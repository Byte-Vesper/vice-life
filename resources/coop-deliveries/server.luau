local crews, member, invites, cooldown = {}, {}, {}, {}
local boardReply={}
local yard
local function say(id,text)
    if boardReply[id] then boardReply[id]=text end
    net.emit(id,"chat:add",{kind="system",text="Co-op: "..text}) end
local function tell(c,text) for _,id in c.ids do if player(id) then say(id,text) end end end
local function distance(a,b) local dx,dy=a.x-b.x,a.y-b.y;return math.sqrt(dx*dx+dy*dy) end
local function balance(id) return call("online","balance",id) end
local function mark(c,point,label,ground)
    for _,id in c.ids do net.emit(id,"coop:route",if point then {x=point.x,y=point.y,z=point.z,ground=ground,label=label..": "..point.name} else nil) end
end
local function stop(c,text)
    if yard and c.run and c.run.field then yard.clear(c) end
    c.run=nil
    for _,key in c.keys do cooldown[key]=now()+COOP.cooldown end
    mark(c,nil,"")
    if text then tell(c,text) end
end
local function valid(c)
    for i,id in c.ids do local p=player(id);if not p or p.key~=c.keys[i] then return false end end
    return true
end
-- Optional City Guide integration. Expose no keys, wallet data or route.
if provide then
    provide("city_crew",function(src)
        local c=member[src] and crews[member[src]]
        if not c or not valid(c) then return {busy=false,arrival=true,invited=invites[src]~=nil} end
        local partner=if src==c.ids[1] then c.ids[2] else c.ids[1]
        return {busy=c.run~=nil,partner=partner}
    end)
end
-- A single private SQLite row holds this small server's latest receipt per identity.
-- FasterMP serializes db requests to this database. Persist "sending" BEFORE pay.
-- A crash during a wallet request must never trigger an automatic second payment.
local ready,blocked=false,false
local receipts,serial,busy={},0,{}
local function same(id,key)
    local p=player(id)
    return p and p.key==key and p
end
local function private(id,key,text)
    if same(id,key) then say(id,text) end
end
local function pause(reason)
    if blocked then return end
    blocked=true;ready=false
    print("coop: receipt storage unavailable ("..reason.."). Check the private database before resuming.")
    for _,p in players() do
        say(p.id,"Delivery receipt storage failed. Jobs paused. Check /money and ask the host to review before retrying.")
    end
end
local function save(done)
    if blocked then return end
    local encoded,payload=pcall(json.encode,{schema=1,serial=serial,receipts=receipts})
    if not encoded or type(payload)~="string" then return pause("encode") end
    local scheduled=pcall(function()
        db.transaction({{query="INSERT INTO delivery_book(slot,payload) VALUES(1,?) ON CONFLICT(slot) DO UPDATE SET payload=excluded.payload",values={payload}}},function(ok,err)
            if not ok or err then return pause("unconfirmed write") end
            if not blocked and done then done() end
        end)
    end)
    if not scheduled then pause("queue") end
end
local function validInt(n)
    return type(n)=="number" and n>=0 and n<9007199254740991 and n%1==0
end
local function openBook(row,err)
    if err then return pause("read") end
    if row then
        local ok,book=pcall(json.decode,row.payload)
        if not ok or type(book)~="table" or book.schema~=1 then return pause("invalid book") end
        receipts,serial=book.receipts,book.serial
    else
        -- The old writer may still hold failed writes in RAM. Read its snapshot
        -- once and preserve every uncertain record. Never issue a legacy payment.
        receipts,serial=store.get("receipts") or {},store.get("serial") or 0
    end
    if not validInt(serial) or type(receipts)~="table" then return pause("invalid ledger") end
    local count,review=0,0
    for key,r in receipts do
        if type(key)~="string" or type(r)~="table" or not validInt(r.job) or not validInt(r.amount) or r.amount<1 then return pause("invalid record") end
        serial=math.max(serial,r.job)
        if r.parts~=nil and not validInt(r.parts) then return pause("invalid parts tally") end
        if r.state=="sending" or r.state=="refused" or (not row and r.state~="submitted") then
            r.prior=r.state;r.state="review"
        end
        if r.state~="review" and r.state~="owed" and r.state~="submitted" and r.state~="settled" then return pause("unknown state") end
        count+=1
        if r.state=="review" then
            review+=1
            print("coop: held for review, delivery #"..r.job.." $"..r.amount.." prior "..(r.prior or "unknown"))
        end
    end
    save(function()
        ready=true
        print("coop: private SQLite ready, "..count.." receipts, "..review.." for review, no automatic replay")
    end)
