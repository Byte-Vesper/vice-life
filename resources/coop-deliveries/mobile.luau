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
    local exploring,page=false,1
    local function mapped(action,fallback)
        if input and input.action_key then
            local ok,key=pcall(input.action_key,action)
            if ok and type(key)=="string" and key~="" and #key<=12 and not key:find("[%c~]") then
                return if key==" " then "Space" else key
            end
        end
        return fallback
    end
    local function targetName() return mapped("target","Target") end
    local function menuName() return mapped("spawn","Menu") end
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
    -- Build 198 reports home tile focus separately from rows in an open app.
    -- Drain events even when another page owns the keyboard. Never replay a
    -- selection made on a covered screen when focus returns.
    local paused=false
    local function covered()
        for _,probe in {input and input.overlay_busy,IsNuiFocused,IsTitleOverlayOpen,map and map.is_open} do
            if probe then
                local ok,v=pcall(probe)
                if not ok or v then return true end
            end
        end
        return false
    end
    local function leaving(n)
        return n==-1 or n==5 or n==14 or n==13 or n==0 or n==4
    end
    local function unavailable()
        if not phone.state then return false end
        local ok,n=pcall(phone.state)
        return not ok or leaving(n)
    end
    local lastRows
    local priorInvite,expires,changeNote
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
        paused=false;priorInvite=nil;expires=nil;changeNote=nil
        if opened then pcall(show,{"Checking dispatch..."},{},nil) end
        checking=false;exploring=false;page=1;opened=false;actions={};stamp=nil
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
        if not s.free then checking=false;exploring=false;page=1;accounts=nil end
        local incoming=s.free and s.invite
        if priorInvite and not s.partner and not s.job and s.free then
            if not incoming then changeNote="Invite ended · No crew formed"
            elseif priorInvite~=s.stamp then changeNote="Invite changed · Check who sent it" end
        end
        priorInvite=if incoming then s.stamp else nil
        expires=if incoming then now()+math.max(0,incoming.left) else nil
        if checking then
            if incoming then line("Crew invite · Return to review") end
            compare(line,s.wallet,accounts)
            line("Back to crew","shift")
            show(rows,verbs,s.stamp)
            return
        end
        if exploring and not (s.invite or s.job) then
            line("Back to crew","shift")
            line(menuName().." · Vice Life")
            line("  Delivery board · Crew & receipts")
            line("  Suncoast · Start or resume a case")
            line("  Wardrobe · Preview or wear a look")
            line("  Dealership · Browse vehicles")
            line("City Guide · Places & crew")
            line("  Fitting rooms, salons & garages")
            line("  Sunset · Bowling & nights out")
            line("Parts for two · Set work GPS to Mari")
            line("Toggle driving display","display")
            show(rows,verbs,s.stamp)
            return
        end
        exploring=false
        if changeNote and not s.partner and not s.job and s.free then line(changeNote)
        elseif s.notice then line(s.notice) end
        changeNote=nil
        if not s.free then
            line("Return to Free Roam")
            line("Then open Vice Life again")
        elseif s.job then
            page=1
            local j=s.job
            line((j.role or "Courier").."  /  $"..j.pay.." each")
            line(if j.field then (if j.recover then (if j.role=="Driver" then "Park for your runner" else "Recover bag beside car") else stages[j.phase] or "Parts run")
                else (if s.stage=="pickup" then "Collect at "..j.pickup else "Drop at "..j.destination))
            local street=api.street()
            if street then line(street) end
            line("With "..short(s.partner,21))
            line("Set work GPS replaces your pin")
            line("Toggle driving display","display")
            line(menuName().." · Vice Life · Delivery board")
        elseif s.partner then
            page=1
            line("Crew  /  "..short(s.partner,21))
            if not s.ready then line("Storage offline · Ask your host")
            elseif s.holdPayment then line("Both check My receipt on the board")
            elseif s.wait>0 then line("Next run in "..s.wait.."s")
            elseif not s.together then line("Meet in Free Roam · Within "..(s.gather or 100).." m")
            elseif s.leader then
                line("On foot · Face partner within 4 m")
                line(targetName().." · Check or take delivery")
            else
                line("Your leader takes the delivery")
                line("Stay close for both stops")
            end
            line(menuName().." · Vice Life · Delivery board")
        elseif s.invite then
            page=1
            line("Join "..short(s.invite.name,21),"accept")
            line("Delivery invite · "..s.invite.left.."s left")
            line("Back to leave it unanswered")
        else
            local people={}
            for _,who in s.people or {} do
                if not who.unavailable then table.insert(people,who) end
            end
            if page>#people then page=1 end
            if #people==0 then
                line("Need a partner · Both join Free Roam")
            else
                for i=page,math.min(page+2,#people) do
                    local who=people[i]
                    local name=short(who.name,17).." #"..who.id
                    if who.sent then line("Waiting for "..name)
                    else line("Invite "..name,"invite_"..who.id) end
                end
                if #people>3 then line(if page+3>#people then "First partners" else "More partners","more") end
            end
        end
        if s.free then
            line(if amount(s.wallet) then "Wallet check  /  $"..s.wallet else "Wallet check  /  Unavailable","wallet")
            if not s.job then line("Find activities","explore") end
        end
        if not s.ready then
            if not s.partner then line("Receipts offline · Ask your host") end
        elseif s.receipt then
            local r=s.receipt
            line("Last run #"..r.job.."  /  $"..r.amount)
            line(states[r.state] or "Check receipt")
            if r.parts then line("Parts runs  /  "..r.parts) end
        elseif s.free and not s.partner and not s.invite and not s.job then
            line("Two couriers · Both earn full pay")
            line("On foot · Face a friend within 4 m")
            line(targetName().." · Invite to deliver")
        end
        show(rows,verbs,s.stamp)
    end
    net.on("coop:mobileSheet",function(s)
        if not id or not opened or paused or type(s)~="table" or s.session~=session or s.seq~=seq or s.seq<=updated then return end
        updated=s.seq
        if not pcall(render,s) then close() end
    end)
    local function start()
        if not phone.available() then return false end
        id=phone.app_add(NAME,"Vice Life",nil,"a4feb6f7")
        assert(type(id)=="string" and id~="")
        assert(phone.capture(id)~=false)
        phone.screen_texts(NAME,{
            ["0C7108C0"]="Vice Life",["8C61189D"]="Jobs & city help",
            ["BF03BCA5"]="My controls",["26806143"]="Start here · Crew",
            ["4E692A09"]="Job or Mari · Replaces pin",["22D8A919"]="Set work GPS",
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
        paused=false;priorInvite=nil;expires=nil;changeNote=nil
        checking=false;exploring=false;page=1;session+=1;seq=0;updated=0;opened=true
        show({"Checking dispatch..."},{},nil)
        request()
    end
    local function poll()
        local batch=phone.events()
        if not opened and #batch==0 then return end
        if unavailable() then dismiss();return end
        local coveredNow=covered()
        local ignore=coveredNow or paused
        if opened and coveredNow and not paused then
            paused=true
            show({"Input paused · Close the other menu"},{},nil)
        end
        if opened and not ignore and expires and now()>=expires and updated==seq and not checking then
            expires=nil;ignore=true
            show({"Checking invitation…"},{},nil);request()
        end
        for _,e in batch do
            -- "lost" only means a home tile lost highlight. A new "focus"
            -- means the phone has actually returned to its home grid.
            if e.kind=="focus" then dismiss();continue end
            if ignore and e.kind=="select" then continue end
            if coveredNow and e.kind=="launch" and e.app==id then
                dismiss();opened=true;paused=true
                session+=1;seq=0;updated=0
                show({"Input paused · Close the other menu"},{},nil)
                continue
            end
            if e.kind=="exit" then dismiss() end
            if e.app~=id then
                if e.kind=="launch" or e.kind=="taken" then dismiss() end
                continue
            end
            if e.kind=="back" and e.list then
                checking=false;exploring=false;page=1
                if opened then show({"Checking dispatch..."},{},nil);request() end
            elseif e.kind=="back" then dismiss()
            elseif e.kind=="launch" then begin()
            elseif e.kind=="select" and not e.list and opened then
                if e.index==0 then
                    api.controls(menuName(),targetName())
                elseif e.index==1 and now()-requested>0.5 and updated==seq then request()
                elseif e.index==3 then api.gps() end
            elseif e.kind=="select" and e.list and opened and type(e.index)=="number" then
                local verb=actions[e.index+1]
                if verb and now()>=allowedAt and updated==seq then
                    if verb=="display" then
                        allowedAt=now()+0.35;api.toggle()
                    elseif verb=="wallet" or verb=="shift" or verb=="more" or verb=="explore" then
                        checking=verb=="wallet";exploring=verb=="explore"
                        if verb=="more" then page+=3 end
                        request()
                        show({"Checking..."},{},nil)
                    else
                        request(verb)
                        show({"Checking crew..."},{},nil)
                    end
                end
            end
        end
        if coveredNow then return end
        if paused and opened then
            paused=false
            show({"Checking crew…"},{},nil);request()
            return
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
        on("phone_state",function(n) if leaving(n) then dismiss() end end)
    end
    return {close=close}
end
