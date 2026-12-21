local cmds={}
function register_command(k,f) cmds[k]=f end
local oldEmit=net.emit
function net.emit(name,d)
    assert(name~="sixm:robbery","never generate the private game event")
    if name=="sunset:pick" then table.insert(requests,d);return end
    oldEmit(name,d)
end
