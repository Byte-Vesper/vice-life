events.resource_started();advance()
local function sync(name)
    local data=last()
    local result=rpcAsk(1,data.action,table.clone(data))
    local response=assert(result["places:"..name],data.action.." did not emit "..name)
    receivers["places:"..name](response)
end
local function choose(label)
    for i,name in menu do
        if name:find(label,1,true)==1 then pick(i-1,true);return end
    end
    error("Missing phone row "..label)
end
local function walk()
    out[1]={};out[2]={}
    game()
    for _,name in {"near","endRoute","notice"} do
        local event=out[1]["places:"..name]
        if event then receivers["places:"..name](event) end
    end
    advance()
end
local function route()
    launch();sync("directory")
    choose("Fitting rooms");choose("Slinger · Southside");sync("route")
end
route();assert(gps.x==-1759 and menu[4]:find("sidewalk"))
choose("Send to partner");sync("notice")
local invite=get(2)
assert(invite.invite=="Slinger · Southside")
assert(rpcAsk(2,"accept",{token=invite.token})["places:route"].key=="southside")
closePhone()
a.pos=pointAt(-1718,-2407,3.75);b.pos=pointAt(-1720,-2410,3.5)
a.car={object=400,driver=true};walk();assert(gps and not tags.counter)
a.car=false;walk();assert(not next(ground) and gps)
walk();assert(not gps and not next(ground) and not tags.counter and #ran==0)
assert(out[2]["places:notice"].line:find("Both here"))
launch();sync("directory");choose("Try on · Slinger");closePhone();sync("open");advance()
assert(ran[1]=="wardrobe fitting")
launch();sync("directory")
choose("Admin · Shop entrance");choose("Set entrance here");choose("Save my spot")
sync("notice");closePhone();walk()
assert(tags.counter.z==3.75 and not next(ground) and targets[3].zone.x==a.pos.x)
route();assert(gps.x==a.pos.x and gps.z==3.75)
closePhone();events.target_selected(3,{kind="zone"});sync("open");advance()
assert(#ran==2 and ran[2]=="wardrobe fitting" and not gps)
a.pos=pointAt(50,75,12);walk();assert(not targets[3] and not tags.counter and not next(ground))
launch();sync("directory");choose("Browse · Local Autos");closePhone();sync("open");advance()
assert(ran[3]=="showroom")
leave(a);events.resource_stopping()
assert(not next(targets) and not next(ground))
validate()
print("PASS: network round trip from Slinger meetup through entrance confirmation, street target and dealer visit")
