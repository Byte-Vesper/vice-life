-- Full lobby, live street tickets, real home state and delayed storage.
events.resource_started()
local steps,served,menus={},{},{}
local record=net.emit
function net.emit(id,k,d)
    if k=="sunset:street" then menus[id]=d end
    if k=="places:break" then
        assert(not d.name and not d.key and not d.order)
        served[id]=(served[id] or 0)+1;steps[id]=d
    end
    record(id,k,d)
end
local function row(id,prefix,other)
    clock+=0.8;timers[850]();timers[750]()
    local wire=menus[id]
    for i,o in wire and wire.rows or {} do
        assert(not o.stamp and not o.key and not o.token and #o.label<=60)
        if o.friend==(other or 3-id) and o.label:find(prefix,1,true)==1 then
            return {ticket=wire.ticket,index=i}
        end
    end
end
local function choose(id,prefix)
    local option=assert(row(id,prefix),"missing "..prefix)
    rpc["sunset:pick"](id,option)
    return option
end
local function again(id,d) rpc["sunset:pick"](id,d) end
local function cafe()
    visit(a,"cafe");b.pos=clone(a.pos);b.pos.y+=1
end
local function reset()
    a.pos=clone(initial);b.pos=clone(initial)
end
assert(not row(1,"Offer coffee"))
cafe()
stars[2]=2;assert(not row(1,"Offer coffee"));stars[2]=0
busy=true;assert(not row(1,"Offer coffee"));busy=false
recovering=true;assert(not row(1,"Offer coffee"));recovering=false
local offer=choose(1,"Offer coffee")
again(1,offer);assert(row(2,"Accept · Coffee") and not row(2,"Plan a getaway"))
assert(not row(3,"Accept",1))
choose(2,"No thanks");assert(not next(served) and not disk)
clock+=5;choose(1,"Offer coffee");choose(1,"Withdraw");clock+=5
choose(1,"Offer coffee");local timeout=assert(row(2,"Accept · Coffee"))
clock+=46;again(2,timeout);assert(not next(served));timers[850]()
choose(1,"Offer coffee");local stale=assert(row(2,"Accept · Coffee"))
b.pos.z+=9;again(2,stale);timers[850]();b.pos.z-=9;assert(not next(served))
choose(1,"Offer coffee");local accepted=choose(2,"Accept · Coffee")
again(2,accepted)
assert(served[1]==1 and served[2]==1 and steps[1].ticket==steps[2].ticket and steps[1].kind=="drink")
assert(not served[3] and payments==0 and not disk and not row(2,"Offer coffee"))
clock+=14;use(1,"buy");assert(payments==1 and disk.orders[a.key].pending)
assert(not row(1,"Share Corner") and not row(1,"Offer coffee"))
credit=232;timers[500]();assert(not disk.orders[a.key].pending)
reset();choose(1,"Share Corner");local ticket=assert(row(2,"Accept · Corner"))
local k=b.key;b.key="new-user";again(2,ticket);timers[850]();b.key=k
assert(disk.orders[a.key] and not served[3])
choose(1,"Share Corner");local askAgain=assert(row(2,"Accept · Corner"))
events.player_left(b);again(2,askAgain);assert(disk.orders[a.key])
choose(1,"Share Corner");local previous=requests
hold=true;local reply=choose(2,"Accept · Corner")
again(2,reply);assert(requests==previous+1 and disk.orders[a.key] and served[1]==1)
hold=false;commitNow();again(2,reply)
assert(steps[1].kind=="meal" and served[1]==2 and served[2]==2 and not disk.orders[a.key] and payments==1)
assert(not row(1,"Share Corner"))
-- Phone and street share a single invitation. A declined invitation must
-- not authorize a later one, even if the same host offers again.
use(1,"room");choose(1,"Offer second key")
local old=viewHouse(2)
assert(old.from==a.name and not row(3,"Accept second",1))
choose(2,"Decline second");assert(not viewHouse(2).home)
choose(1,"Offer second");use(2,"join",old.token);assert(not viewHouse(2).home)
choose(1,"Withdraw second");choose(1,"Offer second")
local staleKey=assert(row(2,"Accept second"));clock+=92;again(2,staleKey)
assert(not viewHouse(2).home)
choose(1,"Offer second");local yes=choose(2,"Accept second")
again(2,yes);assert(viewHouse(2).guest and viewHouse(1).shared)
assert(not row(1,"Offer second"))
-- Sharing outdoors and leaving a meal at the door are mutually exclusive.
cafe();use(1,"coffee");reset();clock+=15
choose(1,"Share Coffee");local oldMeal=assert(row(2,"Accept · Coffee"))
use(1,"serve");again(2,oldMeal)
assert(viewHouse(2).atTable=="Coffee for two" and served[1]==3 and served[2]==2)
use(2,"eat");assert(served[2]==3 and not viewHouse(2).atTable)
cafe();use(1,"coffee");clock+=13;choose(1,"Share Coffee")
failure=true;choose(2,"Accept · Coffee")
assert(disk.orders[a.key] and payments==1 and served[1]==3 and served[2]==3)
assert(out[1]["places:notice"].line:find("unconfirmed"))
print("PASS: shared meal, two-way room key, decline, replay, separation, paid order, delayed storage, failure, disconnect and home portions")
