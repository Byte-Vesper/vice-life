local base={name="Morgan",model="05fe32fb3876d61d",preset="1234abcd",auto=true}
local person=handlers["wardrobe:person"]
local function read() return json.decode(rows.morgan) end
people[1].zone=1;person(1,"keep",base);assert(not read().person)
people[1].zone=0;person(1,"keep",{name="bad",model=false,preset=false,auto=true});assert(not read().person)
deferWrites=true;person(1,"keep",base);assert(not read().person)
table.remove(queue,1)();deferWrites=false
assert(read().person.name=="Morgan" and not json.decode(rows.riley).person)
save(1,"Day",base,35);handlers["wardrobe:delete"](1,"Day",36);assert(read().person.auto)
local function rejoin()
    handlers.player_left(people[1]);handlers.player_joined(people[1])
    handlers["wardrobe:hello"](1)
    handlers["save:look"](1,{ped=false,preset=false})
end
rejoin();assert(sent[#sent].name=="wardrobe:arrive" and sent[#sent].data.name=="Morgan")
local auth={id=1,model=base.model,preset=base.preset,arrival=true}
people[1].car={driver=true};handlers["wardrobe:authorize"](1,auth);assert(not sent[#sent].data.ok)
people[1].car=false;handlers["wardrobe:authorize"](1,auth);assert(sent[#sent].data.ok)
person(1,"auto",false);assert(not read().person.auto)
handlers["wardrobe:authorize"](1,auth);assert(not sent[#sent].data.ok)
person(1,"wear");assert(sent[#sent].name=="wardrobe:wear" and sent[#sent].data.model==base.model)
person(1,"forget");assert(not read().person and #read().looks==1)
person(1,"keep",base);failNext=true;person(1,"forget");assert(read().person and not sent[#sent].data.ok)
print("PASS: character profile privacy, committed anchor, opt-out, parked guard, story, deletion and failed write")
