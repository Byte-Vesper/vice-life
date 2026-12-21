-- Road deliveries use the courier map catalogue (see CREDITS.txt). The
-- placeholder Z is for GPS only. The only spawn uses the host's surveyed feet.
SuncoastTransfer={}
local T=SuncoastTransfer
local drops={
 {name="La Perle",x=-1041,y=1241,z=5},
 {name="Southwind Xero",x=-6394,y=-6403,z=5},
 {name="Grayson Globe Oil",x=-5765,y=6618,z=5},
 {name="Capri LTD",x=-6860,y=543,z=5},
 {name="Hamlet Arrow",x=-2348,y=-3482,z=5},
 {name="Millport Xero",x=-1296,y=6358,z=5},
 {name="Ocean Beach",x=1882,y=-297,z=5},
 {name="Key Lento South",x=-3005,y=-6526,z=5},
 {name="Gellhorn Alpha",x=-5295,y=3565,z=5},
 {name="Washington North",x=1414,y=2622,z=5},
 {name="Watson Bay",x=-5130,y=-3314,z=5},
 {name="Buckskin Swamp",x=-3635,y=750,z=5},
 {name="Ambrosia Xero",x=-2672,y=4151,z=5},
 {name="Buck Creek Store",x=-3310,y=8003,z=5},
 {name="Catalan Key",x=-214,y=-2021,z=5},
 {name="Waning Sands",x=-298,y=4209,z=5},
 {name="Vice City Airport",x=-2162,y=-909,z=5},
 {name="Belville 247",x=-1826,y=2707,z=5},
 {name="Downtown Vice City",x=-585,y=-397,z=5},
 {name="South Kelly Xero",x=-5319,y=1114,z=5},
 {name="Rialto Islands",x=544,y=1268,z=5},
 {name="Key Lento North",x=-1970,y=-5373,z=5},
 {name="Emerald Springs 247",x=-3359,y=2798,z=5},
 {name="Mariana South",x=-4432,y=-1968,z=5},
 {name="Grassrivers Xero",x=-6230,y=-761,z=5},
 {name="Southside Xero",x=-1678,y=-2191,z=5},
 {name="Washington Beach",x=1878,y=1276,z=5},
 {name="Oyster Point",x=-6548,y=3122,z=5},
 {name="Balsero",x=-2049,y=416,z=5},
 {name="Vice Decor District",x=-242,y=2256,z=5},
 {name="Ferry Island",x=710,y=39,z=5},
 {name="Lummox County",x=-4170,y=7144,z=5},
 {name="Hamlet Xero",x=-3255,y=-2954,z=5},
 {name="Tequesta",x=-1110,y=-1295,z=5},
 {name="Redshaw Gasoline",x=-3145,y=6981,z=5},
 {name="West Vice-Dale 247",x=-4486,y=241,z=5},
 {name="Shoreline",x=-417,y=510,z=5},
 {name="Emerald Country Store",x=-3987,y=2123,z=5},
 {name="Salton",x=-1476,y=-338,z=5},
 {name="Belville Alpha",x=-779,y=2927,z=5},
}
local function metres(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end
function T.offer(pos,serial)
    if not pos then return nil end
    local choices={}
    for _,d in drops do
        local length=metres(pos,d)
        if length>=600 and length<=4000 then
            table.insert(choices,{name=d.name,x=d.x,y=d.y,z=d.z,metres=math.floor(length)})
        end
    end
    if #choices==0 then return nil end
    table.sort(choices,function(a,b) return a.metres<b.metres end)
    return choices[1+serial%math.min(#choices,3)]
end
function T.valid(name)
    for _,d in drops do if d.name==name then return true end end
    return false
end
-- Offer only named forecourts. These are map XY points, never spawn heights.
function T.stop(pos,dest)
    if not pos or not dest then return nil end
    local best,cost=nil,math.min(7500,metres(pos,dest)+4800)
    for _,d in drops do
        if d.name:match(" Xero$") or d.name:match(" Globe Oil$") or d.name:match(" LTD$") or d.name:match(" Gasoline$") then
            local first,last=metres(pos,d),metres(d,dest)
            if first>=200 and last>=200 and first+last<=cost then
                cost=first+last
                best={name=d.name,x=d.x,y=d.y,z=d.z,first=math.floor(first),remaining=math.floor(last)}
            end
        end
    end
    return best
end
function T.prepare(r,field,p,destination,partner,change)
    if partner and field.distance(p.pos,partner.pos)>100 then return false,"Bring your escort within 100 m of the pickup." end
    local length=metres(p.pos,destination)
    if not (length>=600 and length<=4000) then return false,"The pickup moved. Choose a fresh transfer." end
    if destination.roadside and (not field.canFill or destination.service) then return false,"Roadside fuel unavailable." end
    local stop=destination.service and T.stop(p.pos,destination)
    if destination.service and (not field.canFill or not stop or stop.name~=destination.service.name) then
        return false,"The fuel route changed. Select the direct trip or review a new transfer."
    end
    local ok,why=field.act(p.id,{"target"})
    if not ok then return false,why end
    r.job.transfer=table.clone(destination)
    r.job.transfer.metres=math.floor(length)
    r.job.transfer.service=stop
    r.job.route="Direct"
    r.bay={x=destination.x,y=destination.y,z=destination.z}
    if partner then
        r.members[2].role="spotter"
        change(r,"invite",p.name.." needs an escort to "..destination.name..". Bring your own car. Open /recovery within 90 seconds.")
    else
        change(r,"survey","Pickup marked. Walk at least 8 m away and check the parking space.")
    end
    return true
end
local function waiting(r,field,o)
    for _,m in r.members do
        local q=field.live(m.key)
        if not field.safeFoot(q) or field.distance(q.pos,o.pos)>20 then return m end
    end
end
local function atPump(r,field,p,o,now)
    local j=r.job
    local stop=j.transfer.service
    if not stop or j.serviced or j.phase~="returning" or r.stage~="live" or not j.picked or now-j.picked<stop.first/70
        or not o or o.riders~=1 or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2)
        or not p or p.key~=r.host or p.zone~=0 or not p.car or p.car.object~=r.object or not p.car.driver
        or not field.stopped(p) or not field.point(p.pos) or field.distance(p.pos,o.pos)>6 or metres(o.pos,stop)>30 then return false end
    for _,q in field.players() do
        if q.id~=p.id and q.zone==0 and q.car and q.car.object==r.object then return false end
    end
    return true
end
local function pumpReady(j,now)
    return j.pumpAt and now-j.pumpAt>=2 and now-j.pumpSample<=1.75
end
function T.fill(r,field,p,now,radio,credit)
    local j=r.job
    local o=field.exact()
    if not atPump(r,field,p,o,now) or not pumpReady(j,now) or field.distance(o.pos,j.pumpPos)>0.5 then
        j.pumpAt=nil
        return false,"Park the assigned car at the pump and wait for the horn prompt."
    end
    local ok,result=pcall(field.fill,r.object,1)
    if not ok or result~=true then
        j.pumpAt=nil
        return false,"Fuel unconfirmed. Stay parked and try again or cancel for free."
    end
    j.serviced=now;j.pumpAt=nil
    credit(j,p.key,"Fuel stop at "..j.transfer.service.name)
    radio(r,"Ellis • Tank filled. Head to "..j.transfer.name..".")
    return true
end
function T.view(s,r,p,field,row,lead,now)
    local phase=s.phase
    local driver=s.role=="driver"
    local dest=s.transfer
    if phase=="invite" or phase=="survey" then
        s.target=r.target
        s.distance=if p.pos then math.floor(field.distance(p.pos,r.target)) else nil
        if phase=="invite" then
            s.objective=if lead then "Step back from red while your escort joins." else "Follow in your own car and meet the driver at the drop."
            if not lead then row("accept","Join as escort","primary") end
            row("decline",if lead then "Withdraw invite" else "Decline","danger")
            return s
        end
        s.objective=if lead then "Step 8–100 m from red. Check the space is clear, then place the car." else "Stand still 8–100 m from red while your driver places the car."
        if lead then row("place","Place Dominator","primary") end
    elseif phase=="boarding" then
        s.target=r.target
        s.objective=if driver then "Get in the marked Dominator alone. Wait for GPS before driving." else "Take your own vehicle. Follow the driver when GPS appears."
        local o=field.exact()
        if o and field.distance(o.pos,r.target)>25 then
            s.objective="Bring the assigned car back to the red pin to begin the drive."
        elseif o and o.riders and o.riders>1 then
            s.objective="Driver only. The escort needs a separate vehicle."
        end
    elseif phase=="returning" or phase=="returned" then
        s.bay=r.bay
        if dest.service and not r.job.serviced then
            s.bay=dest.service;s.fuelStop=true
            s.distance=if p.pos then math.ceil(metres(p.pos,s.bay)) else nil
            s.elapsed=math.floor(now-r.job.picked)
            if not driver then s.objective="Follow to the fuel stop. Park clear of the pump."
            elseif pumpReady(r.job,now) then
                s.objective="Tap the horn to fill up. Company fuel is included."
                row("refuel","Fill tank · Included","primary")
            elseif r.job.pumpAt then
                s.duration=2;s.hold=math.min(2,math.floor(now-r.job.pumpAt))
                s.objective="Stay parked. Wait for the horn prompt."
            else s.objective="Stop within 30 m of the pump. Stay in the driver’s seat." end
            row("cancel","Cancel transfer","danger")
            return s
        end
        s.distance=if p.pos then math.ceil(metres(p.pos,dest)) else nil
        s.elapsed=math.floor((r.job.arrival or now)-r.job.picked)
        if phase=="returned" then
            s.objective=r.job.blocked or "Park, get out and stand within 20 m of the Dominator."
            local o=field.exact()
            if o and not r.job.blocked then
                local missing=waiting(r,field,o)
                if not missing and r.emptySince then
                    s.hold=math.min(3,math.floor(now-r.emptySince))
                    s.duration=3
                    s.objective="Handing over the car. Stay on foot beside it."
                elseif missing and missing.key~=p.key and field.safeFoot(p) and field.distance(p.pos,o.pos)<=20 then
                    s.objective="Waiting for "..missing.name.." to step out and come within 20 m."
                end
            end
        elseif r.holdAt then
            s.duration=4;s.hold=math.min(4,math.floor(now-r.holdAt))
            s.objective=if driver then "Stay in the driver’s seat until parked." else "Park nearby and get out."
        elseif not driver then
            s.objective="Follow in your own vehicle. Meet the driver at the drop."
        elseif s.distance and s.distance<=25 then
            s.objective="Stop the Dominator here. Stay seated for 4 seconds."
        else s.objective="Drive to the pin. Park within 25 m." end
    elseif phase=="clearing" then
        s.objective="Exit and stand near the car. Host releases it once empty."
        if lead then row("release","Release empty car","primary") end
        return s
    end
    row("cancel","Cancel transfer","danger")
    return s
end

-- A complete, fresh custody sample
-- starts the drive. The same field hold and empty-car gate finish the trip.
function T.tick(r,field,now,change,credit,review,finish,radio)
    local j=r.job
    if j.phase=="clearing" then return end -- The host must explicitly release a cancelled transfer.
    local o=field.exact()
    local host=field.live(r.host)
    if not o or not host then return review(r,"Custody lost. Stay out of the car and ask the host to review.") end
    if SuncoastRoad.tick(r,field,now,radio,credit) then return end
    if j.phase=="boarding" then
        if o.riders~=1 or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2)
            or not host.car or host.car.object~=r.object or not host.car.driver
            or field.distance(host.pos,o.pos)>6 or field.distance(o.pos,r.target)>25 then return end
        j.picked=now;j.found=now
        r.inspected=true;r.holding=true
        credit(j,r.host,"Collected the Dominator")
        local nextStop=j.transfer.service or j.transfer
        change(r,"returning","On the road to "..nextStop.name..". Escort travels separately.")
    elseif j.phase=="returning" and j.transfer.service and not j.serviced then
        if not atPump(r,field,host,o,now) then j.pumpAt=nil;return end
        if not j.pumpAt or now-j.pumpSample>1.75 or field.distance(o.pos,j.pumpPos)>0.5 then
            j.pumpAt=now;j.pumpPos=table.clone(o.pos)
        end
        j.pumpSample=now
    elseif j.phase=="returning" and r.stage=="returned" then
        j.arrival=r.holdAt
        change(r,"returned","Parked. Everyone out and on foot beside the car.")
    elseif j.phase=="returned" then
        if not field.atBay(r,o.pos) then
            r.stage="live";r.holding=true;r.holdAt=nil;r.holdSample=nil;r.holdOwner=nil
            j.arrival=nil;j.blocked=nil;j.after=nil
            change(r,"returning","Outside the drop. Park at the pin again.")
            return
        end
        if waiting(r,field,o) or not r.emptySince or now-r.emptySince<3 then j.blocked=nil;return end
        local ok,why,uncertain=field.act(host.id,{"release"})
        if not ok then
            if uncertain then return review(r,why) end
            j.blocked=why;return
        end
        credit(j,r.host,"Delivered to "..j.transfer.name)
        if r.members[2] then credit(j,r.members[2].key,"Met the driver at handoff") end
        finish(r,now)
    end
end