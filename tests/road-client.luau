local clock,count,actions,hood,poses,repairs,flips,kg=0,0,{},false,0,0,0,0
function now() return clock end
function PlayerPedId() return 1 end
function IsPedInAnyVehicle() return false end
function IsPedDeadOrDying() return false end
function IsPedRagdoll() return false end
function GetEntitySpeed() return kg end
target={add=function(spec) count+=1;actions[count]=spec;return count end,remove=function(id) actions[id]=nil end}
anim={scenario=function(hash) poses+=if hash then 1 else -1;return true end}
car={
    doors=function(id) assert(id==42);return if hood then {"hood"} else {} end,
    door=function(id,name,set) assert(id==42 and name=="hood");hood=set;return true end,
    repair=function(id) assert(id==42);repairs+=1;return true end,
    flip=function(id) assert(id==42);flips+=1;return false,"blocked" end,
}
local display=handlers["suncoast:board"]
local function state(verb)
    return {stamp="turn"..count,number=1,object=42,phase="boarding",role="driver",transfer={name="Stop"},vehicle={plate="SC001 27"},actions={{id=verb,label=verb}}}
end
local s=state("rescue");display(s);display(s);assert(count==1)
events.target_selected(1,{kind="car",car=44});assert(#posted==0)
events.target_selected(1,{kind="car",car=42});assert(posted[1][2]=="rescue")
local w=state("cancel");w.work={id="1/1",kind="rescue",tech=true,holder=true};display(w);display(w)
assert(hood and poses==1 and not next(actions))
events.target_selected(1,{kind="car",car=42});assert(#posted==1)
kg=2;events.tick();assert(not hood and poses==0)
kg=0;display(state("repair"))
w.work={id="1/3",kind="repair",holder=true,tech=false};display(w);assert(hood and poses==0)
w.work.commit=true;display(w);display(w);assert(not hood and repairs==1 and posted[#posted][4]=="ok")
w.work={id="1/5",kind="rightcar",holder=false,tech=true,commit=true};display(w);assert(flips==0)
w.work={id="1/6",kind="rightcar",holder=true,tech=false,commit=true};display(w);display(w)
assert(flips==1 and posted[#posted][4]=="failed")
hood=true;w.work={id="1/7",kind="repair",holder=true,tech=true};display(w)
assert(poses==1);display(state("inspect"));assert(hood and poses==0,"do not close manually opened hood")
local id=count;assert(actions[id].label=="inspect")
display(state("pickup"));assert(not actions[id] and actions[count].label=="pickup")
local call=state("accept");call.inviter=2;call.transfer=nil;call.phase="invite";call.object=nil;call.title="The Lunch Box"
display(call);local join=count;assert(actions[join].player==2 and actions[join].label:find("Lunch Box"))
local before=#posted
events.target_selected(join,{kind="player",player=3});assert(#posted==before)
events.target_selected(join,{kind="player",player=2});assert(posted[#posted][2]=="accept")
local ready=state("dispatch");ready.phase="survey";ready.object=nil;ready.transfer=nil;ready.lead=true;ready.revision=4
ready.bay={x=30,y=5,z=1};display(ready);assert(not actions[join] and actions[count].zone.x==30)
local dispatch=count
local favor=state("turtle");favor.transfer=nil;favor.phase="favor";favor.order=2;favor.sticker="rocket"
favor.actions={{id="turtle",label="Turtle"},{id="rocket",label="Rocket"},{id="door",label="Dent"},{id="bumper",label="Scrape"}}
display(favor);assert(count==dispatch+4 and not actions[dispatch] and actions[count].car==42)
events.target_selected(count-2,{kind="car",car=42});assert(posted[#posted][2]=="rocket")
local back=state("wide");back.phase="returning";back.transfer=nil
display(back);assert(actions[count].label=="wide" and not actions[dispatch+2])
events.resource_stopping();assert(not next(actions) and poses==0)
print("PASS: roadside targets scoped to car and phase, owner-only calls, pose interruption, hood preservation and cleanup")
