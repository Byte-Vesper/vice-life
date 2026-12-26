local nearby,pin,zone,inspection,visitPending,savePending,selected
local stopped,away=false,true
local grant,guide,doorTarget,closetPending,closetGrant
local browseTarget,matchRequest,sequence=nil,nil,0
local function roomBusy() return StreetView and StreetView.muted() end
local function ask(request) net.emit("places:ask",request) end
local function notice(title,line)
    if ui and ui.game_notice then
        local ok,shown=pcall(ui.game_notice,"card",title,line,5)
        if ok and shown then return end
    end
    if ui and ui.notify then ui.notify(title.." · "..line,4800) end
end
net.on("places:notice",function(data) notice(data.title,data.line) end)
local function release()
    if pin then pcall(map.waypoint_release,pin) end
    if selected and map and map.marks then pcall(map.marks,nil) end
    pin=nil;selected=nil
end
local function street(s)
    if map and map.location then
        local ok,where=pcall(map.location,s.x,s.y,s.z)
        if ok and type(where)=="table" and type(where.street)=="string" and where.street~="" then return where.street end
    end
end
net.on("places:route",function(s)
    release()
    local routed,marked=false,false
    if map and (map.route or map.waypoint) and map.waypoint_release then
        local ran,ok,id=pcall(map.route or map.waypoint,s.x,s.y,s.z)
        if (not ran or not ok) and map.route and map.waypoint then ran,ok,id=pcall(map.waypoint,s.x,s.y,s.z) end
        if ran and ok and type(id)=="number" then pin=id;routed=true end
    end
    if map and map.marks then
        local name=if #s.name<=32 then s.name else "City Guide"
        local ok,result=pcall(map.marks,{{x=s.x,y=s.y,z=s.z,label=name,kind="place",listed=true}})
        marked=ok and result~=false
    end
    selected=s
    if guide then guide.routed(s,routed) end
    local location=street(s)
    local message=if routed then (location or "GPS set") elseif marked then "Check your map" else "GPS unavailable"
    if s.kind=="curb" then
        message..=" · Stop here and wait for your passenger"
    elseif s.kind~="park" then
        message..=if s.kind=="home" then " · Private pin" elseif s.kind=="market" or s.kind=="cafe" then " · Takeout" elseif s.kind=="salon" then " · Use the barber chair" elseif s.staff then " · Staffed counter" elseif s.door then " · Shop entrance" else " · Park anywhere in the block"
    end
    notice(s.name,message)
end)
net.on("places:endRoute",function(data)
    if not selected or (not data.reset and selected.key~=data.key) then return end
    release()
    if data.changed then notice("Shop directions changed","Select the stop again in City Guide.") end
    if data.arrived and not data.paired and not roomBusy() and not data.door and not data.staff then
        local line=if data.kind=="market" or data.kind=="cafe" then "Face a friend for coffee" elseif data.kind=="salon" then "Follow the barber chair prompt" else "City Guide · Visit this stop"
        if ui and ui.notify then ui.notify(data.name.." · "..line,2600) else notice(data.name,line) end
    end
end)
-- Local keyboard hint only. Build 198 has no pad-chord name getter.
-- Keep the native target picker and all controller actions available.
local function targetKey()
    if not input or not input.action_key then return nil end
    local ok,key=pcall(input.action_key,"target")
    if not ok or type(key)~="string" or key=="" or #key>16 or key:find("[%c~]") then return nil end
    if key==" " then return "Space" end
    return key
end
-- A marked block may be centred over a roof. Only labelled staff and
-- measured entrances get a cue in the world. Never turn map Z into ground.
local lastShop,lastWords
local function clearStop()
    if zone then pcall(target.remove,zone);zone=nil end
    if label and label.clear then pcall(label.clear,"counter") end
    lastShop=nil;lastWords=nil
end
local function approach(s)
    if stopped or roomBusy() or not s or not (s.staff or s.door) then
        if lastShop then clearStop() end
        return
    end
    if not away or (IsNuiFocused and IsNuiFocused()) then
        if lastWords and label and label.clear then pcall(label.clear,"counter") end
        lastWords=nil
        return
    end
    local words=if s.kind=="dealer" then "Browse showroom" else "Free fitting"
    -- Clerks use the native interaction, not the zone's Target binding.
    local key=if s.door and not s.staff then targetKey() else nil
    local line=if key then key.." · "..words else words
    if lastShop==s and line==lastWords then return end
    if lastShop~=s then clearStop() end
    lastShop=s;lastWords=line
    if not zone and s.door and not s.staff and target and target.add and target.remove then
        local ok,n=pcall(target.add,{kind="zone",zone={x=s.x,y=s.y,z=s.z,radius=1.8},distance=4,label=words})
        if ok and type(n)=="number" then zone=n end
    end
    if label and label.set then
        if not s.staff and not zone then line="City Guide · Visit this stop" end
        pcall(label.set,"counter",{text=line,x=s.x,y=s.y,z=s.z,range=4,height=if s.staff then 2.2 else 1.15,size=1})
    end
