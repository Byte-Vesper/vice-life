-- Online owns wallet and ownership changes. Persist tickets before confirming;
-- tickets never leave the server and uncertain requests are never recreated.
local ready,blocked=false,false
local records,quotes,viewers,limits={},{},{},{}
local function online(verb,...)
    local ok,a,b=pcall(call,"online",verb,...)
    if not ok then return nil,"transport error" end
    return a,b
end
local function same(id,key) local p=player(id);return p and p.key==key and p end
local function permitted(id,channel)
    local p=player(id);if not p or type(p.key)~="string" then return end
    local key=tostring(id)..":"..channel
    if limits[key] and now()-limits[key]<0.5 then return end
    limits[key]=now();viewers[id]=p.key;return p
end
local function pause()
    blocked=true;ready=false
    print("dealership: trade storage unavailable; trading paused for host review")
end
local function write(batch,done)
    local ok=pcall(function()
        db.transaction(batch,function(committed,err)
            if not committed or err then pause();return end
            done()
        end)
    end)
    if not ok then pause() end
end
local publish
local function tradeView(r)
    if not r then return nil end
    return {action=r.action,name=r.name,amount=r.amount,status=if r.finalizing then "pending" else r.status or "review"}
end
local function committed(id,key,r)
    if r.status=="committed" then return end
    r.status="committed";r.finalizing=true
    -- Online retains only the latest receipt. Keep our confirmed outcome so a
    -- later trade in a different resource cannot make a known success uncertain.
    write({{query="UPDATE showroom_trades SET phase='committed' WHERE owner=? AND ticket=?",values={key,r.ticket}}},function()
        r.finalizing=false;publish(id,key,"Trade confirmed and saved.")
    end)
end
local function reconcile(id,key)
    local r=records[key];if not r or r.storing then return r end
    if r.status=="committed" then return r end
    local state=online("garage_result",id,r.ticket)
    if state=="committed" then committed(id,key,r)
    else r.status=if state=="pending" then state else "review" end
    return r
end
local function snapshot(id)
    local cash=online("balance",id)
    local catalog,rules,owned=online("dealer_catalog"),online("dealer_rules"),online("garage_cars",id)
    if type(cash)~="number" or type(catalog)~="table" or type(rules)~="table"
        or type(rules.locations)~="table" or type(owned)~="table" then return nil,"Your wallet or garage is unavailable. Try Refresh shortly." end
    local p=player(id);local dealer,distance="Any location",math.huge
    for _,d in rules.locations do
        if p and p.pos then
            local dx,dy=p.pos.x-d.x,p.pos.y-d.y;local meters=math.sqrt(dx*dx+dy*dy)
            if meters<distance then dealer,distance=d.name,meters end
        end
    end
    local cars,garage={},{}
    for _,c in catalog do table.insert(cars,{name=c.name,category=c.cat,price=c.price}) end
    for _,c in owned do table.insert(garage,{name=c.name,category="Owned",price=math.floor(c.paid/2)}) end
    return {cash=cash,cars=cars,owned=garage,dealer=dealer,distance=if distance<math.huge then math.floor(distance) else nil,
        nearby=rules.buy_anywhere==true or distance<=(rules.radius or 0),purchaseEnabled=ready and not blocked,revision="Live Online catalog"}
end
publish=function(id,key,notice)
    if not same(id,key) then return end
    local state,why=snapshot(id);state=state or {error=why,purchaseEnabled=false}
    state.trade=tradeView(records[key]);state.notice=notice
    net.emit(id,"dealership:catalog",state)
end
local function eligible(id,action,name)
    local state,why=snapshot(id);if not state then return nil,why end
    local list=if action=="buy" then state.cars else state.owned
    local selected
    for _,c in list do if string.lower(c.name)==string.lower(name) then selected=c;break end end
    if not selected then return nil,"That vehicle is no longer available. Refresh the list." end
    if action=="buy" then
        if not state.nearby then return nil,"Visit a dealership before buying. Selling is available anywhere." end
        if #state.owned>=10 then return nil,"Your garage is full." end
        for _,c in state.owned do if string.lower(c.name)==string.lower(selected.name) then return nil,"You already own this vehicle." end end
        if state.cash<selected.price then return nil,"You do not have enough money for this vehicle." end
    end
    return {action=action,name=selected.name,amount=selected.price,cash=state.cash}
end
local function forget(key,r,done)
    write({{query="DELETE FROM showroom_trades WHERE owner=?",values={key}}},function()
        if records[key]==r then records[key]=nil end
        if done then done() end
    end)
end
for event,channel in {open="read",status="status"} do
    net.on("dealership:"..event,function(src)
        local p=permitted(src,channel);if not p then return end
        reconcile(src,p.key);publish(src,p.key)
    end)
