events.resource_started();advance()
local shop={kind="style",key="southside",name="Slinger · Southside",x=-1759,y=-2402,z=5}
local function choose(label)
    for i,name in menu do
        if name==label then pick(i-1,true);return end
    end
    error(label.." was missing")
end
local function home(survey)
    launch()
    reply("directory",{paired=true,locations={shop},here=shop.name,service="style",visit=shop.key,survey=survey,
        meeting=shop.name,bothHere=true})
end
reply("route",shop);reply("near",{shop=shop})
assert(gps.z==5 and not tags.counter and not next(ground) and not targets[3])
reply("endRoute",{key="ocean",arrived=true});assert(gps and display)
gps={id=900};reply("endRoute",{key=shop.key,name=shop.name,arrived=true})
assert(gps.id==900 and not display and not next(ground) and #ran==0)
home(nil);assert(menu[1]=="Try on · Slinger · Southside" and menu[2]=="Met up · Slinger · Southside")
for _,s in menu do assert(not s:find("Admin")) end
choose(menu[1]);assert(last().action=="directory")
closePhone();assert(last().action=="visit" and last().key=="southside")
home({token=42,placed=false});choose("Admin · Shop entrance")
choose("Set entrance here");choose("Go back");assert(last().action=="directory")
home({token=45,placed=false});choose("Admin · Shop entrance")
choose("Set entrance here");choose("Save my spot for everyone")
assert(last().action=="entrance" and last().token==45 and last().mode=="set" and not last().x)
home({token=46,placed=true});choose("Admin · Shop entrance")
choose("Clear entrance");choose("Clear shared entrance")
assert(last().mode=="clear" and last().token==46)
closePhone()
shop.door=true;shop.x=-1721;shop.z=1.75
reply("near",{shop=shop});assert(tags.counter.z==1.75 and targets[3].zone.x==-1721 and not next(ground))
shop.door=false;shop.staff=true
reply("near",{shop=shop});assert(not targets[3] and tags.counter.height==2.2)
shop.staff=false
reply("near",{shop=shop});assert(not tags.counter and not next(ground))
reply("route",shop);launch()
reply("directory",{locations={shop},canEnd=true,meeting=shop.name})
choose("Leave meetup & clear stop");assert(last().action=="end")
reply("endRoute",{reset=true});assert(not gps and not display)
closePhone()
events.resource_stopping()
assert(not next(targets))
print("PASS: City Guide sidewalk visit, no speculative rings, precise entrance, paired status and safe GPS release")
