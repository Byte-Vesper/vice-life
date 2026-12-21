local v=pair()
local first=plan(1,"roll","middle")
dropReply=true;fire(1,first);dropReply=false
assert(view(2).score==0 and dbState.games[v.session].payload.rack.score==7)
clock+=12;timers[1500]()
assert(view(1).score==7 and not view(2).spare and not option(view(1),"roll"))
take(2,"resume");take(1,"resume");assert(view(2).mine and view(2).pins[1]==2)
fire(1,first);assert(view(1).score==7)
local back=drop(2)
people[2]=who(2);people[2].key="different"
assert(view(2).phase=="lobby" and not view(2).spare and not view(2).score)
assert(view(1).grace==90 and not option(view(1),"alone"))
people[2]=back;take(2,"resume")
holdWrite=true;take(2,"roll","right");holdWrite=false
events.resource_stopping();commit();boot()
assert(view(1).score==9 and view(1).frame==2 and not view(1).open)
take(1,"resume");take(2,"resume");assert(view(2).mine)
local prior=plan(2,"roll","middle");b.zone=1;fire(2,prior);timers[1000]();b.zone=0
assert(view(2).score==9 and option(view(2),"resume"))
take(2,"resume");busy=true;timers[1000]();busy=false
take(1,"resume");take(2,"resume")
drop(2);clock+=89;assert(not option(view(1),"alone"));clock+=2;take(1,"alone")
assert(view(1).role=="both" and view(1).score==9)
people[2]=back;assert(view(2).phase=="lobby")
failWrite=true;take(1,"roll","left");failWrite=false
assert(view(1).score==9 and #view(1).actions==0 and view(1).message:find("paused"))
boot();take(1,"resume");assert(view(1).score==9)
print("PASS: Sunset lost callback, FIFO recovery, restart, ID reuse, zone and job interruption, grace expiry and write failure")

local saved=dbState.games[v.session].payload.rack
saved.score=30;boot();assert(view(1).message:find("paused") and not option(view(1),"resume"))
print("PASS: Sunset refuses a rack with a total inconsistent with its accepted balls")

-- A fresh invitation is still needed after a leave. If the receiver drops
-- between consent and commit, the next socket must explicitly resume.
dbState={games={},cards={},journal={},records={},stops={}};boot()
take(1,"inviteLane","2")
holdWrite=true;take(2,"accept");holdWrite=false
local old=drop(2);people[2]=old;commit()
assert(option(view(2),"resume") and not view(2).spare)
take(2,"resume");assert(view(2).spare)
local stale=plan(1,"roll","left")
b.pos.x=80;fire(1,stale);assert(view(1).score==0)
b.pos.x=50;take(2,"pause");assert(not option(view(1),"roll"))
take(2,"resume");take(1,"roll","left");assert(view(2).score==7)
print("PASS: Sunset rejoin during consent commit, distance change and explicit pause")
