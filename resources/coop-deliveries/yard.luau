-- Southside dispatch owns one bag. The crew retains its own car throughout.
PartsYard={}
-- Parts kit candidate from Kerosene's stock list, prop_am_com_bag_firstaid_01a.
-- The raw player duffle is limp without the game's stolen-goods task.
local BAG="b3d251bab367eb1b"
local function point(v)
    if type(v)~="table" then return false end
    for _,k in {"x","y","z"} do
        if type(v[k])~="number" or not (math.abs(v[k])<100000) then return false end
    end
    return true
end
local function dist(a,b,flat)
    if not point(a) or not point(b) then return math.huge end
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(if flat then 0 else (a.z-b.z)^2))
end
local function still(p)
    return p and dist(p.velocity,{x=0,y=0,z=0})<=0.45
end
local function present(p)
    return p and p.key and p.zone==0 and point(p.pos) and (p.health==nil or p.health>0)
end
local function foot(p)
    return present(p) and p.car==false and still(p)
end
local function try(t,k,...)
    if not t or type(t[k])~="function" then return nil end
    local ok,v=pcall(t[k],...)
    if ok then return v end
end
local function make(t,k,...)
    local id=try(t,k,...)
    if type(id)=="number" and id>0 then return id end
    print("coop: yard "..k.." unavailable")
    return nil
end
local function clerk(pt,receiver)
    return make(npc,"create",{model=if receiver then "da82f898af0d7473" else "6f3265ba09a9ff12",
        name=if receiver then "Ellis" else "Mari",x=pt.x,y=pt.y,z=pt.z,heading=pt.heading,
        zone=0,invincible=true,frozen=true,interact=if receiver then "Ellis - Hand over the parts" else "Mari - Parts run for two"})
end
local function erase(t,k,id)
    if id then try(t,k,id) end
end

