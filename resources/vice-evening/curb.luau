-- Optional keyboard target. Stock is the default, including every controller.
-- One choice per pickup. Fail over in place, upgrade on the next pickup only.
DraftCurb={}
local provider="HEADKNOCKA-TARGET"
local owner="vice-evening"
local preference,active,native,retired={},{},{},{}
local function invoke(method,...)
    local ok,result,why=pcall(call,provider,method,...)
    if ok then return result,why end
end
local function has(id) return invoke("has",owner,id) end
local function allowed(link)
    local p=player(link.actor.id)
    local pref=preference[link.actor.id]
    return p and p.key==link.actor.key and pref and pref.key==p.key and now()<pref.untilTime
end
local function forget(id)
    local removed,why=invoke("remove",owner,id)
    if removed==true or has(id)==false or (type(why)=="string" and why:find("is not running",1,true)) then
        retired[id]=nil
        return true
    end
    -- If deletion is unconfirmed never open a second prompt over the first.
    retired[id]=true
    return false
end
local function stock(link)
    if link.native then return true end
    local token=target.add(link.spec)
    if not token then return false end
    link.native=token
    native[token]=link
    return true
end
local function fallback(link)
    link.disabled=true
    if forget(link.id) and not stock(link) then link.failed() end
end
function DraftCurb.remove(link)
    if not link then return end
    if link.native then
        native[link.native]=nil
        target.remove(link.native)
    end
    if link.id then
        active[link.id]=nil
        if not link.native then forget(link.id) end
    end
end
function DraftCurb.add(actor,spec,choose,failed)
    local link={actor=actor,spec=spec,choose=choose,failed=failed}
    if allowed(link) and has("curb-presence")==false then
        local id="curb-"..random.token(12)
        link.id=id
        active[id]=link
        local added=invoke("add",{resource=owner,id=id,kind="zone",zone=spec.zone,distance=spec.distance,
            title="Unpaid practice",options={{name="collect",label="Collect the sun tin",icon="box"}},
            see={actor.id},handler="curbPick"})
        if added==true and has(id)==true then return link end
        link.disabled=true
        if not forget(id) then return link end
    end
    if stock(link) then return link end
    if link.id then active[link.id]=nil end
end
function DraftCurb.selected(id,token,what)
    local link=native[token]
    if not link then return false end
    if id==link.actor.id and what and what.kind=="zone" then link.choose(id,what) end
    return true
end
provide("curbPick",function(id,pick)
    if invoking()~=provider or type(pick)~="table" or pick.option~="collect"
        or type(pick.what)~="table" or pick.what.kind~="zone" then return false end
    local link=active[pick.id]
    if not link or link.disabled or link.native or id~=link.actor.id or not allowed(link) then return false end
    -- Both paths enter the original job's identity, staff, role, phase and distance checks.
    link.choose(id,pick.what)
    return true
end)
net.on("firstnight:eye",function(id,enabled)
    if type(enabled)~="boolean" then return end
    local p=player(id)
    if not p or not p.key then return end
    preference[id]=if enabled then {key=p.key,untilTime=now()+6} else nil
    if not enabled then
        for _,link in active do
            if link.actor.id==id and not link.native and not link.disabled then fallback(link) end
        end
    end
end)
on("player_left",function(p) preference[p.id]=nil end)
set_interval(500,function()
    for id in retired do forget(id) end
    for id,link in active do
        if not link.native and (link.disabled or not allowed(link) or has(id)~=true) then fallback(link) end
    end
end)
on("resource_stopping",function()
    for _,link in active do DraftCurb.remove(link) end
    for id in retired do forget(id) end
end)
