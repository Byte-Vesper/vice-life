-- No card, chat command, external UI or ledger call in this path.
local function poll()
    clock+=0.8;timers[750]()
end
local function list(id)
    local packet=out[id] and out[id]["sunset:street"]
    return packet or {}
end
local function action(id,prefix,other)
    for n,item in list(id).rows or {} do
        assert(not item.key and not item.action and #item.label<=60)
        if item.friend==(other or 3-id) and item.label:find(prefix,1,true)==1 then
            return {ticket=list(id).ticket,index=n}
        end
    end
end
local function selectRow(id,prefix)
    poll()
    local d=assert(action(id,prefix),"Missing "..prefix.." for "..id.." on "..(list(id).title or "street"))
    rpc["sunset:pick"](id,d);poll()
    return d
end
poll()
local old=assert(action(1,"Invite to bowl"))
wanted={get=function(id) return if id==2 then 1 else 0 end}
rpc["sunset:pick"](1,old);poll();assert(not action(1,"Invite to bowl") and not action(2,"Accept"))
wanted=nil;poll();old=assert(action(1,"Invite to bowl"))
b.pos.x+=7;rpc["sunset:pick"](1,old);assert(not action(2,"Accept"))
b.pos.x-=7;poll()
old=assert(action(1,"Invite to bowl"));b.key="different";rpc["sunset:pick"](1,old);assert(not action(2,"Accept"));b.key="fixture-2"
selectRow(1,"Invite to dinner")
selectRow(2,"Accept evening")
assert(not action(2,"Take the wobbly") and not action(3,"Take the wobbly",1))
selectRow(1,"Take the wobbly");selectRow(2,"Flip the car");assert(list(1).line:find("buy back"))
selectRow(1,"Borrow shoes")
assert(action(1,"Roll left · leaves 3 6 10") and action(2,"Point · right · covers 3 6 9 10"))
selectRow(2,"Point · right");assert(list(1).line:find("right covers"))
local first=selectRow(1,"Roll left")
rpc["sunset:pick"](1,first);rpc["sunset:pick"](3,first);poll()
assert(action(2,"Roll right") and not action(1,"Roll right"))
selectRow(2,"Roll right");selectRow(2,"Roll middle");selectRow(1,"Roll middle")
selectRow(1,"Roll left");selectRow(2,"Roll right")
assert(list(1).title:find("29/30"))
selectRow(1,"Keep a private view")
for i=1,2 do selectRow(i,"Nell · Remember");selectRow(i,"Remember this pin") end
selectRow(1,"End my evening");selectRow(2,"End my evening")
selectRow(2,"Invite to bowl");selectRow(1,"Accept bowling")
for i=1,2 do selectRow(i,"Nell · Free");selectRow(i,"Count me in") end
assert(list(2).title:find("Pin 5") and not list(1).title:find("Pin 5") and action(1,"Roll middle · covers"))
selectRow(2,"Point to pin");assert(list(1).line:find("Pin 5"))
local hit=selectRow(1,"Roll middle");rpc["sunset:pick"](1,hit)
assert(list(2).line:find("Clean hit") and dbState.cards[a.key].payload.score==29)
for i=1,2 do selectRow(i,"Keep a private clipping") end
assert(list(1).line:find("retires") and list(2).line:find("retires"))
selectRow(2,"Take down");assert(not list(1).line:find("retires"))
assert(list(2).title:find("Frame 1") and list(2).title:find("0/30"))
local gone=drop(1);poll();assert(not list(2).ticket)
people[1]=gone;poll();selectRow(1,"Resume my seat")
assert(action(2,"Roll left"))
busy=true;poll();assert(not action(2,"Roll left"))
assert(entries(dbState.records)==1)
print("PASS: face-to-face dinner, six balls, private clue, two exits, swapped seats, one hit, clipping, input retry, ID reuse and resume")
