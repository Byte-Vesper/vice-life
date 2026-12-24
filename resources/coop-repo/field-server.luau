local function chat(id,line) net.emit(id,"chat:add",{kind="system",text="Suncoast • "..line}) end
local field=SuncoastField.new({
    players=players,player=player,admin=is_admin,object=object,objects=objects,spawn=spawn_car,fill=car_set_fuel,remove=remove_object,now=os.clock,
    say=function(id,text) net.emit(id,"chat:add",{kind="system",text="Suncoast field lab: "..text}) end,
})
local watching,lastAction={},{}
local function send(id,s) net.emit(id,"suncoast:board",s) end
local function file(rec,cb)
    if rec.order==6 then
        return db.insert("INSERT INTO night_slips(anchor,after_desk,after_trail,after_valet,payload) VALUES((SELECT COALESCE(MAX(id),0) FROM recovery_slips),(SELECT COALESCE(MAX(id),0) FROM dispatch_slips),(SELECT COALESCE(MAX(id),0) FROM pursuit_slips),(SELECT COALESCE(MAX(id),0) FROM valet_slips),?)",{json.encode(rec)},cb)
    end
    if rec.order==5 then
        return db.insert("INSERT INTO valet_slips(anchor,after_desk,after_trail,payload) VALUES((SELECT COALESCE(MAX(id),0) FROM recovery_slips),(SELECT COALESCE(MAX(id),0) FROM dispatch_slips),(SELECT COALESCE(MAX(id),0) FROM pursuit_slips),?)",{json.encode(rec)},cb)
    end
    if rec.order==4 then
        return db.insert("INSERT INTO pursuit_slips(anchor,after_desk,payload) VALUES((SELECT COALESCE(MAX(id),0) FROM recovery_slips),(SELECT COALESCE(MAX(id),0) FROM dispatch_slips),?)",{json.encode(rec)},cb)
    end
    if rec.order==3 then
        return db.insert("INSERT INTO dispatch_slips(anchor,payload) VALUES((SELECT COALESCE(MAX(id),0) FROM recovery_slips),?)",{json.encode(rec)},cb)
    end
    db.insert("INSERT INTO recovery_slips(payload) VALUES(?)",{json.encode(rec)},cb)
end
local shift=SuncoastShift.new({
    db=db,json=json,players=players,admin=is_admin,now=os.clock,file=file,say=chat,send=send,
    wake=function(id) watching[id]=os.clock()+120 end,
    watching=function(id) return watching[id] and watching[id]>os.clock() end,
},field)
local function marks()
    for _,p in players() do net.emit(p.id,"suncoast:field",field.marks(p.key)) end
end
local function jobActive()
    local r=field.run
    return r and r.job and r.job.phase~="complete" and r.job.phase~="cancelled"
end
-- Expose only whether a person is on an active call. No vehicle, position or crew keys.
if provide then
    provide("suncoast_active",function(id)
        local p=player(id)
        return p~=nil and jobActive() and field.member(p.key)~=nil or false
    end)
end
register_command("suncoastfield",function(src,args)
    if src<=0 then
        print(shift.owners.status())
        if shift.sunday.busy() then return print("Suncoast 0.14 dev • Sunday counter busy • no car assigned") end
        local r=field.run
        return print("Suncoast 0.14 dev • "..(if r then "stage "..r.stage.." • object "..tostring(r.object or "none") else "idle, no assigned car").." • simulated fees")
    end
    if shift.sunday.busy() then return chat(src,"Use /recovery to finish or leave the Sunday counter first.") end
    if jobActive() then return chat(src,"The recovery board controls this run. Open /recovery. Field commands are paused.") end
    local ok,text=field.act(src,args)
    net.emit(src,"chat:add",{kind="system",text="Suncoast field lab: "..text})
    if ok and string.lower(args[1] or "")~="check" then marks() end
end,{help="Separate one-car field lab. Use /recovery for dispatch.",usage="/suncoastfield <action>"})

