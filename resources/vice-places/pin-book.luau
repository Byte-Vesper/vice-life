-- One optional memento per unordered pair. This write path never locks
-- the regular Sunset store on error. No public events, player names or chats.
local CREATE="CREATE TABLE IF NOT EXISTS sunset_club(lo TEXT NOT NULL,hi TEXT NOT NULL,card TEXT NOT NULL UNIQUE,payload TEXT NOT NULL,PRIMARY KEY(lo,hi),CHECK(lo<hi))"
local SEAL="CREATE TABLE IF NOT EXISTS sunset_club_ends(id TEXT PRIMARY KEY)"
local TRIM="DELETE FROM sunset_club_ends WHERE id IN (SELECT id FROM sunset_games WHERE phase='closed')"
local END="INSERT OR IGNORE INTO sunset_club_ends(id) VALUES(?)"
local READ="SELECT lo,hi,card,payload FROM sunset_club UNION ALL SELECT '', '', id, '' FROM sunset_club_ends"
local PUT="INSERT INTO sunset_club(lo,hi,card,payload) VALUES(?,?,?,?) ON CONFLICT(lo,hi) DO UPDATE SET card=excluded.card,payload=excluded.payload"
local REMOVE="DELETE FROM sunset_club WHERE lo=? AND hi=? AND card=?"

local function valid(m)
    return type(m)=="table" and type(m.origin)=="string" and #m.origin>0
        and m.rules==1 and type(m.round)=="number" and m.round>0 and m.round%1==0
        and type(m.score)=="number" and m.score%1==0 and m.score>=0 and m.score<30
        and (m.by=="lo" or m.by=="hi") and type(m.pin)=="number" and m.pin%1==0 and m.pin>=1 and m.pin<=10
        and (m.frame==1 or m.frame==2 or m.frame==3)
        and ((m.result==nil and m.played==nil and m.kept==nil)
            or ((m.result=="hit" or m.result=="miss") and type(m.played)=="string"
            and m.played~=m.origin and (m.kept==nil or m.kept==true)))
end

function SunsetPinBook(changed)
    local cards,ready,pending,stopped,epoch={},false,nil,false,0
    local sealed={}
    local function fault()
        ready=false;pending=nil;cards={};epoch+=1
        print("One Pin Club: check sunset_club. Regular bowling remains open.")
        changed()
    end
    local function load()
        ready=false;pending=nil;epoch+=1
        local n=epoch
        local function guard(fn)
            return function(res,err)
                if stopped or n~=epoch then return end
                if not res or err or not pcall(fn,res) then fault() end
            end
        end
        local ok=pcall(db.transaction,{CREATE,SEAL},guard(function()
            db.all(READ,{},guard(function(rows)
                local copy,ends={},{}
                for _,row in rows do
                    if row.lo=="" and row.hi=="" then ends[row.card]=true;continue end
                    local m=json.decode(row.payload)
                    assert(type(row.lo)=="string" and row.lo<row.hi and type(row.card)=="string"
                        and #row.card==32 and row.card:match("^%w+$") and valid(m))
                    copy[row.card]={lo=row.lo,hi=row.hi,card=row.card,data=m}
                end
                cards=copy;sealed=ends;ready=true
                print("One Pin Club: ready")
                changed()
            end))
        end))
        if not ok then fault() end
    end
    local function find(a,b)
        if not ready or not a or not b or a==b then return end
        for _,r in cards do
            if (r.lo==a and r.hi==b) or (r.hi==a and r.lo==b) then return r end
        end
    end
    local function owned(k,id)
        local r=ready and cards[id]
        if r and (r.lo==k or r.hi==k) then return r end
    end
    local function list(k)
        local ids={}
        for id in cards do if owned(k,id) then table.insert(ids,id) end end
        table.sort(ids)
        return ids
    end
    -- The server serializes actions. A fresh card ID also invalidates stale
    -- removal confirmations when two players replace an old memory.
    local function write(r,m,done,seal)
        if not ready or pending or stopped or (m and not valid(m)) then return false end
        local old=find(r.lo,r.hi)
        if old~=r and (not m or m.result or cards[r.card]) then return false end
        local params={r.lo,r.hi,r.card}
        if m then table.insert(params,json.encode(m)) end
        local marker={deadline=now()+10}
        pending=marker
        local rows={{query=if m then PUT else REMOVE,values=params}}
        if seal then table.insert(rows,{query=END,values={seal}}) end
        if next(sealed) then table.insert(rows,{query=TRIM,values={}}) end
        local ok=pcall(db.transaction,rows,function(res,err)
            if stopped or pending~=marker then return end
            pending=nil
            if not res or err then return fault() end
            if seal then sealed[seal]=true end
            if old then cards[old.card]=nil end
            if m then cards[r.card]={lo=r.lo,hi=r.hi,card=r.card,data=m} end
            done()
        end)
        if not ok then fault() end
        return true
    end
    on("resource_started",load)
    on("resource_stopping",function() stopped=true;pending=nil;ready=false;epoch+=1 end)
    set_interval(1750,function()
        if pending and now()>pending.deadline then load() end
    end)
    return {find=find,list=list,owned=owned,write=write,sealed=function(id) return sealed[id] end,ready=function() return ready end,busy=function() return pending~=nil end}
end
