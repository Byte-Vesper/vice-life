-- A voluntary meetup around the game's Free Roam shop scene. No shop,
-- amount, inventory, vehicle or wanted state is written. All state is per run.
function CityGetaway(api)
    local active,byKey,recaps={},{},{}
    local hornCooldown,signalLife=8,30
    local function live(side)
        local p=player(side.id)
        if p and p.key==side.key and api.free(p) and api.point(p.pos) then return p end
    end
    local function stars(p)
        if not wanted or not wanted.get then return end
        local ok,n=pcall(wanted.get,p.id)
        if ok and type(n)=="number" and n%1==0 and n>=0 and n<=6 then return n end
    end
    local function available(p)
        return p and api.free(p) and api.point(p.pos) and not api.busy(p)
    end
    local function ready(p,q)
        return available(p) and available(q) and p.key~=q.key and api.foot(p) and api.foot(q)
            and api.dist(p.pos,q.pos)<=4 and stars(p)==0 and stars(q)==0
    end
    local function vehicle(p)
        if not p or not p.car or not p.car.driver or type(p.car.object)~="number" then return end
        local o=object(p.car.object)
        if o and o.id==p.car.object and o.zone==0 and o.kind=="vehicle" and api.point(o.pos)
            and type(o.quiet)=="number" and o.quiet>=0 and o.quiet<=2 and api.dist(o.pos,p.pos)<=7 then return o.id end
    end
    local function tell(p,title,line)
        api.tell(p.id,title,line)
    end
    local function send(g,side,line,pin,again)
        -- Clear the local prompt filter even after death or leaving Free Roam.
        -- A replacement connection with the same numeric ID gets no cue.
        local p=player(side.id)
        if not p or p.key~=side.key then return end
        if g.phase~="closed" and g.phase~="done" and not api.free(p) then return end
        net.emit(p.id,"getaway:cue",{token=g.id,phase=g.phase,runner=g.runner.id,driver=g.driver.id,
            line=line,pin=pin,force=again==true,manual=g.manual==true})
    end
    local function message(g,side)
        local runner=side==g.runner
        if g.phase=="invite" then
            return if runner then "Waiting for a driver. Meet back here after the run." else "Face your friend to accept. This is the regroup spot."
        elseif g.phase=="out" then
            return if runner then "Choose a shop at least 150 m away. Use the game’s own interactions." else "Take the wheel and wait outside the shop. Tap the horn to signal."
        elseif g.phase=="pickup" then
            if g.met then return "Together at pickup. Both leave the shop area. Keep the driver at the wheel." end
            return if runner then "Meet your driver within 15 m. You can take a second car." else "Wait at the shop in the driver’s seat. Meet within 15 m."
        elseif g.phase=="escape" then
            return if g.missing then "Waiting for both wanted readings." elseif g.heat and g.heat>0 then "Lose the stars together. Highest reported level "..g.heat.."."
                else "Both move 75 m from the shop. Stay clear of stars for six seconds."
        elseif g.phase=="return" then
            return "Meet back at the starting point. Both step out within 12 m."
        else return "Hold together on foot for four seconds." end
    end
    local function show(g,side,again)
        local pin
        if (g.phase=="pickup" or g.phase=="out" and g.signalExpires and now()<g.signalExpires) and side==g.runner then pin=g.pickup
        elseif g.phase=="return" or g.phase=="together" then pin=g.home end
        send(g,side,message(g,side),pin,again)
    end
    local function change(g,phase)
        g.phase=phase;g.hold=nil
        show(g,g.runner);show(g,g.driver)
    end
    local function finish(g,line,complete)
        if not active[g.id] then return end
        active[g.id]=nil;g.phase=if complete then "done" else "closed"
        for _,side in {g.runner,g.driver} do
            byKey[side.key]=nil
            send(g,side,line)
            if complete and live(side) then recaps[side.id]={key=side.key,line=line} end
        end
    end
    local function pair(g)
        local a,b=live(g.runner),live(g.driver)
        if not available(a) or not available(b) then return end
        return a,b
    end
    local function member(p)
        local g=p and byKey[p.key]
        if g and (g.runner.id==p.id or g.driver.id==p.id) then return g end
    end
    local function sideFor(g,p) return if g.runner.id==p.id then g.runner else g.driver end
    local function consent(p,q,choice,stamp)
        local g=member(p)
        if choice=="invite" then
            if g or not ready(p,q) or byKey[p.key] or byKey[q.key] then return end
            g={id=random.token(16),runner={id=p.id,key=p.key},driver={id=q.id,key=q.key},deadline=now()+60}
            active[g.id]=g;byKey[p.key]=g;byKey[q.key]=g
            change(g,"invite")
            return
        end
        if not g or g.phase~="invite" or g.id~=stamp or member(q)~=g or p.id==q.id then return end
        if choice=="cancel" then return finish(g,"Getaway invitation closed.") end
        if choice~="accept" or p.id~=g.driver.id or now()>=g.deadline or not ready(p,q) then return end
        g.home=table.clone(q.pos)
        g.started=now();g.deadline=now()+900
        change(g,"out")
    end
    local function away(g,a)
        return api.dist(a.pos,g.home,true)>=150
    end
    local function pickup(g,p,manual)
        if g.phase~="out" or now()>=g.deadline then return end
        local a,b=pair(g)
        if not a or not away(g,a) or api.dist(a.pos,b.pos)>120 then
            if manual then tell(p,"Getaway","Move 150 m from the meetup and bring the driver within 120 m.") end
            return
        end
        if manual and p.id~=g.runner.id then return end
        g.scene=table.clone(a.pos);g.pickup=table.clone(b.pos);g.manual=manual
        g.deadline=now()+600
        change(g,"pickup")
    end
    -- A nearby client can report only the invitation token. Never relay shop
    -- data or use an untrusted observation as evidence of loot or payment.
    if net.limit then net.limit("getaway:seen",3,2000);net.limit("getaway:signal",3,2000) end
    net.on("getaway:seen",function(id,token)
        local p=player(id);local g=member(p)
        if not g or g.id~=token then return end
        pickup(g,p,false)
    end)
    net.on("getaway:signal",function(id,token)
        local g=member(player(id))
        if not g or token~=g.id or id~=g.driver.id or (g.phase~="out" and g.phase~="pickup")
            or now()<(g.signalAt or 0) then return end
        local a,b=pair(g)
        if not a or not vehicle(b) or api.dist(a.pos,b.pos)>120 or not away(g,a) then return end
        g.signalAt=now()+hornCooldown;g.signalExpires=now()+signalLife
        g.pickup=table.clone(b.pos)
        send(g,g.runner,"Your driver is here. Look for the pickup pin.",g.pickup)
        send(g,g.driver,"Pickup position sent.")
    end)
    local function update(g,t)
        local a,b=pair(g)
        if not a then return finish(g,"Crew unavailable. Getaway closed.") end
        if t>=g.deadline then return finish(g,"Getaway timed out. The game keeps control of your stars.") end
        local gap=g.sample and t-g.sample>2
        g.sample=t
        if g.phase=="invite" then return end
        if g.phase=="out" then
            if g.pickup and g.signalExpires and t>=g.signalExpires then
                g.pickup=nil
                show(g,g.runner)
            end
            return
        end
        local left,right=stars(a),stars(b)
        local unknown=left==nil or right==nil
        local heat=if unknown then nil else math.max(left,right)
        if heat then g.peak=math.max(g.peak or 0,heat) end
        if g.phase=="pickup" then
            local carId=vehicle(b)
            -- A car parked against the shop wall can be close to the person
            -- inside. Keep the horn and pickup pin until both pull away.
            if g.met and carId~=g.met then
                g.met=nil;g.pickup=table.clone(b.pos)
                change(g,"pickup")
            end
            if not g.met and carId and api.dist(a.pos,b.pos)<=15 and api.dist(g.scene,b.pos,true)<=125 then
                g.met=carId
                change(g,"pickup")
            end
            if g.met and api.dist(a.pos,g.scene,true)>=20 and api.dist(b.pos,g.scene,true)>=20 then
                g.missing=unknown;g.heat=heat
                change(g,"escape")
            end
            return
        end
        local changed=unknown~=g.missing or heat~=g.heat
        g.missing=unknown;g.heat=heat
        if unknown or heat>0 then
            g.hold=nil
            if g.phase~="escape" or changed then change(g,"escape") end
            return
        end
        if gap then g.hold=nil end
        if g.phase=="escape" then
            if changed then change(g,"escape") end
            if api.dist(a.pos,g.scene,true)<75 or api.dist(b.pos,g.scene,true)<75 then g.hold=nil;return end
            g.hold=g.hold or t
            if t-g.hold>=6 then change(g,"return") end
            return
        end
        local home=api.foot(a) and api.foot(b) and api.dist(a.pos,g.home)<=12 and api.dist(b.pos,g.home)<=12
        if not home then
            if g.phase=="together" then change(g,"return") end
            return
        end
        if g.phase~="together" then change(g,"together") end
        g.hold=g.hold or t
        if t-g.hold>=4 then
            local elapsed=math.floor(t-g.started)
            local label=if g.manual then "Manual meetup" else "Crew reunited"
            finish(g,string.format("%s · %d:%02d · Peak %d stars · No Vice Life payout",label,math.floor(elapsed/60),elapsed%60,g.peak or 0),true)
        end
    end
    set_interval(950,function() local t=now();for _,g in active do update(g,t) end end)
    on("player_left",function(p)
        recaps[p.id]=nil
        local g=member(p)
        if g then finish(g,"Partner disconnected. Getaway closed.") end
    end)
    on("resource_stopping",function()
        for _,g in active do finish(g,"City Guide stopped. Getaway closed.") end
    end)
    register_command("getaway",function(id,args)
        local p=player(id)
        if not p then return end
        local g=member(p)
        local verb=args and args[1]
        if not g then
            local old=recaps[id]
            return tell(p,"Getaway",if old and old.key==p.key then old.line else "Face a friend at your regroup spot and choose Plan a getaway.")
        end
        if verb=="cancel" then return finish(g,"Getaway cancelled. No Vice Life payout.") end
        if verb=="go" and g.phase=="out" and p.id==g.runner.id then return pickup(g,p,true) end
        show(g,sideFor(g,p),verb=="gps")
    end,{help="Private crew directions, manual pickup or leave",usage="/getaway [gps|go|cancel]"})
    return {member=member,ready=ready,pick=consent}
end
