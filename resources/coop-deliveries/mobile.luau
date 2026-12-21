-- Private, additive game-phone tile. Stock apps, labels and controls stay untouched.
DeliveryPhone={}
local NAME="vicelife"
local function short(s,n)
    -- Preserve UTF-8 boundaries in names and remove game formatting escapes.
    s=tostring(s or ""):gsub("[%c~]"," ")
    local ok,pos=pcall(utf8.offset,s,n+1)
    if not ok then return "Crew" end
    return if pos then string.sub(s,1,pos-1) else s
end
local stages={collect="Pick up the bag",load="Load at the car",drive="Drive to Tequesta",
    unload="Unload at the car",give="Deliver to Ellis"}
local states={submitted="Submitted",settled="Settled",review="Check with host",owed="Unsubmitted",processing="Saving"}
-- This screen observes only. Online and FasterMP's wallet resource own any
-- future reconciliation. A matching pair of samples cannot prove settlement.
local function amount(v)
    return type(v)=="number" and v>=0 and v<1e15 and v%1==0
end
local function compare(line,online,accounts)
    line("Wallet check  /  Read only")
    line(if amount(online) then "Online wallet  $"..online else "Online balance unavailable")
    if not wallet or type(wallet.get)~="function" then
        line("Game wallet API unavailable")
        line("Online payments only")
        return
    end
    local ok,bank,hand,stash=pcall(function()
        return wallet.get("bank"),wallet.get("cash"),wallet.get("stash")
    end)
    if not ok or not amount(bank) or not amount(hand) or not amount(stash) or not amount(hand+stash) then
        line("Game balances unavailable")
        return
    end
    line("BuckMe  $"..bank)
    line("Cash in hand  $"..hand)
    line("Stash  $"..stash)
    if not amount(online) then return end
    line(if bank==online then "Bank amounts match" else "Bank amounts differ")
    if not accounts or accounts.bank~=online or now()-accounts.time>30 then
        line("Waiting for a recent pocket update")
    else
        line("Online pocket  $"..accounts.cash)
        line(if accounts.cash==hand+stash then "Cash + stash match pocket" else "Cash + stash differ from pocket")
    end
    line("Snapshot only. No money moved.")
