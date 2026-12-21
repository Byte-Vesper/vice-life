local original=net.emit
net.emit=function(k,t)
    if k:find("sunset:",1,true) then t.event=k;table.insert(requests,t) else original(k,t) end
end
local pages,cmds,callbacks,screen={}, {}, {}, {}
local hasNui=true
function register_command(name,f) cmds[name]=f end
function RegisterNUICallback(name,f) callbacks[name]=f end
function IsNuiReady() return hasNui end
function SendNUIMessage(t) screen=t end
function SetNuiFocus(a,b) focus=a end
ui.page=function(t) pages=t.rows;return true end
