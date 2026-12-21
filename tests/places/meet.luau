events.resource_started()
local list=get(1)
assert(#list.locations==10 and list.locations[1].name=="Local Autos" and list.here=="Local Autos")
assert(not list.partner and not list.invite and not list.locations[1].owner)
local key=list.locations[1].key
assert(not ask(1,"meet",{key=key})["places:route"] and not get(2).invite)
local route=ask(1,"route",{key=key})["places:route"]
assert(route.name=="Local Autos" and route.x==50 and route.z==0)
ask(1,"meet",{key=key})
assert(out[2]["places:notice"] and not out[2]["places:route"])
local invited=get(2)
assert(invited.invite=="Local Autos" and not get(3).invite)
assert(not ask(3,"accept",{token=invited.token})["places:route"])
assert(not ask(2,"accept",{token=0})["places:route"])
local pin=ask(2,"accept",{token=invited.token})["places:route"]
assert(pin.key==key and not ask(2,"accept",{token=invited.token})["places:route"])
clock+=16;ask(1,"meet",{key=key})
local old=get(2).token
a.key="different"
assert(not ask(2,"accept",{token=old})["places:route"])
a.key="fixture-1"
clock+=16;ask(1,"meet",{key=key});assert(get(2).invite)
clock+=91;assert(not get(2).invite)
clock+=16;ask(1,"meet",{key=key});partners[2]=3
assert(not get(2).invite);partners[2]=1
busy=true
assert(get(1).busy and not ask(1,"route",{key=key})["places:route"])
assert(not ask(1,"visit")["places:open"])
busy=false
rules.locations[1].x=951
assert(not ask(1,"route",{key=key})["places:route"])
assert(not ask(1,"visit",{key=key})["places:open"])
assert(ask(1,"nearest",{kind="dealer"})["places:route"].name=="Import")
offline=true
assert(#get(1).locations==8 and not ask(1,"nearest",{kind="dealer"})["places:route"])
a.pos=pointAt(-1759,-2402)
assert(ask(1,"visit")["places:open"].kind=="style")
a.velocity.x=3;assert(not ask(1,"visit")["places:open"])
a.velocity.x=0;a.car={driver=true,object=400};assert(not ask(1,"visit")["places:open"])
a.car=false;a.zone=4;assert(not get(1))
a.zone=0;a.health=0;assert(not get(1))
validate()
print("PASS: live dealer changes, clothing fallback, free-roam visits and consent before a shared GPS pin")
