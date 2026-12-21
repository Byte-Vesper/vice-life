-- Suncoast only. Never borrow, replace, charge for or modify a crew car.
SuncoastRoad={}
local R=SuncoastRoad
local names={rescue="Priming the fuel system",repair="Working under the hood",rightcar="Righting the car"}
local function stranded(j)
    return j.transfer.roadside and not j.primed
end
local function tech(r)
    return (r.members[2] or r.members[1]).key
end
local function eligible(r)
    local j=r and r.job
    return j and j.transfer and r.stage=="live" and r.object and (j.phase=="boarding" or j.phase=="returning")
end
-- The native requires its local holder on foot within four metres. The
-- technician can be a different crew member. Both must stay at the car.
local function safe(r,f,kind,now,work)
    if not eligible(r) then return end
    local o,owner=f.exact()
    if not o or o.riders~=0 or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2)
        or not r.emptySince or now-r.emptySince<1 or not r.sampleAt or now-r.sampleAt>2
        or f.distance(o.pos,r.samplePos)>0.15 or not f.safeFoot(owner) or f.distance(owner.pos,o.pos)>4 then return end
    if work and (owner.key~=work.owner or owner.id~=work.id or f.distance(work.pos,o.pos)>0.25) then return end
    for _,m in r.members do
        local q=f.live(m.key)
        if not f.safeFoot(q) or f.distance(q.pos,o.pos)>8 then return end
        if m.key==tech(r) and f.distance(q.pos,o.pos)>4 then return end
    end
    for _,q in f.players() do
        if q.zone==0 then
            if q.car==nil or (q.car and q.car.object==r.object) then return end
            if kind=="rightcar" and q.id~=owner.id and (not f.point(q.pos) or f.distance(q.pos,o.pos)<=3) then return end
        end
    end
    if kind=="rescue" and (not stranded(r.job) or f.distance(o.pos,r.target)>12) then return end
    return o,owner
end
function R.view(s,r,p,f,row,now)
    if not eligible(r) then return end
    local j,w=r.job,r.job.work
    local operator=p.key==tech(r)
    s.roadside=stranded(j) or false
    if w then
        s.work={id=w.token,kind=w.kind,holder=w.owner==p.key,tech=operator,commit=w.sent~=nil}
        s.objective=if w.sent then "Waiting for the car. Stay clear." else names[w.kind]..". Stay still on foot."
        s.hold=math.clamp(math.floor(now-w.start),0,4);s.duration=4
        return
    end
    local o=f.exact()
    if s.roadside then
        s.objective=if o and o.riders~=0 then "Tank empty. Everyone out and back at the red pin."
            elseif operator then "Stand beside the hood. Face the car and choose Supply fuel."
            else "Stand beside the empty car while your partner supplies fuel."
    end
    if not o or o.riders~=0 or not f.safeFoot(p) or f.distance(p.pos,o.pos)>5 then return end
    if not operator then
        if not s.roadside then s.objective="Stay near the hood. Your partner can service this car." end
        return
    end
    if now<(j.retryAt or 0) then return end
    if not safe(r,f,"repair",now) then
        s.objective="Everyone out. Both stand still within 4 m of the car."
        return
    end
    if s.roadside then row("rescue","Supply fuel","primary")
    else
        row("repair","Repair assigned car")
        s.objective="Face the car for roadside help or get back in to continue."
    end
    row("rightcar","Right overturned car")
end
function R.start(r,f,p,kind,now)
    local j=r.job
    if not names[kind] or not eligible(r) or p.key~=tech(r) or j.work or now<(j.retryAt or 0) then
        return false,"Wait a moment before starting another service."
    end
    local o,owner=safe(r,f,kind,now)
    if not o then
        return false,if kind=="rightcar" then "Stand 3–4 m from the empty car. Everyone else must stand clear."
            else "Stand still by the empty assigned car with your crew."
    end
    j.serviceSeq=(j.serviceSeq or 0)+1
    j.work={kind=kind,token=r.serial.."/"..j.serviceSeq,id=owner.id,owner=owner.key,
        start=now,last=now,pos=table.clone(o.pos)}
    return true
end
local function stop(j,now)
    j.work=nil;j.retryAt=now+2;j.serviceSeq+=1
end
function R.tick(r,f,now,radio,credit)
    local j=r.job
    local w=j.work
    if not w then return stranded(j) end
    if now-w.last>2 or not safe(r,f,w.kind,now,w) then
        stop(j,now);radio(r,"Service interrupted. Check the car before trying again.")
    elseif w.sent and now-w.sent>=6 then
        stop(j,now);radio(r,"No confirmation. Inspect the car before another attempt.")
    elseif now-w.start>=4 and not w.sent then
        if w.kind=="rescue" then
            local ok,result=pcall(f.fill,r.object,0.35)
            stop(j,now)
            if ok and result==true then
                j.primed=true
                credit(j,tech(r),"Supplied roadside fuel")
                radio(r,"Ellis • Back on the road. Driver in the Dominator, partner in a separate car.")
            else radio(r,"Fuel unconfirmed. Check the gauge before trying again.") end
        else w.sent=now end
    end
    w.last=now
    return true
end
-- Client results are advisory. They cannot award money, skip the fuel step or
-- advance a route. The server never retries a native call on a lost reply.
function R.result(r,f,p,token,obj,result,now,radio,credit)
    if not eligible(r) or not p or r.object~=obj then return false end
    local j,w=r.job,r.job.work
    if not w or not w.sent or w.token~=token or w.id~=p.id or w.owner~=p.key
        or now-w.sent>=6 or not safe(r,f,w.kind,now,w) then return false end
    stop(j,now)
    if result=="ok" then
        local label=if w.kind=="repair" then "Repaired the Dominator" else "Righted the Dominator"
        credit(j,tech(r),label);radio(r,"Ellis • "..label..". Check the car before departing.")
    elseif result=="intact" then radio(r,"No repair needed. The car is undamaged.")
    elseif result=="upright" then radio(r,"The car is already on its wheels.")
    else radio(r,"Service unconfirmed. Check the vehicle, make room and wait before retrying.") end
    return true
end
