local function reply(_) end
handlers.resource_started()
commands.showroom(1,{"Tempesta","(Wrapped)"})
assert(not nativeKeep and messages[#messages].query=="Tempesta (Wrapped)")
assert(#outgoing[1]==1,"Search query must stay local to the showroom")
assert(focus and outgoing[1][1]=="dealership:open")
handlers["dealership:catalog"]({cash=100})
assert(messages[#messages].type=="dealer-state")
assert(callbacks.quote and callbacks.confirm and callbacks.status,"Trade requests use explicit callbacks")
local original=#outgoing
callbacks.quote({action="buy",name="newcar",request=1,session=messages[1].session,id=99,price=0},reply)
assert(#outgoing==original+1 and outgoing[#outgoing][1]=="dealership:quote")
assert(outgoing[#outgoing][2].id==nil and outgoing[#outgoing][2].price==nil)
callbacks.confirm({quote="offer",session=messages[1].session,id=99},reply)
assert(outgoing[#outgoing][1]=="dealership:confirm" and outgoing[#outgoing][2].id==nil)
callbacks.close({},reply)
assert(not focus)
local count=#outgoing
callbacks.refresh({},reply)
callbacks.confirm({quote="offer",session=messages[1].session},reply)
callbacks.quote({action="buy",name="newcar",request=2,session=messages[1].session},reply)
assert(#outgoing==count,"Closed UI cannot buy")
handlers.menu_select("showroom")
assert(messages[#messages].query=="" and focus,"The F3 menu starts with blank search")
callbacks.close({},reply)
commands.showroom();assert(messages[#messages].query=="")
handlers.resource_stopped();assert(not focus,"Stopping releases input")
print("PASS: scoped trade forwarding, no client prices or identities, closed-page rejection and focus cleanup")
local function mode(id,enabled)
    local result
    callbacks.typing({session=id,enabled=enabled},function(r)result=r.ok end)
    return result
end
local function noHold()
    assert(not nativeKeep and not typing and not held)
end
local function launch()
    commands.showroom(1,{})
    local m=messages[#messages]
    assert(m.canType and m.type=="dealer-loading")
    return m.session
end
local id=launch()
assert(not mode(id-1,true));noHold()
keyText="leftover"
assert(mode(id,true))
assert(typing and held and focus and nativeKeep and not webKeys and keyText=="")
local network=#outgoing
local function tick(text,keys)
    keyText=text;pressed=keys or {};handlers.tick();return messages[#messages]
end
local mark=#messages
tick("",{d=true});assert(#messages==mark)
assert(tick("",{o=true}).edit=="d" and tick("",{m=true}).edit=="o" and tick("").edit=="m")
tick("",{a=true});assert(tick("A").edit=="A")
tick("",{space=true});assert(tick("9").edit==" 9")
mark=#messages
tick("",{held_ctrl=true,v=true});tick("",{held_ralt=true,d=true});tick("");assert(#messages==mark)
tick("",{x=true});assert(mode(id,false));assert(mode(id,true));tick("");assert(#messages==mark)
tick("",{b=true});assert(tick("",{escape=true}).back);mark=#messages;tick("");assert(#messages==mark)
assert(#outgoing==network)
print("PASS: local showroom empty-text fallback, rapid letters, delayed text, space, modifiers, Escape and pending key cleanup")
local m=tick("dominator9")
assert(m.type=="dealer-edit" and m.edit=="dominator9" and m.session==id)
assert(tick("\b",{backspace=true}).edit=="\b")
assert(tick("",{backspace=true}).edit=="\b")
assert(tick("a!@B()_ 9\r").edit=="aB()_ 9")
assert(#tick(string.rep("x",300)).edit==160)
assert(tick("discard\27").back)
assert(tick("",{escape=true}).back)
assert(#outgoing==network,"Search edits must never reach the server")
assert(mode(id,false));noHold();assert(focus and webKeys)
local before=reads;handlers.tick();assert(reads==before,"Do not read from the on-screen keyboard")
assert(mode(id,true))
focus=false;handlers.tick();noHold();assert(not focus and not mode(id,true))
id=launch();rejectKeys=true;assert(not mode(id,true));rejectKeys=false;noHold();assert(focus and webKeys)
assert(mode(id,true));callbacks.close({},reply);noHold();assert(not focus)
for _,event in {"nui_unloaded","resource_stopping","resource_stopped"} do
    id=launch();assert(mode(id,true));handlers[event]();noHold();assert(not focus)
end
id=launch();assert(mode(id,true));failEdit=true;tick("a");noHold();assert(not focus)
print("PASS: game text, backspace, Escape, session isolation, keypad handoff, close, unload, failed input handoff and no outgoing edits")
