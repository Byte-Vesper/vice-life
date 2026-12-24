local revision,orderId=nil,nil
local nightStopped
net.on("suncoast:field",function(s)
    if marker then
        for _,name in {"target","bay"} do
            local p=s and s[name]
            if p then marker.set("suncoast-"..name,{x=p.x,y=p.y,z=p.z,colour=if name=="bay" then "blue" else "red",scale=2})
            else marker.clear("suncoast-"..name) end
        end
    end
end)
net.on("suncoast:state",function(s) revision=s.revision;orderId=s.id end)
local paperRows={
        {id="back",label="Back to Suncoast Recovery"},
        {id="review",label="Review current case and paper terms"},{id="new",label="Start a new solo draft; invite friends by command"},
        {id="ready",label="Approve the reviewed terms version"},{id="swap",label="Propose swapping the starting roles"},
        {id="dispatch",label="Dispatch after every member approves"},{id="a",label="Inspect sighting A · plate ending 72"},
        {id="b",label="Inspect sighting B · plate ending 27"},{id="pickup",label="Confirm the existing-damage sheet"},
        {id="wide",label="Pin the wider boulevard"},{id="direct",label="Pin the direct service lane"},
        {id="clean",label="Sample intake · clean and slow"},{id="fast",label="Sample intake · normal and fast"},
        {id="severe",label="Sample intake · severe and slow"},{id="cancel",label="Cancel without money or reputation effects"},
    }
local actions={review="review",new="new",swap="swap",dispatch="dispatch",a="inspect a",b="inspect b",pickup="pickup",wide="route boulevard",direct="route direct",clean="intake clean slow",fast="intake normal fast",severe="intake severe slow",cancel="cancel"}

-- Keep the HTML board, native F3 actions and the headless command path in sync.
local state,active,paper,gps,signature=nil,false,false,nil,nil
local sentHud,reading,openReport=false,nil,nil
local function note(line)
    if ui.notify then ui.notify(line,5500) end
end
local function nui(data)
    if type(SendNUIMessage)~="function" then return false end
    local ok,sent=pcall(SendNUIMessage,data)
    return ok and sent~=false
end
local function refresh() net.emit("suncoast:request","view") end
local function hide()
    if active then
        active=false;reading=nil
        nui({type="close"})
        SetNuiFocus(false,false)
    end
end
local function point(s)
    if not s then return nil end
    if s.transfer then return s.bay or s.target end
    if s.sighting and s.radioDesk then return s.radioDesk end
    if s.order==6 and s.night then return s.turn or s.target or s.bay end
    if s.phase=="radio" or s.phase=="relay" or s.phase=="predict" then return nil end
    if s.phase=="walkback" then return s.turn or s.bay end
    if s.phase=="concierge" or s.phase=="roster" or s.phase=="exitplan" then return s.bay end
    if s.phase=="evidence" then return if s.preferBlue then s.bay else s.target or s.bay end
    if s.phase=="returning" then return s.turn or s.bay end
    if s.phase=="clearing" then return s.parked end
    if s.phase=="identified" or s.phase=="returned" then return s.bay end
    if s.phase=="survey" then return s.bay or s.target end
    return s.target
end
local function clearGPS()
    if gps and map and map.waypoint_release then pcall(map.waypoint_release,gps) end
    gps=nil
end
local function navigate(quiet)
    local p=point(state)
    if not p or not map or not map.waypoint or not map.waypoint_release then return note(if state and state.transfer then "Use the transfer marker on your map." else "Use the ground markers for this step.") end
    local called,ok,id=pcall(map.route or map.waypoint,p.x,p.y,p.z)
    if (not called or not ok) and map.route then called,ok,id=pcall(map.waypoint,p.x,p.y,p.z) end
    if called and ok and type(id)=="number" then
        gps=id;state.keptPin=nil
        if not quiet then note("Work GPS set.") end
    else note(if state.transfer then "GPS unavailable. Use your map." else "GPS unavailable. Follow the ground marker.") end
