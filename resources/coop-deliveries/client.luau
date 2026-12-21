-- The board can only offer actions already available through /coop.
local active,session,seq=false,0,0
local function closeDesk(unloaded)
    if not active then return end
    active=false
    if not unloaded then SendNUIMessage({type="courier-close"}) end
    SetNuiFocus(false,false)
end
-- The route owns only the pin returned by waypoint. Never clear a later manual pin.
local pin,stop,base
local street,frame,displayed,phaseKey,app
local always,away,showUntil=false,true,0
local function time() return if now then now() else 0 end
local function nativeNotice(title,line)
    if ui and ui.game_notice then
        local ok,shown=pcall(ui.game_notice,"card",title,line,4)
        if ok and shown then return end
    end
    if ui and ui.notify then ui.notify(title..(if line then " · "..line else ""),3800) end
end
net.on("coop:cue",function(msg)
    if type(msg)=="table" and type(msg.title)=="string" and type(msg.line)=="string" then
        nativeNotice(msg.title,msg.line)
    end
end)
local function roadName(point)
    if not point or not map or not map.location then return end
    local ok,l=pcall(map.location,point.x,point.y,point.z)
    if ok and type(l)=="table" and type(l.street)=="string" and l.street~="" and #l.street<=65 then
        return l.street
    end
end
local function setTag(key,point,title,height,range)
    if not label or not label.set or not label.clear then return end
    if point and title then
        pcall(label.set,key,{x=point.x,y=point.y,z=point.z,text=title,range=range,height=height,size=0.88})
    else pcall(label.clear,key) end
end
-- Only the parked driver's client gets a rear hold. Never operate on a
-- guessed vehicle, a pre-open trunk or a car that refused the read.
local openTrunk,attempted
local function shut()
    local token=openTrunk
    if not token then return end
    openTrunk=nil
    pcall(car.door,token.id,"boot",false)
end
local function trunk(id)
    if id==attempted then return end
    shut();attempted=id
    if type(id)~="number" or id<=0 or not car or not car.door or not car.doors or not set_timeout then return end
    local ok,list=pcall(car.doors,id)
    if not ok or type(list)~="table" or table.find(list,"boot") then return end
    local token={id=id}
    -- Bound even a lost completion message. A late timer cannot close another hold.
    local armed=pcall(set_timeout,3100,function() if openTrunk==token then shut() end end)
    if not armed then return end
    local ran,yes=pcall(car.door,id,"boot",true)
    if ran and yes then openTrunk=token end
end
local function ownRoute()
    if not pin then return false end
    if not waypoint then return true end
    local ok,x,y=pcall(waypoint)
    return ok and type(x)=="number" and type(y)=="number" and (x-stop.x)^2+(y-stop.y)^2<=4
end
local function obscured()
    if not away or active then return true end
    if IsTitleOverlayOpen then
        local ok,up=pcall(IsTitleOverlayOpen)
        if ok and up then return true end
    end
    return false
end
local function showFrame()
    if not frame or not stop then return end
    local moving=frame.phase=="drive" or (not frame.field and not frame.inside)
    local quiet=moving and not always and time()>showUntil and (frame.distance or 0)>125
        and (frame.left or 0)>45 and not frame.recover and ownRoute()
    if obscured() or quiet then
        if displayed then SendNUIMessage({type="courier-clear"});displayed=false end
        return
    end
    frame.street=street
    SendNUIMessage({type="courier-hud",data=frame});displayed=true
end
local function recall()
    showUntil=time()+7
    showFrame()
