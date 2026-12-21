spawnFail=false
people[1]=foot(1,"a","Morgan",-1500);people[2]=foot(2,"b","Riley",-1470)
local function press(id,verb,token)
    clock+=0.3
    requests["suncoast:request"](id,verb,token or (boards[id] and boards[id].stamp))
    return boards[id]
end
local function pass(n)
    for _=1,n do clock+=1;interval() end
end
local function actionId(s,prefix)
    for _,a in s.actions do if a.id:sub(1,#prefix)==prefix then return a.id end end
end
press(1,"view")
local direct=press(1,"drive")
assert(actionId(direct,"fuel") and not direct.transfer.service)
local via=press(1,"fuel")
local stop=via.transfer.service
assert(stop and stop.first>=200 and stop.remaining>=200 and via.stamp~=direct.stamp)
assert(press(1,"fuel",direct.stamp).transfer.service,"stale toggle")
assert(not press(1,"fuel").transfer.service,"direct trip remains selectable")
via=press(1,"fuel")
press(1,assert(actionId(via,"pair_2_")));press(2,"accept")
people[1].pos.x=-1485
local pickup=press(1,"place")
local r=field.run
assert(pickup.phase=="boarding" and pickup.observe=="before" and boards[2].observe==nil)
assert(spawnProps.plate==pickup.vehicle.plate and #spawnProps.plate==8 and spawnProps.plate:sub(-2)=="27")
assert(spawnProps.fuel==0.25 and boards[2].vehicle.plate==spawnProps.plate)
local v=world[42]
local read=requests["suncoast:reading"]
local plate=spawnProps.plate
local function snap(slot,body,parts)
    read(1,r.serial,42,slot,body,parts,plate)
end
snap("before",1,48);assert(not r.job.before,"too far")
people[1].pos.x=-1496;people[2].pos.x=-1495
read(2,r.serial,42,"before",1,48,plate)
read(1,r.serial+1,42,"before",1,48,plate)
read(1,r.serial,99,"before",1,48,plate)
read(1,r.serial,42,"before",1,48,"OTHER")
snap("after",1,48);snap("before",0/0,48);snap("before",1,2.5);snap("before",1,65536)
assert(not r.job.before and not r.job.after)
snap("before",0.963,48);snap("before",0.24,0)
assert(boards[2].vehicle.before==96 and boards[2].vehicle.seen and not boards[1].observe)
people[1].car={object=42,driver=true};v.riders=1;pass(1)
assert(boards[2].fuelStop and boards[2].bay.name==stop.name)
local function park(at)
    v.pos={x=at.x,y=at.y,z=55}
    people[1].pos=table.clone(v.pos)
end
park(stop);pass(2);press(1,"refuel");assert(fillCalls==0,"no instantaneous jump")
clock+=65;park(r.bay);pass(7);assert(not r.holdAt and r.stage=="live","cannot skip station")
park(stop);pass(2);assert(not actionId(boards[1],"refuel"))
people[1].velocity.x=2;pass(1);people[1].velocity.x=0
pass(2);assert(not actionId(boards[1],"refuel"))
v.riders=2;pass(3);assert(not actionId(boards[1],"refuel"))
v.riders=1;v.quiet=3;pass(3);assert(not actionId(boards[1],"refuel"))
v.quiet=0;pass(3);assert(actionId(boards[1],"refuel") and not actionId(boards[2],"refuel"))
press(2,"refuel");people[1].car.object=99;press(1,"refuel");assert(fillCalls==0)
people[1].car.object=42;pass(3);v.pos.x+=1;press(1,"refuel");assert(fillCalls==0)
park(stop);pass(3);press(1,"refuel");assert(fillCalls==1 and not r.job.serviced)
fillResult="throw";pass(3);press(1,"refuel");assert(fillCalls==2 and not r.job.serviced)
fillResult="ok";pass(3);local old=boards[1].stamp
press(1,"refuel");press(1,"refuel",old);press(1,"refuel")
assert(fillCalls==3 and filled==1 and not boards[2].fuelStop and boards[2].bay.x==r.bay.x)
assert(boards[1].stamp~=old and boards[2].vehicle.station==stop.name)
park(r.bay);pass(2);assert(not r.holdAt)
clock+=65;pass(5);assert(boards[1].observe=="after")
snap("after",0.75,49);assert(boards[2].vehicle.after==75)
park(stop);pass(1);assert(not boards[2].vehicle.after,"abandoned arrival")
park(r.bay);pass(5);snap("after",0.835,48+1+4+256)
people[1].car=false;v.riders=0;people[2].pos=table.clone(v.pos);pass(5)
local rec=boards[1].receipt
assert(rec and rec.simulated and rec.total==1400 and rec.shares[1].amount==700)
assert(rec.vehicle.before==96 and rec.vehicle.after==84 and rec.vehicle.windows==2 and rec.vehicle.doors==1)
assert(boards[2].receipt.vehicle.station==stop.name and not world[42] and #persisted==1)
assert(not SuncoastField.report({plate="<script>"}))
local clean=SuncoastField.report({plate="ABC",after=0,before=-1,doors=99,station="Fake",key="secret"})
assert(clean.after==0 and not clean.before and not clean.doors and not clean.station and not clean.key)
print("PASS: fleet plate, driver observations, new damage only, custody, pump drift, fallback, single fill, final handoff")
