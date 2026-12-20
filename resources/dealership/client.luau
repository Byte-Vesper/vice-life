local active = false
local function close()
    active=false
    SendNUIMessage({type="dealer-close"})
    SetNuiFocus(false,false)
end
local function open()
    active=true
    SetNuiFocus(true,true)
    SendNUIMessage({type="dealer-loading"})
    net.emit("dealership:open")
end
register_command("showroom",open,{help="Browse dealership reference prices and your /money balance",usage="/showroom"})
on("resource_started",function()
    if type(ui.page)=="function" then ui.page({title="Dealership",rows={{id="showroom",label="Browse vehicles and prices"}}}) end
end)
on("menu_select",function(row) if row=="showroom" then open() end end)
RegisterNUICallback("close",function(_,cb) close();cb({ok=true}) end)
RegisterNUICallback("refresh",function(_,cb)
    if active then net.emit("dealership:open") end
    cb({ok=true})
end)
net.on("dealership:catalog",function(state)
    if active then SendNUIMessage({type="dealer-state",state=state}) end
end)
on("resource_stopped",close)