end
on("hud_changed",function(visible) if visible then recall() end end)
on("phone_state",function(n)
    away=n==-1
    if away then recall() else showFrame() end
end)
local function draw()
    local list={}
    if stop then table.insert(list,{x=stop.x,y=stop.y,z=stop.z,kind="place",label=string.sub(stop.label,1,32)}) end
    if base and (not stop or (base.x-stop.x)^2+(base.y-stop.y)^2>36) then
        table.insert(list,{x=base.x,y=base.y,z=base.z,kind="place",listed=true,label=base.label})
    end
    if map and map.marks then
        if stop then list[1].listed=true end
        if base and #list>0 and list[#list].label==base.label then
            list[#list].icon="blip_car"
        end
        local ok,kept=pcall(map.marks,if #list>0 then list else nil)
        if (not ok or kept==false) and #list>0 then
            local p=list[1]
            pcall(map.marks,{{x=p.x,y=p.y,z=p.z,kind="place",label=p.label}})
        end
    end
    setTag("mari",if base and base.open and not stop then base else nil,"Mari",2.1,15)
    setTag("handoff",if stop and stop.ground then stop else nil,if stop and string.find(stop.label,"Ellis") then "Ellis" else "Parts bag",if stop and string.find(stop.label,"Ellis") then 2.1 else 0.9,15)
    if marker and marker.clear then
        pcall(marker.clear,"parts")
        if stop and stop.ground and marker.set then
            pcall(marker.set,"parts",{x=stop.x,y=stop.y,z=stop.z,colour="blue",scale=0.85})
        end
    end
end
local function clearPin()
    if pin and map and map.waypoint_release then pcall(map.waypoint_release,pin) end
    pin=nil
end
local function navigate(destination)
    local pt=destination or stop
    clearPin()
    if pt and map and map.waypoint and map.waypoint_release then
        local called,ok,id=pcall(map.waypoint,pt.x,pt.y,pt.z)
        if called and ok and type(id)=="number" then pin=id end
    end
end
net.on("coop:pin",function() navigate();recall() end)
net.on("coop:yard",function(pt)
    base=pt
    draw()
    if pt.pin and not stop then
        closeDesk()
        navigate(pt)
        nativeNotice(pt.label,if pin then "GPS set" else "Check your map")
    end
end)
net.on("coop:recovery",function() closeDesk();execute("recovery") end)
-- Only the runner receives these cues. GTA VI scenarios use the whole body,
-- so never loop a carry animation while the player is walking with the kit.
-- FasterMP p11.202 /anime lists an unnamed squat and Stand Inspect.
local motions={pick="14EF9BBA",load="A1784D18",unload="A1784D18",give="A1784D18"}
local motion
local function finishMotion(reason)
    local m=motion
    if not m then return end
    motion=nil
    -- scenario(nil) is scoped to this resource. Never clear the ped's tasks.
    pcall(anim.scenario,nil)
    if not m.played then print("coop: parts "..m.action.." "..m.hash.." unconfirmed ("..reason..")") end
end
local function stationary()
    local id=PlayerPedId()
    return id~=0 and not IsPedInAnyVehicle(id,false) and not IsPedDeadOrDying(id,true)
        and not IsPedRagdoll(id) and GetEntitySpeed(id)<0.75
end
local function canPose()
    local ok,ready=pcall(stationary)
    return ok and ready and not obscured()
end
net.on("coop:gesture",function(msg)
    local hash=type(msg)=="table" and motions[msg.action]
    if not hash or not anim or not anim.scenario or not anim.scenario_is or not set_timeout then return end
    finishMotion("next action")
    if not canPose() then return end
    local ms=if msg.hold then 1750 elseif msg.action=="pick" then 1250 else 900
    local m={hash=hash,action=msg.action,hold=msg.hold,deadline=time()+ms/1000}
    -- Arm cleanup before asking for a task. A late timer cannot stop another motion.
    if not pcall(set_timeout,ms,function() if motion==m then finishMotion("deadline") end end) then return end
    if type(msg.heading)=="number" and msg.heading>=0 and msg.heading<360 and ped and ped.face then
        pcall(ped.face,msg.heading)
    end
    local ok,started=pcall(anim.scenario,hash,{enter=true})
    if ok and started then motion=m else print("coop: parts "..msg.action.." scenario unavailable") end
end)
on("tick",function()
    local m=motion
    if not m then return end
    if time()>=m.deadline or not canPose() then return finishMotion("left pose") end
    local ok,state=pcall(anim.scenario_is,m.hash)
    if not ok or (state~="asked" and state~="playing") then return finishMotion("ended") end
    if state=="playing" and not m.played then
        m.played=true
        print("coop: parts "..m.action.." "..m.hash.." playing")
    end
end)
net.on("coop:route",function(point)
    if motion and (point or motion.action~="give") then finishMotion("route changed") end
    trunk(nil)
    stop=point;street=roadName(point)
    frame=nil;phaseKey=nil;displayed=false;showUntil=time()+7
    setTag("rear",nil)
    draw()
    navigate()
    SendNUIMessage({type="courier-clear"})
    if point then
        closeDesk()
        if not string.find(point.label,"Crew car",1,true) then
            nativeNotice(point.label,if pin then street or "GPS set" else "Check your map")
        end
    end
end)
net.on("coop:progress",function(data)
    if not stop or type(data)~="table" then return end
    local key=tostring(data.phase or data.stage)..tostring(data.recover)
    if key~=phaseKey then phaseKey=key;showUntil=time()+7 end
    if motion and (data.recover or (motion.hold and (data.atRear==nil or data.phase~=motion.action))) then
        finishMotion("hold cancelled")
    end
    frame=data
    trunk(if data.field and data.role=="Driver" and (data.phase=="load" or data.phase=="unload")
        and data.atRear~=nil and not data.recover then data.trunk else nil)
    setTag("rear",data.focus,data.focus and data.focus.text,0.6,14)
    showFrame()
end)
net.on("coop:result",function(data)
    if not stop and type(data)=="table" then SendNUIMessage({type="courier-result",data=data}) end
end)
local function request(action,stamp)
    seq+=1
    net.emit("coop:desk",{session=session,seq=seq,action=action,stamp=stamp})
end
local function openDesk()
    if active then request();return end
    if SetNuiFocus(true,true)==false then return ui.notify("Use /coop status in chat.",4500) end
    active=true;session+=1;seq=0
    if SendNUIMessage({type="courier-open",session=session})==false then closeDesk(true);return end
    request()
end
register_command("deliveries",openDesk,{help="Open your co-op delivery board",usage="/deliveries"})
net.on("coop:open",openDesk)
net.on("coop:sheet",function(s)
    if active and type(s)=="table" and s.session==session and s.seq==seq then
        if SendNUIMessage({type="courier-state",data=s})==false then closeDesk(true) end
    end
end)
RegisterNUICallback("close",function(data,cb)
    if active and data.session==session then closeDesk() end
    cb({ok=true})
end)
local verbs={start=true,accept=true,cancel=true,leave=true,claim=true}
RegisterNUICallback("desk",function(data,cb)
    if not active or type(data)~="table" or data.session~=session then return cb({ok=false}) end
    local id=data.action
    if id~=nil and (type(id)~="string" or #id>32 or type(data.stamp)~="number"
        or (not verbs[id] and not string.match(id,"^invite_%d+$"))) then return cb({ok=false}) end
    request(id,data.stamp)
    cb({ok=true,seq=seq})
end)
on("nui_unloaded",function() closeDesk(true) end)
app=DeliveryPhone.new({
    gps=function()
        if stop or (base and base.open) then
            navigate(stop or base);recall()
            nativeNotice(if pin then "GPS set" else "Check your map",(stop or base).label)
        else execute("yard") end
    end,
    street=function() return street end,
    toggle=function()
        always=not always;recall()
        nativeNotice("Driving display",if always then "Always on" else "Auto · D-pad down to recall")
    end,
})
local function cleanup()
    app.close();trunk(nil)
    stop=nil;base=nil;frame=nil;street=nil;phaseKey=nil
    setTag("rear",nil);clearPin();draw();closeDesk()
    finishMotion("resource stopping")
end
on("resource_stopping",cleanup)

on("resource_started",function()
    net.emit("coop:directory",{})
    if type(ui.page)=="function" then ui.page({title="Co-op deliveries",rows={
        {id="parts_yard",label="GPS to Suncoast • Two-player parts run"},
        {id="delivery_board",label="Open delivery board"},
        {id="start",label="Start a delivery with your crew"},
        {id="status",label="Show crew and delivery status"},
        {id="players",label="List players to invite"},
        {id="claim",label="Check pending delivery payment"},
        {id="cancel",label="Cancel the current delivery"},
    }}) end
end)
on("menu_select",function(id)
    if id=="parts_yard" then return execute("yard") end
    if id=="delivery_board" then return openDesk() end
    if id=="start" or id=="status" or id=="players" or id=="claim" or id=="cancel" then execute("coop "..id) end
end)
on("resource_stopped",cleanup)
