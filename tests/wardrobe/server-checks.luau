assert(rows.morgan and rows.riley,"Each identity gets an independent committed row")
assert(json.decode(rows.morgan).looks[1].name=="Legacy Main","Cached legacy looks migrated despite file write denial")
assert(#json.decode(rows.riley).looks==0,"No cross-account migration")
local look={model="0123456789abcdef",preset="1234abcd"}
save(1,"Everyday",look,1);save(2,"Everyday",{model="fedcba9876543210",preset="abcd1234"},2)
assert(json.decode(rows.morgan).looks[2].model==look.model)
assert(json.decode(rows.riley).looks[1].model~=look.model)
handlers["wardrobe:wear"](1,"Everyday");assert(sent[#sent].id==1 and sent[#sent].data.model==look.model)
local before=#json.decode(rows.morgan).looks
save(1,"",look,3);assert(sent[#sent].data.ok==false and #json.decode(rows.morgan).looks==before)
save(1,"Bad",{model="oops",preset="1234abcd"},4);assert(sent[#sent].data.ok==false)
deferWrites=true
local count=#sent;save(1,"Committed only",look,10)
assert(#sent==count,"No success acknowledgement before commit")
assert(#json.decode(rows.morgan).looks==before,"No optimistic persisted state")
save(1,"Repeated while pending",look,11);assert(sent[#sent].data.ok==false,"Concurrent writes rejected explicitly")
queue[1]();table.remove(queue,1);deferWrites=false
assert(sent[#sent].data.ok==true and sent[#sent].data.requestId==10 and #sent[#sent].data.looks==before+1)
local outfit={items={}}
for _,category in {"Tops","Trousers","Shoes"} do for id,piece in GARMENTS do if not piece.price and piece.category==category and piece.gender==2 then table.insert(outfit.items,id);break end end end
local clothed={model="05fe32fb3876d61d",preset="1234abcd",outfit=outfit}
save(1,"Workshop",clothed,20);assert(#json.decode(rows.morgan).looks[4].outfit.items==3)
handlers["wardrobe:equipped"](1,clothed)
assert(json.decode(rows.morgan).equipped.model==clothed.model)
handlers["wardrobe:hello"](1);handlers["save:look"](1,{ped=clothed.model,preset=clothed.preset})
assert(sent[#sent].name=="wardrobe:restore")
-- The ordinary Save resource can report readiness before the wardrobe hello.
handlers.player_left({id=1});handlers["save:look"](1,{ped=clothed.model,preset=clothed.preset})
count=#sent;handlers["wardrobe:hello"](1);assert(#sent==count+1 and sent[#sent].name=="wardrobe:restore","Late hello consumes already-observed readiness")
handlers.player_left({id=1});handlers["wardrobe:hello"](1);count=#sent;assert(#sent==count,"Readiness is cleared at disconnect")
local observed=clone(clothed);observed.observedPreset="faceb00c";handlers["wardrobe:equipped"](1,observed)
handlers["save:look"](1,{ped=observed.model,preset=observed.observedPreset});handlers["wardrobe:hello"](1)
assert(sent[#sent].name=="wardrobe:restore","Known post-clothing preset is accepted without accepting arbitrary presets")
count=#sent;handlers["save:look"](1,{ped=clothed.model,preset=clothed.preset});assert(#sent==count)
handlers["wardrobe:hello"](2);handlers["save:look"](2,{ped=clothed.model,preset=clothed.preset});assert(#sent==count,"Outfits remain isolated")
people[1].zone=1;handlers["wardrobe:authorize"](1,{id=30,model=look.model,preset=look.preset});assert(not sent[#sent].data.ok)
people[1].zone=0
local countBefore=#json.decode(rows.morgan).looks
local victim=json.decode(rows.morgan).looks[1].name
local partnerBefore=rows.riley
deferWrites=true;count=#sent;handlers["wardrobe:delete"](1,victim,31)
assert(#sent==count and #json.decode(rows.morgan).looks==countBefore,"Deletion waits for commit")
queue[1]();table.remove(queue,1);deferWrites=false
assert(sent[#sent].data.ok==true and sent[#sent].data.requestId==31)
assert(#json.decode(rows.morgan).looks==countBefore-1 and rows.riley==partnerBefore,"Delete affects only the selected owner's slot")
assert(json.decode(rows.morgan).equipped.model==clothed.model,"Deleting a slot preserves equipped appearance")
handlers["wardrobe:delete"](1,victim,32);assert(sent[#sent].data.ok==false,"Stale duplicate delete reports absent slot")
people[3]={id=3,key="deletion-failure-test",zone=0};handlers["wardrobe:list"](3);save(3,"Keep me",look,33)
local preserved=rows[people[3].key];failNext=true;handlers["wardrobe:delete"](3,"Keep me",34)
assert(rows[people[3].key]==preserved and sent[#sent].data.ok==false,"Failed delete preserves stored slot")
print("PASS: committed deletion, request acknowledgement, owner isolation, preserved equipped look, repeated deletion and failed-delete preservation")
-- A failed commit must preserve old rows, reject the save and block uncertain subsequent writes.
local old=rows.riley;failNext=true;save(2,"Failed write",look,40)
assert(rows.riley==old and sent[#sent].data.ok==false and sent[#sent].data.requestId==40)
save(2,"No uncertain retry",look,41);assert(rows.riley==old and sent[#sent].data.ok==false)
print("PASS: per-player SQLite rows, file-write-denied migration, isolated saves and wear, invalid input, commit acknowledgement, concurrent writes, full outfit records, matching restore, story guard, failed commit preservation and uncertain-write blocking")
