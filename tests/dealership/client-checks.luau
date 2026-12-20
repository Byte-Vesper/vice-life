local handlers, callbacks, commands, messages, outgoing = {}, {}, {}, {}, {}
local focus=false
function on(n,f) handlers[n]=f end
function register_command(n,f,_) commands[n]=f end
function RegisterNUICallback(n,f) callbacks[n]=f end
function SendNUIMessage(m) table.insert(messages,m) end
function SetNuiFocus(a,_) focus=a end
net={emit=function(...) table.insert(outgoing,{...}) end,on=function(n,f) handlers[n]=f end}
ui={page=function(_) return true end}
