-- Private, in-memory pier outings. The Sunset pier is read-only.
function BellPier(api,occupied)
    local B=BellTrip
    local active,index,book={},{},{}
    local serial=0
    local function seat(p) return {key=p.key,id=p.id} end
    local function who(x)
        local p=x and x.id and player(x.id)
        if api.free(p) and p.key==x.key then return p end
    end
    local function idle(p)
        return api.foot(p) and not api.watching(p.id) and not api.friend(p)
            and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0) and not occupied(p)
    end
    local function near(p,q)
        return p and q and p.key~=q.key and math.abs(p.pos.z-q.pos.z)<=1.5 and api.dist(p.pos,q.pos)<=4
    end
    local function rail(p,at)
        return at and api.dist(p.pos,at)<=8 and math.abs(p.pos.z-at.z)<=2
    end
    local function send(p,v) if p then net.emit(p.id,"bell:card",v) end end
    local function close(s,line)
        if not active[s] then return end
        active[s]=nil
        for i,x in s.seats do
            index[x.key]=nil
            local v={stage="closed",line=line,actions={}}
            if s.w.page then
                v=B.view(s.w,i)
                book[x.key]=v
            end
            send(who(x),v)
        end
    end
    local function unbind(s,x)
        x.id=nil
        for _,other in s.seats do other.card=nil end
    end
    local function observe(s)
        if not active[s] then return end
        for _,x in s.seats do if x.id and not who(x) then unbind(s,x) end end
        local p,q=who(s.seats[1]),who(s.seats[2])
        B.skipper(s.w,p~=nil)
        local open=api.ready() and idle(p) and rail(p,s.at)
            and (s.w.solo or (near(p,q) and idle(q) and rail(q,s.at)))
        if s.w.stage=="offer" and (not open or now()>=s.deadline) then
            return close(s,"Fishing offer closed. No seat was taken.")
        end
        return {p,q,open=open==true}
    end
    local function snapshot(s,i,scene)
        local x=s.seats[i]
        local v=B.view(s.w,i)
        v.paired=not s.w.solo and scene.open
        if not scene.open then
            local safe={}
            for _,r in v.actions do
                if r.id=="leave" or r.id=="shore" or r.id=="keep" then table.insert(safe,r) end
            end
            v.actions=safe
            v.line=if v.status=="checking" then "Skipper away. Ivy has the same skiff on hold. Return to shore or wait."
                elseif not s.w.solo and not scene[3-i] then "Partner away. Use /bell to rejoin this trip."
                elseif s.paper then "Meet on foot at the spot where you started."
                else "Meet on foot at the public pier. Stay within 4 m of each other."
        end
        -- During the final vote, only my own signature changes my choices.
        -- Keep my ticket valid when my partner answers in the same frame.
        local turn=if s.w.stage=="sketch" then "sketch/"..tostring(s.w.copies[i]) else tostring(s.w.rev)
        local sig=turn.."/"..tostring(scene.open).."/"..tostring(scene[3-i]~=nil)
        if not x.card or x.card.sig~=sig then
            x.card={sig=sig,ticket=random.token(16)}
        end
        x.card.rev=s.w.rev
        v.ticket=x.card.ticket
        return v,x.card
    end
    local function publish(s,force)
        local scene=observe(s)
        if not scene then return end
        for i,x in s.seats do
            if scene[i] then
                local v,card=snapshot(s,i,scene)
                if i==force or not card.sent or card.line~=v.line or now()-card.sent>=3 then
                    card.sent=now();card.line=v.line;send(scene[i],v)
                end
            end
        end
    end
    local function start(p,q,route)
        if not api.ready() or index[p.key] or not idle(p) then return end
        if q and (index[q.key] or not near(p,q) or not idle(q)) then return end
        local pt=api.pier()
        if pt and (not rail(p,pt) or (q and not rail(q,pt))) then
            return api.tell(p.id,"Gus","Meet at the public pier on foot.")
        end
        serial+=1
        local s={w=B.new("G"..serial,p.key,q and q.key,route),seats={seat(p)},
            at=table.clone(pt or p.pos),paper=not pt,deadline=now()+90}
        if q then s.seats[2]=seat(q) end
        for _,x in s.seats do index[x.key]=s end
        active[s]=true;publish(s)
    end
    local function act(p,s,verb,ticket)
        local scene=observe(s)
        if not scene then return end
        local i=if s.seats[1].key==p.key then 1 else 2
        if not scene[i] or scene[i].id~=p.id or scene[i].key~=p.key then return end
        local v,c=snapshot(s,i,scene)
        if ticket~=c.ticket then return publish(s,i) end
        for _,a in v.actions do
            if a.id==verb and B.act(s.w,i,verb,c.rev) then
                if s.w.page or s.w.stage=="closed" then return close(s,"Back on shore. No charge.") end
                return publish(s)
            end
        end
        publish(s,i)
    end
    local function list(p,q)
        local s=index[p.key]
        if not s then
            local pt=api.pier()
            if index[q.key] or not pt or not near(p,q) or not rail(p,pt) or not rail(q,pt) then return end
            local tag=pt.x.."/"..pt.y.."/"..pt.z
            return {{verb="invite",bell=true,stamp=tag,label="Fish from the pier · Free"},
                {verb="skiff",bell=true,stamp=tag,label="Borrow a skiff · Practice"}}
        end
        if s.w.solo or index[q.key]~=s then return end
        local i=if s.seats[1].key==p.key then 1 else 2
        local scene=observe(s)
        if not scene or not scene.open or s.seats[i].id~=p.id or s.seats[3-i].id~=q.id then return end
        local v=snapshot(s,i,scene)
        local rows={}
        for _,a in v.actions do table.insert(rows,{verb=a.id,stamp=v.ticket,label=a.label,bell=true}) end
        return rows,true
    end
    local function pick(p,q,verb,ticket)
        if not q then return end
        local s=index[p.key]
        if not s then
            if (verb=="invite" or verb=="skiff") and api.pier() then start(p,q,if verb=="skiff" then "skiff" else "pier") end
        elseif s==index[q.key] then act(p,s,verb,ticket) end
    end
    if net.limit then net.limit("bell:act",6,2000) end
    net.on("bell:act",function(id,d)
        local p=player(id)
        if not api.free(p) or type(d)~="table" or type(d.verb)~="string" or #d.verb>12 then return end
        local s=index[p.key]
        if not s then
            if d.verb=="solo" then return start(p,nil,if d.route=="skiff" then "skiff" else "pier") end
            if d.verb=="invite" or d.verb=="skiff" then
                local friend
                for _,q in players() do
                    if api.free(q) and near(p,q) and not index[q.key] and idle(q) then
                        if friend then return api.tell(id,"Gus","Face one friend at the pier or stand beside just one partner.") end
                        friend=q
                    end
                end
                if friend then return start(p,friend,if d.verb=="skiff" then "skiff" else "pier") end
                return api.tell(id,"Gus","Stand by an available partner or try /bell solo.")
            end
            if book[p.key] then return send(p,book[p.key]) end
            return api.tell(id,"Gus","Try /bell invite or /bell solo at the pier.")
        end
        if not observe(s) then return end
        local i=if s.seats[1].key==p.key then 1 else 2
        local x=s.seats[i]
        if not x.id and d.verb=="view" then
            x.id=p.id
            for _,other in s.seats do other.card=nil end
        end
        if x.id~=p.id then return end
        if d.verb=="view" then return publish(s,i) end
        act(p,s,d.verb,d.ticket)
    end)
    on("player_left",function(p)
        local s=index[p.key]
        if not s then return end
        for _,x in s.seats do
            if p.id==x.id and x.key==p.key then unbind(s,x);publish(s);return end
        end
    end)
    set_interval(800,function() for s in active do publish(s) end end)
    return {list=list,pick=pick}
end
