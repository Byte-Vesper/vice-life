local function poll()
    clock+=0.8;timers[750]()
end
local function advance(n)
    for _=1,n do clock+=1;timers[950]() end
end
local function choice(id,label,other)
    local list=out[id] and out[id]["sunset:street"] or {}
    for i,row in list.rows or {} do
        if row.friend==(other or 3-id) and row.label:find(label,1,true) then
            assert(not row.key and #row.label<=60)
            return {ticket=list.ticket,index=i}
        end
    end
end
local function pick(id,label)
    poll()
    local row=assert(choice(id,label),"missing "..label)
    rpc["sunset:pick"](id,row);return row
end
local function cue(i) return out[i] and out[i]["getaway:cue"] end
local function pose()
    a.car=false;b.car=false;a.pos=pointAt(10,50);b.pos=pointAt(11,50);stars[1]=0;stars[2]=0
end
local function start()
    pose();pick(1,"Plan a getaway")
    assert(cue(2).phase=="invite")
    local reply=pick(2,"I’ll drive")
    assert(cue(1).phase=="out" and cue(1).runner==1 and cue(2).driver==2)
    rpc["sunset:pick"](2,reply)
    return cue(1).token
end
local function drive(x)
    b.car={driver=true,object=400};b.pos=pointAt(x,50);carOne.pos=table.clone(b.pos)
end
local function status(i,verb) commands.getaway(i,{verb}) end
local function nearShop() a.pos=pointAt(401,50);drive(418) end
pose()
busy=true;poll();assert(not choice(1,"Plan a getaway"));busy=false
recovery=true;poll();assert(not choice(1,"Plan a getaway"));recovery=false
stars[2]=1;poll();assert(not choice(1,"Plan a getaway"));stars[2]=0
pick(1,"Plan a getaway")
assert(not cue(3) and not cue(2).key and not cue(2).pin)
poll();local stale=assert(choice(2,"I’ll drive"))
b.pos.x=33;rpc["sunset:pick"](2,stale);assert(cue(2).phase=="invite")
b.pos.x=11;advance(61);assert(cue(1).phase=="closed")
pick(1,"Plan a getaway");pick(2,"Decline");assert(cue(1).phase=="closed")
local key=start();assert(not choice(1,"Invite to bowl"))
rpc["getaway:seen"](1,key);assert(cue(1).phase=="out","too close to home")
nearShop()
rpc["getaway:seen"](3,key);rpc["getaway:seen"](1,"wrong");assert(cue(1).phase=="out")
rpc["getaway:signal"](2,key);assert(cue(1).pin.x==418 and not cue(3))
rpc["getaway:seen"](1,key);assert(cue(1).phase=="pickup" and cue(1).pin.x==418)
rpc["getaway:seen"](2,key);advance(1);assert(cue(1).phase=="pickup")
drive(409);b.car.driver=false;advance(2);assert(cue(1).phase=="pickup")
b.car.driver=true;carOne.quiet=4;advance(2);assert(cue(1).phase=="pickup")
stars[2]=3;carOne.quiet=0;advance(1);assert(cue(2).phase=="pickup" and cue(1).pin)
drive(431);advance(2);assert(cue(2).phase=="pickup","runner still inside")
drive(409);b.car=false;advance(1);assert(cue(2).line:find("Wait at the shop"))
drive(409);advance(1);drive(431);a.pos=pointAt(430,50);advance(1)
assert(cue(2).phase=="escape" and not cue(1).pin)
stars[2]=0;advance(9);assert(cue(1).phase=="escape","must both leave the shop")
drive(180);a.pos=pointAt(188,50);advance(4);stars[1]=nil;advance(7)
assert(cue(1).line:find("Waiting") and not cue(1).pin)
stars[1]=0;advance(4);clock+=4;advance(3);assert(cue(1).phase=="escape","fresh hold only")
advance(5);assert(cue(1).phase=="return" and cue(2).pin.x==10 and cue(1).pin.y==50)
status(2,"gps");assert(cue(2).force)
stars[2]=1;advance(1);assert(cue(1).phase=="escape" and not cue(1).pin)
stars[2]=0;advance(7);pose();advance(3);assert(cue(1).phase=="together")
a.velocity.x=1;advance(1);assert(cue(1).phase=="return")
a.velocity.x=0;advance(5)
assert(cue(1).phase=="done" and cue(1).line==cue(2).line and cue(1).line:find("Peak 3") and not cue(3))
status(1);assert(out[1]["places:notice"].line==cue(1).line)
local nextKey=start();nearShop()
rpc["getaway:seen"](1,key);status(2,"go");assert(cue(1).phase=="out","old token or driver")
status(1,"go");assert(cue(2).phase=="pickup" and cue(2).manual)
busy=true;advance(1);busy=false;assert(cue(1).phase=="closed")
start();status(2,"cancel");assert(cue(1).phase=="closed")
start();a.health=0;advance(1);assert(cue(1).phase=="closed" and cue(2).phase=="closed");a.health=100
start();a.zone=2;advance(1);assert(cue(1).phase=="closed" and cue(2).phase=="closed");a.zone=0
local signalKey=start();nearShop();rpc["getaway:signal"](2,signalKey)
status(1,"gps");assert(cue(1).pin.x==418 and cue(1).force)
advance(31);assert(not cue(1).pin and cue(1).phase=="out")
status(1,"cancel")
start();local original=b.key;b.key="reused";advance(1);assert(cue(1).phase=="closed" and cue(2).phase~="closed");b.key=original
start();drop(2);assert(cue(1).phase=="closed")
assert(#dbState.journal==0 and not next(dbState.games))
for _,entry in log do assert(entry[1]=="coop-deliveries" and entry[2]=="city_crew") end
print("PASS: getaway street consent, roles, horn, crew-only pickup, chase, fresh stars, pin withdrawal, reunion, replay, privacy and disconnect")
