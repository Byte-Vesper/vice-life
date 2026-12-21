local clock,vehicle,speed,seat,locked,horn=1,42,0,3,true,false
local lights,held,signals,engineCalls,unlocked="off",{},0,{},0
local destination,pins=nil,0
function now() return clock end
function PlayerPedId() return 3 end
function GetVehiclePedIsIn(id) assert(id==3);return 100 end
function NetworkGetNetworkIdFromEntity(v) assert(v==100);return vehicle end
function GetPedInVehicleSeat(v,n) assert(v==100 and n==-1);return seat end
function GetEntitySpeed(v) assert(v==100);return speed end
map.waypoint=function(x) destination=x;pins+=1;return true,pins end
local function tick(dt) clock+=dt or 0.25;events.tick() end
local value="OTHER"
car={
    fuel=function(id) assert(id==42);return 0.251 end,
    health=function(id) assert(id==42);return {body=0.905,parts=48} end,
    plate=function(id) assert(id==42);return value end,
    horn=function() return horn end,
    key_locked=function() return locked end,
    unlock_keys=function() unlocked+=1;locked=false;return true end,
    engine=function(on) table.insert(engineCalls,if on==nil then "released" else on);return true end,
    lights_held=function() return table.clone(held) end,
    lights=function(opts)
        if not opts then return {indicators=lights} end
        held=opts;signals+=1;return true
    end,
}
local display=handlers["suncoast:board"]
local mission={number=4,phase="boarding",role="driver",object=42,vehicle={plate="SC004 27"},stamp="4-car",observe="before",
    transfer={name="End",service={name="Fuel",x=400,y=0,z=5}},target={x=10,y=10,z=0},actions={}}
display(mission);local base=#posted
tick();assert(#posted==base,"mismatched plate")
value="SC004 27";tick(1);assert(#posted==base+1)
local reading=posted[#posted]
assert(reading[1]=="suncoast:reading" and reading[2]==4 and reading[3]==42 and reading[4]=="before" and reading[6]==48)
local function tryKey() commands.recovery(0,{"keys"}) end
vehicle=73;tryKey();vehicle=42;seat=5;tryKey();seat=3;speed=2;tryKey();assert(unlocked==0)
speed=0;tryKey();tryKey();assert(unlocked==1 and engineCalls[1]==true)
tick();assert(engineCalls[2]=="released" and #engineCalls==2)
local pump=table.clone(mission)
pump.phase="returning";pump.target=nil;pump.observe=nil;pump.fuelStop=true
pump.stamp="4-service";pump.bay=pump.transfer.service;pump.actions={{id="refuel",label="Fill tank"}}
vehicle=73;display(pump);tick();horn=true;tick()
assert(browser[#browser].data.vehicle.tank==25)
assert(destination==400 and pins==1 and blips[1].label=="Fuel" and signals==0 and #posted==base+1)
vehicle=42;lights="left";tick();assert(signals==0,"manual indicator")
horn=false;lights="off";tick()
assert(held.indicators=="hazard")
horn=true;tick();tick();assert(#posted==base+2 and posted[#posted][2]=="refuel" and posted[#posted][3]==pump.stamp)
tick(2);assert(not held.indicators and signals==2 and #posted==base+2,"no repeat or stuck hazard")
local drop=table.clone(pump);drop.bay={x=1250,y=7,z=5};drop.stamp="4-filled";drop.fuelStop=nil;drop.actions={}
display(drop);display(drop);tick()
assert(pins==2 and destination==1250 and gpsReleased==1 and blips[1].label=="End")
local arrived=table.clone(drop);arrived.phase="returned";arrived.observe="after";arrived.stamp="4-end"
display(arrived);tick();assert(posted[#posted][4]=="after" and held.indicators=="hazard")
events.resource_stopping();assert(not held.indicators and gpsReleased==2)
local n=#posted;tick(2);assert(#posted==n and unlocked==1)
print("PASS: road controls, personal vehicle isolation, horn edge, lock guard, signal cleanup and two GPS legs")
