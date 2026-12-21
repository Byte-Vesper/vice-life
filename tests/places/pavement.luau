events.resource_started()
-- Enter each block from different elevations. No borrowed positions.
local original=get(1)
for _,s in original.locations do
    a.pos=pointAt(s.x+32,s.y,36)
    out[1]={};tick()
    local near=out[1]["places:near"].shop
    assert(near.key==s.key and not near.door and not near.staff and near.z~=36)
    a.pos.z=2;tick();assert(ask(1,"visit",{key=s.key})["places:open"])
    assert(not ask(1,"visit",{key=s.key,door=true})["places:open"])
end
a.pos=pointAt(-1729,-2409,2.25);b.pos=table.clone(a.pos)
local function mark(id,ref,mode)
    return ask(id,"entrance",{token=ref.token,mode=mode,x=999,z=99,key="ocean"})
end
local s=get(1)
assert(s.here=="Slinger · Southside" and s.visit=="southside" and not s.survey.placed)
assert(not get(2).survey)
mark(2,s.survey,"set");assert(not next(rows))
mark(1,s.survey,"clear");assert(not next(rows))
local t=get(1).survey;a.pos.x+=3
mark(1,t,"set");assert(not next(rows))
t=get(1).survey;clock+=31;mark(1,t,"set");assert(not next(rows))
t=get(1).survey;busy=true;mark(1,t,"set");busy=false;assert(not next(rows))
t=get(1).survey;a.car={driver=true};mark(1,t,"set");a.car=false;assert(not next(rows))
t=get(1).survey;a.velocity.x=1;mark(1,t,"set");a.velocity.x=0;assert(not next(rows))
delayed=true
t=get(1).survey;mark(1,t,"set")
assert(not get(1).survey and not next(rows) and not get(2).locations[1].door)
nextWrite();delayed=false
local door=rows["door:southside"]
assert(door and door.x==a.pos.x and door.z==2.25 and not next(actors))
assert(not rows["door:ocean"] and get(1).survey.placed)
mark(1,t,"clear");assert(rows["door:southside"])
local route=ask(2,"route",{key="southside"})["places:route"]
assert(route.x==a.pos.x and route.y==a.pos.y and route.door and not route.staff)
tick();assert(out[2]["places:near"].shop.door)
assert(ask(2,"visit",{key="southside",door=true})["places:open"])
b.pos.x-=5;assert(not ask(2,"visit",{key="southside",door=true})["places:open"])
assert(ask(2,"visit",{key="southside"})["places:open"])
b.pos.z+=22;tick();assert(not out[2]["places:near"].shop)
assert(not ask(2,"visit",{key="southside"})["places:open"] and not get(2).visit)
a.pos.x-=5;a.pos.z=27
assert(not get(1).visit and get(1).survey.placed)
mark(1,get(1).survey,"move")
assert(rows["door:southside"].z==27)
tick();assert(out[2]["places:endRoute"].changed)
a.pos.z=2.25
local fix=get(1)
assert(not fix.visit and fix.survey.name=="Slinger · Southside")
mark(1,fix.survey,"move")
assert(rows["door:southside"].x==a.pos.x)
cmd(1,"staff");assert(not get(1).survey and get(1).locations[1].staff and not get(1).locations[1].door)
cmd(1,"remove");assert(get(1).locations[1].door)
events.resource_stopping()
print("PASS: every block, Slinger curb coordinates, floor checks, staff priority and confirmed admin writes")
