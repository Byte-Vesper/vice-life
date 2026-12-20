local revision,orderId=nil,nil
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
    if not p or not map or not map.waypoint or not map.waypoint_release then return note("Use the ground markers for this step.") end
    local called,ok,id=pcall(map.waypoint,p.x,p.y,p.z)
    if called and ok and type(id)=="number" then gps=id;note("GPS set to the current objective.")
    else note("GPS unavailable. Follow the ground marker.") end
end
local lastDestination
local function draw(s)
    local p=point(s)
    local dest=if p then tostring(p.x).."/"..tostring(p.y).."/"..tostring(p.z) else ""
    if dest~=lastDestination then clearGPS();lastDestination=dest end
    local marks={}
    for _,spec in {{"target","red",if s.pinned then "Pinned rear lot" else "Search area"},{"bay","blue","Suncoast bay 06"},{"turn","blue","Wide turn"},{"parked","red","Parked recovery car"}} do
        local slot,colour,title=spec[1],spec[2],spec[3]
        local q=s[slot]
        local id="recovery-"..slot
        if q then
            if marker and marker.set then pcall(marker.set,id,{x=q.x,y=q.y,z=q.z,colour=colour,scale=if slot=="bay" then 3 else 2}) end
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
            if #label>74 then label=string.sub(label,1,(utf8.offset(label,17) or 2)-1).."…" end
            if a.id=="ready" then label="Approve simulated split • "..state.role end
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
    if not action(verb,state and state.stamp) then note("Refresh with /recovery status for current actions.") end
end,{help="Suncoast dispatch board and simulated recovery",usage="/recovery [status|gps|close|action]"})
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
net.on("suncoast:board",function(s)
    if type(s)~="table" or type(s.stamp)~="string" or type(s.actions)~="table" then return end
    local moved=not state or state.phase~=s.phase
    state=s
    local sig=s.stamp..(s.route or "")..tostring(s.pinned)..tostring(s.turn~=nil)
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
    if moved and inJob and not active then note(s.objective) end
    if showText then
        showText=false
        local names={}
        for _,a in s.actions do table.insert(names,a.id) end
        note(s.objective.." /recovery "..table.concat(names," | "))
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
