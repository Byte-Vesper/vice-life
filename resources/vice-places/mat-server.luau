-- The only references into Sundial are read-only place and eligibility checks.
function WelcomeMat(api,ready,address,stop)
    local M=Pockets
    local index,all,serial={},{},0
    local function person(x)
        local p=x and x.id and player(x.id)
        if p and p.key==x.key then return p end
    end
    local function safe(p)
        return api.free(p) and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
            and api.crew(p.id).busy==false and not (api.busy and api.busy(p))
    end
    local function foot(p) return api.foot(p) and safe(p) end
    local function near(p,q)
        return foot(p) and foot(q) and p.key~=q.key and math.abs(p.pos.z-q.pos.z)<=1.5 and api.dist(p.pos,q.pos)<=4
    end
    local function place(p,q)
        if not ready() or not api.foot(p) then return end
        if q and (p.key==q.key or not api.foot(q) or math.abs(p.pos.z-q.pos.z)>1.5 or api.dist(p.pos,q.pos)>4) then return end
        local owner,h=address(p.key)
        local function here(r)
            return api.dist(r.pos,h.pos)<=6 and math.abs(r.pos.z-h.pos.z)<=1.5
        end
        if owner and here(p) and (not q or (address(q.key)==owner and here(q))) then
            if safe(p) and (not q or safe(q)) then return "Room 8",owner,h.pos end
            return
        end
        local counter=stop(p)
        if counter and (not q or stop(q)==counter) and safe(p) and (not q or safe(q)) then return "Porchlight",nil,p.pos end
    end
    local function at(s,p)
        return s.at and foot(p) and math.abs(p.pos.z-s.at.z)<=1.5 and api.dist(p.pos,s.at)<=6
    end
    local function emit(p,data) if p then net.emit(p.id,"mat:card",data) end end
    local function clear(x,line)
        emit(person(x),{stage="closed",line=line})
        index[x.key]=nil
    end
    local function seat(s,p)
        local x={key=p.key,id=p.id}
        s.people[p.key]=x;index[p.key]=s
        return x
    end
    local function other(s,k)
        local w=s.w
        return person(s.people[if k==w.first then w.second else w.first])
    end
    local function dropHelper(s,line)
        local x=s.helper
        if not x then return end
        if s.w.handler==x.key then M.rest(s.w) end
        clear(x,line or "The outing pass ended. Pockets is safe.")
        s.people[x.key]=nil;s.helper=nil;s.untilHelp=nil
    end
    local function endVisit(s,line)
        all[s]=nil
        for _,x in s.people do clear(x,line) end
    end
    local function name(p)
        local label=if p and type(p.name)=="string" then p.name:gsub("%c"," ") else ""
        if label=="" or not utf8.len(label) then return "Your friend" end
        return label:sub(1,(utf8.offset(label,17) or (#label+1))-1)
    end
    local function show(s,p)
        local w,k=s.w,p.key
        local x=s.people[k]
        local v={stage=w.stage,ticket=x.ticket,practice=true,actions={}}
        local function add(id,label) table.insert(v.actions,{id=id,label=label}) end
        if w.stage=="offer" then
            v.paired=true
            if k==w.first then v.line="Waiting for your friend. No key or payment needed."
            else
                v.line=name(other(s,k)).." wants to share care at "..s.site..". Both of you can take the lead."
                add("yes","Share care · Pockets")
            end
            add("no",if k==w.first then "Withdraw invitation" else "Maybe later")
            return v
        end
        if x==s.helper then
            if s.untilHelp then
                v.stage="helper";v.line="Take Pockets for this walk only? No home access."
                add("accept","Take the lead for this walk");add("decline","Pass this time")
            else
                v.stage="walk";v.line="One walk only. Return the lead whenever you like."
                add("return","Return Pockets to Jules")
            end
            return v
        end
        local q=other(s,k)
        local together=near(p,q)
        v.paired=together==true
        v.number=w.number;v.weather=w.weather;v.spot=w.spot;v.site=s.site
        v.count=w.arrivals[k] or 0;v.visits=w.visits
        if not s.at then
            v.stage="refuge";v.line="Pockets is safe with Jules. Meet at a café or market to set a new mat."
            if stop(p) then add("meet","Meet Pockets at this counter") end
        elseif w.stage=="mat" then
            v.line=M.clue(w,k,not together)
            add("bench","Try the bench");add("lamp","Try the lamp");add("jules","Let Jules help")
        elseif w.stage=="clinic" then
            v.line=(if w.room=="quiet" then "Quiet side room." else "Written visit.").." Tell Dr. Ward what Pockets likes."
            add("slipper","Show the blue slipper");add("leash","Show the walking lead");add("cancel","Leave the clinic")
        elseif w.hold then
            v.stage="hold";v.line="Jules has Pockets. Take the lead now or let him rest."
            add("lead","Take the lead from Jules");add("return","Let Pockets rest")
        elseif w.handler then
            v.stage="walk"
            if s.helper then
                v.line=if s.untilHelp then "Waiting for the helper. You can withdraw the pass." else "A helper has the lead for this walk only."
                add("revoke","Withdraw the helper pass")
            elseif w.handler==k then
                v.line=if w.ask then "Your partner asked for the lead." else "You have the lead. Face a friend to offer one walk."
                if w.ask and together then add("pass","Pass the lead") end
                add("return","Bring Pockets back")
            else
                v.line=if w.ask then "Waiting for the handoff." else "Your partner has the lead. Walk together or meet later."
                if together and not w.ask then add("ask","Ask for the lead") end
            end
        else
            v.line="Pockets settles by the "..w.spot.."."..(if w.second then " He saves the other slipper for the last one home." else " A blue slipper waits by the mat.")
            if w.note then v.note=w.note end
            if at(s,p) then
                add("lead","Take the lead · Pockets")
                add("quiet","Free clinic · Quiet room")
                add("written","Free clinic · Written visit")
                add("weather",if w.weather=="morning" then "Try a rainy evening" else "Try a bright morning")
            end
        end
        return v
    end
    local function publish(s)
        for _,x in s.people do
            x.ticket=random.token(16)
            local p=person(x)
            if p then emit(p,show(s,p)) end
        end
    end
    local function begin(p,q)
        local site,owner,pt=place(p,q)
        if not site or index[p.key] or (q and index[q.key]) then return end
        serial+=1
        local s={w=M.new("P"..serial,p.key,q and q.key),people={},site=site,owner=owner,
            at=table.clone(pt),expiry=now()+90}
        all[s]=true;seat(s,p)
        if q then seat(s,q) end
        publish(s)
    end
    local function refuge(s)
        if s.w.stage=="offer" then return endVisit(s,"Invitation closed. No keys changed.") end
        dropHelper(s);M.rest(s.w)
        s.at=nil;s.owner=nil;s.site="Porchlight"
        s.w.away={};s.w.waiting=nil;s.w.room=nil
        s.w.stage=if s.w.spot then "home" else "mat"
        publish(s)
    end
    local function checkRooms()
        for s in all do
            local w=s.w
            if s.owner and (address(w.first)~=s.owner or (w.second and address(w.second)~=s.owner)) then refuge(s) end
        end
    end
    local function observe(s)
        if not all[s] then return false end
        local w=s.w
        local a,b=person(s.people[w.first]),person(s.people[w.second])
        if w.stage=="offer" then
            if now()>=s.expiry or not near(a,b) or not at(s,a) or not at(s,b) then
                endVisit(s,"Invitation closed. No charge.");return false
            end
            return true
        end
        local holder=person(s.people[w.handler])
        if s.helper then
            local guest=person(s.helper)
            if not guest or not safe(guest) or guest.car~=false or not (safe(a) or safe(b))
                or (s.untilHelp and (now()>=s.untilHelp or not near(holder,guest))) then
                dropHelper(s);publish(s)
            end
        end
        if w.handler and not holder then
            M.rest(w);w.hold=now()+90;publish(s)
        elseif w.handler and (not safe(holder) or holder.car~=false) then
            dropHelper(s);M.rest(w);publish(s)
        elseif w.hold and now()>=w.hold then
            M.rest(w);publish(s)
        elseif w.ask and not near(a,b) then
            w.ask=nil;publish(s)
        end
        return true
    end
    local function act(s,p,verb,ticket)
        if not observe(s) or not ready() or not foot(p) then return end
        local w,k=s.w,p.key
        local x=s.people[k]
        if not x or x.id~=p.id then return end
        local v=show(s,p)
        if verb=="view" or ticket~=x.ticket then return emit(p,v) end
        -- Voluntary, personal exit only. Never turn a withdrawn key into
        -- a new guardian or allow an active lead to lose its handler.
        if verb=="leave" and M.guardian(w,k) and not w.handler and not w.hold
            and (w.stage=="home" or w.stage=="mat") then
            if not w.second then return endVisit(s,"Pockets is resting with Jules.") end
            clear(x,"You stepped down. Pockets is safe with the other guardian.")
            s.people[k]=nil
            w.first=if w.first==k then w.second else w.first
            w.second=nil;w.waiting=nil;w.away[k]=nil;w.arrivals[k]=nil
            if s.owner==k then return refuge(s) end
            return publish(s)
        end
        local allowed=false
        for _,a in v.actions do if a.id==verb then allowed=true;break end end
        if not allowed then return emit(p,v) end
        if verb=="no" then return endVisit(s,"Maybe another day. No charge.")
        elseif verb=="yes" then w.stage="mat"
        elseif verb=="meet" then
            s.site="Porchlight";s.at=table.clone(p.pos)
        elseif verb=="bench" or verb=="lamp" or verb=="jules" then M.settle(w,verb)
        elseif verb=="weather" then M.practice(w)
        elseif verb=="quiet" or verb=="written" then w.stage="clinic";w.room=verb
        elseif verb=="slipper" or verb=="leash" then M.file(w,verb)
        elseif verb=="cancel" then w.stage="home";w.room=nil
        elseif verb=="lead" then M.take(w,k)
        elseif verb=="ask" then w.ask=k
        elseif verb=="pass" then M.pass(w,k,w.ask)
        elseif verb=="accept" then w.handler=k;s.untilHelp=nil
        elseif verb=="return" or verb=="revoke" then dropHelper(s);M.rest(w)
        elseif verb=="decline" then dropHelper(s)
        else return end
        publish(s)
    end
    local function list(p,q)
        if not ready() then return end
        local s=index[p.key]
        if not s then
            if index[q.key] then return end
            local site,owner=place(p,q)
            if site then return {{verb="mat/start",stamp=owner or site,label="Meet Pockets · Share care at "..site}} end
            return
        end
        if index[q.key]~=s and not (s.w.handler==p.key and not s.helper) then return end
        if not near(p,q) then return end
        local x=s.people[p.key]
        if not x or x.id~=p.id then return end
        if not index[q.key] and not s.helper and s.w.handler==p.key and not s.w.ask then
            return {{verb="mat/help",stamp=x.ticket,label="Offer Pockets’ lead · One walk only"}}
        end
        local y=s.people[q.key]
        if not y or y.id~=q.id then return end
        local rows={}
        for _,a in show(s,p).actions do
            table.insert(rows,{verb="mat/"..a.id,stamp=x.ticket,label=a.label})
        end
        return rows,s.w.stage=="offer" or x==s.helper
    end
    local function pick(p,q,verb,ticket)
        local rows=list(p,q)
        for _,r in rows or {} do
            if r.verb~="mat/"..verb or r.stamp~=ticket then continue end
            if verb=="start" then return begin(p,q) end
            local s=index[p.key]
            if verb=="help" then
                if not observe(s) or s.w.handler~=p.key or s.people[p.key].ticket~=ticket then return end
                s.helper=seat(s,q);s.untilHelp=now()+30
                return publish(s)
            end
            return act(s,p,verb,ticket)
        end
    end
    local function leave(p)
        local s=index[p.key]
        if not s then return end
        local x=s.people[p.key]
        if x.id~=p.id then return end
        x.id=nil;x.ticket=nil
        observe(s)
    end
    -- Bind only by account. Restore the record, never the lead or a greeting.
    local function attach(p)
        local s=index[p.key]
        if not s then return end
        local x=s.people[p.key]
        if not x.id and M.guardian(s.w,p.key) and s.w.stage~="offer" then
            x.id=p.id;x.ticket=random.token(16)
        end
        if x.id==p.id then return s end
    end
    if net.limit then net.limit("mat:act",6,2000) end
    net.on("mat:act",function(id,d)
        local p=player(id)
        if not api.free(p) or type(d)~="table" or type(d.verb)~="string" or #d.verb>12 then return end
        local s=attach(p)
        if s then return act(s,p,d.verb,d.ticket) end
        if d.verb=="solo" and place(p) then return begin(p) end
        if d.verb=="invite" then
            local q
            for _,other in players() do
                if not index[other.key] and place(p,other) then
                    if q then return api.tell(id,"Porchlight","Face one friend to choose your partner.") end
                    q=other
                end
            end
            if q then return begin(p,q) end
        end
        emit(p,{stage="closed",line="Meet at your shared door, a café or a market. Face a friend or try /pockets solo."})
    end)
    set_interval(700,function()
        if not ready() or not next(all) then return end
        for _,p in players() do
            local s=index[p.key]
            if s then
                local x=s.people[p.key]
                if x.id and not person(x) then leave({id=x.id,key=x.key}) end
                attach(p)
            end
        end
        for s in all do
            if not observe(s) or not s.at then continue end
            local w=s.w
            for k,x in s.people do
                local p=person(x)
                if not api.free(p) or not M.guardian(w,k) then continue end
                local distance=api.dist(p.pos,s.at,true)
                local greeting=M.cross(w,k,distance,math.abs(p.pos.z-s.at.z)<=1.5,
                    w.away[k] and distance<=5 and foot(p))
                if greeting then
                    local v=show(s,p)
                    v.greeting=greeting
                    v.line=if greeting=="second" then "He fetches the other blue slipper. He was waiting for you."
                        elseif w.second then "One blue slipper for you. Pockets leaves its mate by the door."
                        else "Pockets brings you a blue slipper and settles beside you."
                    emit(p,v)
                end
            end
        end
    end)
    local function resting(key)
        local s=index[key]
        return not s or (s.w.stage=="home" and not s.w.handler and not s.w.hold)
    end
    return {list=list,pick=pick,leave=leave,checkRooms=checkRooms,resting=resting}
end
