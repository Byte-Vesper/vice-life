local lastRequest=request()
ride(2,"pass",lastRequest)
assert(not get(2).lift and not ride(2,"drive",lastRequest)["places:route"])
lastRequest=request();clock+=61
assert(not ride(2,"drive",lastRequest)["places:route"] and not get(2).lift)
local pin=collect()
local function stopped()
    assert(out[2]["places:endRoute"] and out[2]["places:endRoute"].key==pin.key)
    local offer=get(2).lift
    assert(not offer or offer.ask)
end
a.pos.x+=27;tick();stopped();a.pos.x-=27
pin=collect();busy=true;tick();stopped();busy=false
pin=collect();stars[1]=1;tick();stopped();stars[1]=0
pin=collect();recovery=true;tick();stopped();recovery=false
pin=collect();partners[2]=3;tick();stopped();partners[2]=1
pin=collect();clock+=301;tick();stopped()
pin=collect();local newer=ask(2,"nearest",{kind="dealer"})["places:route"]
assert(newer.kind=="dealer" and newer.lift.ask);stopped()
pin=collect();ask(1,"end");stopped()
pin=collect();ride(1,"cancel",get(1).lift.token);stopped()
pin=collect();events.player_left(a);stopped()
clock+=15
local stale=ask(1,"route",{key="southside"})["places:route"].lift
local key=b.key;b.key="another"
ride(1,"ask",stale.token)
assert(not get(2).lift)
b.key=key
pin=collect();b.key="replacement";out[2]={};tick()
assert(not out[2]["places:endRoute"] and not get(2).lift)
b.key=key
clock+=15
local menu=get(1).lift
ask(1,"nearest",{kind="dealer"});ride(1,"ask",menu.token)
assert(not get(2).lift)
stars[2]=2;assert(not get(1).lift)
stars[2]=0;busy=true;assert(not get(1).lift)
assert(credit==250 and payments==0 and not disk)
print("PASS: pickup consent, expiry, route replacement, leaving the curb, changing activity, stars and reconnect")