end
local initialized=pcall(function()
    db.transaction({"CREATE TABLE IF NOT EXISTS delivery_book(slot INTEGER PRIMARY KEY,payload TEXT NOT NULL)"},function(ok,err)
        if not ok or err then return pause("schema") end
        local scheduled=pcall(function() db.one("SELECT payload FROM delivery_book WHERE slot=?",{1},openBook) end)
        if not scheduled then pause("read queue") end
    end)
end)
if not initialized then pause("database required") end

local function describe(id,key)
    local r=receipts[key]
    if not ready then return say(id,"Delivery storage is unavailable. Ask the host to check it.") end
    if not r then return say(id,"No delivery receipt on file.") end
    local msg="Delivery #"..r.job.." ($"..r.amount.."): "
    if busy[key] then msg..="processing. Check /coop receipt again shortly."
    elseif r.state=="review" then msg..="host review required. Check /money. No automatic retry."
    elseif r.state=="owed" then msg..="unsubmitted. Use /coop claim in Free Roam."
    elseif r.state=="settled" then msg..="marked settled after review."
    else msg..="submitted to Online. Check /money. Do not retry." end
    say(id,msg)
end
local function claim(id)
    local p=player(id)
    if not p or not p.key then return end
    local key=p.key
    local r=receipts[key]
    if not ready or busy[key] or not r or r.state~="owed" then return describe(id,key) end
    if p.zone~=0 then return say(id,"Return to Free Roam to claim a delivery.") end
    local hasWallet,cash=pcall(balance,id)
    if not hasWallet or type(cash)~="number" then return say(id,"Wallet unavailable. Your receipt is saved. Use /coop claim later.") end
    busy[key]=true;r.state="sending"
    save(function()
        local who=same(id,key)
        if not who or who.zone~=0 then
            r.state="owed"
        else
            local ran,accepted=pcall(call,"online","pay",id,r.amount,"Co-op delivery #"..r.job)
            if ran and accepted==true then r.state="submitted"
            elseif ran and accepted==false then r.state="owed"
            else r.state="review";r.prior="unknown wallet response" end
        end
        save(function()
            busy[key]=nil
            print("coop delivery #"..r.job..": player #"..id.." payment $"..r.amount.." "..r.state)
            if same(id,key) then
                describe(id,key)
                net.emit(id,"coop:result",{id=r.job,pay=r.amount,state=r.state,parts=r.parts})
            end
        end)
    end)
end
local function payout(c,r)
    stop(c,nil)
    -- The next ordinary route can be quoted once both players meet again.
    -- No GPS or job changes until the leader deliberately takes the offer.
    c.nextQuote=not r.field
    for _,key in c.keys do
        local parts=receipts[key] and receipts[key].parts
        if r.field then parts=(parts or 0)+1 end
        busy[key]=true;receipts[key]={job=r.id,amount=r.pay,state="owed",parts=parts}
    end
    for _,id in c.ids do net.emit(id,"coop:result",{id=r.id,pay=r.pay,state="processing"}) end
    if not r.field then tell(c,"Both arrived. Saving your two $"..r.pay.." delivery receipts.") end
    save(function()
        for i,id in c.ids do
            local key=c.keys[i]
            busy[key]=nil
            if not r.field then private(id,key,"Delivery complete! Your $"..r.pay.." receipt is saved. Check /money after submission.") end
            if same(id,key) then claim(id) end
        end
    end)
