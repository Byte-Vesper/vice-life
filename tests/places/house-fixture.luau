local disk,requests,payments,credit=nil,0,0,250
local failure,hold,commitNow=false,false,nil
local originalCall=call
function call(name,verb,id,n)
    if name=="online" and verb=="balance" then return credit end
    if name=="online" and verb=="charge" then payments+=1;assert(n==18 or n==12);return true end
    return originalCall(name,verb,id,n)
end
function on(name,f)
    local before=events[name]
    events[name]=if before then function(...) before(...);return f(...) end else f
end
local function clone(src)
    if type(src)~="table" then return src end
    local dst={}
    for k,v in src do dst[k]=clone(v) end
    return dst
end
json={encode=clone,decode=clone}
local oldDb=db.transaction
db.transaction=function(sql,fn)
    local q=sql[1]
    if type(q)~="table" or not q.query:find("sundial_state",1,true) then return oldDb(sql,fn) end
    requests+=1
    local function save()
        if failure then return fn(false,"disk") end
        disk=clone(q.values[1]);fn(true)
    end
    if hold then commitNow=save else save() end
end
db.one=function(sql,params,fn) fn(if disk then {payload=clone(disk)} else nil) end
local function viewHouse(id) return ask(id,"house")["places:house"] end
local function use(id,verb,token)
    return ask(id,"living",{verb=verb,token=token or viewHouse(id).token})
end
local function visit(p,kind)
    for _,pt in CityServices do
        if pt.kind==kind then p.pos=pointAt(pt.x+1,pt.y,3);return pt end
    end
end
local initial=pointAt(50,75)
local function room()
    use(1,"room")
    use(1,"invite")
    assert(viewHouse(2).from==a.name and not viewHouse(3).from)
    use(2,"join")
    assert(viewHouse(1).shared and viewHouse(2).guest)
end
