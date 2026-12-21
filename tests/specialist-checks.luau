local L=SuncoastLastStop
for i=1,3 do try(i,"view") end
for i=1,2 do
    local s=boards[i]
    assert(s.badge.points==750 and s.firstDesk=="D-1" and s.bend==4 and s.drawing==3)
    use(i,"fourth");assert(boards[i].locked and not offeredTo(i,"solo"))
    try(i,"solo");assert(not field.run)
end
for i=2,4 do
    openDeskCase(false)
    use(2,"readpayment");use(2,if i%2==0 then "date1" else "date2")
    people[1].pos.x=3;use(1,"readplate");use(1,if i==4 then "plate1" else "plate2")
    use(1,"verify");use(1,"ack");use(2,"ack")
    assert(boards[1].receipt.id=="D-"..i and boards[2].badge.points==500+250*i)
end
assert(boards[1].badge.rank=="Specialist" and boards[2].badge.rank=="Specialist")
local initial=spawns
people[1].pos.x=30;use(1,"desk");use(1,"fourth");joinPair()
use(1,"reuse");assert(not offeredTo(1,"ready"));try(1,"dispatch")
people[1].pos.x=32;use(1,"alternate");assert(not boards[1].alternate)
people[1].pos.x=60;use(1,"alternate");use(1,"ready");use(2,"ready")
local oldSurvey=boards[1].stamp
use(1,"swap");assert(next(field.run.ready)==nil)
try(1,"dispatch",oldSurvey);use(1,"swap")
use(1,"ready");use(2,"ready");use(1,"dispatch")
assert(boards[1].phase=="survey","Meet at the blue bay before starting")
people[1].pos.x=30;use(1,"dispatch")
assert(boards[1].phase=="radio" and not boards[1].runSheet.signA and boards[2].runSheet.signA)
waitSteps(7)
assert(boards[1].runSheet.clue and not boards[2].runSheet.clue and not offeredTo(2,"relay"))
try(2,"relay");assert(boards[2].phase=="relay")
use(1,"relay");assert(boards[2].runSheet.clue and not offeredTo(1,"stopa"))
try(1,"stopa");try(3,"stopb",boards[1].stamp);assert(boards[1].phase=="predict" and not boards[3].runSheet)
use(2,"stopa");local oldCheck=boards[1].stamp
use(1,"watch");assert(boards[1].phase=="watch","Out of range")
people[1].pos.x=12;use(1,"watch")
assert(boards[1].phase=="radio" and boards[1].runSheet.round==2 and spawns==initial)
waitSteps(7);use(1,"relay");use(2,"stopa");try(1,"watch",oldCheck)
assert(boards[1].phase=="watch" and boards[1].runSheet.plate=="JF 218")
waitSteps(76);assert(boards[1].phase=="radio" and boards[1].runSheet.round==3 and spawns==initial)
waitSteps(7);use(1,"relay");use(2,"stopa");use(1,"watch")
assert(boards[1].phase=="parked" and not offeredTo(2,"place"))
try(2,"place");assert(spawns==initial)
use(1,"reroute");waitSteps(7);use(1,"relay");use(2,"stopb")
people[1].pos.x=48;use(1,"watch")
world[83]={id=83,kind="vehicle",zone=0,pos={x=60,y=0,z=0}}
use(1,"place");assert(spawns==initial and boards[1].phase=="parked","Recheck occupied stop")
world[83]=nil
local request=boards[1].stamp
use(1,"place");try(1,"place",request)
assert(spawns==initial+1 and boards[2].object==42 and world[42].pos.x==60)
assert(not offeredTo(1,"inspect") and not offeredTo(2,"pickup"))
people[1].pos.x=55;people[2].pos.x=57;use(2,"inspect");assert(boards[2].phase=="search")
waitSteps(4);people[1].car={driver=true,object=42}
use(2,"inspect");assert(boards[2].phase=="search")
waitSteps(1);people[1].car=false;waitSteps(1);use(2,"inspect")
assert(boards[2].phase=="search","Seat disagreement resets the three-second wait")
waitSteps(3);use(2,"inspect");try(2,"pickup")
assert(boards[1].phase=="identified" and not offeredTo(2,"pickup"))
use(1,"pickup");use(2,"direct");people[2].pos.x=30;use(2,"intakedesk")
world[42].riders=1;people[2].car={driver=true,object=42};world[42].pos.x=30
waitSteps(5);assert(boards[1].phase=="returning" and not field.run.holdAt,"Spotter cannot deliver")
people[2].car=false;people[1].car={driver=true,object=42};people[1].pos.x=30
world[42].riders=2;waitSteps(5);assert(boards[1].phase=="returning" and not field.run.holdAt,"Extra rider blocks intake")
world[42].riders=1
waitSteps(5);assert(boards[1].phase=="returned")
try(1,"release");assert(world[42] and #trailRows==0)
people[1].car=false;world[42].riders=0;waitSteps(4)
local finalStamp=boards[1].stamp;use(1,"release");try(1,"release",finalStamp)
assert(not world[42] and #trailRows==1 and #deskRows==4 and #persisted==4 and inserts==4)
for i=1,2 do
    local s=boards[i];local slip=s.receipt
    assert(slip.id=="S-1" and slip.trail.plate=="JF 218" and slip.trail.rounds==4 and slip.trail.stop=="B")
    assert(slip.shares[i].amount==700 and slip.shares[i].rep==400 and s.badge.points==1900)
    assert(not slip.shares[i].key and not slip.survey and not slip.host and not slip.lot)
end
print("PASS: 750 to 1500 to 1900, two roles, three-site survey, wrong stop, stale click, expiry, reroute, occupied site, single spawn, empty inspection, occupied release guard and exact S-1")
