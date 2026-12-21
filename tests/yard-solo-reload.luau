local saved=enterOffice(1)
assert(saved.balance==12000 and not saved.deed)
yardWait=true;use(1,"ySign");yardCallback(nil,true);yardWait=false
assert(boards[1].yard.step=="wait" and not offeredTo(1,"ySign"))
local counted=#yardRows;try(1,"ySign");assert(#yardRows==counted)
