-- A crew can share a single curb on the way to a public City Guide stop.
-- The server samples the rider once. Only the accepting driver gets the pin.
function CityLift(api)
    local byId={}
    local function current(side)
        local p=player(side.id)
        if p and p.key==side.key then return p end
    end
    local function available(p)
        if not api.free(p) or api.busy(p) then return false end
        if not wanted or not wanted.get then return false end
        local ok,n=pcall(wanted.get,p.id)
        return ok and n==0
    end
    local function pair(p,q)
        if not p or not q or p.key==q.key or not available(p) or not available(q) then return false end
        local a,b=api.crew(p.id),api.crew(q.id)
        return not a.busy and not b.busy and a.partner==q.id and b.partner==p.id
    end
    local function occupied(v)
        return v.trip and not v.trip.closed and not v.trip.done and now()<v.trip.expires
    end
    local function tellBoth(r,line)
        for _,side in {r.rider,r.driver} do
            if current(side) then api.tell(side.id,r.name,line) end
        end
    end
    local function close(r,line)
        if byId[r.rider.id]~=r then return end
        byId[r.rider.id]=nil;byId[r.driver.id]=nil
        local d=current(r.driver)
        if r.accepted and d then
            -- Only release this ride's waypoint, even if the player has
            -- already selected another stop or started a job.
            net.emit(d.id,"places:endRoute",{key=r.pin})
        end
        if line then tellBoth(r,line) end
    end
    local function stop(id)
        local r=byId[id]
        if r then close(r,"Pickup cancelled. No fare.") end
    end
    local function check(r)
        local p,q=current(r.rider),current(r.driver)
        if now()>=r.expires then return close(r,"Pickup expired.") end
        if not pair(p,q) or not api.shop(r.key) or api.session(p).route~=r.key
            or occupied(api.session(p)) or occupied(api.session(q)) then
            return close(r,"Pickup ended. Check your current route.")
        end
        if api.dist(p.pos,r.curb)>25 then return close(r,"Rider left the pickup spot.") end
        return p,q
    end
    local function canAsk(p,v)
        if not v.route or not api.shop(v.route) or occupied(v) or byId[p.id] or not api.foot(p)
            or now()<(v.liftAfter or 0) then return end
        local id=api.crew(p.id).partner
        local q=id and player(id)
        if q and not byId[id] and pair(p,q) and not occupied(api.session(q)) then return q end
    end
    local function info(p,v)
        local r=byId[p.id]
        if r and check(r) then
            local driver=r.driver.id==p.id
            return {token=r.token,name=r.name,driver=driver,accepted=r.accepted}
        end
        local q=canAsk(p,v)
        if not q then return end
        -- Bind the visible choice to this crew and stop. Reopening an old
        -- screen must never request a ride from a replacement partner.
        local a=v.liftChoice
        if not a or a.key~=v.route or a.id~=q.id or a.owner~=q.key or now()>=a.untilTime then
            a={key=v.route,id=q.id,owner=q.key,token=random.token(16),untilTime=now()+60}
            v.liftChoice=a
        end
        return {ask=true,token=a.token,name=api.shop(v.route).name}
    end
    local function act(p,v,data)
        local verb=data.verb
        if verb=="ask" then
            local a=v.liftChoice
            local q=canAsk(p,v)
            if not q or not a or data.token~=a.token or a.id~=q.id or a.owner~=q.key or a.key~=v.route
                or now()>=a.untilTime then return api.tell(p.id,"Pickup unavailable","Stand still and check Places & crew.") end
            v.liftChoice=nil;v.liftAfter=now()+12
            local r={rider={id=p.id,key=p.key},driver={id=q.id,key=q.key},token=random.token(16),
                key=v.route,name=api.shop(v.route).name,expires=now()+60,accepted=false,
                curb={x=p.pos.x,y=p.pos.y,z=p.pos.z}}
            byId[p.id]=r;byId[q.id]=r
            api.tell(p.id,r.name,"Pickup requested. Wait within 25 m of this spot.")
            api.tell(q.id,r.name,"Ride request · City Guide → Places & crew. Accept within 60 s to replace your GPS.")
            return
        end
        local r=byId[p.id]
        if not r or r.token~=data.token or not check(r) then return end
        if verb=="cancel" then return stop(p.id) end
        if p.id~=r.driver.id or r.accepted then return end
        if verb=="pass" then return close(r,"Ride declined. Directions unchanged.") end
        if verb~="drive" then return end
        if not api.still(p) or (p.car~=false and not (p.car and p.car.driver)) then
            return api.tell(p.id,"Pull over first","Accept on foot or at the wheel while stopped.")
        end
        r.accepted=true;r.expires=now()+300;r.token=random.token(16);r.pin="curb/"..r.token
        api.clear(v)
        net.emit(p.id,"places:route",{kind="curb",key=r.pin,name="Partner pickup",
            x=r.curb.x,y=r.curb.y,z=r.curb.z})
        api.tell(r.rider.id,r.name,"Your ride is on the way. Wait by the curb.")
    end
    local function advance(r)
        local p,q=check(r)
        if not p or not r.accepted then return end
        local car=q.car
        local id=car and car.driver and car.object
        local o=type(id)=="number" and object(id)
        if not o or o.kind~="vehicle" or o.zone~=0 or o.id~=id or type(o.quiet)~="number"
            or not (o.quiet>=0 and o.quiet<=2) or api.dist(o.pos,r.curb)>20
            or api.dist(o.pos,q.pos)>7 or not api.still(q) then
            r.boarded=nil;return
        end
        if r.arrived~=id then
            r.arrived=id
            api.tell(p.id,r.name,"Your ride is here. Get in as a passenger.")
            api.tell(q.id,r.name,"Stay parked until your partner is seated.")
        end
        if not p.car or p.car.driver~=false or p.car.object~=id or api.dist(o.pos,p.pos)>7 then
            r.boarded=nil;return
        end
        -- Two consecutive observations protect against transient seat replication.
        if r.boarded~=id then r.boarded=id;return end
        close(r)
        api.depart(p,q,api.shop(r.key))
    end
    local function tick()
        for id,r in byId do if id==r.rider.id then advance(r) end end
    end
    return {info=info,act=act,tick=tick,stop=stop,active=function(id) return byId[id]~=nil end}
end
