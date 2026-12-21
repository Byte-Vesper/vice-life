local clock=100
local function foot(id,key,name,x)
    return {id=id,key=key,name=name,zone=0,pos={x=x,y=0,z=0},heading=90,car=false,velocity={x=0,y=0,z=0}}
end
local people={[1]=foot(1,"a","Morgan",0),[2]=foot(2,"b","Riley",12),[3]=foot(3,"c","Other",1000)}
local objects,spawns,removed,messages={},0,{},{}
local spawnFail=false
local api={
    now=function() return clock end,
    players=function() local list={};for _,p in people do table.insert(list,p) end;return list end,
    player=function(id) return people[id] end,
    admin=function(id) return id==1 end,
    object=function(id) return objects[id] end,
    objects=function() local list={};for _,o in objects do table.insert(list,o) end;return list end,
    say=function(id,text) table.insert(messages,{id=id,text=text}) end,
    spawn=function(id,model,options)
        spawns+=1;assert(id==1 and options.handoff==true and #options.at==3)
        if spawnFail then return nil end
        objects[42]={id=42,kind="vehicle",model=model,owner=id,zone=0,pos={x=options.at[1],y=0,z=0},ambient=false,riders=0,quiet=0}
        return 42
    end,
    remove=function(id) assert(id==42);table.insert(removed,id);objects[id]=nil;return true end,
}
local lab=SuncoastField.new(api)
local function yes(id,...) local ok,why=lab.act(id,{...});assert(ok,why) end
local function no(id,...) local ok=lab.act(id,{...});assert(not ok) end
local function tick(t) clock=t;lab.tick(t) end
no(2,"open","Morgan")
yes(1,"open","Riley");no(3,"target");no(3,"status")
no(2,"check")
objects[9]={id=9,kind="vehicle",zone=0,parked=true,pos={x=3,y=0,z=0}}
local ok,why=lab.act(1,{"target"})
assert(not ok and string.find(why,"parked vehicle 3.0 m",1,true) and lab.run.revision==1 and lab.run.target==nil,"A blocked survey should stop here, before walking away")
objects[9]=nil
yes(1,"target");people[1].pos.x=30;yes(1,"bay")
assert(lab.run.revision==3 and lab.marks("c")==nil)
people[1].pos.x=10;yes(1,"ready","1","3");yes(2,"ready","1","3")
people[1].pos.x=31;yes(1,"bay");assert(next(lab.run.ready)==nil)
no(1,"spawn","1","3");people[1].pos.x=10
yes(1,"ready","1","4");yes(2,"ready","1","4")
people[2].zone=1;no(1,"spawn","1","4");tick(101);assert(not lab.run.ready.b)
people[2].zone=0;yes(2,"ready","1","4")
-- Both crew members can be still and approved at blue while red is blocked.
people[1].pos.x=31;people[2].pos.x=31
objects[99]={id=99,kind="vehicle",zone=0,parked=true,pos={x=7,y=0,z=0}}
objects[98]={id=98,kind="ped",zone=0,driving=true,pos={x=2.5,y=0,z=0}}
no(3,"check")
ok,why=lab.act(2,{"check"})
assert(not ok and string.find(why,"traffic 2.5 m",1,true) and spawns==0,"Report the closest actual obstruction")
ok,why=lab.act(1,{"spawn","1","4"})
assert(not ok and string.find(why,"traffic 2.5 m",1,true) and not lab.run.spawnAttempted and spawns==0)
objects[98].driving=false;people[1].pos.x=2
ok,why=lab.act(1,{"target"})
assert(not ok and string.find(why,"pedestrian",1,true) and lab.run.target.x==0 and lab.run.bay.x==31 and lab.run.revision==4 and lab.run.ready.b==4,"A rejected move preserves survey and consent")
people[1].pos.x=31
objects[98].zone=1;objects[99].pos.x=8
yes(2,"check");assert(spawns==0,"Exactly 8 m is clear and a check never spawns")
objects[99].pos=nil
ok,why=lab.act(1,{"spawn","1","4"})
assert(not ok and string.find(why,"distance is unknown",1,true) and spawns==0,"Unresolved positions cannot be called nearby or authorize a spawn")
local originalObject=api.object
api.object=function(id) assert(id==99);return {id=id,kind="vehicle",zone=0,pos={x=200,y=0,z=0}} end
yes(2,"check")
api.object=function(id) assert(id==99);return nil end
yes(2,"check")
api.object=originalObject;objects[99]=nil;objects[98]=nil
people[3].pos.x=7.9;no(1,"spawn","1","4");people[3].pos.x=1000
people[1].pos.x=10;people[2].pos.x=12
people[1].car=nil;no(1,"spawn","1","4");people[1].car=false
yes(1,"spawn","1","4");assert(spawns==1 and lab.run.object==42)
no(1,"spawn","1","4");no(1,"close");no(3,"inspect")
no(1,"check")
people[1].pos.x=6;yes(1,"inspect");no(2,"release")
yes(2,"intake");people[1].car={object=99,driver=true};people[1].pos.x=31;objects[42].pos.x=31;objects[42].riders=1
tick(102);tick(107);assert(lab.run.stage=="live","Look-alike driver cannot check in assigned car")
people[1].car={object=42,driver=true};tick(108);tick(109);tick(110);tick(111);assert(lab.run.stage=="live")
objects[42].pos.x=45;tick(112);objects[42].pos.x=31;tick(113);tick(114);tick(115);tick(116);assert(lab.run.stage=="live","Leaving the bay resets four-second hold")
-- A driver/owner swap keeps the same exact object and resets hold timing.
people[1].car=false;people[2].car={object=42,driver=true};people[2].pos.x=31;objects[42].owner=2
tick(117);tick(118);tick(119);tick(120);assert(lab.run.stage=="live");tick(121);assert(lab.run.stage=="returned" and lab.run.object==42 and spawns==1)
no(1,"release");assert(#removed==0,"Never delete occupied target")
people[2].car=false;objects[42].riders=0;tick(122);tick(123);tick(124);tick(125)
people[3].car=nil;no(1,"release");people[3].car=false
objects[42].pos.x=32;no(1,"release");objects[42].pos.x=31
yes(1,"release");assert(#removed==1 and lab.run.stage=="released" and lab.marks("a")==nil)
no(1,"release");assert(#removed==1)
-- Missing targets and uncertain native requests never trigger automatic respawn.
people[1].pos.x=0;yes(1,"open","Riley");yes(1,"target");people[1].pos.x=30;yes(1,"bay");people[1].pos.x=10
yes(1,"ready","2","3");yes(2,"ready","2","3");spawnFail=true;no(1,"spawn","2","3");no(1,"spawn","2","3");no(1,"close");assert(spawns==2)
local fresh=SuncoastField.new(api);assert(fresh.run==nil and spawns==2,"Reload never adopts/replays old object IDs or spawns")
print("PASS: field lab permissions, live identities, surveyed distance, versioned consent, same-zone foot/clearance guards, one spawn, exact-object intake, reset on movement/driver swap, occupied release refusal, stationary empty release, duplicate safety and uncertain-spawn quarantine")

-- Wire the actual server adapter to the same in-memory world for event tests.
local events,command,interval,lastChat,lastMarks={},nil,nil,{},{}
local function register_command(name,fn) assert(name=="suncoastfield");command=fn end
local function on(name,fn) events[name]=fn end
local function set_interval(ms,fn) assert(ms==1000);interval=fn end
local players,player,is_admin,object,objectsList,spawn_car,remove_object=api.players,api.player,api.admin,api.object,api.objects,api.spawn,api.remove
local world=objects
local objects=objectsList
local os={clock=api.now,time=function() return 1000 end}
local boards,requests,notices={}, {}, {}
local inserts,saveCallback,persisted,waiting,delayed=0,nil,{},false,nil
local json={encode=function(rec) return Suncoast.copy(rec) end,decode=function(rec) return Suncoast.copy(rec) end}
local deskRows,trailRows,valetRows,nightRows={},{},{},{}
local sundayRows,sundayWrites,sundayWait,sundayCallback={},0,false,nil
local yardRows,yardWrites,yardWait,yardCallback={},0,false,nil
local db={
    transaction=function(_,cb) cb(true) end,
    all=function(sql,values,cb)
        if string.find(sql,"FROM southside_log",1,true) then
            local page={}
            for _,entry in yardRows do
                if entry.seq>values[1] and #page<32 then table.insert(page,Suncoast.copy(entry)) end
            end
            cb(page);return
        end
        if string.find(sql,"FROM sunday_journal",1,true) then
            local page={}
            for _,entry in sundayRows do
                if entry.id>values[1] and #page<32 then table.insert(page,Suncoast.copy(entry)) end
            end
            cb(page);return
        end
        assert(string.find(sql,"ORDER BY anchor, boundary, track, gate, desk, id LIMIT 32",1,true))
        local rows={}
        for _,row in persisted do
            if row.id>values[1] then table.insert(rows,{desk=0,id=row.id,anchor=row.id,payload=row.payload}) end
        end
        for _,row in deskRows do
            if row.id>values[2] then table.insert(rows,row) end
        end
        for _,row in trailRows do
            if row.id>values[3] then table.insert(rows,row) end
        end
        for _,row in valetRows do
            if row.id>values[4] then table.insert(rows,row) end
        end
        for _,row in nightRows do
            if row.id>values[5] then table.insert(rows,row) end
        end
        table.sort(rows,function(a,b)
            if a.anchor~=b.anchor then return a.anchor<b.anchor end
            local x=a.boundary or (if a.desk==1 then a.id else 0)
            local y=b.boundary or (if b.desk==1 then b.id else 0)
            if x~=y then return x<y end
            local ta=a.track or (if a.desk==2 then a.id else 0)
            local tb=b.track or (if b.desk==2 then b.id else 0)
            if ta~=tb then return ta<tb end
            local va=a.gate or (if a.desk==3 then a.id else 0)
            local vb=b.gate or (if b.desk==3 then b.id else 0)
            if va~=vb then return va<vb end
            if a.desk~=b.desk then return a.desk<b.desk end
            return a.id<b.id
        end)
        while #rows>32 do table.remove(rows) end
        cb(rows)
    end,
    insert=function(sql,v,cb)
        if string.find(sql,"INSERT INTO southside_log",1,true) then
            yardWrites+=1
            local function commit(err,lost)
                if err then cb(nil,err);return end
                if #yardRows+1~=v[1] then return cb(nil,"duplicate") end
                table.insert(yardRows,{seq=v[1],book=v[2],body=Suncoast.copy(v[3])})
                if lost then cb(nil,"unconfirmed") else cb(v[1]) end
            end
            if yardWait then yardCallback=commit else commit() end
            return
        end
        if string.find(sql,"INSERT INTO sunday_journal",1,true) then
            sundayWrites+=1
            local function commit(err)
                if err then cb(nil,err);return end
                for _,row in sundayRows do if row.crew==v[1] and row.rev==v[2] then return cb(nil,"duplicate") end end
                local id=#sundayRows+1
                table.insert(sundayRows,{id=id,crew=v[1],rev=v[2],payload=Suncoast.copy(v[3])});cb(id)
            end
            if sundayWait then sundayCallback=commit else commit() end
            return
        end
        assert(string.find(sql,"recovery_slips",1,true))
        inserts+=1
        if waiting then saveCallback=cb;delayed=v[1];return end
        if string.find(sql,"INSERT INTO night_slips",1,true) then
            local id=#nightRows+1
            table.insert(nightRows,{desk=4,id=id,anchor=if persisted[1] then persisted[1].id else 0,boundary=#deskRows,track=#trailRows,gate=#valetRows,payload=v[1]})
            cb(id)
        elseif string.find(sql,"INSERT INTO valet_slips",1,true) then
            local id=#valetRows+1
            table.insert(valetRows,{desk=3,id=id,anchor=if persisted[1] then persisted[1].id else 0,boundary=#deskRows,track=#trailRows,payload=v[1]})
            cb(id)
        elseif string.find(sql,"INSERT INTO pursuit_slips",1,true) then
            local id=#trailRows+1
            table.insert(trailRows,{desk=2,id=id,anchor=if persisted[1] then persisted[1].id else 0,boundary=#deskRows,payload=v[1]})
            cb(id)
        elseif string.find(sql,"INSERT INTO dispatch_slips",1,true) then
            local id=#deskRows+1
            table.insert(deskRows,{desk=1,id=id,anchor=if persisted[1] then persisted[1].id else 0,payload=v[1]})
            cb(id)
        else
            local id=if persisted[1] then persisted[1].id+1 else 1
            table.insert(persisted,1,{id=id,payload=v[1]});cb(id)
        end
    end,
}
local net={on=function(name,fn) requests[name]=fn end,emit=function(id,event,data)
    if event=="chat:add" then lastChat[id]=data.text
    elseif event=="suncoast:field" then lastMarks[id]=data or false
    elseif event=="suncoast:board" then boards[id]=data
    elseif event=="suncoast:notice" then notices[id]=data
    else error("Unexpected field event "..event) end
end}
