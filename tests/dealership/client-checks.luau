local handlers, callbacks, commands, messages, outgoing = {}, {}, {}, {}, {}
local focus,webKeys,held,typing,nativeKeep=false,false,false,false,false
local keyText,pressed,reads="",{},0
local rejectKeys,failEdit=false,false
input={
    text=function(on) typing=on end,
    capture=function(on) held=on end,
    typed=function()
        assert(typing and held and focus and nativeKeep and not webKeys,"Typing outside active modal")
        reads+=1
        local t=keyText;keyText="";return t
    end,
    has_key=function(key) return key~="lwin" and key~="rwin" end,
    down=function(key) return pressed["held_"..key]==true end,
    pressed=function(key) return pressed[key]==true end
}
function on(n,f) handlers[n]=f end
function register_command(n,f,_) commands[n]=f end
function RegisterNUICallback(n,f) callbacks[n]=f end
function SendNUIMessage(m) table.insert(messages,m);return not (failEdit and m.type=="dealer-edit") end
function IsNuiFocused() return focus end
function SetNuiFocus(a,b) focus=a or b;webKeys=a;return true end
function SetNuiFocusKeepInput(on)
    if on and rejectKeys then return false end
    if on then assert(held and typing) end
    nativeKeep=on;return true
end
net={emit=function(...) table.insert(outgoing,{...}) end,on=function(n,f) handlers[n]=f end}
ui={page=function(_) return true end}
