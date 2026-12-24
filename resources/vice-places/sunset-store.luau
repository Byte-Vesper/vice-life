-- A saved turn is the session row plus exactly one journal entry. Only the
-- callback publishes the new state. On a lost callback the FIFO read follows
-- the write and reconstructs the room from the last *committed* revision.
local SCHEMA={
    "CREATE TABLE IF NOT EXISTS sunset_party(id TEXT PRIMARY KEY,revision INTEGER NOT NULL,phase TEXT NOT NULL,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS sunset_games(id TEXT PRIMARY KEY,revision INTEGER NOT NULL,phase TEXT NOT NULL,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS sunset_actions(id TEXT NOT NULL,actor TEXT NOT NULL,request TEXT NOT NULL,revision INTEGER NOT NULL,slot TEXT NOT NULL,intent TEXT NOT NULL,receipt TEXT NOT NULL,PRIMARY KEY(actor,request),UNIQUE(id,revision),UNIQUE(id,slot))",
    "CREATE TABLE IF NOT EXISTS sunset_scores(id TEXT NOT NULL,game INTEGER NOT NULL,total INTEGER NOT NULL CHECK(total BETWEEN 0 AND 30),sheet TEXT NOT NULL,PRIMARY KEY(id,game))",
    "CREATE TABLE IF NOT EXISTS sunset_album(owner TEXT PRIMARY KEY,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS sunset_stops(place TEXT PRIMARY KEY,payload TEXT NOT NULL)",
}
local READ="SELECT g.id,g.revision,g.payload,a.receipt FROM sunset_games AS g LEFT JOIN sunset_actions AS a ON a.id=g.id AND a.revision=g.revision WHERE g.phase<>'closed' UNION ALL SELECT g.id,g.revision,g.payload,a.receipt FROM sunset_party AS g LEFT JOIN sunset_actions AS a ON a.id=g.id AND a.revision=g.revision WHERE g.phase<>'closed'"
local CARDS="SELECT owner,payload FROM sunset_album"
local STOPS="SELECT place,payload FROM sunset_stops"
local REPLAY="SELECT id,intent,receipt FROM sunset_actions WHERE actor=? AND request=?"
local LOG="INSERT INTO sunset_actions(id,actor,request,revision,slot,intent,receipt) VALUES(?,?,?,?,?,?,?)"
local SAVE="INSERT INTO sunset_games(id,revision,phase,payload) VALUES(?,?,?,?) ON CONFLICT(id) DO UPDATE SET revision=excluded.revision,phase=excluded.phase,payload=excluded.payload"
local PARTY_SAVE="INSERT INTO sunset_party(id,revision,phase,payload) VALUES(?,?,?,?) ON CONFLICT(id) DO UPDATE SET revision=excluded.revision,phase=excluded.phase,payload=excluded.payload"
local SCORE="INSERT INTO sunset_scores(id,game,total,sheet) VALUES(?,?,?,?)"
local CARD="INSERT INTO sunset_album(owner,payload) VALUES(?,?) ON CONFLICT(owner) DO UPDATE SET payload=excluded.payload"
local STOP="INSERT INTO sunset_stops(place,payload) VALUES(?,?) ON CONFLICT(place) DO UPDATE SET payload=excluded.payload"
local function statement(sql,...)
    return {query=sql,values={...}}
end
function SunsetStore(api)
    local seq=0
    local writable,work,stopped=false,nil,false
    local function fault()
        seq+=1;writable=false;work=nil
        print("Sunset: read only. Check the outing journal before resuming.")
        api.blocked()
    end
    local function load()
        seq+=1
        local current=seq
        writable=false;work=nil
        local function guard(fn)
            return function(value,err)
                if current~=seq or stopped then return end
                if not value or err or not pcall(fn,value) then fault() end
            end
        end
        db.transaction(SCHEMA,guard(function()
            db.all(READ,{},guard(function(games)
                db.all(CARDS,{},guard(function(cards)
                    db.all(STOPS,{},guard(function(stops)
                        api.load(games,cards,stops)
                        writable=true
                        print("Sunset: ready, paused "..#games..", cards "..#cards..", public stops "..#stops)
                    end))
                end))
            end))
        end))
    end
    local function transact(rows,done)
        if not writable or work or stopped then return false end
        local marker={deadline=now()+10}
        work=marker
        local ok=pcall(db.transaction,rows,function(success,err)
            if work~=marker or stopped then return end
            work=nil
            if not success or err then return fault() end
            done()
        end)
        if not ok then fault() end
        return ok
    end
    local function save(game,actor,req,slot,intent,receipt,score,card,done)
        local rows={
            statement(LOG,game.id,actor,req,game.rev,slot,intent,receipt),
            statement(if game.kind=="party" then PARTY_SAVE else SAVE,game.id,game.rev,game.phase,json.encode(game)),
        }
        if score then table.insert(rows,statement(SCORE,game.id,game.round,game.rack.score,json.encode(game.rack.frames))) end
        if card then table.insert(rows,statement(CARD,actor,json.encode(card))) end
        return transact(rows,done)
    end
    local function replay(key,request,done)
        local stamp=seq
        local ok=pcall(db.one,REPLAY,{key,request},function(r,err)
            if not stopped and stamp==seq and not err then done(r) end
        end)
        if not ok then fault() end
    end
    on("resource_started",function() if not pcall(load) then fault() end end)
    on("resource_stopping",function() stopped=true;work=nil;seq+=1 end)
    set_interval(1500,function()
        if work and now()>work.deadline then
            if not pcall(load) then fault() end
        end
    end)
    return {save=save,replay=replay,ready=function() return writable and not stopped end,
        writing=function() return work~=nil end,
        survey=function(k,pt,done) return transact({statement(STOP,k,json.encode(pt))},done) end}
end