function PartsYard.new(api)
    local self={}
    local origin,drop
    for _,pt in COOP.stops do
        if pt.name=="Southside Xero" then origin=pt elseif pt.name=="Tequesta" then drop=pt end
    end
    if not origin or not drop then return nil end
    local site,loading,mari,recovery,desk,active
    local initialized,writing=false,false
    local say,tell=api.say,api.tell
    local function mapSite(id,pin)
        local pt=site or origin
        net.emit(id,"coop:yard",{x=pt.x,y=pt.y,z=pt.z,label=if site then "Suncoast • Southside" else "Southside Xero • Yard site",pin=pin==true,open=site~=nil})
    end
    local function hands(r,runner)
        r.lift=nil
        erase(prop,"remove",r.bag);r.bag=nil
        erase(props,"detach",r.heldBag);r.heldBag=nil
        if runner then r.heldBag=make(props,"attach",runner,BAG,"right_hand",{x=0.04},{y=90}) end
    end
    local function ground(r)
        r.bag=make(prop,"place",{model="0x"..BAG,x=loading.x,y=loading.y,z=loading.z,
            zone=0,solid=false,frozen=true,interact="Pick up the parts bag",data={job=r.id}})
    end
    local function gesture(src,action,pt,hold)
        -- Only a direction and an action. Never ask the runner to grant custody.
        local runner=player(src)
        local heading
        if runner and point(runner.pos) and pt and dist(runner.pos,pt,true)>0.15 then
            heading=math.deg(math.atan2(runner.pos.x-pt.x,pt.y-runner.pos.y))%360
        end
        pcall(net.emit,src,"coop:gesture",{action=action,heading=heading,hold=hold})
    end
    local function lift(r,src,valid)
        gesture(src,"pick",loading)
        -- Disarm the prompt now. Leave the kit in place for the reach, then
        -- exchange the two visual handles. A quick load/seat/clear retires this token.
        local token={}
        r.lift=token
        local function finish()
            if r.lift~=token then return end
            local p=player(src)
            local eligible=present(p) and now()<=(r.expires or r.untilTime) and valid(p) and p.car==false
            hands(r,if eligible then src else nil)
        end
        if not (r.bag and set_timeout and try(prop,"set",r.bag,{interact=false})
            and pcall(set_timeout,780,finish)) then finish() end
    end
    -- One optional fitting at the idle yard. It has no crew, job or receipt.
    local sample
    local function endSample()
        if not sample then return end
        hands(sample,nil);sample=nil
    end
    local function sampleBag(p)
        if not site or not initialized or writing or active or not foot(p) or dist(p.pos,site)>6 then
            return say(p.id,"Stand on foot by Mari when the parts bay is free.")
        end
        if sample then return say(p.id,"A practice bag is already out. It clears shortly.") end
        local s={id="sample",owner=p.id,key=p.key,untilTime=now()+30}
        sample=s
        local function watch()
            if sample~=s then return end
            local who,crew=player(s.owner),api.crew(s.owner)
            if (crew and crew.run) or now()>=s.untilTime or not present(who) or who.key~=s.key or who.car~=false or dist(who.pos,site)>16
                or not pcall(set_timeout,400,watch) then endSample() end
        end
        watch()
        if not sample then return say(p.id,"Practice unavailable.") end
        ground(s)
        if not s.bag then endSample();return say(p.id,"Practice bag unavailable.") end
        say(p.id,"Practice · Pick up the bag beside Mari within 30 seconds. It clears after 8 seconds. No job or pay.")
    end
    local function trySample(src)
        local s,p,crew=sample,player(src),api.crew(src)
        if crew and crew.run then return end
        if not s or s.owner~=src or not foot(p) or p.key~=s.key or s.taken or now()>=s.untilTime then return end
        if dist(p.pos,loading)>3 then return say(src,"Move closer to the practice bag beside Mari.") end
        s.taken=true;s.untilTime=now()+8
        lift(s,src,function(who) return sample==s and who.key==s.key and dist(who.pos,site)<=16 end)
    end
    local function activate(pt)
        endSample()
        erase(target,"remove",recovery);erase(target,"remove",desk);erase(npc,"remove",mari)
        site={x=pt.x,y=pt.y,z=pt.z,heading=pt.heading,name="Southside"}
        local turn=math.rad(pt.heading)
        loading={name="Parts bag",x=pt.x+3*math.cos(turn),y=pt.y+3*math.sin(turn),z=pt.z}
        mari=clerk(site,false)
        recovery,desk=nil,nil
        if mari then
            recovery=make(target,"add",{kind="npc",npc=mari,label="Browse Suncoast calls",bucket=0,distance=3})
            desk=make(target,"add",{kind="npc",npc=mari,label="Crew and delivery receipts",bucket=0,distance=3})
        end
        for _,p in players() do mapSite(p.id,false) end
        print("coop: Southside site loaded, dispatcher="..tostring(mari~=nil))
    end
    local function allowed(pt)
        return point(pt) and type(pt.heading)=="number" and pt.heading>=0 and pt.heading<=360
            and dist(pt,origin,true)<=90 and dist(pt,drop,true)>=COOP.min_trip and dist(pt,drop,true)<=COOP.max_trip
    end
    local function failed()
        initialized=false;writing=false
        print("coop: yard site storage unavailable. Ordinary deliveries remain separate.")
    end
    -- A separate row keeps the temporary field session out of the payment journal.
    on("resource_started",function()
        local ok=pcall(function()
            db.transaction({"CREATE TABLE IF NOT EXISTS parts_yard(slot INTEGER PRIMARY KEY,payload TEXT NOT NULL)"},function(done,err)
                if not done or err then return failed() end
                local read=pcall(db.one,"SELECT payload FROM parts_yard WHERE slot=?",{1},function(row,problem)
                    if problem then return failed() end
                    if row then
                        local decoded,pt=pcall(json.decode,row.payload)
                        if not decoded or not allowed(pt) then return failed() end
                        activate(pt)
                    end
                    initialized=true
                    if not row then print("coop: Southside awaits one admin visit. Use /yard at Southside Xero.") end
                end)
                if not read then failed() end
            end)
        end)
        if not ok then failed() end
    end)
    on("player_joined",function(p) if site then mapSite(p.id,false) end end)

    net.on("coop:directory",function(id)
        if site and player(id) then mapSite(id,false) end
    end)
    local function commission(p,move)
        if not is_admin(p.id) then return say(p.id,"The host opens or moves the yard.") end
        if not initialized or writing or active then return say(p.id,"Wait for site storage and an empty loading bay.") end
        if site and not move then return say(p.id,"The yard is already open. Use /yard for directions.") end
        if not foot(p) then return say(p.id,"Stand still on foot in Free Roam.") end
        local pt={x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading}
        if not allowed(pt) then return say(p.id,"Choose flat paving within 90 m of Southside Xero. Use /yard.") end
        local key,id=p.key,p.id
        writing=true
        local ok=pcall(function()
            db.transaction({{query="INSERT INTO parts_yard(slot,payload) VALUES(1,?) ON CONFLICT(slot) DO UPDATE SET payload=excluded.payload",values={json.encode(pt)}}},function(done,err)
                writing=false
                if not done or err then return failed() end
                activate(pt)
                local who=player(id)
                if who and who.key==key then say(id,"Yard saved. Step away, then face Mari. Leave her right side clear for the bag.") end
            end)
        end)
        if not ok then failed() end
    end
    local function park(driver,r,atDrop)
        if not present(driver) or not still(driver) or not driver.car or not driver.car.driver then return end
        local id=driver.car.object
        if type(id)~="number" or id<=0 or (r.truck and r.truck~=id) then return end
        local o=object(id)
        if not o or o.id~=id or o.kind~="vehicle" or o.zone~=0 or not point(o.pos)
            or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) or not o.riders or o.riders<1
            or type(o.model)~="string" or (r.model and r.model~=o.model)
            or dist(o.pos,driver.pos)>6 or dist(o.pos,if atDrop then drop else site,atDrop)>(if atDrop then 25 else 18) then return end
        return o
    end
    local function unhook(r)
        erase(target,"remove",r.handle)
        r.handle=nil
    end
    function self.clear(c)
        if active~=c then return end
        local r=c.run
        active=nil
        unhook(r);hands(r,nil)
        erase(npc,"remove",r.ellis);r.ellis=nil
    end
    local function hook(c,action)
        local r=c.run
        unhook(r)
        r.handle=make(target,"add",{kind="car",car=r.truck,label=action,bucket=0,distance=4,
            can_see={c.ids[2]},data={job=r.id,phase=r.phase}})
    end
    -- Heading is north at zero and increases counter-clockwise. A missing
    -- heading disables hands-free transfer, never the original car target.
    local function rear(o)
        if not o or type(o.heading)~="number" or not (o.heading>=0 and o.heading<=360) then return end
        local t=math.rad(o.heading)
        return {x=o.pos.x+2.7*math.sin(t),y=o.pos.y-2.7*math.cos(t),z=o.pos.z}
    end
    local function resetHold(r)
        r.since=nil;r.origin=nil;r.anchor=nil
    end
    local function stage(c,phase)
        local r=c.run
        resetHold(r)
        r.phase=phase
        if phase=="load" then
            hook(c,"Load the parts bag")
            -- The runner can head for the car as soon as the pickup is accepted.
            local o=park(player(c.ids[1]),r,false)
            local pt=rear(o) or (o and table.clone(o.pos))
            if pt then pt.name="Crew car";api.mark(c,pt,"Load") end
        elseif phase=="drive" then
            unhook(r)
            r.stage="delivery";r.started=now()
            r.expires=now()+r.length/COOP.slowest+COOP.grace
            api.mark(c,drop,"Parts run")
        elseif phase=="unload" then
            hook(c,"Take the bag to Ellis")
        elseif phase=="give" then
            unhook(r)
            api.mark(c,r.counter,"Handoff",true)
        end
        api.progress(c)
    end
    function self.begin(c)
        local r=c.run
        endSample()
        active=c
        r.field=true;r.phase="collect";r.length=dist(site,drop,true)
        ground(r)
        api.mark(c,loading,"Southside",true)
        -- Both players get the same fee and their own objective on the HUD.
        api.progress(c)
    end
    local function road(c)
        if not c or active~=c then return false end
        local r=c.run
        return api.available() and active==c and api.valid(c) and r and r.field and now()<=r.expires
            and present(player(c.ids[1])) and present(player(c.ids[2]))
    end
    local function collect(c,src)
        if not road(c) then return end
        local r=c.run
        if src~=c.ids[2] then return say(src,"Stay in the driver seat. Your partner handles the bag.") end
        local runner,driver=player(src),player(c.ids[1])
        if not foot(runner) then return say(src,"Stop on foot beside the bag.") end
        if dist(runner.pos,loading)>3 then return say(src,"The bag is beside Mari. Stand within 3 m.") end
        local car=park(driver,r,false)
        if not car then return say(src,"Your driver must park a shared car within 18 m of Mari and stay at the wheel.") end
        r.truck=car.id;r.model=car.model
        stage(c,"load")
        lift(r,src,function(who)
            if active~=c or c.run~=r or not api.valid(c) or r.phase~="load" or r.recover then return false end
            -- A quick seat entry can fall entirely between the one-second polls.
            if who.car then
                r.recover=true;resetHold(r);unhook(r)
                api.progress(c)
                return false
            end
            return true
        end)
    end

    local function handleCar(c,src,fromHold)
        if not road(c) or src~=c.ids[2] then return end
        local r=c.run
        if r.recover then return say(src,"Step out beside the parked car to get the bag back.") end
        local runner,driver=player(src),player(c.ids[1])
        local o=park(driver,r,r.stage=="delivery")
        if not foot(runner) or not o or dist(runner.pos,o.pos)>4.5 then
            return say(src,"Stand beside the original car with your driver parked at the stop.")
        end
        if r.phase=="load" then
            hands(r,nil)
            stage(c,"drive")
            -- Send a manual interaction after the new route clears the old pose.
            if not fromHold then gesture(src,"load",o.pos) end
        elseif r.phase=="unload" then
            -- Use the runner's street level, never the map's display altitude.
            -- Stand on the pavement side of the car so the customer faces the door.
            local d=dist(runner.pos,o.pos,true)
            if d<1 then return say(src,"Step to the pavement side of the car.") end
            if not r.parked or dist(o.pos,r.parked)>1 then return say(src,"Hold still until the car settles again.") end
            local x,y=(runner.pos.x-o.pos.x)/d,(runner.pos.y-o.pos.y)/d
            r.counter={name="Ellis",x=runner.pos.x+x*3.6,y=runner.pos.y+y*3.6,z=runner.pos.z,
                heading=math.deg(math.atan2(x,-y))%360}
            r.ellis=clerk(r.counter,true)
            hands(r,src)
            stage(c,"give")
            if not fromHold then gesture(src,"unload",o.pos) end
        end
    end
    local function give(c,src)
        if not road(c) or src~=c.ids[2] then return end
        local r=c.run
        local runner=player(src)
        local car=park(player(c.ids[1]),r,true)
        if r.recover or r.phase~="give" or not foot(runner) or dist(runner.pos,r.counter)>2.75 or not car
            or dist(car.pos,r.counter)>12 or now()-r.started<r.length/COOP.fastest then
            return say(src,"Stand by Ellis with your driver parked in the original car near the pin.")
        end
        gesture(src,"give",r.counter)
        -- The existing payout removes the run before queuing either wallet request.
        api.pay(c,r)
    end
    local function dispatch(src)
        local p=player(src)
        if not site or writing or not initialized or not foot(p) or dist(p.pos,site)>3 then
            return say(src,"Meet Mari on foot at Southside. Use /yard to find her.")
        end
        local c=api.crew(src)
        if c and c.run then return say(src,"Finish your current delivery before taking another.") end
        if active then return say(src,"Another crew is on the parts run. Regular deliveries are open.") end
        if not c then
            local invite=api.invite(src)
            local host=invite and player(invite.from)
            if host and host.key==invite.key and invite.target==p.key and invite.expires>=now()
                and foot(host) and dist(host.pos,site)<=18 then
                return api.command(src,{"accept"},true)
            end
            local other
            for _,who in players() do
                if who.id~=src and who.key~=p.key and not api.crew(who.id) and foot(who) and dist(who.pos,site)<=18 then
                    if other then return net.emit(src,"coop:open",{}) end
                    other=who
                end
            end
            if not other then return say(src,"Bring a free partner on foot within 18 m, or use /deliveries to invite one.") end
            local waiting=api.invite(other.id)
            if waiting and waiting.from~=src and waiting.expires>=now() then return say(src,"Your partner already has an invitation.") end
            return api.command(src,{"invite",tostring(other.id)},true)
        end
        if not api.valid(c) or src~=c.ids[1] then return say(src,"Your crew leader takes the call from Mari.") end
        local partner=player(c.ids[2])
        if not foot(partner) or dist(partner.pos,site)>18 then return say(src,"Bring your partner within 18 m on foot.") end
        local metres=dist(site,drop,true)
        api.start(c,src,{from=site,to=drop,cargo="Fuel pump",pay=math.floor(COOP.base+COOP.per_km*metres/1000)})
    end
    function self.tick(c)
        local r=c.run
        if not road(c) then return api.stop(c,"Parts run ended. Return to Free Roam together. No payment.") end
        local driver,runner=player(c.ids[1]),player(c.ids[2])
        if r.truck then
            local obj=object(r.truck)
            if not obj or obj.kind~="vehicle" or obj.zone~=0 or obj.model~=r.model then
                return api.stop(c,"The original car is unavailable. Delivery cancelled without payment.")
            end
        end
        if r.phase=="load" or r.phase=="give" then
            if runner.car and not r.recover then
                -- A seat key can also select the vehicle. The bag stays at the
                -- stop. Never let a seated runner skip loading or the handoff.
                r.recover=true
                resetHold(r);hands(r,nil);unhook(r)
            end
            if r.recover then
                local car=park(driver,r,r.stage=="delivery")
                if not foot(runner) or not car or dist(runner.pos,car.pos)>4.5 then
                    return api.progress(c)
                end
                r.recover=nil;hands(r,runner.id)
                if r.phase=="load" then hook(c,"Load the parts bag") end
                return api.progress(c)
            end
        end
        if r.phase=="drive" or r.phase=="unload" then
            -- A destination press alone cannot complete a route. Observe the driver
            -- and original vehicle together on the road before accepting a stop.
            if driver.car and driver.car.driver and driver.car.object==r.truck then
                local o=object(r.truck)
                if point(o.pos) and dist(driver.pos,o.pos)<=6 and type(o.quiet)=="number" and o.quiet>=0 and o.quiet<=2
                    and dist(o.pos,site,true)>65 and dist(o.pos,drop,true)>65 then r.travelled=true end
            end
            local car=park(driver,r,true)
            local eligible=car and r.travelled and now()-r.started>=r.length/COOP.fastest
            if eligible and r.parked and dist(car.pos,r.parked)<=1 then
                if r.phase=="drive" then return stage(c,"unload") end
            else
                r.parked=if eligible then table.clone(car.pos) else nil
                if r.phase=="unload" then unhook(r);resetHold(r);r.phase="drive" end
            end
        end
        if r.phase=="load" or r.phase=="unload" then
            local o=park(driver,r,r.phase=="unload")
            local at=rear(o)
            if not at or not foot(runner) or dist(at,runner.pos,true)>1.55
                or dist(runner.pos,o.pos)>4.5 or math.abs(at.z-runner.pos.z)>1.9
                or dist(runner.pos,o.pos,true)<1 then
                resetHold(r)
            elseif not r.since or dist(o.pos,r.origin)>0.35 or dist(at,r.anchor)>0.45 then
                r.since=now();r.origin=table.clone(o.pos);r.anchor=at
                gesture(runner.id,r.phase,o.pos,true)
            elseif now()-r.since>=2 then
                resetHold(r)
                return handleCar(c,runner.id,true)
            end
        end
        api.progress(c)
    end
    function self.focus(c,id)
        local r=c.run
        if r.recover then return nil end
        if r.phase=="load" or r.phase=="unload" then
            local pt=rear(park(player(c.ids[1]),r,r.phase=="unload"))
            if pt and id==c.ids[2] then
                pt.text=if r.phase=="load" then "Load here" else "Unload here"
                return pt
            end
        end
    end
    function self.hint(c,id)
        local r=c.run
        local driver=id==c.ids[1]
        local car=park(player(c.ids[1]),r,r.stage=="delivery")
        if r.recover then
            return if driver then "Park at the stop so your partner can get the bag back." else "Step out beside the parked car to recover the bag."
        end
        if r.since then return if driver then "Hold the car still." else "Stay by the trunk." end
        if r.phase=="collect" then
            if not car then return if driver then "Park within 18 m of Mari. Stay at the wheel." else "Wait by the bag while your driver parks." end
            return if driver then "Stay parked while your partner collects the bag." else "Face the bag beside Mari and pick it up."
        elseif r.phase=="load" then
            if not car then return "Bring the same car back to Mari and park." end
            if driver then return "Hold here while your partner loads the car." end
            return if rear(car) then "Stand behind the car for 2 seconds to load." else "Aim at the car · Left Alt or LB + Y · Load bag"
        elseif r.phase=="drive" then
            if not r.travelled and dist(player(c.ids[1]).pos,drop,true)<65 then return "Drive the original car 80 m out, then return." end
            if car then return "Stay parked. Checking the delivery car." end
            return if driver then "Park within 25 m. Leave room behind the car." else "Meet your driver at the pin and step out."
        elseif r.phase=="unload" then
            if driver then return "Stay at the wheel. Leave room behind the car." end
            return if rear(car) then "Stand behind the car for 2 seconds to unload." else "Aim at the car · Left Alt or LB + Y · Unload"
        end
        return if driver then "Stay parked beside Ellis for the handoff." else "Walk the bag to Ellis and hand it over."
    end
    on("npc_interact",function(src,id)
        if not player(src) then return end
        if mari and id==mari then return dispatch(src) end
        local c=api.crew(src)
        if c and c==active and id and c.run.ellis==id then give(c,src) end
    end)
    on("prop_interact",function(src,id,data)
        if sample and id and id==sample.bag and data and data.job==sample.id then return trySample(src) end
        local c=api.crew(src)
        if c and active==c and id and c.run.bag==id and c.run.phase=="collect" and data and data.job==c.run.id then collect(c,src) end
    end)
    on("target_selected",function(src,id,what,data)
        if not id or not what then return end
        if mari and (id==recovery or id==desk) and what.kind=="npc" and what.npc==mari then
            local p=player(src)
            if foot(p) and dist(p.pos,site)<=3 then
                net.emit(src,if id==desk then "coop:open" else "coop:recovery",{})
            end
            return
        end
        local c=api.crew(src)
        local r=c and c.run
        if active==c and r and r.handle==id and what.kind=="car" and what.car==r.truck
            and data and data.job==r.id and data.phase==r.phase then handleCar(c,src) end
    end)
    register_command("yard",function(src,args)
        if src<=0 then return print("coop: yard ready="..tostring(initialized).." open="..tostring(site~=nil).." active="..tostring(active~=nil)) end
        local p=player(src)
        if not present(p) then return say(src,"Visit Southside in Free Roam.") end
        local v=args[1]
        if v=="open" or v=="move" then return commission(p,v=="move") end
        local c=api.crew(src)
        if v=="sample" then
            if c and c.run then return say(src,"Finish your delivery before trying the practice bag.") end
            return sampleBag(p)
        end
        if v=="use" then
            if sample and sample.owner==src and not sample.taken and not (c and c.run) then return trySample(src) end
            if not c or not c.run then return dispatch(src) end
            if not road(c) then return say(src,"Use /coop status for this delivery.") end
            local phase=c.run.phase
            if phase=="collect" then return collect(c,src) end
            if phase=="load" or phase=="unload" then return handleCar(c,src) end
            if phase=="give" then return give(c,src) end
            return say(src,self.hint(c,src))
        end
        if c and c.run then return api.command(src,{"gps"}) end
        mapSite(src,true)
        if site then return say(src,"Meet Mari on foot with your partner. Bring a shared car. Use /yard use if a prompt is missing.") end
        say(src,if is_admin(src) then "At Southside Xero stand on flat paving, leave 3 m clear on your right, then /yard open once." else "Meet your host at Southside Xero to open dispatch.")
    end,{help="Find the Southside parts run",usage="/yard [use|sample]"})
    on("resource_stopping",function()
        endSample()
        if active then self.clear(active) end
        erase(target,"remove",desk);erase(target,"remove",recovery);erase(npc,"remove",mari)
    end)
    return self
end
