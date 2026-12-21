-- Use the shipping catalogue and an isolated site row alongside the receipt fixture.
local startPt,finishPt
for _,v in COOP.stops do
    if v.name=="Southside Xero" then startPt=v end
    if v.name=="Tequesta" then finishPt=v end
end
local function spot(v,dx,dy,z) return {x=v.x+(dx or 0),y=v.y+(dy or 0),z=z or 12} end
local function walk(i,where)
    local p=people[i]
    p.car=false;p.pos=table.clone(where);p.velocity={x=0,y=0,z=0};p.heading=0
end
walk(1,spot(startPt));walk(2,spot(startPt,1));walk(3,spot(startPt,60))
local vehicle={id=504,kind="vehicle",model="demo",zone=0,quiet=0,riders=1}
local function drive(where)
    walk(1,where);vehicle.pos=table.clone(where);people[1].car={object=vehicle.id,driver=true}
end
function object(n) if vehicle and vehicle.id==n then return vehicle end end
function is_admin(id) return id==1 end
local sites,held,bags,options,card,seen={},{},{},{},{},{}
local gestures={}
local latest=0
local function create(list,spec)
    latest+=1;list[latest]=spec;return latest
end
local function destroy(list,n)
    assert(list[n],"Removing a foreign handle");list[n]=nil;return true
end
npc={create=function(spec) return create(sites,spec) end,remove=function(n) return destroy(sites,n) end}
prop={place=function(spec) return create(bags,spec) end,remove=function(n) return destroy(bags,n) end}
props={attach=function(id,model,bone,offset,turn)
    assert(model=="b3d251bab367eb1b" and bone=="right_hand" and offset.x==0.04 and turn.y==90)
    return create(held,id)
end,detach=function(n) return destroy(held,n) end}
target={add=function(t) return create(options,t) end,remove=function(n) return destroy(options,n) end}
local originalEmit=net.emit
net.emit=function(id,name,data)
    if name=="coop:yard" then card[id]=data end
    if name=="coop:gesture" then seen[id]=(seen[id] or 0)+1;table.insert(gestures,{id=id,data=data,marker=marks[id]}) end
    originalEmit(id,name,data)
end
local get,transaction=db.one,db.transaction
local yardRow,failSite,postpone,releaseSite
db.one=function(query,args,cb)
    if string.find(query,"parts_yard") then return cb(yardRow,nil) end
    return get(query,args,cb)
end
db.transaction=function(rows,cb)
    local row=rows[1]
    if type(row)=="table" and string.find(row.query,"parts_yard") then
        local function reply()
            if failSite then return cb(false,"offline") end
            yardRow={payload=row.values[1]};cb(true,nil)
        end
        if postpone then releaseSite=reply;return end
        return reply()
    end
    return transaction(rows,cb)
end
local function yardCmd(src,arg) commands.yard(src,{arg}) end
local function atNpc(name)
    for n,t in sites do if t.name==name then return n,t end end
end
local function greet(id) local n=assert(atNpc("Mari"));handlers.npc_interact(id,n) end
local function openSite()
    handlers.resource_started()
    yardCmd(1,"open")
    assert(atNpc("Mari") and card[1].open)
end
local function launch()
    greet(1);greet(2);greet(1)
    assert(progressLog[1].phase=="collect" and progressLog[2].role=="Runner")
    assert(marks[1].ground and marks[1].z==12)
end
local function take()
    local n,b=next(bags)
    assert(b.model=="0xb3d251bab367eb1b" and b.solid==false and b.zone==0 and b.z==12)
    walk(2,spot(b));drive(spot(startPt,8))
    handlers.prop_interact(2,n,b.data)
    assert(progressLog[2].phase=="load" and not next(bags) and next(held))
end
local function carPrompt()
    for n,t in options do if t.kind=="car" then
        assert(t.car==504 and #t.can_see==1 and t.can_see[1]==2)
        return n,t.data
    end end
end
local function selectCar()
    local n,data=carPrompt();assert(n)
    handlers.target_selected(2,n,{kind="car",car=504},data)
end
local function loadBag()
    walk(2,spot(vehicle.pos,-2));selectCar()
    assert(progressLog[2].phase=="drive" and not carPrompt() and not next(held))
    assert(marks[1].x==finishPt.x and not marks[1].ground)
end
local function arrive()
    drive(spot(startPt,200,200));wait(18)
    drive(spot(finishPt,0,0,22));walk(2,spot(finishPt,2,0,22));wait(2)
    assert(progressLog[2].phase=="unload" and carPrompt())
end
local function unloadBag()
    selectCar()
    assert(progressLog[1].phase=="give" and not carPrompt() and next(held))
    local n,pt=atNpc("Ellis")
    assert(n and pt.z==22 and marks[2].ground and marks[2].z==22)
    return n,pt
end
local function clean()
    assert(not atNpc("Ellis") and not next(bags) and not next(held) and not carPrompt())
    assert(not marks[1] and not marks[2])
end
