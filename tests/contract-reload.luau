assert(shift.ready and not field.run)
for i=1,3 do try(i,"view");use(i,"locker") end
assert(boards[1].badge.points==1125 and boards[1].standdowns==2 and boards[1].returns==5 and boards[1].bend==4)
assert(boards[1].history[1].id==5 and boards[1].history[2].id=="D-2" and boards[1].history[3].id=="D-1")
assert(boards[2].badge.points==250 and boards[2].history[1].id=="D-1" and boards[2].history[1].shares[2].rep==125)
assert(boards[3].badge.points==0 and not boards[3].firstDesk and #boards[3].history==0)
-- Finish the third file. Reverse the two roles on the fourth.
openDeskCase(true);assert(boards[1].issued=="31 August")
use(1,"readpayment");use(1,"date2");people[1].pos.x=3;use(1,"readplate");use(1,"plate2");use(1,"verify")
use(1,"ack");assert(boards[1].badge.points==1375 and boards[1].receipt.id=="D-3" and #deskRows==3)
openDeskCase(false);assert(boards[1].issued=="03 October" and boards[1].registration=="AV 595")
people[2].pos.x=3;use(2,"readplate");use(2,"plate1");use(1,"readpayment");use(1,"date1")
use(1,"verify");use(2,"ack")
waiting=true
local stale=boards[1].stamp
use(1,"ack");assert(boards[1].phase=="filing" and boards[1].badge.points==1375 and inserts==5)
try(1,"ack",stale);saveCallback(nil,"unknown commit");try(1,"ack",stale);saveCallback(4,nil)
assert(boards[1].phase=="review" and boards[1].badge.points==1375 and inserts==5 and #deskRows==3)
assert(spawns==3 and #removed==2 and not world[42])
-- Simulate a database commit whose success callback never arrived. Startup reads it once.
table.insert(deskRows,{id=4,anchor=5,desk=1,payload=delayed})
print("PASS: all four dispute files, mixed-history reload, role reversal, failed filing locks actions and no phantom reputation")
