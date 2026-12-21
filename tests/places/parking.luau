events.resource_started()
local function garage(id) return ask(id,"garage")["places:garage"] end
local g=garage(1)
assert(g.known and g.cars[1].name=="coupe1" and not g.cars[1].secret and not g.cars[1].model and not g.finish)
assert(garage(2).cars[1].name=="coupe2" and garage(2).cars[1].paid==1000)
local function save() return ask(1,"finish",{object=400})["places:save"] end
assert(not save())
a.car={driver=false,object=400};assert(not save());tick()
a.car=false;tick();assert(not get(1).parked)
a.car={driver=true,object=400}
assert(garage(1).finish==400 and not ask(1,"finish",{object=401})["places:save"])
carOne.quiet=5;assert(not save());carOne.quiet=0
carOne.model="other";assert(not save());carOne.model="demo"
busy=true;assert(not garage(1).finish and not save());busy=false
assert(save().object==400 and not save())
tick();a.car=false;tick()
assert(get(1).parked and not get(2).parked)
carOne.pos=pointAt(900,900)
local pin=ask(1,"parking")["places:route"]
assert(pin.x==50 and pin.y==75 and not pin.id and not pin.key)
busy=true;assert(not ask(1,"parking")["places:route"]);busy=false
events.player_left(a);assert(not get(1).parked)
a.car={driver=true,object=400};a.pos=pointAt(900,900);tick()
assert(not garage(1).finish and not save())
a.car=false;tick(7);assert(not get(1).parked)
offline=true;assert(not garage(1).known)
validate()
print("PASS: private garage projection, exact vehicle guards, finish request cooldown and static session parking")
