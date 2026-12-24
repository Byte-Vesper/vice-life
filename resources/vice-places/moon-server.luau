-- One active paper order per account. Network slots and vehicle names are
-- presentation details. No garage, health, insurance or account exports.
function PalmaDispatch(api)
    local M=Palma
    local active,index,stored,last={},{},{},{}
    local serial=0
    local function plain(line)
        return {line=line,actions={},simulated=true,stage="desk"}
    end
    local function send(id,v) net.emit(id,"moon:card",v) end
    local function who(seat)
        local p=seat and seat.id and player(seat.id)
        if api.free(p) and p.key==seat.key then return p end
    end
    local function near(a,b)
        return api.foot(a) and api.foot(b) and math.abs(a.pos.z-b.pos.z)<=1.5 and api.dist(a.pos,b.pos)<=4
    end
    -- An invitation belongs to the two accounts on the last joint slip.
    -- Slot numbers, names, paint and server-only links never go on a receipt.
    local rematch={}
    local function retire(key)
        local r=rematch[key]
        if r then rematch[r.owner]=nil;rematch[r.mechanic]=nil end
    end
    local function begin(s)
        for _,seat in s.seats do retire(seat.key) end
    end
    local function remember(s)
        if s.solo or not s.work or not s.work.receipt then return end
        local w=s.work
        local r={owner=s.seats[2].key,mechanic=s.seats[1].key,
            example=if w.vin==w.id.."-A" then "second" else "first",tag=w.id}
        rematch[r.owner]=r;rematch[r.mechanic]=r
    end
    local function match(p,q)
        local r=rematch[p.key]
        if r and r.owner==p.key and r.mechanic==q.key
            and not stored[p.key] and not stored[q.key] then return r end
    end
    local function slip(key)
        local v,r=last[key],rematch[key]
        if v and r and r.owner==key and not stored[key] and not stored[r.mechanic] then
            v=table.clone(v)
            v.line..=" Face your partner to swap roles or use /moon swap."
        end
        return v
    end
    local function offer(s,i,v)
        v.line=if i==1 then "Your turn as owner. Waiting for your last partner. No key issued."
            else "Swap roles for a different paper coupe? You’ll be the mechanic. The last bill stays closed."
        if i==2 then table.insert(v.actions,{id="switch",label="Take the mechanic’s side · New coupe"}) end
    end
    local function inviteBack(p,street)
        local r=rematch[p.key]
        if r and p.key==r.owner then
            for _,q in players() do
                if q.key==r.mechanic and near(p,q) and match(p,q) and not index[q.key]
                    and api.idle(p) and api.idle(q) then
                    return street(p,q,"moon/swap",r.tag)
                end
            end
        end
        send(p.id,plain("Meet your last repair partner on foot. Only the last mechanic can offer the swap."))
    end

    local function invalidate(s)
        for _,seat in s.seats do seat.card=nil end
    end
    local function close(s,line)
        active[s]=nil
        remember(s)
        local w=s.work
        if w and w.stored then
            if s.seats[2] then w.partnerKey=s.seats[2].key end
            w.returnTag=random.token(16)
            stored[s.seats[1].key]=w
        end
        for i,seat in s.seats do
            index[seat.key]=nil
            local v
            if w and w.receipt then
                v=M.view(w,i,s.solo)
                last[seat.key]=v
                v=slip(seat.key)
            elseif w and w.stored then
                v=plain(if i==1 then (if w.partnerKey then "Stored free. Keys home. Face your mechanic to finish together. Finish solo with /moon resume." else "Keys home. Finish solo with /moon resume.") else "Key returned. The owner can invite you back or finish solo.")
            elseif s.returning then
                v=plain(line.." Repair still stored.")
            else v=plain(line) end
            local p=who(seat)
            if p then send(p.id,v) end
        end
    end
    local function observe(s)
        if not s.work and now()>=s.expires then close(s,"Offer expired. No checkout.");return end
        for _,seat in s.seats do
            if seat.id and not who(seat) then
                if not s.work then close(s,"Invitation closed.");return end
                seat.id=nil;invalidate(s)
            end
        end
        local a,b=who(s.seats[1]),who(s.seats[2])
        if s.street and not s.work and not near(a,b) then
            return close(s,"Invitation closed. Meet again on foot. No checkout.")
        end
        return {a,b,ready=if s.solo then api.foot(a) else near(a,b)}
    end
    local function snapshot(s,i,people)
        local seat=s.seats[i]
        local peer=people[3-i]
        local v
        if s.work then
            v=M.view(s.work,i,s.solo)
            if v.stage=="drive" and v.key=="owner" and s.street=="moon/return" then
                v.line="Key with the owner. Check in the same paper coupe at Palma’s."
                for _,action in v.actions do
                    if action.id=="intake" then action.label="Check the coupe in at Palma’s" end
                end
            end
            if not people.ready then
                v.line=if not s.solo and not peer then "Partner away. Meet again to rejoin or type /moon to check the sheet."
                    else "Stand still together on foot within 4 m on the same level."
                v.actions={v.actions[#v.actions]}
            end
        else
            v=plain(if i==1 then "Waiting for a mechanic. No key issued." else "Join a paper test drive and repair? The owner can lend you the coupe tonight.")
            if s.returning then
                v.line=if i==1 then "Waiting for your mechanic. The coupe stays stored."
                    else "Finish the stored repair together? An existing estimate needs fresh approval."
            end
            if s.street=="moon/swap" then offer(s,i,v)
            elseif i==2 then table.insert(v.actions,{id="join",label=if s.returning then "Finish our repair together" else "Join Palma’s practice run"}) end
            table.insert(v.actions,{id="pass",label="Pass · No checkout"})
        end
        if peer then v.friend=peer.id end
        -- A parallel lamp or wheel check may arrive first. Keep a seat's
        -- permission if its own choices, partner and quote are unchanged.
        local sig=v.stage.."/"..tostring(v.version).."/"..tostring(v.friend).."/"..tostring(people.ready)
        for _,a in v.actions do sig..="/"..a.id end
        if not seat.card or seat.card.sig~=sig then
            seat.card={sig=sig,ticket=random.token(16),version=v.version}
        end
        v.ticket=seat.card.ticket
        return v,seat.card
    end
    local function publish(s,force,feedback)
        local people=observe(s)
        if not people then return end
        for i,seat in s.seats do
            if people[i] then
                local v,card=snapshot(s,i,people)
                if force==i and feedback then v.feedback=feedback end
                if force==i or not card.sent or card.line~=v.line or now()-card.sent>=3 then
                    card.sent=now();card.line=v.line;send(seat.id,v)
                end
            end
        end
    end
    local function start(p,verb,example)
        if not api.foot(p) then return send(p.id,plain("Stand still on foot in Free Roam.")) end
        local s={seats={{key=p.key,id=p.id}},solo=verb~="invite",expires=now()+30}
        if verb=="resume" then
            local w=stored[p.key]
            if not w or not M.resume(w) then return send(p.id,plain("No matching stored sheet. No charge.")) end
            s.work=w;stored[p.key]=nil
        else
            if stored[p.key] then return send(p.id,plain("Finish your stored order with /moon resume first.")) end
            if not s.solo then
                local partner
                for _,other in players() do
                    if api.free(other) and other.key~=p.key and not index[other.key] and near(p,other) then
                        if partner then return send(p.id,plain("Stand beside just one available partner.")) end
                        partner=other
                    end
                end
                if not partner then return send(p.id,plain("Stand together on foot within 4 m or use /moon solo.")) end
                s.seats[2]={id=partner.id,key=partner.key}
            end
            serial+=1;s.number="P"..serial
            if example=="second" or example=="empty" then s.example=example end
            if s.solo then s.work=M.new(s.number,s.example) end
        end
        if s.work then begin(s) end
        active[s]=true
        for _,seat in s.seats do index[seat.key]=s end
        publish(s)
    end
    -- Inside PalmaDispatch. Use its one seat index, clock, stored sheet and
    -- publisher. No lookup by name, vehicle model, plate or previous slot.
    local function available(p,q)
        return near(p,q) and p.key~=q.key and api.idle(p) and api.idle(q)
    end
    local function option(p,q)
        if not near(p,q) or p.key==q.key then return end
        local s=index[p.key]
        if s then
            if not s.work or s.solo or index[q.key]~=s then return end
            local i=if s.seats[1].key==p.key then 1 else 2
            if s.seats[i].id or s.seats[3-i].key~=q.key then return end
            return "moon/back",s.work.id,"Rejoin the repair at Palma’s",i
        end
        if index[q.key] then return end
        local w=stored[p.key]
        if w then
            if w.partnerKey==q.key then
                return "moon/return",w.returnTag,"Ask to finish our repair at Palma’s"
            end
            return
        end
        local r=match(p,q)
        if r and available(p,q) then return "moon/swap",r.tag,"Swap roles · My turn as owner" end
        local lot=api.lot(p,q)
        if lot then return "moon/start",lot,"Keep the Moon · Practice repair" end
    end
    local function street(p,q,verb,stamp)
        local choice,tag,label,i=option(p,q)
        if not choice then return end
        if not verb then return {verb=choice,stamp=tag,label=label} end
        if choice~=verb or tag~=stamp or not available(p,q) then return end
        if i then
            -- Rebind only the returning account. Two disconnected partners
            -- each opt back in. Never approve work as a side effect of rejoin.
            local s=index[p.key]
            s.seats[i].id=p.id
            invalidate(s)
            return publish(s,i)
        end
        -- Reserve both seats, but leave the paper car in storage until both
        -- agree. Decline, timeout and either disconnect release only the offer.
        local s={seats={{id=p.id,key=p.key},{id=q.id,key=q.key}},solo=false,
            expires=now()+30,returning=stored[p.key],street=choice,tag=tag}
        if not s.returning and choice~="moon/swap" then serial+=1;s.number="P"..serial end
        active[s]=true;index[p.key]=s;index[q.key]=s
        publish(s)
    end
    local function accept(s,a,b)
        if s.street and not available(a,b) then return false end
        if s.street=="moon/start" and api.lot(a,b)~=s.tag then return false end
        if s.street=="moon/swap" then
            local r=match(a,b)
            if not r or r.tag~=s.tag then return false end
            serial+=1
            s.work=M.new("P"..serial,r.example)
            return true
        end
        local w=s.returning
        if not w then s.work=M.new(s.number,s.example);return true end
        if stored[a.key]~=w or w.partnerKey~=b.key or w.returnTag~=s.tag then return false end
        if not M.resume(w) then return false end
        stored[a.key]=nil;s.returning=nil;s.work=w
        return true
    end

    net.on("moon:act",function(id,msg)
        local p=player(id)
        if not api.free(p) or type(msg)~="table" or type(msg.action)~="string" or #msg.action>16 then return end
        local verb=msg.action
        local s=index[p.key]
        if not s then
            if verb=="swap" then return inviteBack(p,street) end
            if verb=="invite" or verb=="solo" or verb=="resume" then return start(p,verb,msg.example) end
            if stored[p.key] then return send(id,plain(if stored[p.key].partnerKey then "Stored free. Face your mechanic to finish together. Finish solo with /moon resume." else "Stored free. Finish solo with /moon resume.")) end
            return send(id,slip(p.key) or plain("Palma’s · /moon invite or /moon solo. Practice only."))
        end
        local people=observe(s)
        if not people then return end
        local i=if s.seats[1].key==p.key then 1 else 2
        local seat=s.seats[i]
        if not seat.id and verb~="view" then return end
        if not seat.id then seat.id=id;invalidate(s);return publish(s,i) end
        if seat.id~=id then return end
        if verb=="view" then return publish(s,i) end
        local v,card=snapshot(s,i,people)
        if msg.ticket~=card.ticket then return publish(s,i,"Sheet refreshed. Check the current choices.") end
        if not s.work then
            if verb=="pass" then return close(s,"Invitation declined. No checkout.") end
            local reply=if s.street=="moon/swap" then "switch" else "join"
            if i~=2 or verb~=reply then return end
            if not people.ready then return close(s,"Too far apart. Invite again on foot.") end
            if not accept(s,people[1],people[2]) then
                return close(s,"Invitation closed. No checkout or change to stored work.")
            end
            begin(s)
        else
            if not people.ready and verb~="store" and verb~="leave" then return publish(s,i) end
            local ok,reason=M.play(s.work,i,s.solo,verb,card.version)
            if not ok then return publish(s,i,reason or "Hold for review. No charge.") end
            if s.work.receipt or s.work.stored then return close(s) end
        end
        publish(s,i)
    end)
    on("player_left",function(p)
        local s=index[p.key]
        if not s then return end
        for _,seat in s.seats do
            if seat.id==p.id and seat.key==p.key then
                if not s.work then return close(s,"Invitation closed.") end
                seat.id=nil;invalidate(s);publish(s);return
            end
        end
    end)
    set_interval(500,function() for s in active do publish(s) end end)
    return street
end
