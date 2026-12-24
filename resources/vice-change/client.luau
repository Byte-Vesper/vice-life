-- No money is sent to the server. Only the owner sees this passive card.
-- A matching observation is never proof of a sale or an item entitlement.
do
    local seq,mode,untilTime,nextPoll,deadline,stopped=0,nil,0,0,nil,false
    -- Vary the starting request number across client restarts. The number
    -- correlates replies only. The server always checks the current player.
    if ChangeTrial() then seq=math.random(1,900000000) end
    local accounts,sample,shown,firstSeen,lastLine,off
    local function paint(data)
        if SendNUIMessage then
            local ok,result=pcall(SendNUIMessage,{type="change",data=data})
            if ok and result~=false then return end
        end
        if data.kind=="closed" then return end
        local line=data.note
        if data.bank then line="Bank $"..data.bank.." · "..(if data.cash then "Cash $"..data.cash.." · Total $"..data.total else "Cash unavailable").." · "..line end
        if data.price then line=(data.product or "Sample").." · $"..data.price.." · "..line end
        if data.practice then line="SAMPLE · "..line end
        if line~=lastLine and ui and ui.notify then ui.notify(line,3200) end
        lastLine=line
    end
    -- The server names a measured desk. The player's own table must agree
    -- with the current Wallet price list. No personal balance is needed.
    local listing,tag,tagExpires,probeAt=nil,nil,0,0
    local function unavailable(line)
        tag=nil
        paint({kind="price",note=line or "Check the price in the store. Fittings are free."})
    end
    local function atTill(t)
        if not t or not me or not player then return false end
        local mine=me()
        local p=mine and player(mine.id)
        local pos=p and p.pos
        if not pos or (p.zone~=nil and p.zone~=0) or p.car then return false end
        for _,axis in {"x","y","z"} do if type(pos[axis])~="number" then return false end end
        return math.abs(pos.z-t.z)<=1.5 and (pos.x-t.x)^2+(pos.y-t.y)^2+(pos.z-t.z)^2<=9
    end
    local function matches(t,v)
        if not atTill(t) or t.item:lower()~=v.item or not ChangeAmount(v.price)
            or not listing or listing[v.item]~=v.price or type(shop)~="table" or type(shop.price_of)~="function" then return false end
        local ok,n=pcall(shop.price_of,v.item)
        if not ok or not ChangeAmount(n) then return false end
        return n==v.price,"Prices differ. Check the tag at this counter."
    end
    local function showTag(v)
        local t=ChangeTill(v.counter)
        if not t or not atTill(t) then
            if v.reason=="counter" then return unavailable("Stand beside a confirmed clothing counter.") end
            return unavailable()
        end
        local same,why=matches(t,v)
        if not same then return unavailable(why) end
        tag=v;tagExpires=now()+1.6;probeAt=now()+0.25
        paint({kind="price",price=v.price,store=t.name,product=t.label,
            note="Check the tag for your colour before paying at the counter."})
    end
    if ChangeTrial() then
        net.on("wallet:prices",function(list)
            if stopped then return end
            listing=nil
            if type(list)=="table" and type(ChangeProfile.counters)=="table" then
                listing={}
                for key in ChangeProfile.counters do
                    local t=ChangeTill(key)
                    if t then
                        local item=t.item:lower()
                        if ChangeAmount(list[item]) then listing[item]=list[item] end
                    end
                end
            end
            if mode=="price" then
                seq+=1;deadline=nil
                unavailable("Checking the latest store price…")
            end
        end)
    end
    local function checkTag()
        local t=now()
        if not tag or t<probeAt then return end
        probeAt=t+0.25
        if t>=tagExpires or not matches(ChangeTill(tag.counter),tag) then
            unavailable("Check the current price at the counter.")
        end
    end

    local function clear()
        mode=nil;deadline=nil;tag=nil;sample=nil;shown=nil;lastLine=nil
        paint({kind="closed"})
    end
    -- Local practice uses the two tested sample statements. No account lookup,
    -- cash action, server event, player name, persistent state or focus capture.
    local practiceRows = {{{["\098\097\110\107"]=300,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\049\047\049\049\032\194\183\032\083\116\097\114\116",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=40,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\050\047\049\049\032\194\183\032\087\105\116\104\100\114\101\119\032\036\052\048",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\051\047\049\049\032\194\183\032\078\111\032\112\114\105\099\101\032\121\101\116",["\112\114\097\099\116\105\099\101"]=true},{["\105\116\101\109"]="\097\098\099\049\050\051\101\102",["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\052\047\049\049\032\194\183\032\083\097\109\112\108\101\032\112\114\105\099\101",["\112\114\105\099\101"]=24,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\119\097\105\116\105\110\103",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\053\047\049\049\032\194\183\032\087\097\105\116\032\102\111\114\032\119\097\108\108\101\116",["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=40,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\054\047\049\049\032\194\183\032\087\097\108\108\101\116\032\114\101\097\100\121",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=16,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\055\047\049\049\032\194\183\032\080\097\105\100\032\111\110\099\101",["\116\111\116\097\108"]=276,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=276,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\056\047\049\049\032\194\183\032\067\104\097\110\103\101\032\100\101\112\111\115\105\116\101\100",["\116\111\116\097\108"]=276,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=276,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\057\047\049\049\032\194\183\032\082\101\106\111\105\110\101\100",["\116\111\116\097\108"]=276,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\049\048\047\049\049\032\194\183\032\083\097\108\101\032\101\110\100\101\100",["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=809,["\099\097\115\104"]=9,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\049\032\194\183\032\049\049\047\049\049\032\194\183\032\080\097\114\116\110\101\114\032\117\110\099\104\097\110\103\101\100",["\116\111\116\097\108"]=818,["\112\114\097\099\116\105\099\101"]=true}},{{["\098\097\110\107"]=300,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\049\047\049\049\032\194\183\032\083\116\097\114\116",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=40,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\050\047\049\049\032\194\183\032\087\105\116\104\100\114\101\119\032\036\052\048",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\051\047\049\049\032\194\183\032\078\111\032\112\114\105\099\101\032\121\101\116",["\112\114\097\099\116\105\099\101"]=true},{["\105\116\101\109"]="\097\098\099\049\050\051\101\102",["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\052\047\049\049\032\194\183\032\083\097\109\112\108\101\032\112\114\105\099\101",["\112\114\105\099\101"]=18,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\119\097\105\116\105\110\103",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\053\047\049\049\032\194\183\032\087\097\105\116\032\102\111\114\032\119\097\108\108\101\116",["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=40,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\054\047\049\049\032\194\183\032\087\097\108\108\101\116\032\114\101\097\100\121",["\116\111\116\097\108"]=300,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=260,["\099\097\115\104"]=22,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\055\047\049\049\032\194\183\032\080\097\105\100\032\111\110\099\101",["\116\111\116\097\108"]=282,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=282,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\056\047\049\049\032\194\183\032\067\104\097\110\103\101\032\100\101\112\111\115\105\116\101\100",["\116\111\116\097\108"]=282,["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=282,["\099\097\115\104"]=0,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\057\047\049\049\032\194\183\032\082\101\106\111\105\110\101\100",["\116\111\116\097\108"]=282,["\112\114\097\099\116\105\099\101"]=true},{["\107\105\110\100"]="\112\114\105\099\101",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\049\048\047\049\049\032\194\183\032\083\097\108\101\032\101\110\100\101\100",["\112\114\097\099\116\105\099\101"]=true},{["\098\097\110\107"]=809,["\099\097\115\104"]=9,["\107\105\110\100"]="\115\101\108\102",["\110\111\116\101"]="\080\114\097\099\116\105\099\101\032\050\032\194\183\032\049\049\047\049\049\032\194\183\032\080\097\114\116\110\101\114\032\117\110\099\104\097\110\103\101\100",["\116\111\116\097\108"]=818,["\112\114\097\099\116\105\099\101"]=true}}}
    local demoStart, demoRound, demoStep, demoRefresh
    local function practice()
        local index = math.floor((now()-demoStart)/5)+1
        local frame = practiceRows[demoRound][index]
        if not frame then return clear() end
        if index~=demoStep or now()>=demoRefresh then
            demoStep=index
            demoRefresh=now()+2
            paint(frame)
        end
    end

    local function waiting(note)
        sample=nil;shown=nil
        paint({kind="waiting",note=note or "Waiting for Bank and Cash. Leave checkout closed."})
    end
    local function sync()
        if now()-firstSeen>=60 then return waiting("Wallet delayed. Keep this outing free. Rejoin before checkout.") end
        waiting()
    end
    local function read()
        if not ChangeTrial() or not accounts or type(wallet)~="table" or type(wallet.get)~="function" then return end
        local ok,bank,cash,stash=pcall(function()
            return wallet.get("bank"),wallet.get("cash"),wallet.get("stash")
        end)
        if ok and ChangeAmount(bank) and ChangeAmount(cash) and ChangeAmount(stash) and bank==accounts.bank
            and cash+stash==accounts.cash then return {bank=bank,cash=cash,stash=stash} end
    end
    local function same(a,b)
        return a and b and a.bank==b.bank and a.cash==b.cash and a.stash==b.stash
    end
    local function invalidate()
        if mode=="self" then
            seq+=1;deadline=nil;nextPoll=now()
            sync()
        end
    end
    if ChangeTrial() then
        net.on("wallet:accounts",function(a)
            if stopped then return end
            local valid=type(a)=="table" and ChangeAmount(a.bank) and ChangeAmount(a.cash)
            if valid and accounts and accounts.cash==a.cash and accounts.bank==a.bank then return end
            accounts=if valid then {bank=a.bank,cash=a.cash} else nil
            invalidate()
        end)
        on("money_changed",function() if not stopped then invalidate() end end)
    end
    local function request()
        seq+=1;deadline=now()+2;nextPoll=now()+1
        net.emit("change:read",{seq=seq,kind=mode})
    end
    net.on("change:view",function(v)
        if stopped or not deadline or now()>=deadline or now()>=untilTime or type(v)~="table"
            or v.seq~=seq or v.kind~=mode then return end
        deadline=nil
        if v.unavailable then tag=nil;return waiting("Free Roam only. Use City Guide when you return.") end
        if mode=="price" then return showTag(v) end
        if not ChangeTrial() or not v.trial then
            sample=nil;shown=nil
            return paint({kind="bank",bank=if ChangeAmount(v.bank) then v.bank else nil,
                note="Cash unavailable. Use /money and City Guide."})
        end
        local a=read()
        if not a or a.bank~=v.bank then return sync() end
        if not same(a,sample) then
            sync();sample=a;sample.time=now();return
        end
        if now()-sample.time<0.9 then return end
        shown=a
        paint({kind="self",bank=a.bank,cash=a.cash,total=a.bank+a.cash,
            note=if a.stash>0 then "Bank + pocket only. Stashed cash excluded." else "Only the game handles payment."})
    end)
    register_command("change",function(_,args)
        if stopped then return end
        local verb=string.lower(args and args[1] or "self")
        off=verb=="fit" and mode=="fit" and not off or false
        clear()
        if verb=="cancel" or verb=="close" then return end
        if verb=="practice" then
            mode="practice";demoStart=now();untilTime=demoStart+55
            demoRound=if args[2]=="2" then 2 else 1
            demoStep=0;demoRefresh=0
            return practice()
        end
        if verb=="fit" then
            mode="fit";untilTime=now()+20
            return paint({kind="fit",off=off,note="Your outfit stays on. No charge."})
        end
        if verb~="price" and verb~="self" then return end
        mode=verb;firstSeen=now();untilTime=now()+(if mode=="price" then 15 else 75)
        if mode=="price" and not ChangeTrial() then nextPoll=now()+2;return unavailable() end
        waiting(if mode=="price" then "Checking the shelf tag…" else "Checking your account…")
        request()
    end,{help="Private Bank and Cash · shelf tag · free fitting",usage="/change [practice [2]|price|fit|cancel]"})
    on("tick",function()
        if stopped or not mode then return end
        if now()>=untilTime or (IsNuiFocused and IsNuiFocused()) then return clear() end
        if mode=="practice" then return practice() end
        if mode=="fit" then return end
        if mode=="price" then
            if not ChangeTrial() then
                if now()>=nextPoll then nextPoll=now()+2;unavailable() end
                return
            end
            checkTag()
        end
        if deadline and now()>=deadline then
            if mode=="price" then deadline=nil;return unavailable("No reply from the counter. Check the store tag.") end
            deadline=nil;waiting("Service unavailable. Use /money and City Guide.")
        end
        if shown and now()>=nextPoll and not deadline and not same(read(),shown) then sync() end
        if not deadline and now()>=nextPoll then request() end
    end)
    local function stop() stopped=true;accounts=nil;clear() end
    on("resource_stopping",stop)
    on("resource_stopped",stop)
end
