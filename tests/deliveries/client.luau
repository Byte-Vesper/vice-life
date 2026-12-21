local marks,menu,notice,exec
local events,remote={},{}
local callbacks,sent,opened={},{},{}
local focus=false
function RegisterNUICallback(k,fn) callbacks[k]=fn end
function register_command(k,fn) callbacks[k]=fn end
function SetNuiFocus(value) focus=value end
function SendNUIMessage(data) table.insert(opened,data) end
net={emit=function(name,data) table.insert(sent,{name=name,data=data}) end,on=function(k,f) remote[k]=f end}
map={marks=function(v) marks=v end}
ui={page=function(p) menu=p end,notify=function(t) notice=t end}
function on(k,f) events[k]=f end
function execute(t) exec=t end
