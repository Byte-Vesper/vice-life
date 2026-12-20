local crews, member, invites, cooldown = {}, {}, {}, {}
local receipts = store.get("receipts") or {}
-- Only a refusal observed in this running resource is safe to retry.
-- A stored record recovered after a crash may lag behind a submitted wallet call.
local retryable = {}
local serial = store.get("serial") or 0
local function say(id,text) net.emit(id,"chat:add",{kind="system",text="Co-op: "..text}) end
local function tell(c,text) for _,id in c.ids do if player(id) then say(id,text) end end end
local function distance(a,b) local dx,dy=a.x-b.x,a.y-b.y;return math.sqrt(dx*dx+dy*dy) end
local function balance(id) return call("online","balance",id) end
local function save_receipts() store.set("receipts",receipts) end
local function mark(c,point,label)
    for _,id in c.ids do net.emit(id,"coop:route",if point then {x=point.x,y=point.y,z=point.z,label=label..": "..point.name} else nil) end
end
local function stop(c,text)
    c.run=nil
    for _,key in c.keys do cooldown[key]=now()+COOP.cooldown end
    mark(c,nil,"")
    if text then tell(c,text) end
end
local function valid(c)
    for i,id in c.ids do local p=player(id);if not p or p.key~=c.keys[i] then return false end end
    return true
end
local function claim(id)
    local p=player(id);if not p or not p.key then return end
    local r=receipts[p.key]
    if not r then return say(id,"No delivery payment is waiting.") end
    if r.state~="refused" then
        return say(id,"Delivery #"..r.job..": payment "..r.state..". Check /money. Payments already submitted are never retried automatically.")
    end
    if not retryable[p.key] then return say(id,"This payment needs host review after a restart. It will not be retried automatically.") end
    if type(balance(id))~="number" then return say(id,"Your wallet is unavailable. Try /coop claim shortly.") end
    -- Persist before calling pay. If interrupted here, an uncertain payment is not replayed.
    retryable[p.key]=nil;r.state="sending";save_receipts()
    local ok=call("online","pay",id,r.amount,"Co-op delivery #"..r.job)
    r.state=if ok==true then "submitted" else "refused"
    print("coop delivery #"..r.job..": player #"..id.." payment $"..r.amount.." "..r.state)
    if ok~=true then retryable[p.key]=true end
    save_receipts()
    if ok==true then
        say(id,"$"..r.amount.." payment submitted to your /money wallet. Check /money after it saves.")
    else say(id,"Your $"..r.amount.." payment was refused. It remains available through /coop claim.") end
end
local function payout(c,r)
    -- Finish the job before any wallet call so another tick cannot award it twice.
    stop(c,nil)
    for i,id in c.ids do
        receipts[c.keys[i]]={job=r.id,amount=r.pay,state="refused"}
        retryable[c.keys[i]]=true
    end
    save_receipts()
    tell(c,"Delivery complete! Each crew member earned $"..r.pay..".")
    for _,id in c.ids do claim(id) end
