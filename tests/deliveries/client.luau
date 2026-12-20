local marks,menu,notice,exec
local events,remote={},{}
net={on=function(k,f) remote[k]=f end}
map={marks=function(v) marks=v end}
ui={page=function(p) menu=p end,notify=function(t) notice=t end}
function on(k,f) events[k]=f end
function execute(t) exec=t end