end
local lastDestination
local function draw(s)
    local p=point(s)
    local dest=if p then tostring(p.x).."/"..tostring(p.y).."/"..tostring(p.z) else ""
    if dest~=lastDestination then
        clearGPS();lastDestination=dest
        if s.transfer and s.phase=="returning" then
            -- Never guess that the route is free after a failed read.
            local ok,x,y=pcall(waypoint)
            if ok and x==nil and y==nil then navigate(true) end
        end
    end
    local marks={}
    for _,spec in {{"radioDesk","blue","Spotter radio · Compare sightings"},{"alternate","red","Stop B"},{"target","red",if s.order==6 then "Night pickup • Tempesta" elseif s.order==5 then "Paragon • Valet pickup" elseif s.order==4 then (if s.alternate then "Stop A" else "Last Stop • Assigned site") elseif s.order==3 then "Red • Plate report" elseif s.order==2 then "Family pickup" elseif s.pinned then "Rear lot · 27" else "Search area"},{"bay","blue",if s.order==3 then "Blue • Customer window" else "Suncoast bay 06"},{"turn","blue",if s.order==6 then "Signal post" elseif s.order==5 then "Service arch" else "Wide turn"},{"parked","red","Parked recovery car"}} do
        local slot,colour,title=spec[1],spec[2],spec[3]
        if s.transfer and slot=="target" then title="Transfer pickup" end
        local q=s[slot]
        local id="recovery-"..slot
        if q then
            if s.transfer and slot=="bay" then
                -- Display height is a placeholder. Never place a 3D marker there.
                title=if s.fuelStop then s.transfer.service.name else s.transfer.name
                if marker and marker.clear then pcall(marker.clear,id) end
            elseif marker and marker.set then pcall(marker.set,id,{x=q.x,y=q.y,z=q.z,colour=colour,scale=if slot=="bay" then 3 else 2}) end
            table.insert(marks,{x=q.x,y=q.y,z=q.z,kind="place",label=title})
        elseif marker and marker.clear then pcall(marker.clear,id) end
    end
    if map and map.marks then pcall(map.marks,if #marks>0 then marks else nil) end
end
local function offered(id)
    if not state then return false end
    for _,a in state.actions do if a.id==id then return true end end
    return false
end
local function action(id,stamp)
    if not state or stamp~=state.stamp or not offered(id) then refresh();return false end
    net.emit("suncoast:request",id,stamp)
    return true
end
-- Native controls are local to the exact, stationary, shared driver's seat.
-- The board remains usable without a vehicle binding or any of these natives.
local open
local road=SuncoastRoadClient and SuncoastRoadClient(action,function(verb,what) if verb=="comparePlate" then openReport(what) else open() end end)
-- Local keyboard hint only. Build 198 has no pad-chord name getter.
-- Keep the native target picker and all controller actions available.
local function targetKey()
    if not input or not input.action_key then return nil end
    local ok,key=pcall(input.action_key,"target")
    if not ok or type(key)~="string" or key=="" or #key>16 or key:find("[%c~]") then return nil end
    if key==" " then return "Space" end
    return key
end
-- One assigned vehicle is real. The painted-plane sighting is a report,
-- not an extra entity, and no client reading is evidence for the server.
local function plateLocation(s)
    local v=NetworkGetEntityFromNetworkId(s.object)
    if not v or v==0 or NetworkGetNetworkIdFromEntity(v)~=s.object then return nil end
    local pos=GetEntityCoords(v,false)
    if not pos or (pos.x==0 and pos.y==0 and pos.z==0) then return nil end
    return pos,v
end
local function plateAnchor(v,pos)
    local bone=GetEntityBoneIndexByName(v,"platelight")
    if not bone or bone<0 then return nil end
    local p=GetWorldPositionOfEntityBone(v,bone)
    if not p or (p.x==0 and p.y==0 and p.z==0) or (p.x-pos.x)^2+(p.y-pos.y)^2+(p.z-pos.z)^2>16 then return nil end
    local visible,x,y=World3dToScreen2d(p.x,p.y,p.z)
    if visible and x>=0.3 and x<=0.7 and y>=0.08 and y<=0.70 then return {x=x,y=y} end
    return nil
end
local function reportPlace(s)
    if not s or not s.sighting or s.phase~="search" or s.pinned or s.sighting.reported
        or not (s.sighting.solo or s.role=="spotter") or not offered("pin") then return nil end
    local mine=me()
    local person=mine and player(mine.id)
    local pt=person and person.pos
    if not pt or person.car or (IsPedInAnyVehicle and PlayerPedId and IsPedInAnyVehicle(PlayerPedId(),false)) then return nil end
    local function near(p) return p and (pt.x-p.x)^2+(pt.y-p.y)^2+(pt.z-p.z)^2<=16 end
    if near(s.radioDesk) then return "desk" end
    local pos,v=plateLocation(s)
    if near(pos) and GetEntitySpeed(v)<=0.3 then
        local ok,anchor=pcall(plateAnchor,v,pos)
        return "car",if ok then anchor else nil
    end
    return nil
end
local function checkPlace(s)
    local ok,place,anchor=pcall(reportPlace,s)
    if ok then return place,anchor end
    return nil
end
local function stillReading(s)
    return reading and s and s.stamp==reading.stamp and s.object==reading.object
        and s.role==reading.role and checkPlace(s)==reading.place
end
openReport=function(what)
    local s=state
    local where=checkPlace(s)
    if active or not where or (where=="car" and (what.kind~="car" or what.car~=s.object))
        or (where=="desk" and what.kind~="zone") then return end
    if not SetNuiFocus or (IsNuiReady and not IsNuiReady()) then return note("Use /recovery status for the report.") end
    if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
    if SetNuiFocus(true,true)==false then return note("Use /recovery status for the report.") end
    active=true
    reading={stamp=s.stamp,object=s.object,role=s.role,place=where}
    local live
    if where=="car" and car and car.plate then
        local ok,value=pcall(car.plate,s.object)
        if ok and type(value)=="string" and #value<=16 and value:find("%S") and not value:find("[%c~]") then live=value end
    end
    if not nui({type="report",car=where=="car",reading=live,stamp=s.stamp}) then hide();note("Use /recovery status for the report.") end
end
-- Presentation only. Local position never authorises a case action.
local function nearbyAction(s)
    if not road or not s.actions then return nil end
    local mine=me()
    local person=mine and player(mine.id)
    local pt=person and person.pos
    if not pt or person.car or (IsPedInAnyVehicle and PlayerPedId and IsPedInAnyVehicle(PlayerPedId(),false)) then return nil end
    local function near(pos) return pos and (pt.x-pos.x)^2+(pt.y-pos.y)^2+(pt.z-pos.z)^2<=16 end
    if s.radioDesk and near(s.radioDesk) then
        if s.sighting and s.sighting.reported and road.bound("pin") then return "pin" end
        if road.bound("photo") then return "photo" end
        if road.bound("pin") then return "pin" end
    end
    if near(s.bay) and road.bound("intakedesk") then return "intakedesk" end
    if not s.object or not s.target then return nil end
    local position,vehicle=plateLocation(s)
    if not near(position) or GetEntitySpeed(vehicle)>0.3 then return nil end
    if s.sighting and s.sighting.reported then return nil end
    for _,verb in {"radioPlate","inspect","pickup"} do
        if road.bound(verb) then return verb end
    end
    return nil
end
local function blockedByGame()
    for _,fn in {IsTitleOverlayOpen,map and map.is_open,input and input.overlay_busy} do
        local ok,up=pcall(fn)
        if ok and up then return true end
    end
    if phone and phone.state then
        local ok,n=pcall(phone.state)
        if ok and type(n)=="number" and n~=-1 then return true end
    end
    return false
end
local search,cueUntil,wasNear=nil,0,false
local function localCue(s)
    local before,old,key,previous=s.inReach,s.covered,s.keyHint,s.pinAnchor
    local ok,verb=false,nil
    if s.order==1 and not s.transfer and me and player then ok,verb=pcall(nearbyAction,s) end
    s.inReach=if ok then verb else nil
    s.pinAnchor=nil
    if s.sighting and road and road.bound("comparePlate") then
        local where,anchor=checkPlace(s)
        if where then s.inReach="comparePlate";s.pinAnchor=anchor end
    end
    s.keyHint=if s.inReach then targetKey() else nil
    local muted=false
    if s.sighting and now then
        -- A new report earns one brief direction. Once reached, the
        -- prompt disappears immediately on departure, even mid-timer.
        local id=s.stamp.."/"..tostring(s.role).."/"..tostring(s.pinned).."/"..tostring(s.sighting.reported)
        if id~=search then search=id;cueUntil=now()+4;wasNear=false end
        if s.inReach then wasNear=true end
        muted=not s.inReach and (wasNear or now()>=cueUntil)
    else search=nil end
    s.covered=muted or (not active and blockedByGame())
    return before~=s.inReach or old~=s.covered or key~=s.keyHint or (previous~=nil)~=(s.pinAnchor~=nil)
        or (previous and s.pinAnchor and (math.abs(previous.x-s.pinAnchor.x)>0.003 or math.abs(previous.y-s.pinAnchor.y)>0.003))
end
local cueAt=0
on("hud_changed",function(show)
    if show and state and state.sighting and not active and now then
        cueUntil=now()+4;wasNear=false;cueAt=0
    end
end)
local function seated(s)
    if not s or s.role~="driver" or not s.object or not s.vehicle then return false end
    local ped=PlayerPedId()
    if not ped or ped==0 then return false end
    local veh=GetVehiclePedIsIn(ped,false)
    return veh and veh~=0 and NetworkGetNetworkIdFromEntity(veh)==s.object
        and GetPedInVehicleSeat(veh,-1)==ped and GetEntitySpeed(veh)<=0.3
end
local function releaseFlash()
    local held=car.lights_held()
    if held and held.indicators=="hazard" then
        held.indicators=nil
        car.lights(held)
    end
end
local flash,engine,flashKey,wasDown,lockNote
local nextRead,nextSeat=0,0
local function releaseEngine()
    if engine then engine=nil;pcall(car.engine) end
end
local function releaseSignals()
    if flash then flash=nil;pcall(releaseFlash) end
end
local function keys(s)
    if not s or not s.transfer or (s.phase~="boarding" and s.phase~="returning") or not seated(s)
        or not car.key_locked() or not car.unlock_keys then return false end
    if car.unlock_keys()~=true then return false end
    if car.engine and car.engine(true)==true then engine=true end
    return true
end
local function observe(s)
    if s.scanAt and me and player then
        local mine=me()
        local q=mine and player(mine.id)
        local pos=q and q.pos
        if pos and (pos.x-s.scanAt.x)^2+(pos.y-s.scanAt.y)^2>15^2 then return end
    end
    local h=car.health(s.object)
    if not h or type(h.body)~="number" or type(h.parts)~="number" then return end
    local plate=car.plate and car.plate(s.object)
    if plate and plate:gsub(" ","")~=s.vehicle.plate:gsub(" ","") then return end
    net.emit("suncoast:reading",s.number,s.object,s.observe,h.body,h.parts,plate)
end
local function roadControls(s,t,ready)
    if not seated(s) then releaseSignals();return end
    if s.transfer and (s.phase=="boarding" or s.phase=="returning") and car.key_locked and lockNote~=s.number and car.key_locked() then
        lockNote=s.number;note("Assigned car locked? Use /recovery keys while parked.")
    end
    if not (ready or s.phase=="returned") then releaseSignals();return end
    local key=tostring(s.number).."/"..s.phase
    if key==flashKey or not car.lights or not car.lights_held then return end
    local l=car.lights()
    if not l or l.indicators~="off" then return end
    local held=car.lights_held()
    if not held or next(held) then return end
    flashKey=key;flash=t+2
    car.lights({indicators="hazard"})
end
on("tick",function()
    releaseEngine()
    if road then road.tick() end
    if reading and (not stillReading(state) or (IsTitleOverlayOpen and IsTitleOverlayOpen())) then hide() end
    if state and sentHud and not active and now and now()>=cueAt then
        cueAt=now()+(if state.pinAnchor then 0.08 else 0.25)
        if localCue(state) then nui({type="state",data=state}) end
    end
    if not car or not now then return end
    local t=now()
    if flash and t>=flash then releaseSignals() end
    local s=state
    if not s or not s.vehicle or s.role~="driver" or not s.object then
        if flash then releaseSignals() end
        wasDown=false;return
    end
    if s.observe and s.phase~="review" and t>=nextRead and car.health then
        nextRead=t+0.8;pcall(observe,s)
    end
    local ready=s.fuelStop and offered("refuel")
    if t>=nextSeat then
        nextSeat=t+0.2
        if s.transfer or s.phase=="returned" or flash then pcall(roadControls,s,t,ready) end
    end
    if not ready or not car.horn then wasDown=nil;return end
    local ok,down=pcall(car.horn)
    if ok and down and wasDown==false and not active then
        local checked,here=pcall(seated,s)
        if checked and here then action("refuel",s.stamp) end
    end
    wasDown=if ok then down else nil
end)
local choices={}
local function menu()
    if not paper and SetNuiFocus and (not IsNuiReady or IsNuiReady()) then return end
    if paper then ui.page({title="Suncoast paper rehearsal",rows=paperRows});return end
    choices={}
    local rows={{id="board",label="Open dispatch board"},{id="sync",label="Refresh call and nearby crew"}}
    if state then
        for _,a in state.actions do
            local id="job_"..a.id
            local label=a.label
            if a.id=="relay" and state.runSheet then label="Relay Dani’s update (read /recovery status)" end
            if #label>74 then label=string.sub(label,1,(utf8.offset(label,17) or 2)-1).."…" end
            if a.id=="ready" then
                local fee=if state.order==3 then (if #state.members==1 then "$600" else "$300") else "split"
                label=if state.walk then "Approve 00"..state.order.." • walk only • "..state.role else "Approve 00"..(state.order or 1).." • simulated "..fee.." • "..state.role
            end
            if a.id=="ready" or a.id=="dispatch" then label=label.." #"..state.number.." v"..state.revision end
            choices[id]={verb=a.id,stamp=state.stamp}
            table.insert(rows,{id=id,label=label})
        end
        if point(state) then table.insert(rows,{id="gps",label="Replace my GPS waypoint with the objective"}) end
    end
    table.insert(rows,{id="paper",label="Paper rehearsal • practice separately"})
    ui.page({title="Suncoast Recovery",rows=rows})
end
open=function()
    if reading then hide() end
    paper=false;menu();refresh()
    if type(SetNuiFocus)~="function" or (IsNuiReady and not IsNuiReady()) then
        return note("Board loading or unavailable. Open Suncoast Recovery in the game menu or use /recovery status.")
    end
    if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
    if SetNuiFocus(true,true)==false then return note("Open Suncoast Recovery in the game menu.") end
    active=true
    if not nui({type="open",data=state}) then hide();note("Board unavailable. Open Suncoast Recovery in the game menu.") end
end
local showText=false
register_command("recovery",function(_,args)
    local verb=args and args[1]
    if not verb then return open() end
    if verb=="close" then return hide() end
    if verb=="keys" then
        local ok,done=pcall(keys,state)
        return note(if ok and done then "Transfer key accepted." else "Use only in the parked, key-locked transfer car as its driver.")
    end
    if verb=="status" then showText=true;return refresh() end
    if verb=="gps" then return navigate() end
    if verb=="drive" and offered("drive") then action(verb,state.stamp);return open() end
    if not action(verb,state and state.stamp) then note("Refresh with /recovery status for current actions.") end
end,{help="Suncoast dispatch board and simulated recovery",usage="/recovery [drive|status|gps|keys|close|action]"})
on("resource_started",function() menu();refresh() end)
on("resource_stopping",function() if road then road.close() end;releaseEngine();releaseSignals();state=nil;hide();draw({});clearGPS() end)
on("menu_select",function(id)
    if paper then
        if id=="back" then paper=false;menu();refresh()
        elseif id=="ready" then if revision and orderId then execute("suncoast ready "..orderId.." "..revision) else execute("suncoast review") end
        elseif actions[id] then execute("suncoast "..actions[id]) end
        return
    end
    if id=="paper" then paper=true;menu();note("Reopen the game menu for the paper rehearsal.")
    elseif id=="board" then open()
    elseif id=="sync" then refresh()
    elseif id=="gps" then navigate()
    elseif choices[id] then action(choices[id].verb,choices[id].stamp) end
end)
local function yardStatus(s)
    local d=s.yard
    local msg=(d.name or "Southside").." • Paper only. "..s.objective
    if d.step=="offer" then
        msg..=" $"..d.total.." of $"..d.price..". Your share $"..d.charge..". After signing $"..d.after.."."
        for _,m in d.members do msg..=" "..m.name.." $"..m.pledge..(if m.signed then " signed" else " pending") end
    elseif d.step=="job" then msg..=" "..d.request.." $"..d.pay.." crew."
    elseif d.till then msg..=" Till $"..d.till.." • Held $"..d.held..". "..(d.detail or "") end
    return msg
end
local function sundayStatus(s)
    local d=s.sunday
    local lead=if d.client then d.client.." • $"..d.share.." each. " else ""
    local money=if d.till then " Paper till $"..d.till.."." else ""
    local detail=d.note or d.preview or d.detail
    if d.step=="offer" then detail=d.promise.." $125 wage. "..d.fallback end
    return lead..s.objective..(if detail then " "..detail else "")..money
end
local reviewedOffer,nightTicket
net.on("suncoast:board",function(s)
    if type(s)~="table" or type(s.stamp)~="string" or type(s.actions)~="table" then return end
    -- Local gauge only. Never infer a successful fill from a client's reading.
    if s.transfer and s.vehicle and s.object and car and car.fuel and (s.phase=="boarding" or s.phase=="returning" or s.phase=="returned") then
        local ok,gauge=pcall(car.fuel,s.object)
        if ok and type(gauge)=="number" and gauge>=0 and gauge<=1 then s.vehicle.tank=math.floor(gauge*100+0.5) end
    end
    local moved=not state or state.phase~=s.phase
    if s.yard and not active and not showText and (not state or state.stamp~=s.stamp) then note(yardStatus(s)) end
    if s.sunday and not active and not showText and (not state or state.stamp~=s.stamp) then
        note("Sundays Off • "..sundayStatus(s).." /recovery")
    end
    if moved and s.sighting then hide() end
    if moved and s.transfer and (s.phase=="boarding" or s.phase=="returning"
        or (s.lead and (s.phase=="invite" or (s.phase=="survey" and state and state.phase=="board")))) then hide() end
    if moved or not state or s.object~=state.object or s.fuelStop~=state.fuelStop then
        releaseSignals();nextRead=0;wasDown=nil
    end
    if s.work and (not state or not state.work) then hide() end
    local stateBefore=state and state.yard and state.yard.starling
    state=s
    if road then road.update(s) end
    if reading and not stillReading(s) then hide() end
    local n=s.yard and s.yard.starling
    if n and n.id==nightTicket and n.stage=="line" and road and (road.bound("yWarn") or road.bound("ySlide")) then
        hide()
        note(s.objective.." Face your partner or use /recovery.")
    elseif n and n.stage=="choice" and road and road.bound("reviewNight") and not active and (not stateBefore or stateBefore.stage~="choice") then
        note("Both clues shared. Face your partner to compare them or open /recovery.")
    end
    if not s.yard or s.yard.step~="wait" then nightTicket=if n and n.stage=="ticket" then n.id else nil end
    local q=s.yard and s.yard.pier
    if q and q.stage=="dock" and q.id==reviewedOffer and road and road.bound("yRelay") then
        hide()
        note("Pier Nine • Face your partner to call the fuel dock. Either of you can start. /recovery for the desk.")
    elseif q and q.stage=="proof" and road and road.bound("yFile") and not active then
        note("The clerk signed. Face your partner to file the handoff or use /recovery.")
    end
    if not s.yard or s.yard.step~="wait" then
        reviewedOffer=if q and q.stage=="quote" then q.id else nil
    end
    local sig=s.stamp..tostring(s.preferBlue)..tostring(s.target~=nil)..tostring(s.bay~=nil)..(s.route or "")..tostring(s.pinned)..tostring(s.turn~=nil)..tostring(s.alternate~=nil)
    for _,a in s.actions do sig=sig.."/"..a.id end
    if sig~=signature or s.parked then
        signature=sig
        if not paper then menu() end
        draw(s)
    end
    local inJob=s.phase~="board" and s.phase~="complete"
    local presented=false
    if inJob then
        if waypoint and not gps and point(s) then
            local ok,x,y=pcall(waypoint)
            s.keptPin=ok and type(x)=="number" and type(y)=="number"
        end
        localCue(s)
    end
    if active or inJob or sentHud then
        presented=nui({type="state",data=s})
        sentHud=inJob
    end
    if moved and inJob and not active and (not presented or s.phase=="review") then note(s.objective) end
    if moved and s.phase=="complete" and s.receipt and s.receipt.transfer and not active then
        note("Delivered to "..s.receipt.transfer.." • Slip #"..s.receipt.id.." • /recovery")
    end
    if s.phase=="evidence" and moved then note("Order dated "..s.issued.." • Plate "..s.registration.." • Verify on foot.") end
    if s.phase=="favor" and moved then note("Family sticker • "..s.sticker.."   /   Ellis • old left door dent") end
    if s.night and s.night.line and (moved or s.phase=="signal" and s.night.stopped~=nightStopped) and not active then note(s.night.line) end
    nightStopped=s.night and s.night.stopped
    local pass=s.valet
    local booking=if pass then pass.hotel.." • "..pass.guest.." • "..pass.time.." • "..(pass.note or pass.gate or "See desk") else ""
    if pass and moved and not active then note(booking) end
    local sheet=s.runSheet
    if sheet and moved and not active then
        if sheet.clue then note(sheet.clue) end
        if sheet.signA and s.phase=="predict" then note("A • "..sheet.signA.." / B • "..sheet.signB) end
    end
    if showText then
        showText=false
        local names={}
        for _,a in s.actions do table.insert(names,a.id) end
        local clue=if s.phase=="favor" then " Sticker • "..s.sticker.."   /   old left door dent." else ""
        if s.sighting then clue=" File 27 • Painted plane 72 / Rear lot 27." end
        if s.phase=="evidence" then clue=" Plate "..s.registration.." • Issued "..s.issued.."." end
        if s.night and s.night.line then clue=" "..s.night.line end
        if pass then clue=" "..booking end
        if sheet then
            clue=" "..sheet.plate.." • "..(sheet.clue or sheet.first)
            if sheet.signA then clue=clue.." A • "..sheet.signA.." / B • "..sheet.signB end
            if sheet.remaining then clue=clue.." • "..sheet.remaining.." s" end
        end
        if s.badge and s.phase=="board" then clue=" "..s.badge.rank.." • "..s.badge.points.." company rep." end
        note((if s.yard then yardStatus(s) elseif s.sunday then sundayStatus(s) else s.objective..clue).." /recovery "..table.concat(names," | "))
    end
end)
net.on("suncoast:notice",function(line,ok)
    if reading then
        if ok==false then hide();note(line) end
    elseif active then nui({type="notice",line=line,ok=ok}) else note(line) end
end)
if type(RegisterNUICallback)=="function" then
    RegisterNUICallback("close",function(_,cb) hide();cb({ok=true}) end)
    RegisterNUICallback("act",function(data,cb)
        if not active or type(data)~="table" or type(data.id)~="string" then cb({ok=false});return end
        if reading then
            local valid=data.id=="pin" and data.stamp==reading.stamp and stillReading(state)
            hide()
            cb({ok=valid and action("pin",data.stamp) or false})
            return
        end
        if data.id=="refresh" then refresh();cb({ok=true});return end
        if data.id=="gps" then
            if data.stamp and (not state or state.stamp~=data.stamp) then cb({ok=false});return end
            navigate();cb({ok=gps~=nil});return
        end
        cb({ok=action(data.id,data.stamp)})
    end)
end
