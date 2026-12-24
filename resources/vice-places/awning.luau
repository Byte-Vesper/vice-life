-- Wrong Level. A scripted incident has no link to the game's injury or respawn state.
-- Only this module settles a patient. Time and proximity come from the server.
AwningCall={}
do
    local A=AwningCall
    local function change(c) c.rev+=1 end
    local function admit(c,p,why)
        if p.outcome then return end
        p.outcome="transport";p.reason=why
        p.quote=math.clamp(p.sample-100,0,150)
        c.offer=nil;c.assist=nil
        change(c)
    end
    local function discharge(c,p,contribute)
        if p.receipt or p.outcome~="transport" then return end
        local fee=if contribute then p.quote else 0
        p.receipt={number=p.number,paid=fee,left=p.sample-fee,fund=150-fee,simulated=true}
        change(c)
    end
    function A.new(number,mode,sample,t)
        local c={number=number,mode=mode,rev=1,due=t+60,patients={},kit=1,shared=false}
        for i=1,(if mode=="both" then 2 else 1) do
            c.patients[i]={number=number.."-"..i,sample=sample}
        end
        if mode=="serious" then admit(c,c.patients[1],"Hospital required") end
        return c
    end
    function A.finished(c)
        for _,p in c.patients do if not p.receipt then return false end end
        return true
    end
    local function stop(c)
        if c.assist or c.offer then
            c.assist=nil;c.offer=nil;c.interrupted=true
            change(c)
        end
    end
    function A.drop(c,i)
        -- The Suncoast reconnect trial owns its own clock. Never renew aid here.
        stop(c)
        local p=c.patients[i]
        if p and p.outcome=="transport" then discharge(c,p,false) end
        change(c)
    end
    function A.tick(c,t,scene)
        for i,p in c.patients do
            if not p.outcome and t>=c.due then admit(c,p,"Medic 12 arrived") end
            if p.outcome=="transport" and not scene.online[i] then discharge(c,p,false) end
        end
        local a=c.assist
        if not (a or c.offer) then return end
        if (c.offer and c.offer~=scene.pair) or not scene.close or c.kit~=1 or not scene.online[1] or not scene.online[2] then return stop(c) end
        if not a then return end
        -- Require continuous observations of the same consenting pair. A stalled
        -- tick or moving away and back cannot count as five seconds together.
        if not a.accepted or scene.pair~=a.pair or t-a.observed>1 or t<a.observed then return stop(c) end
        a.observed=t
        if t<a.finish then return end
        local p=c.patients[1]
        if p.outcome then return stop(c) end
        p.outcome="assisted";p.receipt={number=p.number,simulated=true,used=1}
        c.assist=nil;c.offer=nil;c.kit=0
        change(c)
    end
    local function row(v,id,label,face)
        table.insert(v.actions,{id=id,label=label,face=face or false})
    end
    function A.view(c,i,t,scene)
        local p=c.patients[i]
        local subject=p or c.patients[1]
        local v={title="Wrong Level · "..subject.number,actions={},simulated=true,kit=c.kit,
            outcome=subject.outcome,number=subject.number,role=if p then "patient" else "helper"}
        if subject.outcome=="assisted" then
            v.line="Back on your feet. One practice kit used. No charge."
        elseif subject.outcome=="transport" then
            if not p then
                v.line="Medic 12 took over. Practice kit kept. Your partner chooses their own exit."
            elseif p.receipt then
                v.receipt=table.clone(p.receipt)
                v.line="Exit 3 · Free shuttle. Paper share $"..p.receipt.paid.." · Fund $"..p.receipt.fund.." · Left $"..p.receipt.left.."."
            else
                v.line=p.reason..". Free shuttle · Exit 3. Paper balance $"..p.sample..(if p.quote>0 then ". Optional share $"..p.quote.."." else ".")
                row(v,"free","Community fund · Free exit",true)
                if p.quote>0 then row(v,"share","Contribute $"..p.quote.." on paper",true) end
            end
        else
            v.seconds=math.max(0,math.ceil(c.due-t))
            v.title=v.title.." · "..v.seconds.."s"
            if c.assist then
                v.progress=5-math.max(0,math.ceil(c.assist.finish-t))
                v.line="Stay together · "..v.progress.."/5 seconds. Either person can stop."
                row(v,"stop","Stop assist · Keep kit",true)
            elseif c.offer then
                v.line=if p then "Partner offered one practice kit. Stay beside them for five seconds." else "Waiting for consent. Keep close."
                if p then row(v,"accept","Accept help · Five seconds",true) end
                row(v,"stop",if p then "Decline help" else "Withdraw offer",true)
            elseif c.mode=="both" then
                v.line="Both down in this drill. Choose care independently."
            elseif c.mode=="solo" or c.left then
                v.line="No helper available. Go straight to care for free."
            elseif p then
                v.line=if not c.shared then "Inez • What can you see? Freezer under beam 7."
                    elseif not scene.online[2] then "Clue sent. Partner offline. Medic 12 is coming."
                    elseif c.interrupted then "Stopped. The kit is safe. Your partner can offer again."
                    else "Clue sent. Your partner can offer a practice kit at the ramp."
                if not c.shared then row(v,"clue","Share · Freezer under beam 7",true) end
            else
                v.line=if c.shared then "Passenger • Freezer under beam 7." else "Pick an entrance or wait for the passenger’s clue."
                if c.door=="ramp" then
                    v.line=if scene.close then (if c.interrupted then "Kit kept. Offer again when ready." else "Bait shop ramp. Offer the kit on foot.")
                        else "Bait shop ramp. Stand within 3 m on the same level."
                    if scene.close and c.kit==1 then row(v,"offer","Offer practice kit",true) end
                else
                    if c.door=="deck" then v.line="Inez • They can hear you up there. Try the ramp." end
                    if c.door~="deck" then row(v,"deck","Check bridge deck",true) end
                    row(v,"ramp","Take bait shop ramp",true)
                end
            end
            if p then
                row(v,"hospital","Hospital now · Review paper share",true)
                row(v,"free","Skip to free discharge",true)
            else row(v,"leave","Leave drill · No cost",true) end
        end
        return v
    end
    function A.act(c,i,verb,t,scene)
        A.tick(c,t,scene)
        local allowed=false
        for _,r in A.view(c,i,t,scene).actions do if r.id==verb then allowed=true;break end end
        if not allowed then return false end
        local p=c.patients[i]
        if verb=="hospital" or verb=="free" or verb=="share" then
            admit(c,p,"Hospital now")
            if verb~="hospital" then discharge(c,p,verb=="share") end
        elseif verb=="clue" then c.shared=true
        elseif verb=="deck" or verb=="ramp" then c.door=verb
        elseif verb=="offer" then c.offer=scene.pair;c.interrupted=false
        elseif verb=="accept" then
            if c.offer~=scene.pair then stop(c);return false end
            c.assist={pair=scene.pair,accepted=true,finish=t+5,observed=t}
            c.offer=nil
        elseif verb=="stop" then stop(c)
        elseif verb=="leave" then stop(c);c.left=true
        else return false end
        change(c)
        return true
    end
end