end
net.on("dealership:quote",function(src,data)
    local p=permitted(src,"quote");if not p then return end
    if type(data)~="table" or (data.action~="buy" and data.action~="sell") or type(data.name)~="string"
        or #data.name<1 or #data.name>128 or type(data.request)~="number" or type(data.session)~="number" then return end
    local response={request=data.request,session=data.session};local old=reconcile(src,p.key)
    if not ready or blocked then response.error="Trading is unavailable while receipt storage is checked."
    elseif old and (old.status~="committed" or old.finalizing) then response.error="Your previous trade needs a status check. No new trade was submitted."
    else
        local quote,why=eligible(src,data.action,data.name)
        if quote then
            quote.id=random.token();quote.expires=now()+30;quote.src=src;quotes[p.key]=quote
            response.quote={id=quote.id,action=quote.action,name=quote.name,amount=quote.amount,cash=quote.cash,seconds=30}
        else response.error=why end
    end
    net.emit(src,"dealership:quote",response)
end)
net.on("dealership:confirm",function(src,data)
    local p=permitted(src,"confirm");if not p then return end
    if type(data)~="table" or type(data.quote)~="string" then return end
    if not ready or blocked then return publish(src,p.key,"Trading is paused. No new trade was submitted.") end
    local prior=reconcile(src,p.key)
    if prior and (prior.status~="committed" or prior.finalizing) then return publish(src,p.key,"Check your previous trade before trying another.") end
    local q=quotes[p.key]
    if not q or q.src~=src or q.id~=data.quote or now()>=q.expires then return publish(src,p.key,"This offer expired. Select the vehicle again.") end
    quotes[p.key]=nil
    local current,why=eligible(src,q.action,q.name)
    if not current or current.amount~=q.amount then return publish(src,p.key,why or "The price changed. Select the vehicle again to review it.") end
    local ticket,problem=online("garage_request",src,q.action,q.name)
    if type(ticket)~="string" then return publish(src,p.key,problem or "The trade could not be prepared. Nothing was submitted.") end
    local key=p.key
    local r={ticket=ticket,action=q.action,name=q.name,amount=q.amount,status="preparing",storing=true,src=src};records[key]=r
    publish(src,key,"Preparing your trade. Please wait.")
    write({{query="INSERT INTO showroom_trades(owner,ticket,action,name,amount) VALUES(?,?,?,?,?) ON CONFLICT(owner) DO UPDATE SET ticket=excluded.ticket,action=excluded.action,name=excluded.name,amount=excluded.amount,phase='pending'",values={key,ticket,q.action,q.name,q.amount}}},function()
        r.storing=false
        if r.cancelled or not same(src,key) then return forget(key,r) end
        local live,changed=eligible(src,q.action,q.name)
        if not live or live.amount~=q.amount then return forget(key,r,function() publish(src,key,changed or "The price changed. Review a fresh offer.") end) end
        local result,reason=online("garage_confirm",src,ticket)
        if result=="pending" or result=="committed" then
            if result=="committed" then committed(src,key,r) else r.status=result end
            publish(src,key,"Trade submitted. Waiting for its receipt to save.")
        elseif reason=="transport error" or reason=="unknown" then
            r.status="review";publish(src,key,"The result is uncertain. Check status; a second trade will not be submitted.")
        else
            r.status="refused"
            forget(key,r,function() publish(src,key,reason or "Online refused this trade. No trade was submitted.") end)
        end
    end)
end)
local nextPoll=0
on("tick",function()
    if now()<nextPoll then return end;nextPoll=now()+2
    for id,key in viewers do
        local r=records[key]
        if same(id,key) and r and not r.storing and r.status~="committed" then
            local before=r.status;reconcile(id,key)
            if r.status~=before then publish(id,key,if r.status=="committed" then "Trade confirmed and saved." else "Trade is not confirmed. Check status before trying another.") end
        end
    end
end)
on("player_left",function(p)
    local key=viewers[p.id];viewers[p.id]=nil
    if key and records[key] and records[key].storing and records[key].src==p.id then records[key].cancelled=true end
    if key and quotes[key] and quotes[key].src==p.id then quotes[key]=nil end
    for _,channel in {"read","status","quote","confirm"} do limits[tostring(p.id)..":"..channel]=nil end
end)
-- Explicit operator reconciliation only; this never changes Online money/cars.
register_command("showroomreview",function(src,args)
    if src~=0 then return end
    local id=tonumber(args[1]);local p=id and player(id)
    if not p then return print("showroomreview <connected player id> [clear]: check /money and /garage before clearing an uncertain request") end
    local r=reconcile(id,p.key);local state=snapshot(id)
    if not r then return print("dealership: no recorded trade for player #"..id) end
    print("dealership: player #"..id.." "..r.action.." "..r.name.." $"..r.amount.." "..r.status)
    if state then print("dealership: current balance $"..state.cash..", owned cars "..#state.owned) end
    if args[2]~="clear" then return end
    local result,reason=online("garage_result",id,r.ticket)
    if r.storing or r.finalizing or r.status~="review" or result or reason~="unknown" then
        return print("dealership: request cannot be cleared while pending, confirmed or unavailable")
    end
    forget(p.key,r,function()
        print("dealership: uncertain request cleared after host reconciliation; Online wallet and garage unchanged")
        publish(id,p.key,"The host reconciled your previous trade. Refresh to continue.")
    end)
end,{help="Console-only review of an uncertain showroom trade",usage="showroomreview <player id> [clear]"})
write({"CREATE TABLE IF NOT EXISTS showroom_trades(owner TEXT PRIMARY KEY,ticket TEXT NOT NULL,action TEXT NOT NULL,name TEXT NOT NULL,amount BIGINT NOT NULL,phase TEXT NOT NULL DEFAULT 'pending')"},function()
    local ok=pcall(function()
        db.all("SELECT owner,ticket,action,name,amount,phase FROM showroom_trades",{},function(rows,err)
            if err or type(rows)~="table" then pause();return end
            for _,r in rows do
                if type(r.owner)~="string" or type(r.ticket)~="string" or (r.action~="buy" and r.action~="sell")
                    or type(r.name)~="string" or type(r.amount)~="number" or r.amount<0
                    or (r.phase~="pending" and r.phase~="committed") then pause();return end
                records[r.owner]={ticket=r.ticket,action=r.action,name=r.name,amount=r.amount,status=if r.phase=="committed" then "committed" else "review"}
            end
            ready=true;print("dealership: live Online catalog and confirmed garage trades ready")
        end)
    end)
    if not ok then pause() end
end)