if net.limit then net.limit("suncoast:service",4,2000) end
net.on("suncoast:service",function(id,token,obj,result)
    if type(token)=="string" and #token<=40 and type(result)=="string" and #result<=20
        and shift.serviceResult(player(id),token,obj,result) then shift.publish() end
end)
net.on("suncoast:reading",function(id,serial,obj,slot,body,parts,plate)
    if field.reading(player(id),serial,obj,slot,body,parts,plate) then shift.publish() end
end)
net.on("suncoast:request",function(id,verb,token)
    local p=player(id)
    if not p or not p.key or type(verb)~="string" or #verb>48 then return end
    local now=os.clock()
    if verb=="view" then
        if watching[id] and watching[id]>now+119.8 then return end
        watching[id]=now+120
        send(id,shift.snapshot(p))
        return
    end
    if lastAction[id] and now-lastAction[id]<0.18 then return end
    lastAction[id]=now
    watching[id]=now+120
    local ok,reason=shift.act(p,verb,token)
    if reason then
        chat(id,reason)
        net.emit(id,"suncoast:notice",reason,ok)
    end
    if ok then shift.publish() else send(id,shift.snapshot(p)) end
end)
local function stopped(changed)
    if changed then
        print("Suncoast field • "..field.view())
        marks()
    end
end
set_interval(1000,function()
    local now=os.clock()
    stopped(field.tick(now))
    shift.tick(now)
end)
on("player_joined",function(p)
    field.joined(p);marks()
    if field.run and field.run.job and field.member(p.key) then
        send(p.id,shift.snapshot(p))
        if field.run.warning then chat(p.id,field.run.warning) end
    end
end)
on("player_left",function(p)
    watching[p.id]=nil;lastAction[p.id]=nil
    shift.left(p)
    if field.run and not field.run.job then stopped(field.left(p.key)) end
end)
on("object_removed",function(id)
    if field.removed(id) then
        stopped(true);shift.tick(os.clock())
    end
end)
-- Keep active objects in memory. An interrupted session can never spawn from disk.
-- Rebuild lockers by paging over committed slips. Never rewrite an old receipt
-- or use a saved ID to recreate a car. Invalid history leaves dispatch paused.
local function validSlip(rec,desk,trail,valet,night)
    if type(rec)~="table" or rec.simulated~=true or type(rec.shares)~="table"
        or #rec.shares<1 or #rec.shares>2 or type(rec.seconds)~="number" or type(rec.search)~="number" then return false end
    if night then
        if not SuncoastNight.valid(rec,field.distance) then return false end
    elseif valet then
        local expected=SuncoastValet.proof(rec.file)
        local lot=rec.lot
        if rec.schema~=4 or rec.order~=5 or not expected or type(rec.valet)~="table" or type(lot)~="table"
            or not SuncoastValet.lot(lot.target,lot.bay,lot.turn,field.distance)
            or rec.seconds<0 or rec.search<0 or rec.seconds%1~=0 or rec.search%1~=0
            or (rec.route~="Direct" and rec.route~="Wide") or rec.arch~=(rec.route=="Wide")
            or rec.base~=1250 or rec.rush~=(if rec.seconds<=300 then 150 else 0) or rec.total~=rec.base+rec.rush then return false end
        for key,value in expected do if rec.valet[key]~=value then return false end end
        rec.valet=expected;rec.bend=false;rec.favor=false
    elseif trail then
        local t,sites=rec.trail,rec.survey
        if rec.schema~=3 or rec.order~=4 or type(t)~="table" or type(sites)~="table" or type(rec.lot)~="table"
            or not SuncoastLastStop.lot(sites.a,sites.b,sites.bay,field.distance)
            or type(t.rounds)~="number" or t.rounds<1 or t.rounds%1~=0
            or rec.base~=1250 or rec.rush~=(if rec.seconds<=300 then 150 else 0) or rec.total~=rec.base+rec.rush then return false end
        local expected=SuncoastLastStop.proof(rec.file,t.rounds)
        if not expected or t.area~=expected.area or t.stop~=expected.stop or t.plate~=expected.plate or t.name~=expected.name then return false end
        rec.trail=expected
        rec.lot={target=if expected.stop=="A" then sites.a else sites.b,bay=sites.bay}
    elseif desk then
        if rec.schema~=2 or rec.order~=3 or rec.resolution~="standdown" or rec.base~=600 or rec.total~=600 or rec.rush~=0
            or rec.lot~=nil or type(rec.proof)~="table" or type(rec.file)~="number" then return false end
        local proof=SuncoastDispatch.proof(rec.file)
        if not proof or rec.proof.issued~=proof.issued or rec.proof.paid~=proof.paid or rec.proof.plate~=proof.plate then return false end
        rec.proof=proof
    elseif rec.schema~=1 or (rec.order~=nil and rec.order~=1 and rec.order~=2)
        or (rec.order==2 and rec.favor~=true) or rec.base~=1250 or (rec.rush~=0 and rec.rush~=150)
        or rec.total~=rec.base+rec.rush then return false end
    if rec.transfer~=nil and (rec.order~=1 or rec.lot~=nil or rec.route~="Direct" or not SuncoastTransfer.valid(rec.transfer)) then return false end
    local seen={}
    for _,x in rec.shares do
        if type(x)~="table" or type(x.key)~="string" or x.key=="" or seen[x.key] or type(x.name)~="string"
            or (x.role~="driver" and x.role~="spotter") or x.amount~=rec.total/#rec.shares or type(x.credits)~="table" then return false end
        seen[x.key]=true
    end
    return seen[rec.host]==true
