-- The real City Guide ticket path against the actual delivery server.
local cards,cues,n,scan={}, {},0,nil
local quoteCount=0
local emit,online=net.emit,call
function net.emit(id,event,x)
    if event=="sunset:street" then cards[id]=x end
    if event=="coop:cue" then cues[id]=x;if x.title:find("Courier") then quoteCount+=1 end end
    emit(id,event,x)
end
local offline=false
function call(module,name,...)
    if module=="coop-deliveries" then
        if offline then error("no delivery resource") end
        local ok,value=pcall(exposes[name],...)
        if not ok then print('delivery bridge error',value);error(value) end
        return value
    end
    return online(module,name,...)
end
function set_interval(ms,fn) assert(ms==750);scan=fn end
local star,menu
wanted={get=function(id) return if id==star then 1 else 0 end}
random={token=function() n+=1;return string.format("%032d",n) end}
openSite()
local leave=handlers.player_left
SunsetStreet({
    ready=function() return true end,
    foot=function(p) return p.car==false end,
    dist=function(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end,
    watching=function(id) return menu==id end,
    friend=function() end,
    view=function(p)
        local v={session="",revision=0,phase="lobby",actions={}}
        local peers={}
        for _,q in people do
            if q~=p and not exposes.city_crew(q.id).busy and not exposes.city_crew(p.id).busy then
                peers[tostring(q.id)]=q.key
                table.insert(v.actions,{action="inviteLane",choice=tostring(q.id)})
            end
        end
        return v,peers
    end,
    pick=function() error("Courier taps must stay out of bowling") end
})
local function row(id,label,other)
    scan()
    local v=cards[id] or {}
    for i,r in v.rows or {} do
        assert(not r.key and not r.stamp and not r.verb and #r.label<=60)
        if r.friend==(other or 3-id) and r.label:find(label,1,true)==1 then return {index=i,ticket=v.ticket} end
    end
end
local tap=deskEvents["sunset:pick"]
local function pick(id,label)
    local x=assert(row(id,label),"No "..label)
    tap(id,x);return x
end
local invite,join="Invite to deliver","Join delivery"
local function fresh() assert(not exposes.city_crew(1).partner and not marks[1]) end
offline=true;assert(not row(1,invite) and row(1,"Invite to bowl"));offline=false
menu=2;assert(not row(1,invite));menu=nil
local old=assert(row(1,invite))
people[2].key="other";tap(1,old);people[2].key="riley"
assert(not row(2,join))
old=assert(row(1,invite));people[2].pos.z+=6;tap(1,old);people[2].pos.z-=6
assert(not row(2,join))
people[2].velocity.x=1;assert(not row(1,invite));people[2].velocity.x=0
star=1;assert(not row(1,invite));star=nil
people[2].zone=1;assert(not row(1,invite));people[2].zone=0
local request=pick(1,invite);tap(1,request)
assert(not row(1,invite) and row(2,join))
walk(3,spot(startPt));assert(not row(3,invite,2));walk(3,spot(startPt,60))
old=assert(row(2,join));cmd(1,"invite","2");tap(2,old);fresh()
old=assert(row(2,join));wait(61);tap(2,old);fresh()
pick(1,invite);pick(2,join)
assert(exposes.city_crew(1).partner==2 and not marks[1])
assert(cues[1].line==cues[2].line and cues[1].title==cues[2].title)
local pay=assert(tonumber(cues[1].title:match("%$(%d+)")))
local start="Take delivery · $"..pay.." each"
assert(not row(2,"Take delivery") and row(1,start))
pick(2,"Review delivery");assert(not marks[1])
old=assert(row(1,start));people[2].car={object=504};tap(1,old);assert(not marks[1]);people[2].car=false
old=assert(row(1,start));wait(6);tap(1,old);assert(not marks[1])
local ok=pick(1,start);tap(1,ok)
assert(not row(1,invite) and not row(1,start) and not row(2,"Review delivery"))
assert(progressLog[1].pay==pay and progressLog[2].pay==pay and progressLog[1].id==1 and marks[1].x==marks[2].x)
assert(cues[1].line==progressLog[1].pickup.." → "..progressLog[1].destination)
local function park() for i=1,2 do walk(i,spot(marks[i])) end end
park();wait(5);assert(progressLog[1].stage=="delivery")
wait(65);park();wait(5)
assert(#payments==2 and balances[1]==100+pay and balances[2]==250+pay)
assert(resultLog[1].id==1 and resultLog[2].id==1 and not marks[2])
tap(1,ok);assert(not row(1,"Check next") and #payments==2)
local prior=quoteCount
people[2].car={driver=true,object=400};wait(31)
assert(not row(1,"Take delivery") and quoteCount==prior)
people[2].car=false;star=2;assert(not row(1,"Take delivery") and quoteCount==prior);star=nil
assert(row(1,"Take delivery") and row(2,"Review delivery") and not row(1,"Check next"))
assert(quoteCount==prior+2 and cues[1].line==cues[2].line and not marks[1] and not marks[2])
tap(1,ok);assert(not marks[1] and #payments==2,"old ticket must not accept a new offer")
old=assert(row(1,"Take delivery"));leave(people[2]);tap(1,old)
fresh();assert(#payments==2)
print("PASS: nearby courier crew, private identical quote, stale joins, movement, menu, wanted, leader, two holds, pay once and next quote")