end
-- Explicit console reconciliation only. This never calls Online. An unpaid
-- decision allows that same owner to claim later after checking the wallet.
local function console(args)
    if args[1]=="ledger" then
        print("coop: SQLite ready="..tostring(ready).." last job="..serial)
        for _,p in players() do
            local r=receipts[p.key]
            if r then print("coop: player #"..p.id.." job #"..r.job.." $"..r.amount.." "..r.state) end
        end
        return
    end
    if args[1]~="review" then return print("coop ledger | coop review <online player ID> <job> <amount> <paid|unpaid> after checking both wallets") end
    local id=tonumber(args[2] or "")
    local p=id and player(id)
    local key=p and p.key
    local r=key and receipts[key]
    local decision=args[5]
    if not ready or not key or busy[key] or not r or r.state~="review" or r.job~=tonumber(args[3] or "") or r.amount~=tonumber(args[4] or "") or (decision~="paid" and decision~="unpaid") then
        return print("coop: no matching review. Check coop ledger.")
    end
    busy[key]=true;r.state=if decision=="unpaid" then "owed" else "settled"
    save(function()
        busy[key]=nil
        print("coop: review saved for #"..id.." job #"..r.job.." "..r.state..". No payment sent.")
        if same(id,key) then describe(id,key) end
    end)
