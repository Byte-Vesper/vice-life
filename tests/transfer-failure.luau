-- Run a separate copy of the adapter with one deliberately ambiguous removal.
spawnFail=false
people[1]=foot(1,"a","Morgan",0);people[2]=foot(2,"b","Riley",30)
local function sendRoad(verb)
    clock+=0.25
    requests["suncoast:request"](1,verb,boards[1] and boards[1].stamp)
end
local function samples(n)
    for _=1,n do clock+=1;interval() end
end
sendRoad("view");sendRoad("drive");sendRoad("solo");people[1].pos.x=12;sendRoad("place")
local car=world[42]
people[1].car={driver=true,object=42};people[1].pos.x=0;car.riders=1;samples(1)
clock+=70;car.pos=table.clone(field.run.bay);people[1].pos=table.clone(car.pos)
samples(6);people[1].car=false;car.riders=0;samples(15)
assert(removeCalls==1 and field.run.stage=="needs review" and boards[1].phase=="review")
sendRoad("place");sendRoad("release");samples(4)
assert(#persisted==0 and removeCalls==1 and world[42])
print("PASS: unconfirmed transfer removal needs review, one call only, no slip")
