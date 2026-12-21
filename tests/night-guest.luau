-- An Elite member invites a first-time spotter after the second night.
assert(shift.ready)
local function freshPair()
    people[1].pos.x=30;people[3].pos.x=30
    try(1,"view");try(3,"view")
    if boards[1].phase=="complete" then use(1,"desk") end
    if boards[1].order~=6 then use(1,"sixth") end
    for _,a in boards[1].actions do
        if a.label=="Invite Other" then use(1,a.id);break end
    end
    use(3,"accept");assert(boards[3].award==125 and not boards[3].walk)
    use(1,"reuse");use(1,"ready");use(3,"ready");use(1,"dispatch")
    people[1].pos.x=4;use(1,"sign")
end
local function returnUnit()
    people[1].pos.x=15;use(1,"place")
    people[1].pos.x=4;waitSteps(4);use(1,"inspect");use(1,"pickup")
    world[42].riders=1;moveUnit(1,55,1)
end
local function arrive()
    moveUnit(1,30,5);assert(boards[3].phase=="returned")
    people[1].car=false;world[42].riders=0;waitSteps(4)
end
freshPair()
use(3,"address1");use(1,"seal1");use(3,"via2");returnUnit();use(3,"lane2");arrive();use(1,"release")
assert(boards[3].receipt.id=="K-3" and boards[3].firstKey=="K-3" and boards[3].badge.points==125)
assert(boards[1].firstKey=="K-1" and boards[1].nights==3 and boards[1].badge.points==7500)
assert(try(2,"view").receipt.id=="K-1")
use(3,"locker");use(3,"again4");assert(boards[3].locked and not offeredTo(3,"solo"))
freshPair()
use(3,"address2");use(1,"seal2");use(3,"via1");returnUnit();use(3,"lane1");arrive()
local n=#removed
waiting=true;local pending=boards[1].stamp
use(1,"release");try(1,"release",pending)
assert(boards[1].phase=="filing" and inserts==4 and #removed==n+1)
saveCallback(nil,"fixture storage offline");waiting=false
try(1,"release",pending);try(3,"nightfinish")
assert(inserts==4 and #removed==n+1 and #nightRows==3 and not world[42] and boards[1].phase=="review")
assert(boards[3].badge.points==125 and #boards[3].actions==0)
print("PASS: Rookie guest K-3 pays no wallet and awards 125 rep, no rank bypass, fourth case fails closed after single removal")
