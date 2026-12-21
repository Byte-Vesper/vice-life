local plays,stops,mode,moving,carried,muted=0,0,nil,false,false,false
local hash
function PlayerPedId() return 65 end
function IsPedInAnyVehicle() return carried end
function IsPedDeadOrDying() return false end
function IsPedRagdoll() return false end
function GetEntitySpeed() return if moving then 0.8 else 0 end
StreetView={muted=function() return muted end}
anim={scenario=function(h)
    if h then hash=h;plays+=1;mode="playing"
    else stops+=1;mode=nil end
    return true
end,scenario_is=function(h) assert(h==hash);return mode end}
local function serve(id,kind) receivers["places:break"]({ticket=id,kind=kind or "drink"}) end
serve("first");assert(plays==1 and hash=="68AA60CB")
serve("first");moving=true;advance();moving=false
assert(stops==1 and plays==1)
serve("first");assert(plays==1)
serve("second","meal");assert(plays==2 and hash=="A399EA23")
advance(8);assert(stops==2)
carried=true;serve("third");carried=false
focus=true;serve("fourth");focus=false
muted=true;serve("in a shop scene");muted=false
serve("bad","arbitrary");assert(plays==2)
serve("fifth");mode=nil;advance(9);assert(stops==2,"don't clear another resource's scenario")
serve("sixth");events.resource_stopping();assert(stops==3)
serve("late");assert(plays==4 and not next(requests) and not next(ran))
print("PASS: coffee and food poses, interruption, muted scenes, independent ownership, duration, cleanup and replay")
