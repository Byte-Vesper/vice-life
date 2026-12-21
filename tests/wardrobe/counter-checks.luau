local paid="1d93b99c"
local outfit={items={paid}}
for _,cat in {"Trousers","Shoes"} do
    for id,piece in GARMENTS do if piece.category==cat and piece.gender==2 and not piece.price then table.insert(outfit.items,id);break end end
end
local look={model="05fe32fb3876d61d",preset="1234abcd",outfit=outfit,id=8}
local function quote(i)
    handlers["wardrobe:quote"](i or 1,look)
    if sent[#sent].name=="wardrobe:offer" then return sent[#sent].data.token end
end
local function bag() return json.decode(rows.morgan).bag end
local function buy(t) handlers["wardrobe:buy"](1,t) end
handlers["wardrobe:authorize"](1,look);assert(not sent[#sent].data.ok)
save(1,"Cheat",look,2);assert(not sent[#sent].data.ok)
site=nil;assert(not quote());site="southside"
amount=15;assert(not quote());amount=320
local t=quote()
clock+=30;buy(t);assert(charges==0)
t=quote();site="other";buy(t);site="southside";assert(charges==0)
t=quote();amount=500;buy(t);assert(charges==0)
t=quote();handlers["wardrobe:buy"](2,t);assert(charges==0)
deferWrites=true;buy(t);buy(t);assert(charges==0 and not bag().hold)
deferWrites=false;table.remove(queue,1)()
assert(charges==1 and bag().hold and not bag().owned[paid])
buy(t);poll();assert(not quote() and charges==1)
amount=455;poll()
assert(bag().owned[paid] and bag().last.cost==45 and not bag().hold and not quote())
handlers["wardrobe:authorize"](1,look);assert(sent[#sent].data.ok)
save(1,"Bought",look,5);assert(bag().owned[paid] and not json.decode(rows.riley).bag.owned[paid])
local other
for id,v in GARMENTS do if id~=paid and v.price==45 and v.gender==2 then other=id;break end end
outfit.items[1]=other
accepted=false;buy(quote());assert(not bag().hold and not bag().owned[other])
accepted=true;buy(quote());local h=bag().hold;assert(charges==3)
clock+=13;poll();assert(not quote())
review(2,{"1",tostring(h.number),"paid"});assert(bag().hold)
review(0,{"1","999","paid"});assert(bag().hold)
review(0,{"1",tostring(h.number),"void"});assert(not bag().hold and not bag().owned[other] and charges==3)
buy(quote());h=bag().hold;people[1].key="riley";poll();people[1].key="morgan"
assert(not quote() and bag().hold and charges==4)
review(0,{"1",tostring(h.number),"paid"})
assert(bag().owned[other] and charges==4)
print("PASS: boutique price, funds, distance, pending commit, duplicate, rewear, interrupted wallet and review guards")
