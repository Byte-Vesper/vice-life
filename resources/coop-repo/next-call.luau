-- Same crew, new call. Infer the invitation from the signed return and
-- current connections. Nothing here persists or grants a right to a car.
SuncoastNext={}
local C=SuncoastNext

function C.partner(p,r,latest,field,owners,sunday)
    local slip=latest[p.key]
    if not slip or slip.host~=p.key or slip.transfer or slip.order==3 or not slip.lot
        or #slip.shares~=2 or not r or r.host~=p.key or r.stage~="released"
        or not r.job or r.job.phase~="complete" or r.job.transfer or #r.members~=2
        or r.job.order~=slip.order or not field.safeFoot(p) or sunday.busy() then return end
    local key=r.members[2].key
    if key==p.key or latest[key]~=slip or owners.watching(key) or sunday.watching(key) then return end
    local q=field.live(key)
    if not field.safeFoot(q) or field.distance(p.pos,q.pos)>40 then return end
    return q,if slip.order==1 then 2 else 1
end

-- The two completed jobs can use a common short lot. Longer or special
-- routes are just suggestions and must fit the normal Rookie survey limits.
local function point(p)
    if type(p)~="table" then return false end
    for _,k in {"x","y","z"} do
        local x=p[k]
        if type(x)~="number" or not (math.abs(x)<100000) then return false end
    end
    return true
end

function C.check(r,field,lot)
    if not lot or not point(lot.target) or not point(lot.bay) or type(lot.target.heading)~="number"
        or not (math.abs(lot.target.heading)<=360) then return false,"Mark a new pickup and bay." end
    local d=field.distance(lot.target,lot.bay)
    if d<15 or d>80 then return false,"Use a short lot. Mark two spots 15–80 m apart." end
    for _,m in r.members do
        local q=field.live(m.key)
        if not field.safeFoot(q) or field.distance(q.pos,lot.target)>100 then
            return false,"Both stand still on foot within 100 m of the pickup."
        end
    end
    local ok,why=field.clearance(lot.target)
    if not ok then return false,why end
    return field.clearance(lot.bay,nil,true)
end

function C.restore(r,field,slip)
    local lot=slip and slip.lot
    local ok,why=C.check(r,field,lot)
    if not ok then return false,why end
    r.target=Suncoast.copy(lot.target)
    r.bay=Suncoast.copy(lot.bay)
    -- A signal post or a service arch is not a Rookie turn.
    local turn=lot.turn
    if (slip.order==1 or slip.order==2) and point(turn) and field.distance(turn,r.target)>=10
        and field.distance(turn,r.bay)>=10 and field.distance(turn,r.bay)<=250 then
        r.job.turn=Suncoast.copy(turn)
    end
    field.revise()
    return true,"Lot rechecked. Confirm both spots in your game. Both approve at blue. $625 each plus $75 for a fast return, simulated."
end
