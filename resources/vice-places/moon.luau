-- Keep the Moon. Paper records only. Never identify a car by its model or plate.
Palma={}
do
    local M=Palma
    local boxes={c7g="C7 gloss",c7s="C7 satin",c9s="C9 satin"}
    local function coupe(id,mark,code,finish)
        return {id=id,model="Coupe",mark=mark,code=code,finish=finish,condition=1,key="owner",parked=true}
    end
    function M.new(id,example)
        local a=coupe(id.."-A","crescent by fuel door","C7","satin")
        local b=coupe(id.."-B","scuff on rear arch","C9","satin")
        return {id=id,cars={[a.id]=a,[b.id]=b},vin=if example=="second" then b.id else a.id,
            stage="keys",cash=if example=="empty" then 0 else 500,version=0,premium=0,claims=0}
    end
    -- Cove credits eligible new parts directly to the shop. Never apply it to
    -- the original panel, labor, an unaccompanied loan or a second incident.
    function M.price(parts,covered,panel)
        local eligible=math.clamp(parts,0,500)
        local credit=if covered then math.clamp(eligible-100,0,300) else 0
        local finish=if panel then 80 else 0
        local crew=eligible-credit+finish
        return {parts=eligible,credit=credit,panel=finish,crew=crew,tess=crew+120}
    end
    local function renew(w)
        local c=w.cars[w.vin]
        w.version+=1
        local q=M.price(w.trip.parts,w.trip.covered,w.panel)
        q.number=w.version;q.vin=c.id;q.condition=c.condition;q.incident=w.trip.id
        w.quote=q;w.stage="estimate"
        w.approval=nil;w.codeShown=nil;w.finishShown=nil;w.checks=nil
    end
    local function approved(w)
        local a,q=w.approval,w.quote
        if not a or not q or a.version~=q.number or a.vin~=q.vin or a.incident~=q.incident then return false end
        if a.method=="basic" then return a.due==0 and (w.trip.loan or w.cash<q.crew and not w.panel) end
        return not w.trip.loan and (a.method=="tess" or a.method=="crew") and a.due==q[a.method] and a.due<=w.cash
    end
    local function valid(w)
        local c,t,q=w.cars[w.vin],w.trip,w.quote
        if not c or c.id~=w.vin or w.receipt or w.claims~=0 then return false end
        if not t then return not q and c.key=="owner" and c.parked end
        if t.vin~=c.id or c.condition~=t.condition or t.old~=c.mark or t.code~=c.code or t.finish~=c.finish then return false end
        if not w.stored then
            if w.stage=="drive" then
                if c.key~="tonight" and c.key~="owner" then return false end
            elseif not c.parked or c.key~="shop" or not c.broken then return false end
        end
        if not q then return w.stage=="drive" or w.stage=="walk" end
        if q.number~=w.version or q.vin~=c.id or q.condition~=c.condition or q.incident~=t.id then return false end
        local current=M.price(t.parts,t.covered,w.panel)
        for k,v in current do if q[k]~=v then return false end end
        return w.stage=="estimate" or approved(w)
    end
    local function finish(w)
        local a,q,c=w.approval,w.quote,w.cars[w.vin]
        if not valid(w) or not approved(w) then return false end
        local basic=a.method=="basic"
        local due=a.due
        if a.method~="tess" and not (w.checks.lamp and w.checks.wheel) then return false end
        local credit=if basic then 0 else q.credit
        if credit>0 then w.claims+=1 end
        w.cash-=due
        c.parked=true;c.key="owner";c.broken=false;c.condition+=1
        c.history=w.trip.old
        if not basic and q.panel>0 then c.mark=nil end
        w.receipt={number=w.id,vin=c.id,version=q.number,method=a.method,old=c.history,
            kept=c.mark~=nil,premium=w.premium,parts=if basic then 0 else q.parts,credit=credit,
            labor=if a.method=="tess" then 120 else 0,panel=if basic then 0 else q.panel,
            due=due,spent=w.premium+due,simulated=true}
        w.stage="home"
        return true
    end
    local function row(v,id,label) table.insert(v.actions,{id=id,label=label}) end
    function M.view(w,i,solo)
        local c,q=w.cars[w.vin],w.quote
        local owner=i==1
        local mechanic=i==2 or solo
        local v={stage=w.stage,number=w.id,vin=w.vin,role=if solo then "Solo" elseif owner then "Owner" else "Mechanic",
            simulated=true,actions={},key=c.key,version=w.version}
        if owner then v.balance=w.cash end
        if w.receipt then
            v.receipt=table.clone(w.receipt)
            v.line=(if w.receipt.kept then "Kept the "..w.receipt.old else "Panel restored. Photo kept")..". Keys home. Paper total $"..w.receipt.spent.."."
            if owner then v.line..=" Left $"..w.cash.."." end
        elseif not valid(w) then
            v.line="Sheet changed. Work on hold. Store for free."
        elseif w.stage=="keys" then
            if owner then
                v.line="Before the trip · $"..w.cash.." on paper. A friend driving alone gets a free basic repair."
                if w.cash>=60 then row(v,"cover",if solo then "Cove · $60" else "Ride together · Cove $60") end
                row(v,"plain","Skip coverage · $0")
                if not solo then row(v,"lend","Lend alone · Free basic return") end
            else v.line="A key for tonight. The owner picks coverage before checkout." end
        elseif w.stage=="drive" then
            v.line=(if w.trip.loan then "On loan · Free return." elseif w.trip.covered then "Cove active." else "Uninsured.").." Bent wheel and dark lamp. Bring the paper coupe to Tess."
            if mechanic then row(v,"intake","Return key at Palma’s") end
        elseif w.stage=="walk" then
            if owner or w.photo then
                v.line="Moving-day photo · Old "..c.mark.."."
                if owner and not w.photo and not solo then row(v,"photo","Pin moving-day photo") end
            else v.line="Wheel bent, lamp out. Also a "..c.mark..". Ask about the photo." end
            if mechanic then
                row(v,"faults","New · Wheel and lamp")
                row(v,"all","Wheel, lamp and panel")
            end
        elseif w.stage=="estimate" then
            if w.trip.loan then
                v.line="Borrowed alone. Basic repair is free. No claim or wages."
            else
                v.line="v"..q.number.." · Wheel $180 + lamp $60 · Cove −$"..q.credit.." · Panel $"..q.panel.." · Tess labor $120."
            end
            if owner then
                if not w.trip.loan then
                    v.line..=" Crew $"..q.crew.." or Tess $"..q.tess..". You have $"..w.cash.."."
                    if w.cash>=q.crew then row(v,"crew",(if solo then "Workbench $" else "Work together $")..q.crew.." · $"..(w.cash-q.crew).." left") end
                    if w.cash>=q.tess then row(v,"tess","Tess $"..q.tess.." · $"..(w.cash-q.tess).." left") end
                    row(v,"panel",if w.panel then "Keep the mark · −$80" else "Restore panel · +$80")
                    if w.cash<q.crew then v.line..=" Short on cash." end
                end
                if w.trip.loan or (w.cash<q.crew and not w.panel) then row(v,"basic","Free basic repair · Donated parts") end
            else v.line..=" Owner approves." end
        elseif w.stage=="parts" then
            local code=if owner or w.codeShown then "Under the mat · "..c.code.."." else "Ask for the build code."
            local finishText=if mechanic or w.finishShown then "Parts slip · "..c.finish.."." else "Ask about the finish."
            v.line=code.." "..finishText
            if owner and not solo and not w.codeShown then row(v,"code","Show build card · "..c.code) end
            if mechanic then
                if not solo and not w.finishShown then row(v,"slip","Show parts slip · "..c.finish) end
                for _,id in {"c7g","c7s","c9s"} do
                    local match=(solo or w.codeShown) and boxes[id]==c.code.." "..c.finish
                    row(v,id,(if match then "Match · Fit " else "Fit ")..boxes[id])
                end
            end
        elseif w.stage=="check" then
            local checks=w.checks
            v.line=(if w.approval.method=="basic" then "Donated pair" else "Stationary check")..
                " · Wheel "..(if checks.wheel then "straight" else "waiting")..
                " · Lamp "..(if checks.lamp then "lit" elseif checks.failed then "refit free" else "waiting").."."
            if owner and not checks.wheel then row(v,"wheel","Wheel runs straight") end
            if mechanic and not checks.lamp then
                row(v,"lamp",if checks.failed then "Refit free · Lamp lights" else "Lamp lights in the window")
                if not checks.failed then row(v,"dark","Lamp still dark · Reopen line") end
            end
        end
        if not w.receipt then row(v,if owner then "store" else "leave",if owner then "Store for free" else "Hand keys back · Leave") end
        return v
    end
    function M.play(w,i,solo,verb,version)
        if w.stored or w.receipt or version~=w.version then return false,"Review the latest estimate." end
        local ok=false
        for _,r in M.view(w,i,solo).actions do if r.id==verb then ok=true;break end end
        if not ok then return false,"Check the current sheet." end
        local c=w.cars[w.vin]
        if verb=="store" or verb=="leave" then
            c.parked=true;c.key="owner";w.stored=true
        elseif verb=="cover" or verb=="plain" or verb=="lend" then
            w.premium=if verb=="cover" then 60 else 0
            w.cash-=w.premium
            c.key=if solo then "owner" else "tonight";c.parked=false
            w.trip={id=w.id.."/1",vin=c.id,old=c.mark,condition=c.condition,code=c.code,finish=c.finish,
                covered=verb=="cover",loan=verb=="lend",parts=180+60}
            w.stage="drive"
        elseif verb=="intake" then
            c.key="shop";c.parked=true;c.broken=true;c.condition+=1
            w.trip.condition=c.condition;w.stage="walk"
        elseif verb=="photo" then w.photo=true
        elseif verb=="all" then return false,"Tess found the moving-day photo. Leave the old mark off the claim."
        elseif verb=="faults" then renew(w)
        elseif verb=="panel" then w.panel=not w.panel;renew(w)
        elseif verb=="crew" or verb=="tess" or verb=="basic" then
            local q=w.quote
            w.approval={method=verb,version=q.number,incident=q.incident,vin=q.vin,due=if verb=="basic" then 0 else q[verb]}
            if verb=="tess" then return finish(w) end
            w.checks={};w.stage=if verb=="crew" then "parts" else "check"
        elseif verb=="code" then w.codeShown=true
        elseif verb=="slip" then w.finishShown=true
        elseif boxes[verb] then
            if boxes[verb]~=c.code.." "..c.finish then return false,"Wrong carton. Compare the trunk card and finish. No charge." end
            w.stage="check"
        elseif verb=="dark" then w.checks.failed=true
        elseif verb=="wheel" or verb=="lamp" then
            w.checks[verb]=true
            if w.checks.lamp and w.checks.wheel then
                if finish(w) then return true end
                w.checks[verb]=nil
                return false,"Estimate changed. Signature discarded."
            end
        else return false end
        return true
    end
    function M.resume(w)
        if not w.stored or not valid(w) or not w.cars[w.vin].parked or w.cars[w.vin].key~="owner" then return false end
        w.stored=nil
        if w.trip then
            if w.stage=="drive" then
                -- The solo owner takes the intake step. No new policy or premium.
                w.cars[w.vin].parked=false
            else
                w.cars[w.vin].key="shop"
                if w.quote then renew(w) end
            end
        end
        return true
    end
end
