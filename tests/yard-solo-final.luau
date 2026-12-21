assert(enterOffice(1).balance==0 and boards[1].yard.deed==counted and boards[1].yard.till==0)
for n=1,10 do soloJob(1,"yCrew") end
project(1,"bay");use(1,"yHome")
assert(offeredTo(1,"yTake4") and boards[1].yard.till==4800)
project(1,"pier");use(1,"yCarry");use(1,"yGate2");use(1,"yHome")
assert(boards[1].yard.till==0 and offeredTo(1,"yTake5"))
-- A second qualifying crew on the same server sees its own sign and accounts.
local first=people[1];events.player_left(first);people[1]=foot(1,"new","New owner",0)
office(1);assert(not offeredTo(1,"yVisit1") and not boards[1].yard.till)
finishSunday(false);choice(1,"Practice offer")
assert(boards[1].yard.book~=1)
use(1,"yRoster");use(1,"yName");use(1,"yHome");use(1,"yRest");use(1,"yFund");use(1,"ySign")
assert(boards[1].yard.name=="Blue Hour" and boards[1].yard.count==0 and #boards[1].yard.built==0)
events.player_left(people[1]);people[1]=first
assert(enterOffice(1).name=="Twin Palms" and boards[1].yard.count==10 and #boards[1].yard.built==2)
print("PASS: Owner decline, disk failure, lost confirmation, one recovered deed, solo bay and branch, separate identities and companies")
