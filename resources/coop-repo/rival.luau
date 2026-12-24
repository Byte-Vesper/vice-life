-- The Missing Magnet. All inputs are owner decisions, never amounts or identities
-- from the browser. Replay version 1 with the same terms even if a later bid changes.
SuncoastRival={}
do
    local R=SuncoastRival
    local modes={yCounter="counter",yDeliver="crew",yJune="june",yPass="pass"}
    local service={counter="Counter pickup",crew="Crew delivery",june="June Park delivers",pass="Stand down"}
    local function owner(b,key)
        for _,m in b.members do if m.key==key then return m end end
    end
    function R.available(b,key)
        return b.closed and b.count>0 and not b.job and owner(b,key)~=nil
    end
    local function invitation(b,n,refs)
        return {id="P"..b.deed.."-"..n,number=n,rev=1,stage="quote",refs=refs,
            client="Pier Nine",rival="White Heron",rivalFee=600,base=350,mode="counter",votes={}}
    end
    local function quote(b)
        return b.pier or invitation(b,1,0)
    end
    local function price(q)
        if q.mode=="pass" then return 0 end
        return q.base+(if q.mode=="counter" then 0 else 200)
    end
    local function approved(b,q)
        for _,m in b.members do if not q.votes[m.key] then return false end end
        return true
    end
    -- Store the terms read by the actor in the existing ordered owner journal.
    -- A changed draft, another deed, or an old callback cannot sign this copy.
    function R.event(b,key,verb)
        local q=quote(b)
        return {kind="pier",version=1,actor=key,action=verb,invitation=q.id,revision=q.rev,
            client=q.client,rival=q.rival,rivalFee=q.rivalFee,refs=q.refs,base=q.base,mode=q.mode,fee=price(q)}
    end
    local function decide(b,q,key)
        local reason
        if q.mode=="pass" then reason="Crew stood down"
        elseif q.mode=="counter" then reason="The clerk needs signed delivery"
        elseif price(q)==q.rivalFee and q.refs<2 then reason="White Heron keeps the tie until First call" end
        local crew={}
        if not reason then for _,m in b.members do table.insert(crew,m.key) end end
        q.award={winner=if reason then q.rival else "Suncoast",reason=reason,crew=crew,by=key,
            invitation=q.id,revision=q.rev,fee=price(q),mode=q.mode}
        q.stage=if reason then "lost" else "dock"
    end
    function R.apply(b,e)
        if not R.available(b,e.actor) or type(e.action)~="string" then return false end
        local expected=R.event(b,e.actor,e.action)
        for field,value in expected do if e[field]~=value then return false end end
        local q=quote(b)
        local a=e.action
        if q.stage=="quote" then
            local mode=modes[a]
            if a=="yPrice" or (mode and mode~=q.mode) then
                if a=="yPrice" then
                    if q.mode=="pass" then return false end
                    q.base=if q.base==350 then 400 else 350
                else q.mode=mode end
                q.rev+=1
                q.votes={}
            elseif a=="yApprove" and not q.votes[e.actor] then
                q.votes[e.actor]=true
            elseif a=="yUndo" and q.votes[e.actor] then
                q.votes[e.actor]=nil
            elseif a=="ySubmit" and approved(b,q) then
                decide(b,q,e.actor)
            else return false end
        elseif q.stage=="dock" and a=="yRelay" then
            q.relay=e.actor
            q.stage="proof"
        elseif q.stage=="proof" and a=="yFile" then
            if #b.members>1 and q.relay==e.actor then return false end
            q.stage="filed"
            q.refs=math.min(2,q.refs+1)
            b.pierReceipt={id=q.id,readBy=q.relay,filedBy=e.actor,service=q.award.mode,
                fee=q.award.fee,references=q.refs}
        elseif (q.stage=="filed" or q.stage=="lost") and a=="yCallback" then
            q=invitation(b,q.number+1,q.refs)
        else return false end
        b.pier=q
        return true
    end
    function R.show(p,b,s,d,row)
        local q=quote(b)
        local mine=q.votes[p.key]
        local wage=if q.mode=="june" then 125 else 0
        local v={id=q.id,revision=q.rev,stage=q.stage,refs=q.refs,base=q.base,fee=price(q),
            wage=wage,margin=price(q)-wage,share=if q.mode=="pass" then 0 else 1500/#b.members,
            service=service[q.mode],rival=q.rival,rivalFee=q.rivalFee,crew={}}
        d.step="pier";d.pier=v
        for _,m in b.members do table.insert(v.crew,{name=m.name,ready=q.votes[m.key]==true}) end
        if q.award then v.winner=q.award.winner;v.reason=q.award.reason end
        if q.relay then v.reader=owner(b,q.relay).name end
        if b.pierReceipt then
            local r=b.pierReceipt
            v.slip={id=r.id,service=service[r.service],fee=r.fee,by=owner(b,r.filedBy).name}
        end
        if q.stage=="quote" then
            s.objective="The clerk needs a signature before launch. Changing price or service clears every signature."
            if approved(b,q) then row("ySubmit",if q.mode=="pass" then "Confirm stand-down" else "Submit $"..v.fee.." offer","primary") end
            if mine then row("yUndo","Withdraw signature")
            else row("yApprove",if q.mode=="pass" then "Agree to pass" else "Sign for $"..v.fee,"primary") end
            if q.mode~="pass" then row("yPrice",if q.base==350 then "Set base to $400" else "Set base to $350") end
            if q.mode~="crew" then row("yDeliver","Deliver together · +$200") end
            if q.mode~="june" then row("yJune","Send June · +$200, $125 wage") end
            if q.mode~="counter" then row("yCounter","Counter pickup · base only") end
            if q.mode~="pass" then row("yPass","Propose standing down") end
        elseif q.stage=="dock" then
            s.objective="Sign-out sheet • The clerk moved from the kiosk to the fuel dock. Pass the new stop along."
            row("yRelay",if q.mode=="june" then "Radio June · Fuel dock" else "Call the fuel dock","primary")
        elseif q.stage=="proof" then
            if #b.members>1 and q.relay==p.key then
                s.objective="Fuel dock sent. A partner can file the clerk’s signature."
            else
                s.objective=if q.mode=="june" then "June • The clerk signed at the fuel dock." else "Fuel dock • The clerk signed for the keys."
                row("yFile","File signed handoff","primary")
            end
        else
            s.objective=if q.stage=="lost" then v.reason..". No reference change." else "Signed at the fuel dock. The clerk kept your magnet."
            row("yCallback","Check the next launch list")
        end
        row("yHome","Owner’s desk")
    end
end
