local function chat(id,line) net.emit(id,"chat:add",{kind="system",text="Suncoast • "..line}) end
local field=SuncoastField.new({
    players=players,player=player,admin=is_admin,object=object,objects=objects,spawn=spawn_car,remove=remove_object,now=os.clock,
    say=function(id,text) net.emit(id,"chat:add",{kind="system",text="Suncoast field lab: "..text}) end,
})
local watching,lastAction={},{}
local function send(id,s) net.emit(id,"suncoast:board",s) end
local function file(rec,cb)
    db.insert("INSERT INTO recovery_slips(payload) VALUES(?)",{json.encode(rec)},cb)
end
local shift=SuncoastShift.new({
    players=players,admin=is_admin,now=os.clock,file=file,say=chat,send=send,
    watching=function(id) return watching[id] and watching[id]>os.clock() end,
},field)
local function marks()
    for _,p in players() do net.emit(p.id,"suncoast:field",field.marks(p.key)) end
end
local function jobActive()
    local r=field.run
    return r and r.job and r.job.phase~="complete" and r.job.phase~="cancelled"
end
register_command("suncoastfield",function(src,args)
    if src<=0 then
        local r=field.run
        return print("Suncoast 0.3 • "..(if r then "stage "..r.stage.." • object "..tostring(r.object or "none") else "idle, no assigned car").." • simulated fees")
    end
    if jobActive() then return chat(src,"The recovery board controls this run. Open /recovery. Field commands are paused.") end
    local ok,text=field.act(src,args)
    net.emit(src,"chat:add",{kind="system",text="Suncoast field lab: "..text})
    if ok and string.lower(args[1] or "")~="check" then marks() end
end,{help="Separate one-car field lab. Use /recovery for Order 001.",usage="/suncoastfield <action>"})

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
    if jobActive() then shift.left(p) else stopped(field.left(p.key)) end
end)
on("object_removed",function(id)
    if field.removed(id) then
        stopped(true);shift.tick(os.clock())
    end
end)
-- Keep active objects in memory. An interrupted session can never spawn from disk.
db.transaction({"CREATE TABLE IF NOT EXISTS recovery_slips(id INTEGER PRIMARY KEY AUTOINCREMENT,payload TEXT NOT NULL)"},function(ok,err)
    if not ok or err then return print("Suncoast 0.3 • Slip storage unavailable. Dispatch paused.") end
    db.all("SELECT id,payload FROM recovery_slips ORDER BY id DESC LIMIT 64",function(rows,problem)
        if problem or not rows then return print("Suncoast 0.3 • Could not read slips. Dispatch paused.") end
        for i=#rows,1,-1 do
            local row=rows[i]
            local parsed,rec=pcall(json.decode,row.payload)
            if not parsed or type(rec)~="table" or rec.schema~=1 or rec.simulated~=true or type(rec.shares)~="table" then
                return print("Suncoast 0.3 • Slip data needs review. Dispatch paused.")
            end
            rec.id=row.id;shift.remember(rec)
        end
        shift.ready=true;shift.publish()
        print("Suncoast 0.3 • Two of a Kind ready • "..#rows.." recent slips • simulated fees • no automatic spawns")
    end)
end)
