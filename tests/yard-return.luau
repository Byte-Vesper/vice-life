clock+=86400
local restored=enterOffice(1);assert(restored.till==5075 and restored.held==4800)
use(1,"yProjects");try(1,"yGate2");assert(boards[1].yard.leg==1)
local t=boards[1].stamp;use(1,"yGate1");try(1,"yGate1",t)
local final=boards[1].yard
assert(final.held==0 and final.till==275 and final.built[2]=="Citrus Junction")
use(1,"yHome");assert(offeredTo(1,"yTake6"))
office(3);assert(boards[3].yard.guest.pay==750 and not boards[3].yard.till)
dispatch(1);assert(boards[1].receipt.id=="D-1" and boards[1].badge.points==750 and inserts==0)
print("PASS: Branch entrance after reload, two different owners, correct destination and unchanged employee history")
