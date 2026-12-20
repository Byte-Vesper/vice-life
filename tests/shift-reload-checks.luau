-- These handlers come from a second registration with the same receipt store.
-- The previous live world is deliberately absent after a simulated server restart.
world[42]=nil;people[4]=nil;people[1]=foot(1,"a","Morgan",0);people[2]=foot(2,"b","Riley",30)
req=requests["suncoast:request"]
assert(field.run==nil and spawns==5 and view(1).receipt.id==1 and view(2).receipt.id==1)
assert(not view(3).receipt and inserts==1)
act(1,"solo")
assert(#boards[1].members==1 and has(boards[1],"reuse"))
act(1,"reuse");people[1].pos.x=30;act(1,"ready");act(1,"dispatch")
assert(spawns==6 and world[42] and field.run.stage=="live")
people[1].pos.x=4;act(1,"inspect");act(1,"pickup");act(1,"direct")
local startSolo=field.run.job.picked
people[1].car={object=42,driver=true};people[1].pos.x=30;world[42].pos.x=30;world[42].riders=1
for i=295,299 do advance(startSolo+i) end
assert(boards[1].phase=="returned" and boards[1].rush)
world[42].pos.x=36;advance(startSolo+300);assert(boards[1].phase=="returning")
world[42].pos.x=30
for i=301,305 do advance(startSolo+i) end
assert(boards[1].phase=="returned" and not boards[1].rush and boards[1].elapsed==301)
people[1].car=false;world[42].riders=0
for i=306,309 do advance(startSolo+i) end
waiting=true;local oldStamp=boards[1].stamp
act(1,"release")
assert(inserts==2 and delayed.total==1250 and delayed.shares[1].amount==1250 and boards[1].phase=="filing")
clock+=1;req(1,"release",oldStamp)
assert(inserts==2 and #removed==4 and not world[42])
saveCallback(nil,"unconfirmed write")
assert(boards[1].phase=="review" and not boards[1].receipt and #boards[1].actions==0)
clock+=1;req(1,"release",oldStamp)
assert(inserts==2 and spawns==6 and #removed==4 and #persisted==1)
print("PASS: reload without respawn, private last slip, solo reuse, leaving bay revokes arrival, late return, delayed and failed storage, no duplicate release or receipt")
