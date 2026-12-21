local packets={}
local mine=1
local held=false
function me() return {id=mine} end
function waypoint() if gps then return gps.x,gps.y,gps.z end end
map.route=map.waypoint
car.horn=function() return held end
function net.emit(k,d)
    assert(k=="getaway:seen" or k=="getaway:signal")
    assert(type(d)=="string" and d=="t1")
    table.insert(packets,k)
end
local function update(phase,pt,replace)
    receivers["getaway:cue"]({phase=phase,token="t1",runner=1,driver=2,line="Here",pin=pt,force=replace})
end
local function pulse(id,x)
    receivers["sixm:robbery"]("site",id,x or 12,19,3,{{"demo",12,19,3,1}},19,{})
end
update("invite");pulse(1);assert(#packets==0)
update("out");pulse(3);pulse(1,800);assert(#packets==0)
pulse(1);pulse(1);assert(#packets==1 and packets[1]=="getaway:seen")
local home={x=200,y=300,z=5}
gps={x=112,y=58,z=0,id=771}
update("pickup",home);assert(gps.id==771,"do not overwrite manual pin")
update("pickup",home,true);assert(gps.x==200)
mine=2;advance();held=true;advance();advance()
assert(#packets==2 and packets[2]=="getaway:signal")
update("escape");assert(not gps)
update("return",home);assert(gps.x==200)
gps={x=100,y=120,z=5,id=572};update("closed")
assert(gps.id==572 and not GetawayView.active())
advance(6);assert(not StreetView.muted())
pulse(1);assert(#packets==2,"ignore closed run")
advance(6)
receivers["places:counter"]({key="counter",x=12,y=19,z=3});assert(next(targets))
update("out");assert(not next(targets))
update("closed");assert(next(targets),"restore coffee without waiting for a new counter packet")
gps=nil;update("return",home);events.resource_stopping()
assert(not gps and not GetawayView.active())
print("PASS: native scene read only, transient cue suppression, own crew signal, horn edge and waypoint ownership")
