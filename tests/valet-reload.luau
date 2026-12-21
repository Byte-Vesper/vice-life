assert(shift.ready)
for id=1,2 do
    local s=try(id,"view")
    assert(s.badge.points==4000 and s.firstValet=="P-1" and s.firstDesk=="D-1" and s.firstTrail=="S-1" and s.drawing==3 and s.bend==4)
    use(id,"locker");assert(boards[id].history[1].id=="P-1" and boards[id].history[2].id=="S-5");use(id,"desk")
end
try(1,"release",oldRelease);assert(inserts==1)
if boards[1].order~=5 then use(1,"fifth") end
use(1,"solo");use(1,"reuse");use(1,"ready");use(1,"dispatch")
assert(boards[1].valet.hotel=="Coral House")
use(1,"present");use(1,"entry1");use(1,"courtyard");use(1,"place");waitSteps(4)
people[1].pos.x=4;use(1,"panel3");use(1,"pickup");assert(not boards[1].turn)
clock+=301;people[1].pos.x=30;people[1].car={driver=true,object=42};world[42].riders=1;world[42].pos.x=30;waitSteps(5)
people[1].car=false;world[42].riders=0;waitSteps(4);use(1,"release")
assert(boards[1].receipt.id=="P-2" and boards[1].receipt.total==1250 and boards[1].badge.points==4500)
assert(boards[1].firstValet=="P-1" and try(2,"view").badge.points==4000 and boards[2].receipt.id=="P-1")
assert(boards[1].receipt.valet.gate=="Orchid" and boards[1].receipt.valet.panel=="Rear quarter")
assert(V.proof(3).panel=="Driver’s door" and V.proof(4).gate=="Canal")
print("PASS: mixed locker reload, replay guard, solo courtyard, rotating guest, late base fee and absent partner isolation")
-- With a car already removed, never resubmit a failed filing or invent rep.
use(1,"desk");use(1,"solo");use(1,"reuse");use(1,"ready");use(1,"dispatch")
use(1,"present");use(1,"entry2");use(1,"courtyard");use(1,"place")
people[1].pos.x=4;waitSteps(4);use(1,"panel2");use(1,"pickup")
people[1].pos.x=30;people[1].car={driver=true,object=42};world[42].riders=1;world[42].pos.x=30;waitSteps(5)
people[1].car=false;world[42].riders=0;waitSteps(4);waiting=true
local before=#removed
local attempt=boards[1].stamp
use(1,"release");try(1,"release",attempt)
assert(boards[1].phase=="filing" and #removed==before+1 and #valetRows==2 and inserts==3)
saveCallback(nil,"fixture write unavailable");waiting=false
try(1,"release",attempt);assert(boards[1].phase=="review" and not world[42] and #valetRows==2 and inserts==3)
assert(boards[1].badge.points==4500 and #boards[1].actions==0)
print("PASS: one removal before delayed filing, no automatic resubmission, no phantom P slip or rep on failure")
