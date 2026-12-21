local ms,standing,speed,down,fallen,menu=0,true,0,false,false,false
local current,starts,stops,asked,turn=nil,0,0,false,nil
local timers,lines={},{}
local output=print
local cue=remote["coop:gesture"]
function print(s) table.insert(lines,s) end
function now() return ms/1000 end
function PlayerPedId() return 42 end
function IsPedInAnyVehicle(id) assert(id==42);return not standing end
function IsPedDeadOrDying() return down end
function IsPedRagdoll() return fallen end
function GetEntitySpeed() return speed end
function IsTitleOverlayOpen() return menu end
function set_timeout(duration,cb)
    table.insert(timers,{duration=duration,fn=cb})
    return #timers
end
ped={face=function(h) turn=h;return true end}
anim={
    scenario=function(hash,opts)
        if hash then
            assert(opts.enter and not current)
            starts+=1
        else stops+=1 end
        current=hash;return true
    end,
    scenario_is=function(hash)
        if hash==current then return if asked then "asked" else "playing" end
    end,
}
local pick={action="pick",heading=275}
cue();cue({action="untrusted"});cue({action="walk"})
menu=true;cue(pick);menu=false
standing=false;cue(pick);standing=true
down=true;cue(pick);down=false
fallen=true;cue(pick);fallen=false
speed=1.2;cue(pick);speed=0
assert(starts==0 and not turn)
asked=true;cue(pick);events.tick()
assert(current=="14EF9BBA" and turn==275 and #lines==0)
asked=false;events.tick();events.tick()
assert(#lines==1 and string.find(lines[1],"playing"))
speed=2;events.tick();speed=0;assert(stops==1 and not current)
remote["coop:route"]({x=1,y=2,z=3,label="Crew car"})
cue({action="load",hold=true});timers[1].fn()
assert(current=="A1784D18" and timers[2].duration==1750)
remote["coop:progress"]({phase="load",atRear=0});assert(current)
remote["coop:progress"]({phase="load"});assert(not current)
cue({action="unload",hold=true});standing=false;events.tick();standing=true
assert(not current)
cue(pick);remote["coop:progress"]({recover=true});assert(not current)
asked=true;cue(pick);ms=1251;events.tick()
assert(not current and string.find(lines[#lines],"unconfirmed"))
cue({action="give"});remote["coop:route"](nil);assert(current)
timers[#timers].fn();assert(not current)
cue(pick);events.resource_stopping()
local count=stops
for _,t in timers do t.fn() end
assert(stops==count and not current and starts==stops and #sent==0)
set_timeout=function() error("timers full") end
cue(pick);assert(not current)
output("PASS: runner pose, game playback status, motion and seat interrupts, deadline, teardown, no client settlement")
