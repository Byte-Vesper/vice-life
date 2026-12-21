local V=SuncoastValet
for i=1,3 do try(i,"view") end
local baseSpawns=spawns
assert(boards[1].badge.points==750 and boards[2].badge.points==750)
use(1,"fifth")
assert(boards[1].walk and not offeredTo(1,"mode") and boards[1].award==0)
try(1,"mode");joinPair()
assert(boards[1].walk and boards[2].walk and not offeredTo(2,"switch"))
local function survey()
    people[1].pos.x=30;people[2].pos.x=30
    use(1,"reuse")
    if not boards[1].turn then
        assert(not offeredTo(1,"ready"))
        people[1].pos.x=15;use(1,"turn");assert(not boards[1].turn,"Collinear shortcut must not count")
        people[1].pos.x=55;use(1,"turn")
    end
    people[1].pos.x=30;use(1,"ready");use(2,"ready")
    use(1,"dispatch")
    assert(boards[1].phase=="concierge" and boards[2].valet.time)
end
survey()
local missing=people[2];people[2]=nil;events.player_left(missing)
assert(boards[1].phase=="board" and spawns==baseSpawns and inserts==0)
people[2]=missing;events.player_joined(missing);try(2,"view");try(1,"view")
joinPair();survey()
try(3,"present",boards[1].stamp)
assert(not boards[3].valet and not boards[3].receipt and boards[1].phase=="concierge")
local old=boards[1].stamp
try(2,"present");try(1,"place");assert(boards[1].phase=="concierge")
people[1].pos.x=4;use(1,"present");assert(boards[1].phase=="concierge")
people[1].pos.x=30;use(1,"present")
assert(not offeredTo(1,"entry2"))
try(1,"entry2");use(2,"entry1");assert(boards[2].phase=="roster" and not boards[2].valet.gate)
use(2,"entry2");assert(boards[2].valet.gate=="Palm" and boards[2].valet.extra==50)
use(2,"service");try(1,"place");try(1,"pickup")
assert(boards[1].walk and boards[1].phase=="search" and not boards[1].object)
assert(not field.act(1,{"spawn",tostring(field.run.serial),tostring(field.run.revision)}))
use(1,"panel1");assert(boards[1].phase=="search")
people[1].pos.x=4;try(2,"panel1");use(1,"panel3");assert(boards[1].phase=="search")
use(1,"panel1");assert(boards[1].phase=="walkback" and not offeredTo(2,"walkfinish"))
use(1,"arch");assert(boards[1].turn)
people[1].pos.x=55;use(1,"arch");assert(not boards[1].turn)
use(2,"walkfinish");assert(boards[2].phase=="walkback")
people[1].pos.x=30;use(2,"walkfinish")
assert(boards[1].phase=="debrief" and boards[2].valet.panel=="Front bumper")
use(1,"done");try(1,"present",old)
assert(boards[1].phase=="board" and boards[1].receipt.id=="D-1" and boards[1].badge.points==750)
assert(spawns==baseSpawns and inserts==0 and #valetRows==0)
print("PASS: at 750 rep the two-player White Glove walk-through handles role, distance, wrong gate, wrong panel, empty site, blocked spawn, service arch, debrief and zero writes")
-- Complete the remaining history in the same order as a returning Alpha 4 crew.
for i=2,4 do
    deskRows[i]={id=i,desk=1,anchor=4,payload=Suncoast.copy(deskRows[1].payload)}
    deskRows[i].payload.file=i;deskRows[i].payload.proof=SuncoastDispatch.proof(i)
end
for i=1,5 do
    local rec=Suncoast.copy(seed)
    rec.schema=3;rec.order=4;rec.file=(i-1)%4+1;rec.shares=shares(625)
    rec.trail=SuncoastLastStop.proof(rec.file,1)
    rec.survey={a=rec.lot.target,b={x=60,y=0,z=0,heading=90},bay=rec.lot.bay}
    trailRows[i]={id=i,desk=2,anchor=4,boundary=4,payload=rec}
end
