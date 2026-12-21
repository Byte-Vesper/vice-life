spawnFail=false
local function press(id,verb,token)
    clock+=0.26
    requests["suncoast:request"](id,verb,token or (boards[id] and boards[id].stamp));return boards[id]
end
local function pass(n) for _=1,n do clock+=1;interval() end end
local function find(s,id) for _,a in s.actions do if a.id:sub(1,#id)==id then return a.id end end end
local function begin(solo)
    people[1]=foot(1,"a","Morgan",0);people[2]=foot(2,"b","Riley",9)
    press(1,"view");press(1,"drive")
    local d=press(1,"roadside")
    assert(d.transfer.roadside and not find(d,"fuel"))
    if solo then press(1,"solo") else
        press(1,assert(find(d,"pair_2_")))
        assert(boards[2].inviter==1)
        press(2,"accept")
    end
    people[1].pos.x=-9
    local s=press(1,"place")
    assert(s.roadside and s.phase=="boarding" and requested.fuel==0)
    people[1].pos.x=-2;people[2].pos.x=2
    pass(2)
    return field.run,world[42]
end
local r,v=begin(false)
assert(find(boards[2],"rescue") and not find(boards[1],"rescue"))
press(1,"rescue");assert(not r.job.work)
people[1].car={object=42,driver=true};v.riders=1;pass(3)
assert(r.job.phase=="boarding" and not r.job.picked and not find(boards[2],"rescue"))
v.riders=0;people[1].car=false;pass(2)
local old=boards[2].stamp
press(2,"rescue");assert(boards[1].work.holder and boards[2].work.tech)
pass(2);people[2].pos.x=9;pass(1)
assert(not r.job.work and fills==0,"interruption")
people[2].pos.x=2;pass(3);press(2,"rescue",old);assert(not r.job.work)
press(2,"rescue");pass(1);v.owner=2;pass(1);assert(not r.job.work)
v.owner=1;pass(3);canFill=false;press(2,"rescue");pass(4)
assert(not r.job.primed and fills==0)
canFill=true;pass(3);press(2,"rescue");pass(4);press(2,"rescue");pass(2)
assert(fills==1 and r.job.primed and not find(boards[2],"rescue"))
people[1].car={object=42,driver=true};v.riders=1;pass(1);assert(r.job.phase=="returning")
people[1].car=false;v.riders=0;pass(2);press(2,"repair");pass(4)
local w=boards[1].work;assert(w and w.commit and w.holder and not boards[2].work.holder)
local reply=requests["suncoast:service"]
reply(2,w.id,42,"ok");reply(1,w.id,99,"ok");reply(1,"old",42,"ok")
assert(r.job.work)
reply(1,w.id,42,"ok");reply(1,w.id,42,"ok")
assert(not r.job.work and #r.job.credits.b==2)
pass(3);press(2,"rightcar");assert(not r.job.work,"partner too close")
people[2].pos.x=3.5;pass(1);press(2,"rightcar");pass(4)
local flip=boards[1].work;assert(flip.commit)
pass(6);reply(1,flip.id,42,"ok");assert(not r.job.work and #r.job.credits.b==2,"late reply")
pass(3);press(2,"rightcar");pass(4);reply(1,boards[1].work.id,42,"ok")
assert(#r.job.credits.b==3 and not r.job.work and fills==1)
clock+=80;people[1].car={object=42,driver=true};v.riders=1
v.pos=table.clone(r.bay);people[1].pos=table.clone(r.bay);pass(5)
assert(r.stage=="returned" and not find(boards[1],"repair"))
people[1].car=false;people[2].pos=table.clone(r.bay);v.riders=0;pass(4)
assert(r.stage=="released" and #persisted==1 and boards[1].receipt.total==1400)
local x=boards[2].receipt.shares[2]
assert(x.role=="spotter" and x.amount==700 and #x.credits==4)
r,v=begin(true);press(1,"rescue");pass(4);assert(fills==2)
pass(3);press(1,"repair");pass(1);press(1,"cancel");pass(5)
assert(not r.job.work and r.job.phase=="clearing")
press(1,"release");assert(not world[42] and #persisted==1)
r,v=begin(false);press(2,"rescue");pass(1)
local leaving=people[2];people[2]=nil;events.player_left(leaving);pass(7)
assert(r.stage=="needs review" and fills==2 and world[42] and #persisted==1)
print("PASS: roadside team, stationary hold, move, disconnect, custody, rollback, one fill, repair/flip replies, crew credits, solo cancellation")
