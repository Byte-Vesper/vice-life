-- The same filtered view drives the phone, F3, text and optional HTML card.
-- Only a deliberate open can take focus. Incoming moves never open a screen.
local view,mode,busy,route,phoneDraw,visiblePage
local function notice(text)
    if ui and ui.notify then ui.notify(text,6500) end
end
local function message(kind,data)
    if not SendNUIMessage then return false end
    local ok,sent=pcall(SendNUIMessage,{type=kind,data=data})
    return ok and sent~=false
end
local function unpin()
    if route then pcall(map.waypoint_release,route);route=nil end
end
local function release()
    if mode=="board" then
        message("hide")
        if not IsNuiFocused or IsNuiFocused() then SetNuiFocus(false,false) end
    end
    mode=nil;phoneDraw=nil;view=nil;busy=nil
end
local function read()
    busy=now()+4
    net.emit("sunset:read",{})
end
local function play(index,stamp)
    local a=view and view.actions[index]
    if not mode or busy or not a or stamp~=view.request_id then return false end
    busy=now()+4
    net.emit("sunset:move",{session=view.session,expected_revision=view.revision,request_id=stamp,
        action=a.action,choice=a.choice})
    return true
end
local function rows(v)
    local result={}
    local function put(s,i) if s then table.insert(result,{s,i}) end end
    if v.frame then
        put("Frame "..v.frame.." · Ball "..v.ball.." · "..v.score.."/30")
        put("Up · "..table.concat(v.pins," "))
    elseif v.score then put(v.title.." · "..v.score.."/30")
    else put(v.title.." · Free") end
    if v.number then put("Pin "..v.number.." · One Pin Club") end
    if v.headline then put("Vice City Chronicle");put(v.headline) end
    put(v.message)
    if v.pointer then put("Point · "..v.pointer) end
    if v.notice then put(v.notice) end
    for _,s in v.lines do put(s) end
    if v.open then for _,l in {"left","middle","right"} do put(l.." leaves "..table.concat(v.open[l]," ")) end end
    if v.spare then for _,l in {"left","middle","right"} do put(l.." covers "..table.concat(v.spare[l]," ")) end end
    if v.shared then put("Two stars · Both agreed") end
    if v.album then put("My postcard · "..(if v.album.art=="orange" then "Sunset sign" else "Harbor")) end
    for i,a in v.actions do if a.action~="skip" then put(a.label,i) end end
    for i,a in v.actions do if a.action=="skip" then put(a.label,i) end end
    return result
end
local function page()
    if not ui or not ui.page then return end
    local list={{id="illustrated",label="Open illustrated scorecard"},{id="read",label="Read or refresh my turn"}}
    visiblePage={}
    if view then
        for i,row in rows(view) do
            local id="v"..view.request_id.."_"..i
            local s=row[1]
            if #s>79 then s=string.sub(s,1,utf8.offset(s,0,77)-1).."…" end
            table.insert(list,{id=id,label=s})
            visiblePage[id]=row[2]
        end
        table.insert(list,{id="dismiss",label="Put the card away"})
    end
    pcall(ui.page,{title="Sunset Doubles",rows=list})
end
local function close()
    release();unpin();page()
    net.emit("sunset:away",{})
end
local textPage=1
local function plain(more)
    if not view then return end
    local list={""}
    for _,r in rows(view) do
        local x=if r[2] then r[2].." "..r[1] else r[1]
        if #list[#list]+#x>220 then table.insert(list,"") end
        list[#list]..=(if list[#list]=="" then "" else " · ")..x
    end
    textPage=if more then textPage%#list+1 else 1
    notice(list[textPage].." · /sunset <number>"..(if #list>1 then " · /sunset more "..textPage.."/"..#list else ""))
end
local function open()
    if mode=="board" then return read() end
    if IsNuiFocused and IsNuiFocused() then return notice("Close the other menu first.") end
    release()
    if SetNuiFocus and (not IsNuiReady or IsNuiReady()) then
        if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
        if SetNuiFocus(true,true)~=false then
            mode="board"
            if message("open") then return read() end
            release()
        end
    end
    notice("Open F3 → Sunset Doubles or use City Guide.")
    mode="text";read()
end
local function sendStatus()
    if mode=="board" then read() else mode="text";read() end
end
register_command("sunset",function(_,args)
    local word=args and args[1]
    if not word then open()
    elseif word=="close" then close()
    elseif word=="status" then sendStatus()
    elseif word=="more" and mode=="text" then plain(true)
    elseif tonumber(word) and view and mode=="text" then
        if not play(tonumber(word),view.request_id) then sendStatus() end
    else sendStatus() end
end,{help="Free outing · Phone or F3 for controller",usage="/sunset [status|more|number|close]"})
on("menu_select",function(id)
    if id=="illustrated" then open()
    elseif id=="read" then sendStatus()
    elseif id=="dismiss" then close()
    elseif mode~="board" and view and visiblePage[id] then
        mode="text";play(visiblePage[id],view.request_id)
    end
end)
net.on("sunset:view",function(v)
    if not mode then return end
    if view and view.session==v.session and view.revision>v.revision then return end
    view=v;busy=nil;page()
    if mode=="phone" and phoneDraw then phoneDraw(rows(v),v.request_id)
    elseif mode=="board" then message("view",v)
    else plain() end
end)
net.on("sunset:open",open)
net.on("sunset:close",function()
    if mode=="phone" and phoneDraw then phoneDraw({{"Outing paused · Reopen on foot"}},"") end
    close()
end)
net.on("sunset:clear",unpin)
net.on("sunset:route",function(pt)
    if not mode or not map or not map.waypoint_release then return end
    local put=map.route or map.waypoint
    if not put then return notice("Meet at the named public stop.") end
    unpin()
    local ran,ok,n=pcall(put,pt.x,pt.y,pt.z)
    if ran and ok and type(n)=="number" then route=n
    else notice("Use the public meeting point.") end
end)
if RegisterNUICallback then
    RegisterNUICallback("sunsetClose",function(_,cb)
        if mode=="board" then close() end
        cb({ok=true})
    end)
    RegisterNUICallback("sunsetAct",function(d,cb)
        if mode~="board" or type(d)~="table" then cb({ok=false});return end
        if d.refresh then read();cb({ok=true});return end
        cb({ok=type(d.index)=="number" and play(d.index,d.ticket)})
    end)
end
on("tick",function()
    if mode=="board" and IsNuiFocused and not IsNuiFocused() then close();return end
    if busy and now()>busy then
        busy=nil
        notice("Open or refresh the saved card before trying again.")
        if mode=="board" then message("retry") end
    end
end)
on("resource_started",page)
on("resource_stopping",function() release();unpin() end)
SunsetEvening={
    phone=function(render)
        release();mode="phone";phoneDraw=render;read()
    end,
    play=play,read=read,
    dismiss=function() if mode=="phone" then close() end end,
}
