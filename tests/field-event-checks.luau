-- Replay the ordering in lab 2 without touching either game or its native seats.
spawnFail=false
people[1]=foot(1,"a","Morgan",0)
people[2]=foot(2,"b","Riley",12)
command(1,{"open","Riley"});command(1,{"target"})
people[1].pos.x=30;command(1,{"bay"});people[1].pos.x=10
command(1,{"ready","1","3"});command(2,{"ready","1","3"})
events.player_left({id=2,key="b"})
assert(field.run.stage=="survey" and not field.run.ready.b and field.run.ready.a==3)
command(2,{"ready","1","3"});command(1,{"spawn","1","3"})
assert(spawns==3 and lastMarks[1].object==42 and lastMarks[2].object==42)
people[1].pos.x=5;command(1,{"inspect"});command(2,{"intake"})
world[42].pos.x=30;world[42].riders=2
people[1].car={object=42,driver=true};people[2].car={object=42,driver=false}
clock=200;interval();assert(field.run.holdAt==200)
events.player_left({id=3,key="c"});assert(field.run.stage=="live")
local beforeLeave=SuncoastField.new(api)
beforeLeave.run=table.clone(field.run)
-- Ownership can change before the leave event. Event records have no seat data.
people[1]=nil;world[42].owner=2;world[42].riders=1;people[2].car.driver=true
events.player_left({id=1,key="a"})
assert(field.run.stage=="needs review" and field.run.object==42 and not field.run.holding and not field.run.holdAt)
assert(lastMarks[2]==false and string.find(lastChat[2],"Stay out of car #42",1,true))
assert(beforeLeave.tick(201) and beforeLeave.run.stage=="needs review","Missing member between events must interrupt the hold")
local previous=lastChat[3]
events.player_joined(people[3]);assert(lastChat[3]==previous,"Crew warning must stay private")
people[4]=foot(4,"a","Morgan",12);events.player_joined(people[4])
assert(lastMarks[4]==false and string.find(lastChat[4],"Stay out of car #42",1,true),"Same identity on a new connection gets a warning")
clock=208;interval();command(4,{"status"})
assert(string.find(lastChat[4],"needs review",1,true) and lastMarks[2]==false)
people[4]=nil;people[1]=foot(1,"a","Morgan",30);events.player_joined(people[1])
people[2].car=false;people[2].pos.x=30;world[42].riders=0
for t=209,215 do clock=t;interval() end
for _,verb in {"inspect","intake","release","close","spawn","open"} do command(1,{verb,"1","3"}) end
assert(world[42] and spawns==3 and #removed==1 and field.run.stage=="needs review" and not field.run.holding)
world[42]=nil;events.object_removed(42);events.player_left({id=2,key="b"})
assert(field.run.stage=="needs review" and #removed==1 and spawns==3)
print("PASS: disconnect during intake, handoff with unchanged ID, crew-only warnings, reconnect on a new connection, cleared markers, blocked release and no replacement")
