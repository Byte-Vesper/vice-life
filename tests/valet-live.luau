assert(shift.ready and try(1,"view").badge.points==3500 and try(2,"view").badge.rank=="Professional")
assert(boards[1].firstDesk=="D-1" and boards[1].firstTrail=="S-1" and boards[1].receipt.id=="S-5")
assert(SuncoastDispatch.award(5,3500)==500 and SuncoastDispatch.award(5,3499)==400 and SuncoastDispatch.award(5,500)==250 and SuncoastDispatch.award(5,100)==125)
use(1,"fifth");assert(not boards[1].walk and offeredTo(1,"mode"))
use(1,"mode");assert(boards[1].walk);use(1,"mode");joinPair()
-- Last S was a B pickup. Reset to a fresh site and swap host to spotter.
people[1].pos.x=0;use(1,"target");people[1].pos.x=30;use(1,"bay");people[1].pos.x=55;use(1,"turn")
people[1].pos.x=30;use(1,"ready");use(2,"ready");local stale=boards[1].stamp
use(1,"swap");try(1,"dispatch",stale);assert(boards[2].phase=="survey" and next(field.run.ready)==nil)
use(1,"ready");use(2,"ready");use(1,"dispatch")
use(2,"present");use(1,"entry2");use(1,"service")
assert(boards[2].phase=="admitted" and not offeredTo(2,"place") and spawns==baseSpawns)
people[2].pos.x=4;use(1,"place");assert(boards[1].phase=="admitted" and spawns==baseSpawns)
people[2].pos.x=18;local admit=boards[1].stamp
use(1,"place");try(1,"place",admit);assert(spawns==baseSpawns+1 and world[42].model=="d97cb42a0c5cc67d")
assert(not offeredTo(1,"panel1") and offeredTo(2,"panel1"))
people[2].pos.x=5;use(2,"panel1");assert(boards[2].phase=="search")
waitSteps(4);use(2,"panel2");assert(boards[2].phase=="search")
use(2,"panel1");assert(boards[1].phase=="identified" and not offeredTo(1,"pickup"))
use(2,"pickup");assert(boards[2].turn and not offeredTo(1,"direct"))
use(1,"intakedesk")
world[42].riders=1;people[2].car={driver=true,object=42}
local function drive(x,n)
    people[2].pos.x=x;world[42].pos.x=x;waitSteps(n)
end
drive(30,6);assert(boards[1].phase=="returning" and not field.run.holdAt,"Booked arch cannot be bypassed")
world[42].riders=2;drive(55,1);assert(boards[1].turn)
world[42].riders=1;drive(55,1);assert(not boards[1].turn and not field.run.job.bend)
drive(30,5);assert(boards[1].phase=="returned")
use(1,"release");assert(world[42] and #valetRows==0)
people[2].car=false;world[42].riders=0;waitSteps(4)
local oldRelease=boards[1].stamp;use(1,"release");try(1,"release",oldRelease)
assert(#valetRows==1 and not world[42] and inserts==1)
for i=1,2 do
    local s=boards[i];local rec=s.receipt
    assert(s.firstValet=="P-1" and s.badge.points==4000 and s.badge.goal==7500 and s.bend==4)
    assert(rec.id=="P-1" and rec.route=="Wide" and rec.valet.deduction==0 and rec.valet.panel=="Front bumper")
    assert(rec.shares[i].rep==500 and rec.shares[i].amount==700 and not rec.shares[i].key and not rec.lot)
end
print("PASS: five carried S slips unlock Professional, host spots, assigned Paragon, no route shortcut, single driver, clear release, P-1, zero deduction and 4000 rep")