end
if StreetView then
    StreetView.changed=function(active)
        if active then
            visitPending=nil;grant=nil;matchRequest=nil;clearStop()
        elseif not stopped then approach(nearby) end
    end
end
net.on("places:near",function(data)
    nearby=data.shop
    if visitPending and (not nearby or visitPending.key~=nearby.key) then visitPending=nil end
    -- Passing a shop never queues a five-second card or takes focus.
    if lastShop then clearStop() end
    approach(nearby)
end)
local checkStopAt=0
local function requestVisit(key)
    if roomBusy() then return end
    if not nearby or (key and nearby.key~=key) then return notice("Find a shop","Stand still on foot in a shop block.") end
    visitPending={key=nearby.key,untilTime=now()+18}
    if not away then notice(nearby.name,"Put the phone away to enter.") end
end

local function save(objectId)
    savePending={id=objectId,untilTime=now()+4}
    ask({action="finish",object=objectId})
end
net.on("places:save",function(data)
    if not savePending or savePending.id~=data.object or now()>savePending.untilTime then return end
    savePending=nil
    execute("garage save")
    notice("Garage request sent","Check Online's reply in chat.")
end)
local function closet() closetPending=now()+15 end
local secondTarget,doorToken
local function removeDoor()
    if light and light.clear then pcall(light.clear,"porch") end
    if secondTarget then pcall(target.remove,secondTarget);secondTarget=nil end
    doorToken=nil
    if doorTarget then pcall(target.remove,doorTarget);doorTarget=nil end
    if label and label.clear then pcall(label.clear,"room") end
end
net.on("places:door",function(data)
    removeDoor()
    local pt=data.pos
    if not pt then closetPending=nil;closetGrant=nil;return end
    if data.lamp and light and light.set then
        pcall(light.set,"porch",{x=pt.x,y=pt.y,z=pt.z+2.15,colour={255,181,98},range=5.5,intensity=3})
    end
    if not data.onFoot then return end
    if label and label.set then
        local text=if data.food then "Room 8 · Supper saved" elseif data.lamp then "Room 8 · Porch light on" else "Room 8 · Home"
        pcall(label.set,"room",{text=text,x=pt.x,y=pt.y,z=pt.z,height=1.35,range=12,size=0.9})
    end
    if target and target.add then
        local ok,id=pcall(target.add,{kind="zone",zone={x=pt.x,y=pt.y,z=pt.z,radius=1.6},distance=4,label="Open my closet"})
        if ok and type(id)=="number" then doorTarget=id end
        if data.action and data.token then
            local ran,other=pcall(target.add,{kind="zone",zone={x=pt.x,y=pt.y,z=pt.z,radius=1.6},distance=4,label=data.action})
            if ran and type(other)=="number" then secondTarget=other;doorToken=data.token end
        end
    end
end)
net.on("places:closet",function()
    if away and not (IsNuiFocused and IsNuiFocused()) then closetGrant=now()+1.5 end
end)
local function busy()
    if not away then return true end
    if IsTitleOverlayOpen and IsTitleOverlayOpen() then return true end
    if IsNuiFocused and IsNuiFocused() then return true end
    return input and input.overlay_busy and input.overlay_busy()
end
local pickup
local function retrieve(ticket,slot,name)
    pickup={ticket=ticket,slot=slot,name=name,expires=now()+12,sent=false}
end
net.on("places:retrieve",function(data)
    local p=pickup
    if not p or not p.sent or now()>p.expires or p.ticket~=data.ticket or data.slot~=p.slot or p.name~=data.name then return end
    pickup=nil
    if busy() or not p.name:match("^[%w _%-]+$") then return end
    execute("garage "..p.name)
    notice("Garage requested","Check Online’s reply in chat.")
end)
guide=CityPhone.new({visit=requestVisit,ask=ask,save=save,closet=closet,retrieve=retrieve,
    garagePending=function() return pickup~=nil end,
    cancelPending=function() pickup=nil;closetPending=nil end})
