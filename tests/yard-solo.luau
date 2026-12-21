finishSunday(false)
use(1,"yOpen1");use(1,"yDecline");use(1,"yVoid")
assert(offeredTo(1,"yOpen1"))
use(1,"yOpen1");use(1,"yRest")
assert(boards[1].yard.after==-6000 and not offeredTo(1,"ySign"))
use(1,"yFund");yardWait=true;use(1,"ySign")
yardCallback("out of space");yardWait=false
assert(boards[1].yard.step=="wait" and not boards[1].yard.deed)
dispatch(1);assert(offeredTo(1,"solo"))
