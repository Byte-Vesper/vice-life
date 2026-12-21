local clock=100
local people={
 [1]={id=1,key="morgan",name="Morgan",zone=0,pos={x=0,y=0,z=0}},
 [2]={id=2,key="riley",name="Riley",zone=0,pos={x=0,y=0,z=0}},
 [3]={id=3,key="friend",name="Friend",zone=0,pos={x=0,y=0,z=0}},
}
local balances={[1]=100,[2]=250,[3]=50}
local commands,handlers,messages,payments,marks={}, {}, {}, {}, {}
local disk={}
local rejected={}
local tick
COOP={base=150,per_km=100,reach=25,gather=100,hold=4,cooldown=30,min_trip=400,max_trip=4000,fastest=70,slowest=8,grace=180,pickup_time=600,stops={{name="Depot",x=0,y=0,z=0},{name="Customer",x=1000,y=0,z=0}}}
function now() return clock end
function player(id) return people[id] end
function players() local result={};for _,p in people do table.insert(result,p) end;return result end
function register_command(name,fn,_) commands[name]=fn end
function on(name,fn) handlers[name]=fn end
function set_interval(_,fn) tick=fn end
store={get=function(key) return disk[key] end,set=function(key,v) disk[key]=v end}
local progressLog,resultLog={},{}
local deskEvents,boards={},{}
net={on=function(k,f) deskEvents[k]=f end,emit=function(id,name,data)
 if name=="coop:sheet" then boards[id]=data
 elseif name=="chat:add" then table.insert(messages,{id=id,text=data.text})
 elseif name=="coop:progress" then progressLog[id]=data
 elseif name=="coop:result" then resultLog[id]=data
 elseif name=="coop:route" then marks[id]=data end
end}
function call(resource,name,id,amount,why)
 assert(resource=="online")
 if name=="balance" then return balances[id] end
 assert(name=="pay" and amount>=0 and amount<10000)
 if rejected[id] then return false end
 table.insert(payments,{id=id,amount=amount,why=why})
 balances[id]+=amount
 return true
end
local function cmd(id,... ) commands.coop(id,{...}) end
local function wait(seconds) for _=1,seconds do clock+=1;tick() end end
local function pair() cmd(1,"invite","Riley");cmd(2,"accept") end
local function both(x) people[1].pos.x=x;people[2].pos.x=x end
local function finish() both(0);wait(5);wait(15);both(1000);wait(5) end
-- Model the private database separately from unsaved legacy store data.
local function clone(v)
    if type(v)~="table" then return v end
    local t={}
    for k,item in v do t[k]=clone(item) end
    return t
end
local payloads,dbrow={},nil
local transactions,delay,failAt,throwAt,nWrites={},false,nil,nil,0
json={encode=function(t) local n=#payloads+1;payloads[n]=clone(t);return tostring(n) end,
    decode=function(s) return clone(payloads[tonumber(s)]) end}
db={}
function db.one(_,args,cb)
    assert(args[1]==1)
    cb(if dbrow then {payload=dbrow} else nil,nil)
end
function db.transaction(batch,cb)
    local statement=batch[1]
    if type(statement)=="string" then cb(true,nil);return end
    nWrites+=1
    local n=nWrites
    if n==throwAt then error("queue unavailable") end
    local function commit()
        if n==failAt then cb(false,"synthetic commit failure");return end
        dbrow=statement.values[1];cb(true,nil)
    end
    if delay then table.insert(transactions,commit) else commit() end
end
local function pump()
    assert(#transactions>0)
    table.remove(transactions,1)()
end
local function flush()
    while #transactions>0 do pump() end
end
store.set=function() error("store.json: Permission denied (os error 13)") end
