local hooks,dbState={}, {games={},cards={},journal={},records={},stops={}}
local delayedReply,dropReply,failWrite,holdWrite,commit=false,false,false,false,nil
local rates={}
local uid=0
local function cp(t)
    if type(t)~="table" then return t end
    local x={};for k,v in t do x[k]=cp(v) end;return x
end
json={encode=cp,decode=cp}
random={token=function() uid+=1;return string.format("%032d",uid) end}
world={get=function() return {hour=21} end}
function net.limit(name,count,ms) rates[name]=count end
local currentCall=call
local noCrew=false
function call(res,method,i)
    assert(res=="coop-deliveries" and method=="city_crew","Only crew lookups are allowed")
    if noCrew then error("no crew") end
    return currentCall(res,method,i)
end
function on(e,fn)
    local old=events[e];events[e]=if old then function(...) old(...);fn(...) end else fn
end
target={add=function(spec) assert(spec.kind=="npc");hooks[500]=spec;return 500 end,remove=function(n) hooks[n]=nil end}
function db.all(sql,_,fn)
    if sql:find("sunset_club") then
        local rows={}
        for _,r in dbState.club or {} do table.insert(rows,cp(r)) end
        for id in dbState.ends or {} do table.insert(rows,{lo="",hi="",card=id,payload=""}) end
        return fn(rows)
    end
    local bucket=if sql:find("sunset_games") then dbState.games elseif sql:find("sunset_album") then dbState.cards else dbState.stops
    local result={}
    for _,x in bucket do if not x.payload or x.payload.phase~="closed" then table.insert(result,cp(x)) end end
    fn(result)
end
function db.one(_,arg,fn) fn(dbState.journal[arg[1]..":"..arg[2]]) end
function db.transaction(batch,done)
    if type(batch[1])=="string" then return done(true) end
    local function save()
        if failWrite then return done(false,"failed") end
        local d=cp(dbState)
        local receipt
        for _,stm in batch do
            local sql,x=stm.query,stm.values
            if sql:find("sunset_club_ends") then
                d.ends=d.ends or {}
                if sql:find("^INSERT") then d.ends[x[1]]=true end
            elseif sql:find("sunset_club") then
                d.club=d.club or {}
                if sql:find("^DELETE") then d.club[x[3]]=nil
                else
                    for id,r in d.club do if r.lo==x[1] and r.hi==x[2] then d.club[id]=nil end end
                    d.club[x[3]]={lo=x[1],hi=x[2],card=x[3],payload=x[4]}
                end
            elseif sql:find("sunset_actions") then
                local k=x[2]..":"..x[3];assert(not d.journal[k])
                for _,r in d.journal do assert(r.id~=x[1] or r.slot~=x[5] and r.revision~=x[4]) end
                receipt=x[7]
                d.journal[k]={id=x[1],revision=x[4],slot=x[5],intent=x[6],receipt=x[7]}
            elseif sql:find("sunset_games") then d.games[x[1]]={id=x[1],payload=x[4],revision=x[2],receipt=receipt}
            elseif sql:find("sunset_scores") then
                assert(not d.records[x[1]..x[2]]);d.records[x[1]..x[2]]=x[3]
            elseif sql:find("sunset_album") then d.cards[x[1]]={owner=x[1],payload=x[2]}
            elseif sql:find("sunset_stops") then d.stops[x[1]]={place=x[1],payload=x[2]}
            else error(sql) end
        end
        dbState=d
        if not dropReply then done(true) end
    end
    if holdWrite then commit=save else save() end
end
local function boot()
    events={};timers={};rpc={};out={}
    SecondSunset({dist=function(p,q)
        if not p or not q then return math.huge end
        return math.sqrt((p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2)
    end,free=function(p) return p and p.zone==0 and p.health~=0 end,point=function(p) return p and p.x~=nil end,
    foot=function(p) return p and p.zone==0 and p.health~=0 and p.car==false and p.velocity.x==0 end,
    tell=function(id,title,line) net.emit(id,"places:notice",{title=title,line=line}) end})
    events.resource_started()
    assert(rates["sunset:move"]==8)
end
local function view(i)
    rpc["sunset:read"](i)
    return out[i]["sunset:view"]
end
local function option(v,act,c)
    for _,o in v.actions do if o.action==act and (not c or o.choice==c) then
        return {session=v.session,expected_revision=v.revision,request_id=v.request_id,action=act,choice=o.choice}
    end end
end
local function plan(i,act,c)
    local v=view(i)
    return assert(option(v,act,c),"missing "..act.."/"..tostring(c).." on "..v.phase.." "..tostring(v.message))
end
local function fire(i,d) rpc["sunset:move"](i,d);return out[i] and out[i]["sunset:view"] end
local function take(i,act,c) return fire(i,plan(i,act,c)) end
local function pair(mode)
    take(1,mode or "inviteLane","2")
    return take(2,"accept")
end
local function entries(t) local j=0;for _ in t do j+=1 end;return j end
local function drop(i)
    local p=people[i];events.player_left(p);people[i]=nil;return p
end
boot()
