assert(shift.ready)
for i=1,2 do
    local s=try(i,"view")
    assert(s.firstTrail=="S-1" and s.trails==1 and s.drawing==3 and s.bend==4 and s.firstDesk=="D-1")
    assert(s.badge.points==1900 and s.receipt.id=="S-1" and s.receipt.trail.name=="Skate rink")
    use(i,"locker");use(i,"desk")
end
try(1,"release",finalStamp);assert(#trailRows==1)
if boards[1].order~=4 then use(1,"fourth") end
use(1,"solo");use(1,"reusepair");use(1,"ready");use(1,"dispatch");waitSteps(7)
assert(boards[1].runSheet.plate=="WH 704" and boards[1].runSheet.signA and boards[1].runSheet.clue)
use(1,"relay");use(1,"stopa");people[1].pos.x=12;use(1,"watch")
assert(boards[1].phase=="parked");use(1,"cancel")
assert(boards[1].phase=="board" and inserts==4 and spawns==initial+1)
people[1].pos.x=30;joinPair();use(1,"reusepair");use(1,"swap");use(1,"ready");use(2,"ready");use(1,"dispatch");waitSteps(7)
assert(offeredTo(2,"relay") and not offeredTo(1,"relay"));use(2,"relay");use(1,"stopa")
local missing=people[2];people[2]=nil;events.player_left(missing)
assert(boards[1].phase=="board" and not boards[1].target and inserts==4 and spawns==initial+1)
people[2]=missing
assert(SuncoastDispatch.award(4,0)==125 and SuncoastDispatch.award(4,750)==250)
print("PASS: Specialist reload, private history, keepsakes, repeat route, reuse both sites, solo cancel, driver reversal and interruption before spawn")
-- Fresh pairing with a Rookie as driver. The spotter is the host who
-- placed the vehicle. Network ownership must not be mistaken for the driver.
people[3].pos.x=30;people[1].pos.x=30;people[2].pos.x=1000
try(1,"view");try(3,"view")
if boards[1].order~=4 then use(1,"fourth") end
for _,a in boards[1].actions do if a.label=="Invite Other" then use(1,a.id);break end end
use(3,"accept");use(1,"reusepair");use(1,"swap");use(1,"ready");use(3,"ready")
assert(boards[3].award==125 and boards[1].award==400)
use(1,"dispatch");waitSteps(7);use(3,"relay");use(1,"stopa")
people[3].pos.x=12;use(3,"watch")
assert(boards[1].phase=="parked" and not offeredTo(3,"place"))
use(1,"place");assert(world[42].owner==1 and world[42].pos.x==0)
people[1].pos.x=4;people[3].pos.x=5;waitSteps(4)
use(1,"inspect");use(3,"pickup")
clock+=301
people[1].pos.x=30;people[3].pos.x=30;world[42].pos.x=30
people[3].car={driver=true,object=42};world[42].riders=1;waitSteps(5)
people[3].car=false;world[42].riders=0;waitSteps(4)
assert(boards[1].phase=="returned" and not offeredTo(3,"release"))
use(1,"release")
assert(boards[1].receipt.id=="S-2" and boards[3].receipt.id=="S-2")
assert(boards[1].receipt.shares[1].amount==625 and boards[3].receipt.shares[2].amount==625)
assert(boards[1].badge.points==2300 and boards[3].badge.points==125 and boards[1].trails==2)
assert(boards[1].firstTrail=="S-1" and boards[3].firstTrail=="S-2")
assert(try(2,"view").firstTrail=="S-1" and boards[2].badge.points==1900 and boards[2].receipt.id=="S-1")
print("PASS: Rookie guest driving, host spotting, independent vehicle owner, late base fee, distinct patch numbers and no credit for absent partner")
