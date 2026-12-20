deferWrites=true
cmd(1,"new");cmd(1,"new");assert(#queue==1 and nextId==0,"Repeated create held until commit")
flush();deferWrites=false;assert(nextId==1)
cmd(1,"invite","Riley");deferWrites=true;cmd(2,"accept");cmd(2,"new");assert(#queue==1,"Pending join prevents another crew")
flush();deferWrites=false;assert(#read(1).members==2 and read(1).revision==2)
cmd(1,"ready","1","2");cmd(2,"ready","1","2");cmd(1,"dispatch")
cmd(2,"inspect","a");local old=rows[1];cmd(1,"pickup");assert(rows[1]==old,"Wrong-car card cannot advance")
cmd(2,"inspect","b");cmd(1,"pickup");cmd(2,"route","boulevard");cmd(1,"intake","clean","slow")
assert(read(1).receipt.total==1500 and read(1).receipt.shares[1].amount==750)
old=rows[1];cmd(1,"intake","clean","slow");cmd(3,"cancel");assert(rows[1]==old,"Repeated completion and outsider actions leave receipt unchanged")
assert(balances.a==100 and balances.b==200 and balances.c==300,"No balances change")
-- A completed case retains its immutable record, but presence in its view is live.
local completed=rows[1];local riley=people[2];people[2]=nil;cmd(1,"review")
local lastState=output[#output].data
assert(lastState.members[2].connected==false and rows[1]==completed,"Closed view reads live offline status without rewriting receipt")
people[2]=riley;cmd(1,"review");lastState=output[#output].data
assert(lastState.members[2].connected==true and rows[1]==completed,"Closed view reflects rejoin without changing receipt")
cmd(1,"next");assert(nextId==2 and #read(2).members==2)
cmd(1,"ready","1","1");assert(next(read(2).ready)==nil,"A previous order cannot approve a new one")
deferWrites=true;cmd(1,"ready","2","1");local departed=people[1];events.player_left(departed);people[1]=nil
flush();deferWrites=false;clock+=1;tick()
assert(read(2).leader=="b" and read(2).members[1].connected==false and read(2).ready.a==nil,"A disconnect during a write is reconciled on the next tick")
people[1]=departed;events.player_joined(departed);assert(read(2).members[1].connected)
local rowBefore=rows[2];failNext=true;cmd(2,"cancel");assert(rows[2]==rowBefore,"Failed commit leaves old case intact")
print("PASS: durable create and join, pending-operation isolation, two-player case, wrong lead, duplicate finish, outsider rejection, unchanged wallets, case-bound approvals, disconnect during write, reconnect and failed commit")
