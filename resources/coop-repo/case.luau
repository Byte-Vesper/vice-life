-- GDD 0.9, Order 001. Pure rules. This module cannot spawn cars or call wallets.
Suncoast={}
local M=Suncoast
local function copy(x) if type(x)~="table" then return x end;local out={};for k,v in x do out[k]=copy(v) end;return out end
M.copy=copy
function M.member(s,key) for _,m in s.members do if m.key==key then return m end end end
local function revise(s) s.revision+=1;s.ready={} end
local function credit(s,key,what) s.credits[key]=s.credits[key] or {};s.credits[key][what]=true end
function M.new(key,name)
    return {schema=1,id=0,stage="offer",revision=1,leader=key,members={{key=key,name=name,role="driver",connected=true}},ready={},credits={},cleared={}}
end
function M.add(old,key,name)
    if old.stage~="offer" then return nil,"Join the next rehearsal after this order closes." end
    if #old.members>=4 or M.member(old,key) then return nil,"This crew is full or you are already a member." end
    local s=copy(old);table.insert(s.members,{key=key,name=name,role=({"driver","spotter","scout","route lead"})[#s.members+1],connected=true});revise(s)
    return s,"Crew changed. Review the new terms and mark ready again."
end
function M.shares(total,members,id)
    local out={};local n=#members;local base=math.floor(total/n);local extra=total-base*n
    for i,m in members do out[i]={key=m.key,name=m.name,amount=base} end
    for i=1,extra do out[((id+i-2)%n)+1].amount+=1 end
    return out
end
function M.price(startCondition,endCondition,seconds)
    local damage=startCondition-endCondition
    local modifier=if damage<=5 then 250 elseif damage>25 then -400 else 0
    local rush=if seconds<=300 then 150 else 0
    return 1250+modifier+rush,modifier,rush
end
function M.act(old,key,action,args,at)
    local who=M.member(old,key)
    if not who or not who.connected then return nil,"Only connected crew members can act." end
    if old.stage=="closed" or old.stage=="cancelled" then return nil,"This order is closed. Its receipt is unchanged. Use /suncoast next." end
    local s=copy(old)
    if action=="cancel" then s.stage="cancelled";s.reason="Crew cancelled; no penalty and no money movement.";return s,s.reason end
    if action=="ready" then
        if s.stage~="offer" then return nil,"The crew is already dispatched." end
        if tonumber(args[1])~=s.id or tonumber(args[2])~=s.revision then return nil,"The order or terms changed. Review first, then /suncoast ready "..s.id.." "..s.revision end
        s.ready[key]=s.revision;return s,who.name.." approved terms version "..s.revision.."."
    end
    if action=="swap" then
        if s.stage~="offer" or #s.members<2 then return nil,"Swap roles before dispatch with a partner." end
        s.members[1].role,s.members[2].role=s.members[2].role,s.members[1].role;revise(s);return s,"Starting roles swapped. Everyone reviews and readies again."
    end
    if action=="dispatch" then
        if s.stage~="offer" or key~=s.leader then return nil,"The current leader dispatches the approved offer." end
        for _,m in s.members do if not m.connected or s.ready[m.key]~=s.revision then return nil,"Before dispatch, every crew member must be connected in Free Roam and approve the current terms. Returning members review and approve again." end end
        s.stage="search";s.dispatchedAt=at;return s,"Mari: Two blue Dominators. The order ends in 27. Check both leads; leave other cars alone."
    end
    if action=="inspect" then
        if s.stage~="search" then return nil,"Inspect the two sightings during the search." end
        local lead=string.lower(args[1] or "")
        if lead=="a" then
            if s.cleared.a then return nil,"Lead A is already cleared. Its car remains untouched." end
            s.cleared.a=true;credit(s,key,"cleared wrong plate")
            return s,"Lead A: blue Dominator, painted plane, plate ending 72. Cleared. No vehicle touched."
        elseif lead=="b" then
            s.stage="identified";s.identifiedBy=key;credit(s,key,"identified matching lead")
            return s,"Lead B: blue Dominator behind the block, plate ending 27. Paper target confirmed. Ellis: left door was dented already."
        end
        return nil,"Choose /suncoast inspect a or /suncoast inspect b."
    end
    if action=="pickup" then
        if s.stage~="identified" then return nil,"Confirm the matching sighting before pickup." end
        s.stage="recovering";s.pickedAt=at;s.startCondition=80;credit(s,key,"accepted pickup inspection")
        return s,"Pickup sheet signed: body 80%, existing left-door dent. The simulated rush clock starts here. Pin direct or boulevard."
    end
    if action=="route" then
        if s.stage~="recovering" then return nil,"Choose a return route after pickup." end
        local route=string.lower(args[1] or "")
        if route~="direct" and route~="boulevard" then return nil,"Choose direct or boulevard." end
        s.route=route;credit(s,key,"chose return route")
        return s,if route=="boulevard" then "Dani: the boulevard gives you room. Route pinned on the case card." else "Dani: the service lane is shorter and rough. Route pinned on the case card."
    end
    if action=="intake" then
        if s.stage~="recovering" or not s.route then return nil,"Choose a return route before the sample intake." end
        local condition,speed=args[1],args[2]
        local ending=({clean=76,normal=70,severe=50})[condition or ""]
        local seconds=({fast=280,slow=312})[speed or ""]
        if not ending or not seconds then return nil,"Sample intake: clean|normal|severe and fast|slow." end
        local total,modifier,rush=M.price(s.startCondition,ending,seconds)
        credit(s,key,"completed sample intake")
        local shares=M.shares(total,s.members,s.id)
        for _,share in shares do
            share.status=if s.credits[share.key] then "simulated" else "needs review"
        end
        s.receipt={id=tostring(s.id)..":rehearsal",simulated=true,base=1250,condition=modifier,rush=rush,total=total,shares=shares,endingCondition=ending,seconds=seconds,credits=copy(s.credits)}
        s.stage="closed";return s,"Ellis signed the simulated receipt. No /money change, reputation change or vehicle handoff."
    end
    return nil,"Use review, ready <version>, swap, dispatch, inspect a|b, pickup, route, intake or cancel."
end
function M.connection(old,key,connected,at)
    if not M.member(old,key) then return nil end
    local s=copy(old);local m=M.member(s,key);m.connected=connected
    if s.stage=="offer" and not connected then s.ready[key]=nil end
    if not M.member(s,s.leader).connected then for _,other in s.members do if other.connected then s.leader=other.key;break end end end
    local online=0;for _,other in s.members do if other.connected then online+=1 end end
    if online==0 then s.idleSince=s.idleSince or at else s.idleSince=nil end
    return s
end
function M.tick(old,at)
    if old.stage~="closed" and old.stage~="cancelled" and old.idleSince and at-old.idleSince>=90 then
        local s=copy(old);s.stage="cancelled";s.reason="No crew returned within 90 seconds. Technical cancellation, no penalty.";return s
    end
end
