-- Real timer order with the field fixture, including callbacks already queued at cancellation.
local pending={}
local function schedule(ms,fn)
    table.insert(pending,{due=clock+ms/1000,fn=fn})
    return #pending
end
set_timeout=schedule
local function advance(ms)
    local targetTime=clock+ms/1000
    while true do
        table.sort(pending,function(a,b) return a.due<b.due end)
        if not pending[1] or pending[1].due>targetTime then break end
        local event=table.remove(pending,1)
        clock=event.due
        event.fn()
    end
    clock=targetTime
end
prop.set=function(id,opts)
    assert(bags[id] and opts.interact==false)
    bags[id].interact=false
    return true
end
local function liftAt(id)
    local n,t=next(bags)
    assert(t and t.interact and t.model=="0xb3d251bab367eb1b")
    walk(id,spot(t,-1))
    handlers.prop_interact(id,n,t.data)
    assert(gestures[#gestures].id==id and gestures[#gestures].data.action=="pick")
    assert(gestures[#gestures].data.heading==270)
    assert(not t.interact and not next(held))
    local count=#gestures
    handlers.prop_interact(id,n,t.data)
    assert(not next(held) and #gestures==count)
end
openSite()
local before=dbrow
yardCmd(3,"sample");assert(not next(bags))
yardCmd(1,"sample")
local first,t=next(bags)
assert(first and t.data.job=="sample")
yardCmd(2,"sample");handlers.prop_interact(2,first,t.data)
assert(next(bags)==first and not next(bags,first) and not next(gestures))
liftAt(1);advance(730);assert(next(bags) and not next(held))
advance(60);assert(not next(bags) and select(2,next(held))==1)
advance(7700);clean()
yardCmd(1,"sample");advance(30500);clean()
yardCmd(1,"sample");liftAt(1);people[1].car={driver=false};advance(900);clean()
walk(1,spot(startPt));yardCmd(1,"sample");liftAt(1)
people[1].key="someone-else";advance(1000);clean()
people[1].key="morgan";yardCmd(1,"sample");liftAt(1)
assert(dbrow==before and #payments==0)
launch();advance(1500)
assert(not next(held) and next(bags) and #payments==0)
local actual=next(bags)
yardCmd(2,"sample");assert(next(bags)==actual)
drive(spot(startPt,8));liftAt(2)
assert(progressLog[2].phase=="load" and carPrompt())
cmd(1,"cancel");advance(1500);clean()
local function again()
    wait(31);walk(1,spot(startPt));walk(2,spot(startPt));greet(1)
    drive(spot(startPt,8));liftAt(2)
end
again();loadBag();advance(900)
assert(not next(bags) and not next(held) and progressLog[2].phase=="drive")
cmd(1,"cancel")
again();people[2].car={object=504,driver=false};advance(900)
assert(not next(held) and not next(bags) and not carPrompt() and progressLog[2].recover)
walk(2,spot(vehicle.pos,-2));wait(1)
assert(select(2,next(held))==2);cmd(1,"cancel");clean()
again();handlers.player_left(people[2]);advance(900);clean()
wait(31);walk(1,spot(startPt));walk(2,spot(startPt));launch()
set_timeout=function() error("timer quota") end
take();cmd(2,"cancel");clean();assert(#payments==0)
set_timeout=schedule
again();advance(810)
assert(select(2,next(held))==2 and not next(bags))
local offset=#gestures
vehicle.heading=0
walk(2,spot(vehicle.pos,0,-2.7));wait(3)
assert(#gestures==offset+1 and gestures[#gestures].data.action=="load" and gestures[#gestures].data.hold)
arrive();walk(2,spot(vehicle.pos,0,-2.7,22));wait(3)
assert(#gestures==offset+2 and gestures[#gestures].data.action=="unload" and next(held))
local ellis,pt=atNpc("Ellis")
walk(2,spot(pt,0,0,22));handlers.npc_interact(2,ellis);handlers.npc_interact(2,ellis)
assert(#gestures==offset+3 and gestures[#gestures].data.action=="give")
assert(#payments==2 and balances[1]==356 and balances[2]==506)
clean()
print("PASS: practice bag and live lifts, timer races, seat recovery, trunk cues, two independent payments")
