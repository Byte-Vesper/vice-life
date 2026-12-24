-- Local practice calls. One invitation per account, explicit acceptance, no
-- outside writes. The most recent result survives reconnect in this process.
function AwningDispatch(api)
    local A=AwningCall
    local active,byKey,last,limits={},{},{},{}
    local serial=0
    local function live(p) return p and api.free(p) and p.key~="" end
    local function tell(id,v) net.emit(id,"awning:card",v) end
    local function plain(line)
        return {title="Blue awning · Practice",line=line,actions={},simulated=true}
    end
    local function unbind(s)
        for _,seat in s.seats do if byKey[seat.key]==s then byKey[seat.key]=nil end end
        active[s]=nil
    end
    local function person(seat)
        local p=seat and seat.id and player(seat.id)
        if live(p) and p.key==seat.key then return p end
    end
    local function cancel(s,line)
        for _,seat in s.seats do
            local p=person(seat)
            if p then tell(p.id,plain(line)) end
        end
        unbind(s)
    end
    local function nearby(a,b,r)
        return a and b and api.foot(a) and api.foot(b) and math.abs(a.pos.z-b.pos.z)<=1.5
            and api.dist(a.pos,b.pos)<=r or false
    end
    local function disconnect(s,i,t)
        if not s.call then cancel(s,"Invitation closed. No call started.");return end
        local seat=s.seats[i]
        seat.id=nil;seat.card=nil
        A.drop(s.call,i)
    end
    local function sample(s)
        local a,b=person(s.seats[1]),person(s.seats[2])
        return {online={a~=nil,b~=nil},close=nearby(a,b,3),
            pair=if a and b then s.seats[1].link..s.seats[2].link else nil}
    end
    local function attach(seat,p)
        seat.id=p.id;seat.link=random.token(16);seat.card=nil
    end
    local function observe(s,t)
        if not s.call and t>=s.untilTime then return cancel(s,"Invitation expired. No kit used.") end
        for i,seat in s.seats do
            if seat.id and not person(seat) then
                disconnect(s,i,t)
                if not active[s] then return end
            end
        end
        local scene=sample(s)
        if s.call then A.tick(s.call,t,scene) end
        return scene
    end
    local function snapshot(s,i,t,scene)
        local seat=s.seats[i]
        local peer=person(s.seats[3-i])
        local v
        if s.call then
            v=A.view(s.call,i,t,scene)
        else
            local title=if s.mode=="both" then "Both down" else "Wrong Level"
            v=plain(if i==1 then "Waiting for your partner. No clock yet."
                else title.." · Fictional emergency. Join this free drill?")
            if i==2 then table.insert(v.actions,{id="join",label="Join · "..title,face=true}) end
            table.insert(v.actions,{id="pass",label="Decline practice call",face=true})
        end
        if peer then v.friend=peer.id end
        -- Changing roles, links, proximity or permission invalidates old clicks.
        local sig=tostring(if s.call then s.call.rev else 0).."/"..seat.link.."/"..(scene.pair or "").."/"..tostring(scene.close)
        -- In the two-patient drill each discharge is private. A partner's
        -- simultaneous choice cannot revoke the other patient's own quote.
        if s.call and s.mode=="both" then
            sig=seat.link.."/"..tostring(v.outcome)
        end
        local card=seat.card
        if not card or card.sig~=sig then
            card={sig=sig,ticket=random.token(16)}
            seat.card=card
        end
        v.ticket=card.ticket
        if s.call and s.call.patients[i] then v.exit=seat.link end
        return v,card
    end
    local function publish(s,t,forceId)
        local scene=observe(s,t)
        if not scene then return end
        local done=s.call and A.finished(s.call)
        -- Release either patient before issuing the remaining partner's ticket.
        for i,seat in s.seats do
            local patient=s.call and s.call.patients[i]
            local handedOff=s.call and not patient and s.call.patients[1].outcome=="transport"
            if not seat.released and (done or handedOff or (patient and patient.receipt)) then
                local v=snapshot(s,i,t,scene)
                v.actions={};v.friend=nil;v.ticket=nil;v.exit=nil
                last[seat.key]=v
                local p=person(seat)
                if p then tell(p.id,v) end
                seat.released=true;seat.id=nil
                byKey[seat.key]=nil
            end
        end
        if done then return unbind(s) end
        scene=sample(s)
        for i,seat in s.seats do
            local p=person(seat)
            if p then
                local v,card=snapshot(s,i,t,scene)
                if forceId==p.id or card.friend~=v.friend or not card.sent or card.sent~=(v.seconds or -1) or t-card.at>=3 then
                    tell(p.id,v);card.friend=v.friend;card.sent=v.seconds or -1;card.at=t
                end
            end
        end
    end
    local function start(p,mode,sampleCash,t)
        if not api.foot(p) then return tell(p.id,plain("Stand still on foot in Free Roam.")) end
        local s={mode=mode,sample=sampleCash,seats={{key=p.key}},untilTime=t+30}
        if mode=="invite" or mode=="both" then
            local friend
            for _,q in players() do
                if live(q) and q.key~=p.key and not byKey[q.key] and nearby(p,q,4) then
                    if friend then return tell(p.id,plain("Stand within 4 m of just one free partner.")) end
                    friend=q
                end
            end
            if not friend then return tell(p.id,plain("Stand together on foot within 4 m or use /awning solo.")) end
            s.seats[2]={key=friend.key};attach(s.seats[2],friend)
        end
        serial+=1;s.number="M"..serial
        attach(s.seats[1],p)
        if not s.seats[2] then s.call=A.new(s.number,mode,s.sample,t) end
        active[s]=true
        for _,seat in s.seats do byKey[seat.key]=s end
        publish(s,t)
    end
    local modes={invite=true,both=true,solo=true,serious=true}
    local function request(id,msg)
        local p,t=player(id),now()
        if not live(p) or type(msg)~="table" or type(msg.action)~="string" or #msg.action>20 then return end
        local verb=msg.action
        if verb~="free" and limits[id] and t<limits[id] then return end
        limits[id]=t+0.1
        local s=byKey[p.key]
        if not s then
            if modes[verb] then
                local amount=if msg.sample==350 or msg.sample==140 then msg.sample else 0
                return start(p,verb,amount,t)
            end
            return tell(id,last[p.key] or plain("Stand together. /awning invite or /awning solo. Practice only."))
        end
        local i=if s.seats[1].key==p.key then 1 else 2
        local seat=s.seats[i]
        local scene=observe(s,t)
        if not scene then return end
        if not seat.id then attach(seat,p);return publish(s,t,id) end
        if seat.id~=id then return end
        local v=snapshot(s,i,t,scene)
        -- Free exit stays valid if a proximity change just replaced the action list.
        local ok=verb=="free" and v.exit~=nil and v.exit==msg.exit and not v.receipt
        for _,a in v.actions do if a.id==verb and v.ticket==msg.ticket then ok=true end end
        if not ok then return publish(s,t,id) end
        if not s.call then
            if verb=="pass" then return cancel(s,"No call started. The kit stays with you.") end
            if not nearby(person(s.seats[1]),person(s.seats[2]),4) then
                return cancel(s,"Crew moved away. Invite again together.")
            end
            s.call=A.new(s.number,s.mode,s.sample,t)
        elseif A.act(s.call,i,verb,t,scene) and verb=="leave" then
            byKey[p.key]=nil;s.seats[2]=nil
            tell(id,plain("You left. Kit kept. Your partner still has free transport."))
        end
        publish(s,t)
    end
    net.on("awning:act",request)
    on("player_left",function(p)
        limits[p.id]=nil
        local s=p.key and byKey[p.key]
        if s then
            for i,seat in s.seats do
                if seat.key==p.key and seat.id==p.id then disconnect(s,i,now());break end
            end
        end
    end)
    on("player_joined",function(p)
        -- No previous game's ticket is sent to a reused player slot.
        limits[p.id]=nil
    end)
    set_interval(250,function()
        local t=now()
        for s in active do publish(s,t) end
    end)
end
