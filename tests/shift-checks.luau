-- Real request/event adapter, virtual clock and two independent clients.
spawnFail=false
people[1]=foot(1,"a","Morgan",0);people[2]=foot(2,"b","Riley",30)
clock=500
local req=requests["suncoast:request"]
local function view(id) clock+=0.25;req(id,"view");return boards[id] end
local function has(s,action)
    for _,item in s.actions do if item.id==action then return true end end
    return false
end
local function act(id,action)
    local prev=boards[id]
    assert(has(prev,action),prev.phase.." missing "..action.." • "..tostring(prev.objective))
    clock+=0.25
    req(id,action,prev.stamp)
end
local function pair()
    local s=view(1)
    if s.phase=="complete" then act(1,"desk");s=boards[1] end
    for _,a in s.actions do if a.label=="Invite Riley" then act(1,a.id);return end end
    error("no partner")
end
local function advance(t)
    clock=t;interval()
end
local function crew()
    assert(view(2).admin==false)
    pair();assert(boards[2].phase=="invite");act(2,"accept")
    assert(boards[2].phase=="survey" and boards[2].role=="spotter")
end
local function survey()
    people[1].pos.x=0;people[2].pos.x=30
    act(1,"target");people[1].pos.x=30;act(1,"bay")
end
local function sign()
    act(1,"ready");act(2,"ready");act(1,"dispatch")
    assert(boards[1].phase=="search" and boards[2].object==42)
end
local function collect()
    people[2].pos.x=4;act(2,"inspect");assert(boards[1].phase=="identified")
    people[1].pos.x=4;act(1,"pickup")
    assert(boards[2].phase=="returning")
end
assert(not has(view(2),"solo"))
pair();act(2,"decline");assert(field.run.stage=="closed")
pair();advance(clock+91);assert(field.run.stage=="closed")
crew()
survey()
people[1].pos.x=50;act(1,"turn")
act(2,"ready");local stale=boards[2].stamp
act(1,"swap");assert(boards[2].role=="driver" and not field.run.ready.b)
clock+=1;req(2,"ready",stale);assert(not field.run.ready.b)
clock+=1;req(3,"dispatch",boards[1].stamp);assert(field.run.stage=="survey" and spawns==2)
people[1].pos.x=30;act(1,"ready");act(2,"ready")
world[99]={id=99,kind="vehicle",zone=0,pos={x=1,y=0,z=0}}
act(1,"dispatch");assert(field.run.stage=="survey" and spawns==2)
world[99]=nil;act(1,"dispatch")
assert(spawns==3 and boards[2].phase=="search" and not boards[2].bay and boards[2].target)
command(1,{"release"});assert(#removed==1 and world[42])
act(1,"photo");act(1,"pin");assert(boards[2].pinned and boards[2].cleared)
act(2,"inspect");assert(boards[2].phase=="search" and not field.run.inspected)
advance(clock+91);assert(boards[1].hint and not boards[1].elapsed)
collect()
act(1,"wide");assert(boards[2].turn.x==50)
local start=field.run.job.picked
people[2].car={driver=true,object=99};people[2].pos.x=30
advance(start+1);assert(boards[1].wrong==nil and string.find(boards[1].objective,"Wrong car",1,true))
people[2].car.object=42;world[42].riders=1;world[42].pos.x=50;people[2].pos.x=50
advance(start+2);assert(not boards[2].turn)
people[2].pos.x=30;world[42].pos.x=30
for i=3,6 do advance(start+i) end
world[42].pos.x=42;advance(start+7);assert(not field.run.holdAt)
world[42].pos.x=30
for i=300,304 do advance(start+i) end
assert(boards[2].phase=="returned" and boards[2].elapsed==300 and boards[2].rush)
act(1,"release");assert(#removed==1 and inserts==0)
people[2].car=false;people[1].pos.x=30;world[42].riders=0
for i=305,308 do advance(start+i) end
local old=boards[1].stamp
act(1,"release")
assert(#removed==2 and inserts==1 and not world[42] and boards[1].phase=="complete")
local rec=boards[2].receipt
assert(rec.simulated and rec.rush==150 and rec.total==1400 and rec.shares[1].amount==700 and rec.shares[2].amount==700)
assert(rec.id==boards[1].receipt.id and rec.route=="Wide" and rec.swaps==1 and rec.hints==1 and #rec.shares[2].credits>0)
assert(not rec.shares[1].key and not rec.lot and not boards[1].target and not view(3).receipt)
clock+=1;req(1,"release",old);assert(#removed==2 and inserts==1)
-- Restore the completed lot explicitly. Never spawn from receipts.
crew();act(1,"reuse");assert(boards[1].target and boards[1].bay and boards[1].turn and spawns==3)
sign();act(2,"cancel");assert(boards[1].phase=="clearing")
for i=1,4 do advance(clock+1) end
act(1,"release");assert(#removed==2,"A distant crew cannot clean up remotely")
people[1].pos.x=8;people[2].pos.x=10
act(1,"release");assert(inserts==1 and #removed==3 and field.run.job.phase=="cancelled")
crew();survey();sign();collect()
world[42].owner=2;world[42].riders=1;people[1]=nil
events.player_left({id=1,key="a"})
assert(boards[2].phase=="review" and #boards[2].actions==0 and not boards[2].target)
people[4]=foot(4,"a","Morgan",30);events.player_joined(people[4])
assert(boards[4].phase=="review" and string.find(lastChat[4],"Stay out",1,true))
req(4,"release",boards[4].stamp)
assert(#removed==3 and inserts==1 and world[42] and spawns==5)
print("PASS: Order 001 pair, offer expiry, invitation, role swap and reapproval, access controls, obstruction, clue and hint, exact car, wide turn, wrong-car warning, hold reset, inclusive 5:00, safe handoff, split receipts, reuse, cancellation and interrupted custody")
