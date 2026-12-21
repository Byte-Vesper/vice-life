-- Real shift, field, persistence and net handlers, simulated players and car.
spawnFail=false
people[1]=foot(1,"a","Morgan",0)
people[2]=foot(2,"b","Riley",30)
local function step(id,verb,stamp)
    clock+=0.3
    requests["suncoast:request"](id,verb,stamp or (boards[id] and boards[id].stamp))
    return boards[id]
end
local function waitRoad(n)
    for _=1,n do clock+=1;interval() end
end
local function offered(s,prefix)
    for _,a in s.actions do if string.sub(a.id,1,#prefix)==prefix then return a.id end end
end
assert(not offered(step(2,"view"),"drive"))
assert(offered(step(1,"view"),"drive"))
local home=step(1,"drive")
local dest=home.transfer
assert(dest and dest.metres>=600 and dest.metres<=4000 and not offered(home,"other"))
assert(not step(1,"story").transfer)
home=step(1,"drive")
local startSpawns=spawns
people[2].pos.x=120
step(1,assert(offered(home,"pair_2_")))
assert(boards[1].phase=="board" and spawns==startSpawns)
people[2].pos.x=30;home=step(1,"view");assert(home.transfer.name==dest.name)
local invite=step(1,assert(offered(home,"pair_2_")))
assert(invite.phase=="invite" and not offered(invite,"place") and boards[2].transfer.name==dest.name)
step(1,"place");assert(startSpawns==spawns)
step(2,"accept");assert(boards[1].phase=="survey")
step(1,"place");assert(startSpawns==spawns,"Host must move off the spot")
people[1].pos.x=14
local prep=boards[1].stamp
step(1,"place");step(1,"place",prep)
assert(spawns==startSpawns+1 and boards[1].phase=="boarding" and not offered(boards[1],"inspect"))
local r=field.run
local car=world[42]
people[1].pos=table.clone(car.pos)
people[1].car={driver=true,object=99};car.riders=1
waitRoad(2);assert(r.job.phase=="boarding")
people[1].car.object=42;car.riders=2;waitRoad(1);assert(r.job.phase=="boarding")
car.riders=1;waitRoad(1);assert(r.job.phase=="returning" and boards[2].bay.x==dest.x)
local function move(x)
    car.pos={x=r.bay.x+x,y=r.bay.y,z=42}
    people[1].pos=table.clone(car.pos)
end
move(0);waitRoad(6);assert(not r.holdAt,"An instantaneous jump must not complete the hold")
clock+=65
move(26);waitRoad(6);assert(not r.holdAt)
move(1);car.riders=2;waitRoad(6);assert(not r.holdAt)
car.riders=1;waitRoad(3);assert(r.holdAt and r.stage=="live")
move(40);waitRoad(1);assert(not r.holdAt)
move(20);waitRoad(6);assert(r.stage=="returned" and boards[1].phase=="returned")
move(28);waitRoad(1);assert(r.stage=="live","Moving out must reset arrival")
move(1);waitRoad(6);assert(r.stage=="returned")
step(1,"release");assert(world[42] and not persisted[1],"No manual signoff with an occupied car")
people[1].car=false;car.riders=0;waitRoad(5)
assert(world[42] and boards[1].phase=="returned","Require the escort on foot by the car")
assert(string.find(boards[1].objective,"Waiting for Riley",1,true) and not boards[1].hold)
people[2].pos=table.clone(car.pos);people[2].car={object=62,driver=true}
waitRoad(1);assert(world[42])
people[2].car=false;people[3].car=nil
waitRoad(2);assert(world[42] and not r.emptySince)
people[3].car=false
waitRoad(3);assert(world[42]);waitRoad(2)
assert(r.stage=="released" and not world[42] and boards[1].phase=="complete" and #persisted==1)
local rec=boards[2].receipt
assert(rec.transfer==dest.name and rec.id==boards[1].receipt.id and rec.shares[1].amount==700 and rec.shares[2].amount==700)
assert(not persisted[1].payload.lot and #rec.shares[2].credits==1 and not rec.shares[1].key)
waitRoad(6);step(1,"place",prep);assert(#persisted==1 and spawns==startSpawns+1)
print("PASS: transfer preview, invitation, clearance, driver identity, movement, escort and automatic handoff")