end
local function start(c,src)
    if src~=c.leader then return say(src,"Your crew leader starts the delivery.") end
    if c.run then return say(src,"A delivery is already active. Use /coop status.") end
    if not valid(c) then return say(src,"Your partner is unavailable. Form a new crew.") end
    local a,b=player(c.ids[1]),player(c.ids[2])
    if not a.pos or not b.pos then return say(src,"Waiting for both player positions.") end
    if a.zone~=0 or b.zone~=0 then return say(src,"Meet in the same free-roam session first.") end
    if distance(a.pos,b.pos)>COOP.gather then return say(src,"Meet within "..COOP.gather.." m of one another first.") end
    for i,id in c.ids do
        local r=receipts[c.keys[i]]
        if r and (r.state=="refused" or r.state=="sending") then
            return tell(c,"A crew member has a pending delivery payment. Use /coop claim; uncertain payments need host review.")
        end
        if cooldown[c.keys[i]] and now()<cooldown[c.keys[i]] then return say(src,"Take a short break. Your next run is available shortly.") end
        if type(balance(id))~="number" then return tell(c,"A crew member's wallet is unavailable. Try shortly.") end
    end
    local pickup,closest=nil,math.huge
    for _,pt in COOP.stops do local d=distance(a.pos,pt);if d<closest then pickup,closest=pt,d end end
    local choices={}
    for _,pt in COOP.stops do local d=distance(pickup,pt);if d>=COOP.min_trip and d<=COOP.max_trip then table.insert(choices,pt) end end
    if #choices==0 then return say(src,"No usable delivery route was found.") end
    local destination=choices[math.random(1,#choices)]
    local km=distance(pickup,destination)/1000
    serial+=1;store.set("serial",serial)
    c.run={id=serial,from=pickup,to=destination,stage="pickup",pay=math.floor(COOP.base+COOP.per_km*km),
        expires=now()+COOP.pickup_time,held=nil,arrived=-1,zone=a.zone}
    mark(c,pickup,"Collect together")
    tell(c,"Delivery #"..serial..": collect at "..pickup.name..", then deliver to "..destination.name..". $"..c.run.pay.." EACH. Both must reach each stop together. Share a car or take two vehicles.")
end
register_command("coop",function(src,args)
    if src<=0 then return print("Co-op deliveries: /coop invite <player>, accept, start, status, cancel, leave, claim") end
    local p=player(src);if not p or not p.key then return end
    local verb=args[1] and string.lower(args[1]) or "help"
    local c=member[src] and crews[member[src]]
    if verb=="claim" then return claim(src) end
    if verb=="players" then for _,who in players() do say(src,"#"..who.id.." "..who.name) end;return end
    if verb=="invite" then
        if c then return say(src,"Leave your current crew first.") end
        local name=args[2] and string.lower(table.concat(args," ",2))
        local target=nil
        for _,who in players() do
            if tostring(who.id)==name or string.lower(who.name)==name then
                if target then return say(src,"That name is ambiguous. Use /coop players and invite by ID.") end
                target=who
            end
        end
        if not target or target.id==src or not target.key or target.key==p.key then return say(src,"Use /coop invite <partner name or ID>. Each player needs their own identity. /coop players lists players.") end
        if member[target.id] then return say(src,"That player already has a crew.") end
        invites[target.id]={from=src,key=p.key,target=target.key,expires=now()+60}
        say(src,"Invited "..target.name..". Ask them to use /coop accept within 60 seconds.")
        return say(target.id,p.name.." invited you to a delivery crew. Use /coop accept.")
    end
    if verb=="accept" then
        local invite=invites[src];invites[src]=nil
        local host=invite and player(invite.from)
        if c or not invite or invite.expires<now() or not host or host.key~=invite.key or p.key~=invite.target or member[host.id] then
            return say(src,"There is no available invitation. Ask for a new one.")
        end
        local crew={leader=host.id,ids={host.id,src},keys={host.key,p.key}}
        crews[host.id]=crew;member[host.id]=host.id;member[src]=host.id
        return tell(crew,host.name.." and "..p.name.." are a crew! Meet up, then the leader uses /coop start.")
    end
    if not c then return say(src,"Use /coop invite <partner>, then they use /coop accept. Both get paid for each delivery. /coop claim checks a pending payment.") end
    if verb=="start" then return start(c,src) end
    if verb=="cancel" then if c.run then stop(c,"Delivery cancelled, unpaid. Your crew can start another after a short break.") end;return end
    if verb=="leave" then
        stop(c,"Crew disbanded. Active deliveries are cancelled.")
        for _,id in c.ids do member[id]=nil end
        crews[c.leader]=nil;return
    end
    if c.run then
        local r=c.run;return say(src,r.stage.." at "..(if r.stage=="pickup" then r.from.name else r.to.name).."; $"..r.pay.." each; "..math.max(0,math.ceil(r.expires-now())).." seconds left.")
    end
    say(src,"Crew ready. Leader: /coop start. Anyone: /coop leave.")
end,{help="Two-player delivery jobs: /coop invite <player>, accept, start, status, cancel, leave, claim",usage="/coop <action>"})
set_interval(1000,function()
    for _,c in crews do
        local r=c.run
        if not r then continue end
        if not valid(c) then stop(c,"A crew member left. Delivery cancelled, unpaid.");continue end
        if now()>r.expires then stop(c,"Delivery timed out, unpaid.");continue end
        local point=if r.stage=="pickup" then r.from else r.to
        local count=0
        for _,id in c.ids do
            local p=player(id)
            if p.zone~=r.zone then stop(c,"A crew member changed sessions. Delivery cancelled, unpaid.");break end
            if p.pos and distance(p.pos,point)<=COOP.reach then count+=1 end
        end
        if c.run~=r then continue end
        if count~=r.arrived then r.arrived=count;tell(c,count.."/2 crew members at "..point.name..". Hold together for "..COOP.hold.." seconds.") end
        if count<2 then r.held=nil;continue end
        if not r.held then r.held=now() end
        if now()-r.held<COOP.hold then continue end
        if r.stage=="pickup" then
            r.stage="delivery";r.started=now();r.held=nil;r.arrived=-1
            r.expires=now()+distance(r.from,r.to)/COOP.slowest+COOP.grace
            mark(c,r.to,"Deliver together")
            tell(c,"Collected! Bring the delivery to "..r.to.name.." together. Both earn $"..r.pay..".")
        elseif now()-r.started<distance(r.from,r.to)/COOP.fastest then
            stop(c,"Travel was too fast for a road delivery. Run cancelled, unpaid.")
        else payout(c,r) end
    end
end)
on("player_left",function(p)
    invites[p.id]=nil
    for id,invite in invites do if invite.from==p.id then invites[id]=nil end end
    local c=member[p.id] and crews[member[p.id]]
    if c then
        stop(c,"Your partner disconnected. Delivery cancelled; form a crew again after reconnecting.")
        for _,id in c.ids do member[id]=nil end
        crews[c.leader]=nil
    end
end)
