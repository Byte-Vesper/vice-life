local clock=1
local function pointAt(x,y,z) return {x=x or 0,y=y or 0,z=z or 5} end
local function who(id)
    return {id=id,key="fixture-"..id,name="Player "..id,pos=pointAt(50,75),car=false,
        zone=0,velocity=pointAt(0,0,0),heading=90}
end
local a,b,c=who(1),who(2),who(3)
local people={a,b,c}
local carOne={kind="vehicle",id=400,zone=0,model="demo",quiet=0,pos=pointAt(50,75)}
local rules={locations={{name="Local Autos",x=50,y=75,z=0},{name="Import",x=400,y=700,z=0}},radius=45}
local partners={[1]=2,[2]=1}
local busy,offline=false,false
local rows,actors,events,commands,rpc,timers,out,log={},{},{},{},{},{},{},{}
local n,delayed,fail,nextWrite=50,false,false,nil
function now() return clock end
function players() return people end
function player(i) return people[i] end
function object(i) return if i==400 then carOne else nil end
function is_admin(i) return i==1 end
function on(name,fn) events[name]=fn end
function register_command(name,fn) commands[name]=fn end
function set_interval(ms,fn) timers[ms]=fn end
function call(res,verb,id)
    table.insert(log,{res,verb,id})
    if res=="coop-deliveries" and verb=="city_crew" then return {busy=busy,partner=partners[id]} end
    if offline then return nil end
    if res=="online" and verb=="dealer_rules" then return rules end
    if res=="online" and verb=="garage_cars" then
        return {{name="coupe"..id,model="demo",paid=500*id,secret="don't send"}}
    end
    error("invalid export")
end
net={on=function(k,f) rpc[k]=f end,emit=function(id,k,d)
    assert(id>0)
    out[id]=out[id] or {};out[id][k]=d
end}
npc={create=function(t) n+=1;actors[n]=t;return n end,remove=function(id) actors[id]=nil end}
db={
    transaction=function(batch,done)
        local r=batch[1]
        if type(r)=="string" then return done(true) end
        local function store()
            if fail then return done(false,"failed") end
            local k,x,y,z,h=table.unpack(r.values)
            if x then rows[k]={place=k,x=x,y=y,z=z,heading=h} else rows[k]=nil end
            done(true)
        end
        if delayed then nextWrite=store else store() end
    end,
    all=function(_,__,done) done(rows) end,
}
local function cmd(i,verb) clock+=1;commands.places(i,{verb}) end
local function ask(i,verb,data)
    clock+=0.6
    out[i]={};data=data or {};data.action=verb;data.seq=data.seq or 11
    rpc["places:ask"](i,data)
    return out[i]
end
local function get(i) return ask(i,"directory")["places:directory"] end
local function tick(t) clock+=t or 1;timers[1000]() end
local function validate()
    for _,r in log do
        assert((r[1]=="online" and (r[2]=="dealer_rules" or r[2]=="garage_cars")) or
            (r[1]=="coop-deliveries" and r[2]=="city_crew"),"Unexpected export")
    end
end