local seenArrival=false
net.on("places:arrival",function()
    if seenArrival or stopped then return end
    seenArrival=true
    if nearby or selected or roomBusy() or busy() or (map and map.is_open and map.is_open()) then return end
    if phone and phone.state then
        local ok,n=pcall(phone.state)
        if not ok or n~=-1 then return end
    end
    local label="Menu"
    if input and input.action_key then
        local ok,k=pcall(input.action_key,"spawn")
        if ok and type(k)=="string" and k~="" and #k<=12 and not k:find("[%c~]") then label=if k==" " then "Space" else k end
    end
    -- The compact direction already owns the arrival hint.
end)
net.on("places:model",function(data)
    local r=matchRequest
    if not r or data.seq~=r.seq or data.object~=r.object then return end
    matchRequest=nil
    if stopped or roomBusy() or not away or now()>r.expires or (IsNuiFocused and IsNuiFocused()) then return end
    if type(data.name)~="string" or #data.name>80 or not data.name:match("^[%w][%w _%-]*$") then
        return notice("Showroom","No listing found. Stand still by a shared car between jobs.")
    end
    grant={kind="dealer",query=data.name,expires=now()+1.5}
end)
on("phone_state",function(n)
    away=n==-1
    approach(nearby)
    if not away then
        matchRequest=nil
        -- Reopening the phone after the request went out voids its grant.
        if pickup and pickup.sent then pickup=nil end
    end
    if n==13 or n==0 or n==4 then visitPending=nil;pickup=nil;closetPending=nil end
end)
local nextCheck=0
on("tick",function()
    if nearby and now()>=checkStopAt then
        checkStopAt=now()+0.35
        approach(nearby)
    end
    if matchRequest and now()>matchRequest.expires then
        matchRequest=nil
        if not busy() and not roomBusy() then notice("Showroom","No catalog reply. Try again beside the car.") end
    end
    if pickup and now()>pickup.expires then pickup=nil end
    if pickup and not pickup.sent and not busy() then
        pickup.sent=true;pickup.expires=now()+2
        ask({action="retrieve",ticket=pickup.ticket,slot=pickup.slot})
    end
    if closetPending and now()>closetPending then closetPending=nil end
    if closetGrant and (now()>closetGrant or not away) then closetGrant=nil end
    if closetGrant and not busy() then closetGrant=nil;execute("closet") end
    if closetPending and not busy() then closetPending=nil;ask({action="living",verb="closet"}) end
    if selected and selected.kind=="park" and now()>=nextCheck then
        nextCheck=now()+1
        local mine=me()
        local p=mine and player(mine.id)
        if p and p.pos and (selected.x-p.pos.x)^2+(selected.y-p.pos.y)^2+(selected.z-p.pos.z)^2<=36 then
            release()
            notice("Parking spot","You’re back at the curb you saved.")
        end
    end
    if grant then
        if now()>grant.expires or not away or (IsNuiFocused and IsNuiFocused()) then
            grant=nil
        elseif not busy() then
            local g=grant;grant=nil
            if selected and g.key and selected.key==g.key then release() end
            if g.kind=="dealer" then execute(if g.query then "showroom "..g.query else "showroom")
            else execute("wardrobe fitting") end
        end
    end
    if not visitPending then return end
    if now()>visitPending.untilTime then visitPending=nil;return end
    if busy() then return end
    local k=visitPending.key;visitPending=nil
    if not nearby or nearby.key~=k then return notice("Outside the shop","Walk back to the stop.") end
    ask({action="visit",key=k})
end)
net.on("places:open",function(data)
    if roomBusy() then return end
    if not away or (IsNuiFocused and IsNuiFocused()) then return notice("Finish with the open menu","Visit again when you're ready.") end
    if data.kind~="dealer" and data.kind~="style" then return end
    visitPending=nil
    -- Give the native target picker time to release the controller.
    grant={kind=data.kind,key=data.key,expires=now()+1.5}
end)
-- Local readings only, never a valuation, title check or damage report.
local function value(name,id)
    if not car or not car[name] then return end
    local ok,v=pcall(car[name],id)
    if ok then return v end
end
local function percent(n)
    if type(n)=="number" and n>=0 and n<=1 then return math.floor(n*100+0.5).."%" end
    return "—"
end
local function inspect(id)
    if type(id)~="number" or id<=0 then return end
    local plate=value("plate",id)
    local health=value("health",id)
    local fuel=value("fuel",id)
    local title=if type(plate)=="string" and plate~="" then "Vehicle · "..string.gsub(plate,"[%c~]"," ") else "Vehicle check"
    notice(title,"Body "..percent(type(health)=="table" and health.body).." · Fuel "..percent(fuel))
