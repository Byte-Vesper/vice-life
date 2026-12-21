events.resource_started()
local stock=call
local catalog={{model="F00D",name="dominator",price=2000,secret="private"}}
function call(r,v,id)
    if r=="online" and v=="dealer_catalog" then return catalog end
    return stock(r,v,id)
end
carOne.model="f00d"
local function inspect(num)
    clock+=1;local reply=ask(1,"model",{object=num or 400,query="wrong",seq=23})["places:model"]
    if reply then assert(reply.object==(num or 400) and reply.seq==23 and not reply.secret and not reply.price);return reply.name end
end
assert(inspect()=="dominator")
assert(not inspect(999))
busy=true;assert(not inspect());busy=false
a.car={driver=true,object=400};assert(not inspect());a.car=false
carOne.quiet=8;assert(not inspect());carOne.quiet=0
a.pos.z+=9;assert(not inspect());a.pos.z-=9
carOne.model="absent";assert(not inspect());carOne.model="f00d"
catalog[1].name="bad;input";assert(not inspect())
catalog=nil;assert(not inspect())
for _,q in log do assert(q[2]=="dealer_rules" or q[2]=="city_crew") end
print("PASS: showroom opens only for the exact nearby car, safely named catalog listings, no trade requests")