end
function DeliveryPhone.new(api)
    local accounts,checking=nil,false
    net.on("wallet:accounts",function(snapshot)
        accounts=nil
        if type(snapshot)=="table" and amount(snapshot.bank) and amount(snapshot.cash) and now then
            accounts={bank=snapshot.bank,cash=snapshot.cash,time=now()}
        end
    end)
    local id,stopped,opened=nil,false,false
    local session,seq,updated=0,0,0
    local requested,refreshAt,allowedAt=0,0,0
    local actions,stamp={},nil
    local lastRows
    local function show(rows,verbs,token)
        -- Rebuilding a visible list can move the cursor. Skip unchanged polls.
        local joined=table.concat(rows,"\n")
        if lastRows~=joined then
            phone.screen_list(NAME,rows)
            lastRows=joined
        end
        -- Let a changed action list settle before accepting another press.
        local changed=stamp~=token
        for i,v in actions do if verbs[i]~=v then changed=true end end
        for i,v in verbs do if actions[i]~=v then changed=true end end
        if changed then allowedAt=now()+0.35 end
        actions=verbs;stamp=token
    end
    local function request(action)
        seq+=1;requested=now();refreshAt=requested+3
        net.emit("coop:mobile",{session=session,seq=seq,action=action,stamp=stamp})
    end
    local function dismiss()
        if opened then pcall(show,{"Checking dispatch..."},{},nil) end
        checking=false;opened=false;actions={};stamp=nil
    end
    local function close()
        stopped=true;accounts=nil;dismiss()
        if id then
            pcall(phone.capture,id,false)
            pcall(phone.app_remove,NAME)
            id=nil
        end
    end
    local function render(s)
        local rows,verbs={},{}
        local function line(text,verb)
            if #rows>=11 then return end
            table.insert(rows,short(text,38))
            if verb then verbs[#rows]=verb end
        end
        if not s.free then checking=false;accounts=nil end
        if checking then
            compare(line,s.wallet,accounts)
            line("Back to shift & crew","shift")
            show(rows,verbs,s.stamp)
            return
        end
        if s.notice then line(s.notice) end
        if not s.free then
            line("Return to Free Roam")
        elseif s.job then
            local j=s.job
            line((j.role or "Courier").."  /  $"..j.pay.." each")
            line(if j.field then (if j.recover then (if j.role=="Driver" then "Park for your runner" else "Recover bag beside car") else stages[j.phase] or "Parts run")
                else (if s.stage=="pickup" then "Collect at "..j.pickup else "Drop at "..j.destination))
            local street=api.street()
            if street then line(street) end
            line("With "..short(s.partner,21))
        elseif s.partner then
            line("Crew  /  "..short(s.partner,21))
            if s.holdPayment then line("Check receipt first")
            elseif s.wait>0 then line("Next run in "..s.wait.."s")
            else line(if s.leader then "Meet Mari with your runner" else "Meet your driver at Mari's") end
        elseif s.invite then
            line("Join "..short(s.invite.name,21),"accept")
            line("Invite expires in "..s.invite.left.."s")
        else
            line("Southside  /  2 people")
        end
        if s.free then line(if amount(s.wallet) then "Wallet check  /  $"..s.wallet else "Wallet check  /  Unavailable","wallet") end
        if not s.ready then line("Receipt storage offline")
        elseif s.receipt then
            local r=s.receipt
            line("Last run #"..r.job.."  /  $"..r.amount)
            line(states[r.state] or "Check receipt")
            if r.parts then line("Parts runs  /  "..r.parts) end
        else line("No deliveries yet") end
        if s.free and not s.partner and not s.invite and not s.job then
            for _,who in s.people or {} do
                if who.unavailable then continue end
                local name=short(who.name,17).." #"..who.id
                if who.sent then line("Invited "..name)
                else line("Invite "..name,"invite_"..who.id) end
            end
        end
        show(rows,verbs,s.stamp)
    end
    net.on("coop:mobileSheet",function(s)
        if not id or not opened or type(s)~="table" or s.session~=session or s.seq~=seq or s.seq<=updated then return end
        updated=s.seq
        if not pcall(render,s) then close() end
    end)
    local function start()
        if not phone.available() then return false end
        id=phone.app_add(NAME,"Vice Life",nil,"a4feb6f7")
        assert(type(id)=="string" and id~="")
        assert(phone.capture(id)~=false)
        phone.screen_texts(NAME,{
            ["0C7108C0"]="Vice Life",["8C61189D"]="Courier service",
            ["BF03BCA5"]="Set work GPS",["26806143"]="Shift & crew",
            ["4E692A09"]="On the road",["22D8A919"]="Toggle driving display",
        })
        phone.screen_rows(NAME,1)
        show({"Checking dispatch..."},{},nil)
        pcall(function()
            local key=phone.picture("vlsun",DeliveryPhoneIcon)
            if key then phone.app_icon(NAME,key) end
        end)
        return true
    end

    local function begin()
        checking=false;session+=1;seq=0;updated=0;opened=true
        show({"Checking dispatch..."},{},nil)
        request()
    end
    local function poll()
        for _,e in phone.events() do
            if e.kind=="exit" then dismiss() end
            if e.app~=id then
                if e.kind=="launch" or e.kind=="taken" then dismiss() end
                continue
            end
            if e.kind=="back" and not e.list then dismiss()
            elseif e.kind=="launch" then begin()
            elseif e.kind=="select" and not e.list then
                if not opened then begin() end
                if e.index==0 then api.gps()
                elseif e.index==1 and now()-requested>0.5 and updated==seq then request()
                elseif e.index==3 then api.toggle() end
            elseif e.kind=="select" and e.list and opened and type(e.index)=="number" then
                local verb=actions[e.index+1]
                if verb and now()>=allowedAt and updated==seq then
                    if verb=="wallet" or verb=="shift" then
                        checking=verb=="wallet"
                        request()
                        show({"Checking..."},{},nil)
                    else
                        request(verb)
                        show({"Checking crew..."},{},nil)
                    end
                end
            end
        end
        if opened and now()>=refreshAt then
            if updated<seq then show({"Waiting for dispatch..."},{},nil) end
            request()
        end
    end
    -- Hook installation can lag VM startup. Do no work on builds without it.
    local nextCheck=0
    if phone and phone.available and phone.app_add and phone.events then
        on("tick",function()
            if stopped or now()<nextCheck then return end
            if not id then
                nextCheck=now()+4
                local ok,ready=pcall(start)
                if not ok then close() elseif ready then nextCheck=0 end
                return
            end
            nextCheck=now()+0.075
            if not pcall(poll) then close() end
        end)
        on("phone_state",function(n) if n==-1 then dismiss() end end)
    end
    return {close=close}
end
