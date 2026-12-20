local clock=1000
local os={time=function() return clock end}
local people={[1]={id=1,key="a",name="Morgan",zone=0},[2]={id=2,key="b",name="Riley",zone=0},[3]={id=3,key="c",name="Friend",zone=0}}
local commands,events,output={}, {}, {}
local rows,nextId,queue={},0,{}
local deferWrites,failNext=false,false
local balances={a=100,b=200,c=300}
local snapshots,serial={},0
json={encode=function(value) serial+=1;local id="payload"..serial;snapshots[id]=Suncoast.copy(value);return id end,decode=function(id) assert(snapshots[id]);return Suncoast.copy(snapshots[id]) end}
function player(id) return people[id] end
function players() local out={};for _,p in people do table.insert(out,p) end;return out end
function register_command(name,fn,_) commands[name]=fn end
function on(name,fn) events[name]=fn end
local tick
function set_interval(_,fn) tick=fn end
function call() error("No wallet calls in paper rehearsal") end
function spawn_car() error("No physical cars in paper rehearsal") end
function remove_object() error("No cleanup of game objects") end
net={emit=function(id,name,data) table.insert(output,{id=id,name=name,data=data}) end}
local function job(fn) if deferWrites then table.insert(queue,fn) else fn() end end
db={}
function db.transaction(statements,callback)
    job(function()
        if failNext then failNext=false;callback(false,"test database error");return end
        for _,s in statements do if type(s)=="table" then rows[s.values[2]]=s.values[1] end end
        callback(true,nil)
    end)
end
function db.insert(_,values,callback) job(function() nextId+=1;rows[nextId]=values[1];callback(nextId,nil) end) end
function db.all(_,callback) local out={};for i=1,nextId do table.insert(out,{id=i,payload=rows[i]}) end;callback(out,nil) end
local function cmd(id,...) commands.suncoast(id,{...}) end
local function read(id) local s=json.decode(rows[id]);s.id=id;return s end
local function flush() local fn=table.remove(queue,1);assert(fn);fn() end
