-- Order 001. Reports belong to the active shift. A radio call never
-- grants custody, signs the pickup, starts the clock or moves a vehicle.
SuncoastSightings={}
local S=SuncoastSightings

local function changed(j)
    j.signalSeq=(j.signalSeq or 0)+1
end

function S.view(s,r,me,row)
    local j=r.job
    local solo=#r.members==1
    local driver=not solo and me.role=="driver"
    s.bay=nil;s.turn=nil;s.cleared=j.cleared;s.pinned=j.pinned;s.hint=j.hints>0
    s.sighting={solo=solo,reported=j.readback~=nil,caller=j.caller}
    if not solo and not driver and not j.pinned then s.radioDesk=r.bay end
    if j.pinned then
        s.objective="Rear lot · 27. Check the empty car on foot at red."
    elseif solo then
        s.objective="Airport overflow · Match the file on foot at red."
    elseif driver then
        s.objective=if j.readback then "Plate sent. Stay beside the car or check the shared file."
            else "Airport overflow · Walk to red and radio the plate."
    else
        s.objective=if j.readback then "Driver reports 27. Call the match at blue."
            else "Compare the sightings at blue or open the shared file."
    end
    if not j.pinned and not (driver and j.readback) then
        if not j.cleared then row("photo","Check painted plane · 72") end
        row("pin","Call rear lot · 27",if not driver and not solo then "primary" else nil)
    end
    if driver and not j.pinned and not j.readback then
        row("radioPlate","Radio plate to spotter","primary")
    else
        row("inspect",if j.readback then "Compare with shared file" else "Check plate on foot",
            if j.pinned or driver or solo then "primary" else nil)
    end
    if not s.hint then row("hint","Ask Mari for a hint") end
end

-- The same checks apply to a fresh read, a queued response and pickup.
-- If a second report disagrees about occupancy, wait for another sample.
function S.beside(r,p,field,api)
    local o=field.exact()
    if r.stage~="live" or not o or not field.safeFoot(p) or field.distance(p.pos,o.pos)>8
        or o.riders~=0 or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) then return false end
    for _,q in api.players() do
        if q.zone==0 and q.car and q.car.object==r.object then return false end
    end
    return true
end

local function reader(r,field,api,now)
    local a=r.job.readback
    if not a or a.object~=r.object or now<a.at or now-a.at>=15 then return nil end
    local q=field.live(a.key)
    if not q or q.id~=a.id or not S.beside(r,q,field,api) then return nil end
    return q
end

function S.tick(r,field,api,now,radio)
    local j=r.job
    if not j.readback or reader(r,field,api,now) then return false end
    j.readback=nil;changed(j)
    radio(r,"Dani · Plate check expired. Check the empty car again at red.")
    return true
end

function S.match(r,p,now,credit,change)
    local j=r.job
    j.readback=nil;j.found=now
    credit(j,p.key,"Matched plate 27")
    local call=if j.caller then j.caller.." called the rear lot. " else ""
    change(r,"identified",call.."Ellis · File ends 27. Left door already dented. Sign when ready.")
end

function S.signal(r,p,action,field,api,now,radio,credit,change)
    local j=r.job
    if j.order~=1 or j.transfer or j.phase~="search" or r.stage~="live" or not field.exact() then
        return false,"Check the current assignment at dispatch."
    end
    if action=="radioPlate" then
        if not S.beside(r,p,field,api) then return false,"Stand still on foot within 8 m of the empty assigned car." end
        j.readback={key=p.key,id=p.id,object=r.object,at=now}
        changed(j)
        radio(r,p.name.." · Rear lot, plate ends 27. Can you confirm?")
        return true
    end
    if action=="photo" then
        j.cleared=true;changed(j);credit(j,p.key,"Cleared plate 72")
        radio(r,p.name.." · Painted plane cleared. That plate ends 72. Leave it alone.")
        return true
    end
    if action~="pin" then return false,"Check the shared file." end
    local q=reader(r,field,api,now)
    j.pinned=true;j.caller=p.name;j.readback=nil;changed(j)
    credit(j,p.key,"Pinned the rear lot")
    -- The driver already requested this comparison. The signal alone is
    -- insufficient. Recheck the original reader and the field's assignment.
    if q and q.key~=p.key and field.act(q.id,{"inspect",tostring(r.serial),tostring(r.revision)}) then
        S.match(r,q,now,credit,change)
    else
        radio(r,p.name.." · Rear lot, 27. Check the empty car on foot at red.")
    end
    return true
end
