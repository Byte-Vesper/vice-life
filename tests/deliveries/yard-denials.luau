handlers.resource_started()
failSite=true;yardCmd(1,"open");assert(not yardRow and not next(sites) and #payments==0)
-- A broken or missing site cannot block the wallet book or normal delivery jobs.
pair();cmd(1,"start");assert(marks[1] and not progressLog[1].field)
cmd(1,"cancel");wait(31)
failSite=false
yardRow={payload=json.encode({x=startPt.x,y=startPt.y,z=12,heading=1000})}
handlers.resource_started();assert(not next(sites))
yardRow=nil;handlers.resource_started();yardCmd(1,"open")
greet(1);take();loadBag();arrive()
local n,where=unloadBag()
walk(2,spot(where,0,0,22))
people[2].key="changed"
handlers.npc_interact(2,n)
assert(not next(payments));wait(1);clean()
people[2].key="riley"
wait(31);walk(1,spot(startPt));walk(2,spot(startPt));greet(1);take()
wait(COOP.pickup_time+1);clean()
wait(31);walk(1,spot(startPt));walk(2,spot(startPt));greet(1);take();loadBag();arrive()
local n2,where2=unloadBag()
walk(2,spot(where2,0,0,22))
handlers.npc_interact(2,n);assert(not next(payments))
failAt=nWrites+1
handlers.npc_interact(2,n2)
clean();assert(not next(payments))
print("PASS: invalid or failed site storage, ordinary work isolation, identity change, expiry, retired actor and failed receipt")