end
on("resource_started",function()
    net.emit("places:hello",{})
    if phone and phone.state then
        local ok,n=pcall(phone.state)
        if ok and type(n)=="number" then away=n==-1 end
    end
    if not target or not target.add then return end
    local ok,id=pcall(target.add,{kind="car",label="Check plate, body and fuel",distance=3})
    if ok and type(id)=="number" then inspection=id end
    if StreetView then
        local added,key=pcall(target.add,{kind="car",label="Find this model in the showroom",distance=3})
        if added and type(key)=="number" then browseTarget=key end
    end
end)
on("target_check",function(id,what)
    if CornerPickup and CornerPickup.owns(id) then return CornerPickup.allowed(id,what) end
    if PalmaTarget and PalmaTarget.owns(id) then return PalmaTarget.allowed(id,what) end
    if AwningTarget and AwningTarget.owns(id) then return AwningTarget.allowed(id,what) end
    if StreetView and StreetView.owns(id) then return StreetView.allowed(id,what) end
    if zone and id==zone and (not away or (IsNuiFocused and IsNuiFocused())) then return false end
    if roomBusy() and (id==zone or id==inspection or id==browseTarget or id==doorTarget or id==secondTarget) then return false end
    if browseTarget and id==browseTarget then
        return not matchRequest and not grant and away and what.kind=="car" and type(what.car)=="number"
    end
    if inspection and id==inspection then return what.kind=="car" and type(what.car)=="number" end
    return true
end)
on("target_selected",function(id,what)
    if CornerPickup and CornerPickup.owns(id) then return CornerPickup.pick(id,what) end
    if PalmaTarget and PalmaTarget.owns(id) then return PalmaTarget.pick(id,what) end
    if AwningTarget and AwningTarget.owns(id) then return AwningTarget.pick(id,what) end
    if StreetView and StreetView.pick(id,what) then return end
    if roomBusy() then return end
    if browseTarget and id==browseTarget and what.kind=="car" and type(what.car)=="number" then
        if not away or grant or matchRequest or (IsNuiFocused and IsNuiFocused()) then return end
        sequence+=1
        matchRequest={object=what.car,seq=sequence,expires=now()+3}
        return ask({action="model",object=what.car,seq=sequence})
    end
    if secondTarget and id==secondTarget and doorToken and what.kind=="zone" then
        local token=doorToken;doorToken=nil
        return ask({action="living",verb="doorstep",token=token})
    end
    if doorTarget and id==doorTarget and what.kind=="zone" then return closet() end
    if zone and id==zone and away and not (IsNuiFocused and IsNuiFocused()) and what.kind=="zone" and nearby and nearby.door then ask({action="visit",key=nearby.key,door=true})
    elseif inspection and id==inspection and what.kind=="car" then inspect(what.car) end
end)
local function cleanup()
    if stopped then return end
    stopped=true;guide.close()
    pickup=nil;savePending=nil;visitPending=nil;grant=nil;matchRequest=nil
    if browseTarget then pcall(target.remove,browseTarget);browseTarget=nil end
    if inspection then pcall(target.remove,inspection);inspection=nil end
    removeDoor();clearStop();release()
end
on("resource_stopping",cleanup)
on("resource_stopped",cleanup)

-- F3 opens the City Guide list directly even if the game phone is unavailable.
-- The original resource remains the only writer of public GPS routes.
local board,allowed=nil,{}
local boardSeq=700000000
provide("guide_board",function(kind,key,view,request)
    if invoking()~="vice-evening" or stopped or type(request)~="number" or request%1~=0 or request<1 then return false end
    if kind=="list" then
        boardSeq+=1;board={seq=boardSeq,view=view,request=request,expires=now()+10};allowed={}
        ask({action="directory",seq=boardSeq})
        return true
    end
    if kind=="route" and board and board.ready and board.view==view and board.request==request
        and now()<board.expires and allowed[key] then
        board=nil;allowed={}
        ask({action="route",key=key})
        return true
    end
    return false
end)
net.on("places:directory",function(d)
    if stopped or not board or board.ready or type(d)~="table" or d.seq~=board.seq or now()>=board.expires then return end
    if type(d.locations)~="table" or type(d.services)~="table" or type(d.busy)~="boolean" then return end
    local items,keys={},{}
    for _,group in {d.locations,d.services} do
        for _,s in group do
            if type(s)~="table" or type(s.key)~="string" or type(s.name)~="string"
                or type(s.distance)~="number" or not (s.distance>=0 and s.distance<math.huge) then return end
            keys[s.key]=not d.busy
            table.insert(items,{key=s.key,name=s.name,kind=s.kind,distance=s.distance,locked=d.busy,sample=s.sample})
        end
    end
    table.sort(items,function(a,b)
        return if a.distance==b.distance then a.key<b.key else a.distance<b.distance
    end)
    -- A second packet cannot extend the grant or unlock a protected route.
    local current=board
    current.ready=true
    local ok,accepted=pcall(call,"vice-evening","guide_result",current.view,items,current.request)
    if board==current and ok and accepted==true then
        current.expires=now()+90
        allowed=keys
    end
end)
