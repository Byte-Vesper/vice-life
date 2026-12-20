local clock,handlers,outgoing=1,{},{}
local people={[1]={key="morgan",pos={x=0,y=0}},[2]={key="riley",pos={x=100,y=0}}}
local balances={[1]=50000,[2]=1234}
function now() return clock end
function player(id) return people[id] end
function on(name,fn) handlers[name]=fn end
function call(resource,name,id)
    assert(resource=="online" and name=="balance","Only the read-only balance API is permitted")
    return balances[id]
end
net={on=function(name,fn) handlers[name]=fn end,emit=function(id,name,data) table.insert(outgoing,{id=id,name=name,data=data}) end}
