-- Context actions mirror the existing stamped dispatch actions. The target
-- list is convenience only. The same field checks run on every selection.
function SuncoastRoadClient(submit,review)
    local handles,signature={},nil
    local job,lastNative,stopped=nil,nil,false
    local function clear()
        for id in handles do pcall(target.remove,id) end
        handles={};signature=nil
    end
    local function bind(spec,id,stamp)
        if not target or not target.add or not target.remove then return end
        local ok,key=pcall(target.add,spec)
        if ok and type(key)=="number" then handles[key]={spec=spec,verb=id,stamp=stamp} end
    end
    local function allowed(id,what)
        local h=handles[id]
        if stopped or not h or not what or h.spec.kind~=what.kind or (IsNuiFocused and IsNuiFocused()) then return false end
        return (not h.spec.car or h.spec.car==what.car) and (not h.spec.player or h.spec.player==what.player)
    end
    on("target_check",function(id,what) if handles[id] then return allowed(id,what) end end)
    on("target_selected",function(id,what)
        if allowed(id,what) then
            local h=handles[id]
            if h.verb=="reviewNight" or h.verb=="comparePlate" then review(h.verb,what) else submit(h.verb,h.stamp) end
        end
    end)
    local carActions={radioPlate=true,inspect=true,pickup=true,repair=true,rightcar=true,rescue=true,
        turtle=true,rocket=true,door=true,bumper=true,direct=true,wide=true}
    local function actions(s)
        local sig=s.stamp.."/"..tostring(s.inviter).."/"..tostring(s.object).."/"..tostring(s.clear and s.clear>=3 and s.together)
        for _,a in s.actions do sig..="/"..a.id end
        if sig==signature then return end
        clear();signature=sig
        if s.work then return end
        local night=s.yard and s.yard.starling
        if night and night.partner and night.stage=="choice" and review then
            bind({kind="player",player=night.partner,distance=4,label="Compare clues at G11"},"reviewNight",s.stamp)
        end
        local compare=false
        if s.sighting and not s.pinned and not s.sighting.reported and (s.role=="spotter" or s.sighting.solo) then
            if s.object then
                bind({kind="car",car=s.object,distance=4,label="Check plate"},"comparePlate",s.stamp)
                for _,h in handles do if h.verb=="comparePlate" then compare=true end end
            end
            if s.radioDesk then
                local b=s.radioDesk
                bind({kind="zone",zone={x=b.x,y=b.y,z=b.z,radius=1},distance=3,label="Check plate"},"comparePlate",s.stamp)
            end
        end
        for _,a in s.actions do
            local id=a.id
            local friend=s.transfer and id:match("^pair_(%d+)_")
            local again=id:match("^next_pair_(%d+)_")
            local peer=s.yard and s.yard.pier and s.yard.pier.partner
            if night and night.partner and (id=="yWarn" or id=="ySlide" or id=="yPinSlide") then
                bind({kind="player",player=night.partner,distance=4,label=a.label},id,s.stamp)
            elseif peer and (id=="yRelay" or id=="yFile") then
                bind({kind="player",player=peer,distance=4,label=a.label},id,s.stamp)
            elseif again then
                bind({kind="player",player=tonumber(again),distance=10,label=a.label},id,s.stamp)
            elseif s.nextCall and id=="decline" and s.inviter and not s.lead then
                bind({kind="player",player=s.inviter,distance=10,label="Pass on "..s.nextCall},id,s.stamp)
            elseif s.nextCall and s.bay and s.target and (id=="ready" or id=="swap") then
                local b=s.bay
                local title=if id=="ready" then "Approve "..s.nextCall.." · "..s.role.." · v"..s.revision else a.label
                bind({kind="zone",zone={x=b.x,y=b.y,z=b.z,radius=2},distance=4,label=title},id,s.stamp)
            elseif friend then
                bind({kind="player",player=tonumber(friend),distance=10,label=if s.transfer.roadside then "Invite on a roadside call" else "Invite on a transfer"},id,s.stamp)
            elseif id=="accept" and s.inviter then
                bind({kind="player",player=s.inviter,distance=10,
                    label=if s.transfer then "Join as escort" else "Join Suncoast · "..(s.nextCall or s.title or "Story call")},id,s.stamp)
            elseif id=="dispatch" and s.phase=="survey" and s.bay and s.lead then
                bind({kind="zone",zone={x=s.bay.x,y=s.bay.y,z=s.bay.z,radius=2},distance=4,label=a.label},id,s.stamp)
            elseif id=="place" and s.transfer and s.target then
                bind({kind="zone",zone={x=s.target.x,y=s.target.y,z=s.target.z,radius=2},distance=10,label="Place assigned Dominator"},id,s.stamp)
            elseif s.radioDesk and (id=="photo" or id=="pin") and (s.cleared or s.sighting.reported) then
                local b=s.radioDesk
                bind({kind="zone",zone={x=b.x,y=b.y,z=b.z,radius=2},distance=4,label=a.label},id,s.stamp)
            elseif id=="intakedesk" and s.bay then
                bind({kind="zone",zone={x=s.bay.x,y=s.bay.y,z=s.bay.z,radius=2},distance=4,label="Check in at the bay"},id,s.stamp)
            elseif s.object and not (compare and id=="inspect") and (carActions[id]
                or (id=="release" and s.phase=="returned" and s.together and (s.clear or 0)>=3)) then
                bind({kind="car",car=s.object,distance=4,label=a.label},id,s.stamp)
            end
        end
    end
    local function onFoot()
        local id=PlayerPedId()
        return id and id~=0 and not IsPedInAnyVehicle(id,false) and not IsPedDeadOrDying(id,true)
            and not IsPedRagdoll(id) and GetEntitySpeed(id)<0.6
    end
    local function finish()
        local w=job;job=nil
        if not w then return end
        if w.pose then pcall(anim.scenario,nil) end
        if w.hood then pcall(car.door,w.obj,"hood",false) end
    end
    local function setup(w)
        if not onFoot() then return end
        if w.tech and anim and anim.scenario then
            local ok,yes=pcall(anim.scenario,"14EF9BBA",{enter=true})
            w.pose=ok and yes==true
        end
        if w.holder and w.kind~="rightcar" and car and car.door and car.doors then
            local list=car.doors(w.obj)
            if list and not table.find(list,"hood") then w.hood=car.door(w.obj,"hood",true)==true end
        end
    end
    local function attempt(w)
        if not onFoot() or not car then return "failed" end
        local method=if w.kind=="repair" then car.repair else car.flip
        if not method then return "failed" end
        local done,why=method(w.obj)
        if done then return "ok" end
        if why=="The car is not damaged." then return "intact" end
        if why=="The car is on its wheels." then return "upright" end
        return "failed"
    end
    local function update(s)
        if stopped then return end
        actions(s)
        local w=s.work
        if job and (not w or job.id~=w.id or s.object~=job.obj) then finish() end
        if not w or not s.object or not now or w.id==lastNative then return end
        if not job then
            job={id=w.id,obj=s.object,holder=w.holder,kind=w.kind,tech=w.tech,untilTime=now()+8}
            if not w.commit then pcall(setup,job) end
        end
        if w.commit and w.holder and (w.kind=="repair" or w.kind=="rightcar") then
            local current=job;lastNative=w.id;finish()
            local ok,result=pcall(attempt,current)
            net.emit("suncoast:service",w.id,s.object,if ok then result else "failed")
        end
    end
    local function tick()
        if not job then return end
        local ok,still=pcall(onFoot)
        if not ok or not still or now()>=job.untilTime then finish() end
    end
    local function bound(verb)
        for _,h in handles do if h.verb==verb then return true end end
        return false
    end
    return {update=update,tick=tick,bound=bound,close=function() stopped=true;clear();finish() end}
end
