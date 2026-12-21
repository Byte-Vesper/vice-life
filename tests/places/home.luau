events.resource_started()
local card=viewHouse(1);a.pos.x+=3;use(1,"room",card.token);assert(not disk)
a.pos=clone(initial);room()
assert(not viewHouse(3).home and not use(3,"directions")["places:route"])
tick()
assert(out[1]["places:door"].pos.x==50 and not out[3]["places:door"])
local action=out[1]["places:door"].token
use(1,"doorstep",action);assert(viewHouse(2).lamp)
use(1,"doorstep",action);assert(viewHouse(2).lamp)
assert(use(2,"closet")["places:closet"])
b.pos.z=70;assert(not use(2,"closet")["places:closet"])
b.pos=clone(initial)
assert(not use(2,"revoke")["places:route"] and viewHouse(1).shared)
a.car={object=400,driver=true}
use(1,"park");assert(viewHouse(1).bay and not viewHouse(2).bay)
a.car=false
assert(use(1,"bay")["places:route"].kind=="home")
assert(not get(1).selected)
b.pos.x=890
assert(use(2,"directions")["places:route"].name=="Sundial · Room 8")
use(1,"revoke");tick();assert(out[2]["places:endRoute"].key=="private-door" and not viewHouse(2).home)
b.pos=clone(initial);use(1,"invite");clock+=95
assert(not viewHouse(2).from);use(1,"invite")
b.key="someone-else";assert(not viewHouse(2).from)
b.key="fixture-2";events.player_left(b);assert(not viewHouse(2).from)
use(1,"invite");use(2,"join");assert(viewHouse(1).shared)
busy=true;assert(not use(2,"closet")["places:closet"]);busy=false
visit(a,"market");use(1,"coffee");assert(viewHouse(1).order=="Coffee for two" and payments==0)
assert(not viewHouse(2).order)
a.pos=clone(initial);tick()
assert(out[1]["places:door"].action=="Serve at home")
use(1,"doorstep",out[1]["places:door"].token)
assert(viewHouse(2).atTable=="Coffee for two" and not viewHouse(1).atTable)
use(1,"revoke");assert(viewHouse(1).shared)
events.resource_stopping()
events={};timers={};rpc={}
print("PASS: Room 8 guest consent, key lifetime, private pins, native closet, porch light, parking and saved supper")
