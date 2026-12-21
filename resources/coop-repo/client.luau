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
local sentHud=false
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
        active=false
        nui({type="close"})
        SetNuiFocus(false,false)
    end
end
local function point(s)
    if not s then return nil end
    if s.transfer then return s.bay or s.target end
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
local function navigate()
    local p=point(state)
    if not p or not map or not map.waypoint or not map.waypoint_release then return note(if state and state.transfer then "Use the transfer marker on your map." else "Use the ground markers for this step.") end
    local called,ok,id=pcall(map.waypoint,p.x,p.y,p.z)
    if called and ok and type(id)=="number" then gps=id;note("GPS set to the current objective.")
    else note(if state.transfer then "GPS unavailable. Use your map." else "GPS unavailable. Follow the ground marker.") end
end
local lastDestination
local function draw(s)
    local p=point(s)
    local dest=if p then tostring(p.x).."/"..tostring(p.y).."/"..tostring(p.z) else ""
    if dest~=lastDestination then
        clearGPS();lastDestination=dest
        if s.transfer and s.phase=="returning" then navigate() end
    end
    local marks={}
    for _,spec in {{"alternate","red","Stop B"},{"target","red",if s.order==6 then "Night pickup • Tempesta" elseif s.order==5 then "Paragon • Valet pickup" elseif s.order==4 then (if s.alternate then "Stop A" else "Last Stop • Assigned site") elseif s.order==3 then "Red • Plate report" elseif s.order==2 then "Family pickup" elseif s.pinned then "Pinned rear lot" else "Search area"},{"bay","blue",if s.order==3 then "Blue • Customer window" else "Suncoast bay 06"},{"turn","blue",if s.order==6 then "Signal post" elseif s.order==5 then "Service arch" else "Wide turn"},{"parked","red","Parked recovery car"}} do
        local slot,colour,title=spec[1],spec[2],spec[3]
        if s.transfer and slot=="target" then title="Transfer pickup" end
        local q=s[slot]
        local id="recovery-"..slot
        if q then
            if s.transfer and slot=="bay" then
                -- Display height is a placeholder. Never place a 3D marker there.
                title=s.transfer.name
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
local choices={}
local function menu()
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
local function open()
    paper=false;menu();refresh()
    if type(SetNuiFocus)~="function" or (IsNuiReady and not IsNuiReady()) then
        return note("Board loading or unavailable. Use F3 → Suncoast Recovery or /recovery status.")
    end
    if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
    if SetNuiFocus(true,true)==false then return note("Use F3 → Suncoast Recovery.") end
    active=true
    if not nui({type="open",data=state}) then hide();note("Board unavailable. Use F3 → Suncoast Recovery.") end
end
local showText=false
register_command("recovery",function(_,args)
    local verb=args and args[1]
    if not verb then return open() end
    if verb=="close" then return hide() end
    if verb=="status" then showText=true;return refresh() end
    if verb=="gps" then return navigate() end
    if verb=="drive" and offered("drive") then action(verb,state.stamp);return open() end
    if not action(verb,state and state.stamp) then note("Refresh with /recovery status for current actions.") end
end,{help="Suncoast dispatch board and simulated recovery",usage="/recovery [drive|status|gps|close|action]"})
on("resource_started",function() menu();refresh() end)
on("resource_stopping",function() hide();draw({});clearGPS() end)
on("menu_select",function(id)
    if paper then
        if id=="back" then paper=false;menu();refresh()
        elseif id=="ready" then if revision and orderId then execute("suncoast ready "..orderId.." "..revision) else execute("suncoast review") end
        elseif actions[id] then execute("suncoast "..actions[id]) end
        return
    end
    if id=="paper" then paper=true;menu();note("Reopen F3 for the paper rehearsal.")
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
net.on("suncoast:board",function(s)
    if type(s)~="table" or type(s.stamp)~="string" or type(s.actions)~="table" then return end
    local moved=not state or state.phase~=s.phase
    if s.yard and not active and not showText and (not state or state.stamp~=s.stamp) then note(yardStatus(s)) end
    if s.sunday and not active and not showText and (not state or state.stamp~=s.stamp) then
        note("Sundays Off • "..sundayStatus(s).." /recovery")
    end
    if moved and s.transfer and (s.phase=="boarding" or s.phase=="returning"
        or (s.lead and (s.phase=="invite" or (s.phase=="survey" and state and state.phase=="board")))) then hide() end
    state=s
    local sig=s.stamp..tostring(s.preferBlue)..tostring(s.target~=nil)..tostring(s.bay~=nil)..(s.route or "")..tostring(s.pinned)..tostring(s.turn~=nil)..tostring(s.alternate~=nil)
    for _,a in s.actions do sig=sig.."/"..a.id end
    if sig~=signature or s.parked then
        signature=sig
        if not paper then menu() end
        draw(s)
    end
    local inJob=s.phase~="board" and s.phase~="complete"
    if active or inJob or sentHud then
        nui({type="state",data=s})
        sentHud=inJob
    end
    if moved and inJob and not active and (not s.transfer or s.phase=="review") then note(s.objective) end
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
    if active then nui({type="notice",line=line,ok=ok}) else note(line) end
end)
if type(RegisterNUICallback)=="function" then
    RegisterNUICallback("close",function(_,cb) hide();cb({ok=true}) end)
    RegisterNUICallback("act",function(data,cb)
        if not active or type(data)~="table" or type(data.id)~="string" then cb({ok=false});return end
        if data.id=="refresh" then refresh();cb({ok=true});return end
        if data.id=="gps" then navigate();cb({ok=true});return end
        cb({ok=action(data.id,data.stamp)})
    end)
end
