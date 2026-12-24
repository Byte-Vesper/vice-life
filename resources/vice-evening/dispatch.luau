-- Leave input, focus, the built-in phone apps and navigation with their owners.
DraftDispatch={}
local eye="HEADKNOCKA-TARGET"
local lite="headknocka-phone-lite"
local opted,sent,nextBeat=false,false,0
local function keyboard()
    if not opted or not input or not input.action_key or not input.pad then return false end
    local ok,key=pcall(input.action_key,"target")
    if not ok or key~="LEFT ALT" then return false end
    local read,pad=pcall(input.pad)
    if not read or (pad and pad.connected~=false) then return false end
    -- Native call distinguishes a live resource with no such export from a stopped one.
    local probed,_,why=pcall(call,eye,"__probe")
    return probed and type(why)=="string" and why:find("provides no",1,true)~=nil
end
local function update()
    local use=keyboard()
    if use~=sent or (use and now()>=nextBeat) then
        net.emit("firstnight:eye",use)
        sent=use
        nextBeat=now()+2
    end
end
register_command("eveningeye",function(_,args)
    if args[1]=="on" or args[1]=="off" then opted=args[1]=="on" end
    update()
    if ui and ui.notify then
        ui.notify(if sent then "Keyboard eye enabled for the next pickup." else "Using the standard Target control.",3200)
    end
end,{help="Optional keyboard eye for practice pickups. Standard Target is the default.",usage="/eveningeye on | off"})
set_interval(500,update)
on("resource_stopping",function() if sent then net.emit("firstnight:eye",false) end end)

function DraftDispatch.note(frame)
    if frame.dispatch~=true or frame.phase~="pickup" or not call then return false end
    -- A private, informational note. No app, contact, durable inbox action or phone takeover.
    -- Never reopen a dismissed screen or replay a note on provider restart.
    local ok,accepted,why=pcall(call,lite,"notify","Vice Life · Practice","Six lunches · Collect the sun tin at the practice desk.")
    if ok and accepted==true then return true end
    if ok and (accepted==false or (type(why)=="string" and
        (why:find("is not running",1,true) or why:find("provides no",1,true)))) then return false end
    -- An interrupted send might already have appeared. Keep the marker and action, no second toast.
    return true
end
