local disk={looks={morgan={{name="Legacy Main",model="0123456789abcdef",preset="1234abcd"}}}}
local people={[1]={id=1,key="morgan",zone=0},[2]={id=2,key="riley",zone=0}}
local handlers,sent={},{}
function on(name,fn) handlers[name]=fn end
function register_command() end
function player(id) return people[id] end
function players() local out={};for _,p in people do table.insert(out,p) end;return out end
store={get=function(key) return disk[key] end,set=function() error("Permission denied: the old file store must never be written") end}
net={on=function(n,f) handlers[n]=f end,emit=function(id,name,data) table.insert(sent,{id=id,name=name,data=data}) end}
local function clone(value)
    if type(value)~="table" then return value end
    local result={};for key,item in value do result[key]=clone(item) end;return result
end
local serial,snapshots=0,{}
json={encode=function(value) serial+=1;local text="json"..serial;snapshots[text]=clone(value);return text end,
    decode=function(text) assert(snapshots[text],"invalid stored JSON");return clone(snapshots[text]) end}
local rows,queue={},{}
local deferWrites,failNext=false,false
db={}
function db.transaction(statements,callback)
    local function run()
        if failNext then failNext=false;callback(false,"synthetic database failure");return end
        for _,statement in statements do if type(statement)=="table" then rows[statement.values[1]]=statement.values[2] end end
        callback(true,nil)
    end
    if deferWrites then table.insert(queue,run) else run() end
end
function db.one(_,values,callback) local payload=rows[values[1]];callback(if payload then {payload=payload} else nil,nil) end
function db.scalar(_,callback) local count=0;for _ in rows do count+=1 end;callback(count,nil) end
local function save(id,name,look,requestId) handlers["wardrobe:save"](id,name,look,requestId) end