end
-- Every newer series captures its predecessors' high-water marks in the
-- same INSERT. Older readers can still page over their own tables.
local historySQL=[[
SELECT id AS anchor, 0 AS boundary, 0 AS track, 0 AS gate, 0 AS desk, id, payload FROM recovery_slips WHERE id > ?
UNION ALL
SELECT anchor, id AS boundary, 0 AS track, 0 AS gate, 1 AS desk, id, payload FROM dispatch_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, id AS track, 0 AS gate, 2 AS desk, id, payload FROM pursuit_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, after_trail AS track, id AS gate, 3 AS desk, id, payload FROM valet_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, after_trail AS track, after_valet AS gate, 4 AS desk, id, payload FROM night_slips WHERE id > ?
ORDER BY anchor, boundary, track, gate, desk, id LIMIT 32]]
local function readSlips(yard,desk,trail,valet,night)
    db.all(historySQL,{yard,desk,trail,valet,night},function(rows,problem)
        if problem or type(rows)~="table" then return print("Suncoast 0.14 dev • Could not read slips. Dispatch paused.") end
        for _,row in rows do
            local parsed,rec=pcall(json.decode,row.payload)
            local inquiry,intercept,glove,key=row.desk==1,row.desk==2,row.desk==3,row.desk==4
            if not parsed or not validSlip(rec,inquiry,intercept,glove,key) or type(row.id)~="number" or row.id%1~=0
                or (inquiry and (row.id<=desk or row.anchor~=yard)) or (intercept and (row.anchor~=yard or row.boundary~=desk or row.id<=trail))
                or (glove and (row.anchor~=yard or row.boundary~=desk or row.track~=trail or row.id<=valet))
                or (key and (row.anchor~=yard or row.boundary~=desk or row.track~=trail or row.gate~=valet or row.id<=night))
                or (not inquiry and not intercept and not glove and not key and row.id<=yard) then
                return print("Suncoast 0.14 dev • Slip data needs review. Dispatch paused.")
            end
            rec.seq=row.id
            if inquiry then desk=row.id;rec.id="D-"..row.id
            elseif intercept then trail=row.id;rec.id="S-"..row.id
            elseif glove then valet=row.id;rec.id="P-"..row.id
            elseif key then night=row.id;rec.id="K-"..row.id
            else yard=row.id;rec.id=row.id end
            rec.vehicle=SuncoastField.report(rec.vehicle)
            shift.remember(rec)
        end
        if #rows==32 then return readSlips(yard,desk,trail,valet,night) end
        shift.ready=true;shift.publish()
        shift.sunday.load(shift.owners.load)
        print("Suncoast 0.14 dev • Dispatch ready • Last return #"..yard.." • Last stand-down D-"..desk.." • Last Specialist S-"..trail.." • Last Professional P-"..valet.." • Last Elite K-"..night.." • simulated fees • no automatic spawns")
    end)
end
db.transaction({
    "CREATE TABLE IF NOT EXISTS recovery_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS dispatch_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,anchor INTEGER NOT NULL,payload TEXT NOT NULL)",
    "CREATE INDEX IF NOT EXISTS dispatch_by_return ON dispatch_slips(anchor,id)",
    "CREATE TABLE IF NOT EXISTS pursuit_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,anchor INTEGER NOT NULL,after_desk INTEGER NOT NULL,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS valet_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,anchor INTEGER NOT NULL,after_desk INTEGER NOT NULL,after_trail INTEGER NOT NULL,payload TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS night_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,anchor INTEGER NOT NULL,after_desk INTEGER NOT NULL,after_trail INTEGER NOT NULL,after_valet INTEGER NOT NULL,payload TEXT NOT NULL)"
},function(ok,err)
    if not ok or err then return print("Suncoast 0.14 dev • Slip storage unavailable. Dispatch paused.") end
    readSlips(0,0,0,0,0)
end)
