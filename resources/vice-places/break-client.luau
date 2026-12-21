-- Short ambient scenarios. Neither the user's input nor the order waits
-- for a pose. A different resource's clip must never be stopped here.
local active,previous,closed
local hashes={drink="68AA60CB",meal="A399EA23"}
local function release()
    local old=active;active=nil
    if not old or not anim or not anim.scenario then return end
    local ok,state=pcall(anim.scenario_is,old.hash)
    if ok and (state=="asked" or state=="playing") then pcall(anim.scenario,nil) end
end
local function available()
    if closed or (StreetView and StreetView.muted()) or (IsNuiFocused and IsNuiFocused())
        or (input and input.overlay_busy and input.overlay_busy())
        or (phone and phone.state and phone.state()~=-1) then return false end
    local id=PlayerPedId()
    return id and id~=0 and not IsPedInAnyVehicle(id,false) and not IsPedDeadOrDying(id,true)
        and not IsPedRagdoll(id) and GetEntitySpeed(id)<0.55
end
net.on("places:break",function(d)
    if closed or type(d)~="table" or type(d.ticket)~="string" or not hashes[d.kind] or previous==d.ticket
        or not anim or not anim.scenario or not anim.scenario_is or not now then return end
    previous=d.ticket
    local ok,safe=pcall(available)
    if not ok or not safe or active then return end
    local hash=hashes[d.kind]
    local ran,yes=pcall(anim.scenario,hash,{enter=true})
    if ran and yes then active={hash=hash,untilTime=now()+8} end
end)
on("tick",function()
    if not active then return end
    local ok,safe=pcall(available)
    if not ok or not safe or now()>=active.untilTime then return release() end
    local read,state=pcall(anim.scenario_is,active.hash)
    if read and not state then active=nil end
end)
local function close() closed=true;release() end
on("resource_stopping",close)
on("resource_stopped",close)