end
-- Reserve one route per crew so both players preview the exact same job.
local function routeOffer(c)
    if c.offer then return c.offer end
    local driver=player(c.leader)
    if not driver or driver.zone~=0 or not driver.pos then return nil end
    local pickup,closest=nil,math.huge
    for _,pt in COOP.stops do
        local d=distance(driver.pos,pt)
        if d<closest then pickup,closest=pt,d end
    end
    if not pickup then return nil end
    local choices={}
    for _,pt in COOP.stops do
        local d=distance(pickup,pt)
        if d>=COOP.min_trip and d<=COOP.max_trip then table.insert(choices,pt) end
    end
    if #choices==0 then return nil end
    if c.previousPickup and #choices>1 then
        local i=table.find(choices,c.previousPickup)
        if i then table.remove(choices,i) end
    end
    local to=choices[math.random(1,#choices)]
    local metres=distance(pickup,to)
    local cargo=if to.name=="Vice City Airport" then "Flight cases"
        elseif to.name=="Vice Decor District" then "Paint samples"
        elseif to.name=="Downtown Vice City" then "Print order"
        elseif to.name=="Oyster Point" or to.name=="Watson Bay" or to.name=="Ferry Island" then "Bait coolers"
        elseif string.find(to.name,"Xero") or string.find(to.name,"Oil") then "Filter kits"
        elseif string.find(to.name,"247") or string.find(to.name,"Store") then "Bakery crates"
        elseif string.find(to.name,"Beach") or string.find(to.name,"Key") then "Linen bags"
        else "Parts delivery"
    c.offer={from=pickup,to=to,cargo=cargo,metres=math.floor(metres),pay=math.floor(COOP.base+COOP.per_km*(metres/1000))}
    return c.offer
end
local function jobView(r,c,id)
    return {field=r.field,phase=r.phase,recover=r.recover,hint=if r.field then yard.hint(c,id) else nil,role=if r.field then (if id==c.ids[1] then "Driver" else "Runner") else nil,
        id=r.id,cargo=r.cargo,pickup=r.from.name,destination=r.to.name,pay=r.pay,
        left=math.max(0,math.ceil(r.expires-now())),arrived=math.max(0,r.arrived),
        held=if r.held then math.min(COOP.hold,math.floor(now()-r.held)) else 0}
end
-- The dashboard is read-only. Distance and arrival come from server positions.
local function progress(c)
    local r=c.run
    local pt=r.counter or (if r.stage=="pickup" then r.from else r.to)
    for i,id in c.ids do
        local p=player(id)
        local partner=player(c.ids[3-i])
        local data=jobView(r,c,id)
        data.stage=r.stage;data.hold=COOP.hold;data.reach=COOP.reach
        data.partner=partner.name
        if r.field then
            data.focus=yard.focus(c,id)
            if i==1 and r.since then data.trunk=r.truck end
            data.atRear=r.since and math.min(2,math.floor(now()-r.since)) or nil
        end
        if p.pos then
            local d=distance(p.pos,pt)
            data.distance=math.ceil(d)
            data.inside=d<=COOP.reach
        end
        net.emit(id,"coop:progress",data)
    end
end
local function start(c,src,partsOffer)
    if not ready then return say(src,"Delivery storage is not ready. Try /coop receipt.") end
    if src~=c.leader then return say(src,"Your crew leader starts the delivery.") end
    if c.run then return say(src,"A delivery is already active. Use /coop status.") end
    if not valid(c) then return say(src,"Your partner is unavailable. Form a new crew.") end
    local a,b=player(c.ids[1]),player(c.ids[2])
    if not a.pos or not b.pos then return say(src,"Waiting for both player positions.") end
    if a.zone~=0 or b.zone~=0 then return say(src,"Meet in the same free-roam session first.") end
    if distance(a.pos,b.pos)>COOP.gather then return say(src,"Meet within "..COOP.gather.." m of one another first.") end
    for i,id in c.ids do
        local r=receipts[c.keys[i]]
        if busy[c.keys[i]] or (r and r.state~="submitted" and r.state~="settled") then
            return tell(c,"Pending payment. Both check /coop receipt. Uncertain payments need host review.")
        end
        if cooldown[c.keys[i]] and now()<cooldown[c.keys[i]] then return say(src,"Take a short break. Your next run is available shortly.") end
        local online,cash=pcall(balance,id)
        if not online or type(cash)~="number" then return tell(c,"A crew member's wallet is unavailable. Try shortly.") end
    end
    local offer=partsOffer or routeOffer(c)
    if not offer then return say(src,"No usable delivery route was found.") end
    local pickup,destination=offer.from,offer.to
    serial+=1;save(nil)
    if blocked then return end
    c.previousPickup=pickup;c.offer=nil;c.nextQuote=nil
    c.run={id=serial,from=pickup,to=destination,stage="pickup",pay=offer.pay,cargo=offer.cargo,
        expires=now()+COOP.pickup_time,held=nil,arrived=-1,zone=a.zone}
    if partsOffer then return yard.begin(c) end
    mark(c,pickup,"Pickup");progress(c)
    tell(c,"Delivery #"..serial..": collect at "..pickup.name..", then deliver to "..destination.name..". $"..c.run.pay.." EACH. Both must reach each stop together. Share a car or take two vehicles.")
end
local function cue(id,title,line)
    net.emit(id,"coop:cue",{title=title,line=line})
end
local function command(src,args,atYard,byPhone)
    if src<=0 then return console(args) end
    local p=player(src);if not p or not p.key then return end
    local verb=args[1] and string.lower(args[1]) or "help"
    local c=member[src] and crews[member[src]]
    if verb=="gps" then
        if c and c.run and valid(c) then net.emit(src,"coop:pin",{}) end
        return
    end
    if verb=="menu" then return net.emit(src,"coop:open",{}) end
    if verb=="receipt" then return describe(src,p.key) end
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
        if byPhone=="street" then
            cue(src,"Delivery invitation sent","Your partner has 60 seconds to join.")
            return cue(target.id,"Delivery invitation","Face your partner and choose Join delivery crew.")
        end
        if byPhone or atYard then
            cue(src,"Invite sent",target.name.." has 60 seconds to join.")
            return cue(target.id,p.name.." invited you",if byPhone then "Phone · Vice Life · Start here · Crew" else "Talk to Mari to join the parts run.")
        end
        say(src,"Invited "..target.name..". They have 60 seconds to join from Vice Life.")
        return say(target.id,p.name.." invited you. Phone → Vice Life → Start here · Crew → Join.")
    end
    if verb=="accept" then
        local invite=invites[src];invites[src]=nil
        local host=invite and player(invite.from)
        if c or not invite or invite.expires<now() or not host or host.key~=invite.key or p.key~=invite.target or member[host.id] then
            return say(src,"There is no available invitation. Ask for a new one.")
        end
        local crew={leader=host.id,ids={host.id,src},keys={host.key,p.key}}
        crews[host.id]=crew;member[host.id]=host.id;member[src]=host.id
        if byPhone=="street" then
            return -- The street handler shares the route or cooldown with both players.
        end
        if atYard or byPhone then
            cue(host.id,"Crew ready",if atYard then "Talk to Mari to take the call." else "Face your partner on foot. Target them to check the delivery.")
            return cue(src,"Joined "..host.name,if atYard then "Stay near Mari while your driver takes the call." else "Meet your leader on foot. They take the delivery.")
        end
        return tell(crew,host.name.." and "..p.name.." are a crew! Meet on foot. Leader opens Vice Life in the menu, then Delivery board.")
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
        local r=c.run
        if r.field then return say(src,yard.hint(c,src)) end
        return say(src,r.stage.." at "..(if r.stage=="pickup" then r.from.name else r.to.name).."; $"..r.pay.." each; "..math.max(0,math.ceil(r.expires-now())).." seconds left.")
    end
    say(src,"Crew ready. Leader: /coop start. Anyone: /coop leave.")
end
-- City Guide asks for one nearby interaction. Keep the invite, price, route
-- and authorization here. Merely looking at a friend never reserves a trip.
if provide then
    local function standing(p)
        if not p or type(p.key)~="string" or p.key=="" or p.zone~=0 or p.car~=false
            or (p.health and p.health<=0) or (wanted and wanted.get and (wanted.get(p.id) or 0)>0) then return false end
        local function vector(v)
            return v and type(v.x)=="number" and math.abs(v.x)<100000
                and type(v.y)=="number" and math.abs(v.y)<100000
                and type(v.z)=="number" and math.abs(v.z)<100000
        end
        local v=p.velocity
        return vector(p.pos) and vector(v) and v.x^2+v.y^2+v.z^2<=0.45^2
    end
    local function pending(p)
        local i=invites[p.id]
        if i and i.expires>=now() and i.target==p.key and not member[i.from] and same(i.from,i.key) then return i end
    end
    local function available(c)
        for _,k in c.keys do
            local r=receipts[k]
            if busy[k] or (r and r.state~="submitted" and r.state~="settled")
                or (cooldown[k] or 0)>now() then return false end
        end
        return true
    end
    local function option(verb,label,record)
        if record and not record.street then record.street=random.token(16) end
        return {verb=verb,label=label,stamp=if record then record.street else "free"}
    end
    local quote
    local function street(p,q,preview)
        if not ready or not standing(p) or not standing(q) or p.key==q.key
            or (p.pos.x-q.pos.x)^2+(p.pos.y-q.pos.y)^2+(p.pos.z-q.pos.z)^2>16 then return end
        local c=crews[member[p.id]]
        if not c then
            if member[q.id] then return end
            local i=pending(p)
            if i then
                if i.from==q.id and i.key==q.key then return option("join","Join delivery crew",i) end
                return
            end
            if not pending(q) then return option("invite","Invite to deliver together") end
            return
        end
        if c.run or not valid(c) or member[q.id]~=c.leader or not available(c) then return end
        if preview and c.nextQuote then
            c.nextQuote=nil
            quote(c)
        end
        if not c.offer then return option("plan","Check next delivery",c) end
        local lead=c.leader==p.id
        return option(if lead then "start" else "read",
            (if lead then "Take delivery" else "Review delivery").." · $"..c.offer.pay.." each",c.offer)
    end
    quote=function(c)
        if not c or c.run then return end
        if not available(c) then
            for _,id in c.ids do cue(id,"Crew ready","Check your receipt or wait for the next run.") end
            return
        end
        local offer=routeOffer(c)
        if not offer then return tell(c,"No usable delivery route was found.") end
        local route=offer.from.name.." → "..offer.to.name
        for _,id in c.ids do
            cue(id,"Courier · $"..offer.pay.." each",route)
        end
    end
    provide("street_delivery",function(id,other,verb,stamp)
        local p,q=player(id),player(other)
        local row=street(p,q,verb==nil)
        if verb==nil then return row end
        if not row or row.verb~=verb or row.stamp~=stamp then return false end
        if verb=="invite" then
            command(id,{"invite",tostring(other)},false,"street")
        elseif verb=="join" then
            command(id,{"accept"},false,"street")
            quote(crews[member[id]])
        elseif verb=="start" then
            command(id,{"start"})
        elseif verb=="plan" or verb=="read" then
            quote(crews[member[id]])
        end
        return true
    end)
end

register_command("coop",command,{help="Two-player delivery jobs: /coop menu, invite <player>, accept, start, status, gps, cancel, leave, receipt, claim",usage="/coop <action>"})
yard=PartsYard.new({
    start=start,pay=payout,valid=valid,stop=stop,mark=mark,progress=progress,say=say,tell=tell,command=command,
    available=function() return ready and not blocked end,
    invite=function(id) return invites[id] end,
    crew=function(id) return member[id] and crews[member[id]] end,
})
-- The board is a private projection of the same job and receipt records as /coop.
-- Keep identity keys, full receipts, and the console reconciliation API server-side.
local viewers,phones,version={},{},0
local function project(src,p,mobile)
    local c=member[src] and crews[member[src]]
    local inv=invites[src]
    local host=inv and same(inv.from,inv.key)
    if not host or inv.target~=p.key or member[host.id] or inv.expires<now() or c then inv=nil end
    local job=c and c.run
    local receipt=ready and receipts[p.key]
    local s={name=p.name,stage="crew",people={},ready=ready,hold=COOP.hold,reach=COOP.reach,gather=COOP.gather,
        free=p.zone==0,leader=c and c.leader==src or false,wait=0}
    local allowed={}
    if receipt then
        local state=if busy[p.key] then "processing" else receipt.state
        s.receipt={job=receipt.job,amount=receipt.amount,state=state,parts=receipt.parts}
        if state=="owed" and s.free then allowed.claim=true end
    end
    if c then
        s.stage="ready"
        allowed.leave=true
        local partner
        for i,id in c.ids do
            local who=same(id,c.keys[i])
            if id~=src then partner=who end
            local key=c.keys[i]
            s.wait=math.max(s.wait,math.ceil((cooldown[key] or 0)-now()))
            local r=receipts[key]
            if busy[key] or (r and r.state~="submitted" and r.state~="settled") then s.holdPayment=true end
        end
        s.partner=if partner then partner.name else "Disconnected"
        if not mobile and not job and ready and not s.holdPayment and s.wait==0 and valid(c) then
            local offer=routeOffer(c)
            if offer then s.offer={pickup=offer.from.name,destination=offer.to.name,metres=offer.metres,pay=offer.pay,cargo=offer.cargo} end
        end
        s.together=partner and partner.zone==0 and s.free and partner.pos and p.pos and distance(partner.pos,p.pos)<=COOP.gather or false
        if job then
            s.stage=job.stage
            s.job=jobView(job,c,src)
            allowed.cancel=true
        elseif s.offer and s.leader and s.together and s.wait==0 and ready and not s.holdPayment then
            allowed.start=true
        end
    else
        if inv and (not mobile or (s.free and host.zone==0)) then
            s.invite={name=host.name,left=math.ceil(inv.expires-now())}
            allowed.accept=true
        end
        for _,who in players() do
            if who.id~=src and who.key and who.key~=p.key and not member[who.id] and who.zone==0 then
                local pending=invites[who.id]
                local sent=pending and pending.from==src and pending.key==p.key and pending.target==who.key and pending.expires>=now()
                if #s.people>=16 then break end
                table.insert(s.people,{id=who.id,name=who.name,sent=sent or false})
                if not sent and s.free and (not mobile or not pending or pending.expires<now()) then
                    allowed["invite_"..who.id]=who.key
                elseif mobile and not sent then s.people[#s.people].unavailable=true end
            end
        end
    end
    s.canStart=allowed.start==true
    s.canClaim=allowed.claim==true
    return s,{key=p.key,crew=c,job=job,offer=c and c.offer,stage=s.stage,invite=inv,receipt=receipt,allowed=allowed}
end
local function unchanged(a,b)
    if not a or a.key~=b.key or a.crew~=b.crew or a.offer~=b.offer or a.job~=b.job or a.stage~=b.stage or a.invite~=b.invite or a.receipt~=b.receipt then return false end
    for k,v in a.allowed do if b.allowed[k]~=v then return false end end
    for k,v in b.allowed do if a.allowed[k]~=v then return false end end
    return true
end
local function sheetRequest(src,data,mobile)
    local p=player(src)
    if src<=0 or not p or not p.key or type(data)~="table" or not validInt(data.session) or not validInt(data.seq) then return end
    local channel=if mobile then phones else viewers
    local prior=channel[src]
    if mobile and prior and prior.key==p.key and now()-prior.at<0.25 then
        -- A genuine selection can follow an automatic refresh immediately.
        if type(data.action)~="string" or not prior.allowed[data.action] or prior.stamp~=data.stamp
            or prior.session~=data.session or prior.tapped then return end
    end
    local s,view=project(src,p,mobile)
    local notice
    if data.action~=nil then
        if type(data.action)~="string" or #data.action>32 or not unchanged(prior,view)
            or (mobile and (not s.free or (data.action~="accept" and not string.match(data.action,"^invite_%d+$"))))
            or prior.stamp~=data.stamp or prior.session~=data.session or not view.allowed[data.action] then
            notice="The crew or job changed. Review the new details."
        else
            local target=string.match(data.action,"^invite_(%d+)$")
            -- Never forward free-form commands, job numbers or amounts from the browser.
            local args=if target then {"invite",target} else {data.action}
            channel[src]=nil;prior=nil
            boardReply[src]=true
            command(src,args,false,mobile)
            if type(boardReply[src])=="string" then notice=boardReply[src] end
            boardReply[src]=nil
            if not same(src,p.key) then return end
            s,view=project(src,p,mobile)
        end
    end
    if unchanged(prior,view) and prior.session==data.session then view.stamp=prior.stamp
    else version+=1;view.stamp=version end
    view.session=data.session
    view.at=now();view.tapped=data.action~=nil;channel[src]=view
    s.stamp=view.stamp;s.seq=data.seq;s.session=data.session;s.notice=notice
    if mobile then
        -- Only a private balance read. Never take a payment or a job from an app row.
        if s.free and ready then
            local ok,value=pcall(balance,src)
            if ok and type(value)=="number" and math.abs(value)<1e15 then s.wallet=math.floor(value) end
        end
        if same(src,p.key) then net.emit(src,"coop:mobileSheet",s) end
    else net.emit(src,"coop:sheet",s) end
end
net.on("coop:desk",function(src,data) sheetRequest(src,data,false) end)
net.on("coop:mobile",function(src,data) sheetRequest(src,data,true) end)

set_interval(1000,function()
    for _,c in crews do
        local r=c.run
        if not r then continue end
        if blocked then stop(c,"Storage unavailable. Delivery cancelled before payment.");continue end
        if not valid(c) then stop(c,"A crew member left. Delivery cancelled, unpaid.");continue end
        if now()>r.expires then stop(c,"Delivery timed out, unpaid.");continue end
        if r.field then yard.tick(c);continue end
        local point=if r.stage=="pickup" then r.from else r.to
        local count=0
        for _,id in c.ids do
            local p=player(id)
            if p.zone~=r.zone then stop(c,"A crew member changed sessions. Delivery cancelled, unpaid.");break end
            if p.pos and distance(p.pos,point)<=COOP.reach then count+=1 end
        end
        if c.run~=r then continue end
        if count~=r.arrived then r.arrived=count end
        if count<2 then r.held=nil;progress(c);continue end
        if not r.held then r.held=now() end
        if now()-r.held<COOP.hold then progress(c);continue end
        if r.stage=="pickup" then
            r.stage="delivery";r.started=now();r.held=nil;r.arrived=-1
            r.expires=now()+distance(r.from,r.to)/COOP.slowest+COOP.grace
            mark(c,r.to,"Drop-off");progress(c)
            tell(c,"Collected! Bring the delivery to "..r.to.name.." together. Both earn $"..r.pay..".")
        elseif now()-r.started<distance(r.from,r.to)/COOP.fastest then
            stop(c,"Travel was too fast for a road delivery. Run cancelled, unpaid.")
        else payout(c,r) end
    end
end)
on("player_left",function(p)
    viewers[p.id]=nil;phones[p.id]=nil;boardReply[p.id]=nil
    invites[p.id]=nil
    for id,invite in invites do if invite.from==p.id then invites[id]=nil end end
    local c=member[p.id] and crews[member[p.id]]
    if c then
        stop(c,"Your partner disconnected. Delivery cancelled; form a crew again after reconnecting.")
        for _,id in c.ids do member[id]=nil end
        crews[c.leader]=nil
    end
end)
