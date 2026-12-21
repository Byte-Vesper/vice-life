-- Start with the reported post-Alpha 3 locker. No need for debug rank grants.
local originalSpawns=spawns
local function nightSurvey(solo,swap)
    people[1].pos.x=30;people[2].pos.x=30
    try(1,"view");try(2,"view")
    if boards[1].phase=="complete" or boards[1].page=="locker" then use(1,"desk") end
    if boards[1].order~=6 then use(1,"sixth") end
    if solo then use(1,"solo") else joinPair() end
    use(1,"reuse")
    if not boards[1].turn then
        assert(not offeredTo(1,"ready"))
        people[1].pos.x=55;use(1,"turn");people[1].pos.x=30
    end
    if swap then
        use(1,"ready");use(2,"ready");local old=boards[1].stamp
        use(1,"swap");try(1,"dispatch",old);assert(not boards[1].members[1].ready and not boards[2].members[2].ready)
    end
    use(1,"ready")
    if not solo then use(2,"ready") end
    use(1,"dispatch");assert(boards[1].phase=="nightdesk")
end
nightSurvey(false,false)
assert(boards[1].walk and boards[2].walk and boards[1].badge.points==750)
assert(not offeredTo(2,"sign") and boards[1].target and boards[2].bay)
local tooEarly=boards[1].stamp;use(1,"sign");assert(boards[1].phase=="nightdesk")
people[1].pos.x=4;use(1,"sign");try(1,"sign",tooEarly)
try(3,"view");try(3,"address2",boards[2].stamp);assert(not boards[3].night and not boards[3].receipt)
use(2,"address1");assert(boards[1].phase=="address")
use(2,"address2");assert(boards[1].phase=="seal")
assert(not string.find(boards[1].night.line,"F-62",1,true) and string.find(boards[2].night.line,"F-62",1,true))
use(1,"seal2");assert(boards[1].phase=="seal")
use(2,"readback");assert(string.find(boards[1].night.line,"F-62",1,true))
use(1,"seal1");use(2,"via2");assert(boards[2].phase=="approach")
use(2,"via1");try(1,"place");try(1,"pickup")
assert(boards[1].phase=="signal" and not offeredTo(2,"lane2"))
assert(not field.act(1,{"spawn",tostring(field.run.serial),tostring(field.run.revision)}))
people[1].pos.x=55;waitSteps(1)
assert(offeredTo(2,"lane1") and not offeredTo(1,"lane2"))
people[1].pos.x=30;use(2,"lane2");assert(boards[2].phase=="signal")
people[1].pos.x=55;waitSteps(2);use(2,"lane1");assert(boards[2].phase=="signal")
use(2,"lane2");use(2,"nightfinish");assert(boards[2].phase=="nightback")
people[1].pos.x=30;use(2,"nightfinish");use(1,"done")
assert(boards[2].phase=="board" and boards[2].badge.points==750 and boards[2].receipt.id=="D-1")
assert(not boards[1].firstKey and #nightRows==0 and inserts==0 and spawns==originalSpawns)
nightSurvey(false,false)
assert(field.run.job.file==2 and string.find(boards[1].night.line,"87 Palm Dr",1,true))
local missing=people[2];people[2]=nil;events.player_left(missing)
assert(boards[1].phase=="board" and spawns==originalSpawns);people[2]=missing;events.player_joined(missing)
print("PASS: 750 rep night practice, wrong envelope/address/roads, distance, optional radio, privacy, no car or writes, disconnect")
-- Build an Elite locker by replaying historical successes through the actual reader.
for i=2,4 do
    deskRows[i]=Suncoast.copy(deskRows[1]);deskRows[i].id=i
    deskRows[i].payload.file=i;deskRows[i].payload.proof=SuncoastDispatch.proof(i)
end
for i=1,5 do
    local rec=Suncoast.copy(seed)
    rec.schema=3;rec.order=4;rec.file=(i-1)%4+1;rec.shares=shares(625)
    rec.trail=SuncoastLastStop.proof(rec.file,1)
    rec.survey={a=rec.lot.target,b={x=60,y=0,z=0,heading=90},bay=rec.lot.bay}
    trailRows[i]={id=i,desk=2,anchor=4,boundary=4,payload=rec}
end
for i=1,8 do
    local rec=Suncoast.copy(seed)
    rec.schema=4;rec.order=5;rec.file=(i-1)%4+1;rec.shares=shares(625)
    rec.valet=SuncoastValet.proof(rec.file);rec.lot.turn={x=55,y=0,z=0};rec.arch=false
    valetRows[i]={id=i,desk=3,anchor=4,boundary=4,track=5,payload=rec}
end
