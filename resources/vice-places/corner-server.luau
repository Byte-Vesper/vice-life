-- Reuse Sundial's public stops and current visit. Nothing here opens or writes
-- an order, a wallet, a cupboard or a room. Only the named cook and reader act.
function CornerCounter(api,porch,stop,idle,ready)
    local P=CornerPie
    local active,index,last,passes,latest={},{},{},{},{}
    local serial=0
    local function seat(p) return {id=p.id,key=p.key} end
    local function who(x)
        local p=x and x.id and player(x.id)
        if api.free(p) and p.key==x.key then return p end
    end
    local function standing(p)
        return api.foot(p) and idle(p) and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
    end
    local function counter(p)
        if not ready() or not standing(p) then return end
        local shop=stop(p)
        if not shop then return end
        if shop.desk then
            if api.dist(p.pos,shop.desk)<=3 then return shop end
        elseif api.dist(p.pos,shop,true)<=6 then return shop end
    end
    local function pair(p,q)
        return p and q and p.key~=q.key and standing(p) and standing(q)
            and api.dist(p.pos,q.pos)<=4 and math.abs(p.pos.z-q.pos.z)<=1.5
    end
    local function location(p,q)
        if not ready() or not pair(p,q) then return end
        local pass=porch and porch.mealPass(p,q)
        if pass then return "visit",pass end
        local shop=counter(p)
        if shop and counter(q)==shop then return "counter",shop.key end
    end
    local function tell(p,v)
        if p then net.emit(p.id,"corner:card",v) end
    end
    local function close(s)
        if not active[s] then return end
        active[s]=nil
        if s.pass then passes[s.pass]=nil end
        for _,x in s.seats do
            if latest[x.key]~=s.w.number then continue end
            if index[x.key]==s then index[x.key]=nil end
            local v
            if s.w.receipt then
                v=P.view(s.w,x.key,false)
                last[x.key]=v
            else v={stage="closed",line="Supper canceled. No real order changed.",actions={}} end
            tell(who(x),v)
        end
    end
    local function invalidate(s)
        for _,x in s.seats do x.card=nil end
    end
    local function offline(s,x)
        if s.w.stage=="invite" then close(s);return end
        x.id=nil;x.away=now()
        invalidate(s)
    end
    local function observe(s)
        if not active[s] then return end
        if s.w.stage=="invite" and now()>=s.untilTime then close(s);return end
        for _,x in s.seats do
            if x.id and not who(x) then offline(s,x);if not active[s] then return end end
        end
        local p,q=who(s.seats[1]),who(s.seats[2])
        -- A pass check may synchronously revoke the pass and retire an invite.
        local linked=p and q and porch and porch.mealPass(p,q)
        if not active[s] then return end
        if s.pass and linked~=s.pass then
            passes[s.pass]=nil;s.pass=nil;invalidate(s)
        end
        local shared=false
        if not s.detached and p and q and pair(p,q) then
            local shop=counter(p)
            shared=if s.pass then ready() else shop~=nil and counter(q)==shop
        end
        if s.w.stage=="invite" and not shared then close(s);return end
        -- Once a box goes to a public counter, it must not tie up the cook.
        -- A late collection cannot close or overwrite their next supper.
        if s.w.stage=="box" and not s.w.solo and not s.pass and not shared then
            if index[s.w.cook]==s then index[s.w.cook]=nil end
            s.detached=true
        end
        return {p,q,shared=shared}
    end
    local function snapshot(s,i,scene)
        local w,x=s.w,s.seats[i]
        local p=scene[i]
        local other=s.seats[3-i]
        local assist=other and other.away and now()-other.away>=90 and w.stage~="box" or false
        local shop=counter(p)
        local allowed=scene.shared or (not s.pass and shop~=nil and (w.solo or assist or w.stage=="box"))
        local v=P.view(w,x.key,assist)
        v.assist=assist
        v.paired=scene.shared and not w.solo
        local pickup=w.stage=="box" and x.key==w.guest
        if not allowed then
            local keep={}
            for _,a in v.actions do
                if a.id=="cancel" or a.id=="decline" or a.id=="pass" then table.insert(keep,a) end
            end
            v.actions=keep
            if s.pass then v.line="Stand beside one another on foot."
            elseif pickup then v.line="Your box is at a public café or market counter. Use /corner take there."
            elseif w.stage=="box" then v.line="Della served. Only your partner can collect the box."
            elseif other and other.away then v.line="Partner offline. Rosa can help at a counter after 90 seconds."
            else v.line="Meet at the same public café or market counter." end
        elseif pickup and not s.pass and shop and shop.desk then
            v.desk={x=shop.desk.x,y=shop.desk.y,z=shop.desk.z}
        end
        if pickup then
            v.pickup=if s.pass then "visit" else "counter"
            if allowed and not s.pass then
                v.line=if v.desk then "Collect your box at the counter or use /corner take." else "At the counter. Use /corner take or /corner decline."
            end
        end
        local sig=w.revision.."/"..tostring(s.pass~=nil).."/"..tostring(allowed).."/"..tostring(assist).."/"..tostring(scene.shared).."/"..tostring(shop and shop.key)
        if not x.card or x.card.sig~=sig then
            x.card={sig=sig,ticket=random.token(16),revision=w.revision}
        end
        v.ticket=x.card.ticket
        return v,x.card
    end
    local function publish(s,force,feedback)
        local scene=observe(s)
        if not scene then return end
        for i,x in s.seats do
            if scene[i] and latest[x.key]==s.w.number and not (i==1 and s.detached and x.informed) then
                local v,card=snapshot(s,i,scene)
                if force==i then v.feedback=feedback end
                if force==i or not card.sent or now()-card.sent>=3 then
                    card.sent=now();tell(scene[i],v)
                    if i==1 and s.detached then x.informed=true end
                end
            end
        end
    end
    if porch then porch.watchMeal(function(pass)
        local s=passes[pass]
        if not s then return end
        passes[pass]=nil;s.pass=nil;invalidate(s)
        if s.w.stage=="invite" then close(s) else publish(s) end
    end) end
    local function start(p,q,recipe)
        if index[p.key] or q and index[q.key] then return end
        local place,stamp
        if q then
            place,stamp=location(p,q)
            if not place then return end
        elseif not counter(p) then return api.tell(p.id,"Rosa","Stand at a café or market counter.") end
        serial+=1
        local s={w=P.new("C"..serial,p.key,q and q.key,recipe),seats={seat(p)},untilTime=now()+90}
        if q then s.seats[2]=seat(q) end
        if place=="visit" then s.pass=stamp;passes[stamp]=s end
        active[s]=true
        for _,x in s.seats do index[x.key]=s;latest[x.key]=s.w.number end
        publish(s)
    end
    local function act(s,p,verb,ticket)
        local scene=observe(s)
        if not scene then return end
        local i=if s.w.cook==p.key then 1 else 2
        local x=s.seats[i]
        if not x or x.id~=p.id or x.key~=p.key then return end
        local v,card=snapshot(s,i,scene)
        if not ticket or ticket~=card.ticket then return publish(s,i,"Tray updated. Check your current step.") end
        local ok=false
        for _,a in v.actions do if a.id==verb then ok=true;break end end
        if not ok then return publish(s,i,"This action is unavailable.") end
        local away=s.seats[3-i] and s.seats[3-i].away
        local changed,why=P.act(s.w,p.key,verb,card.revision,away and now()-away>=90 or false)
        if not changed then return publish(s,i,why) end
        if s.w.receipt or s.w.stage=="closed" then return close(s) end
        publish(s)
    end
    local function list(p,q,locked)
        local s=index[p.key]
        if not s then
            if index[q.key] then return end
            local venue,stamp=location(p,q)
            if not venue or locked and venue~="visit" then return end
            return {{verb="corner/start",stamp=stamp,label="Save me a corner · Pantry pie"}}
        end
        if s~=index[q.key] or s.w.solo then return end
        local i=if s.w.cook==p.key then 1 else 2
        local scene=observe(s)
        if not scene or not scene.shared or s.seats[i].id~=p.id or s.seats[3-i].id~=q.id then return end
        local rows={}
        local v=snapshot(s,i,scene)
        for _,a in v.actions do table.insert(rows,{verb="corner/"..a.id,label=a.label,stamp=v.ticket}) end
        return rows,true
    end
    local function pick(p,q,verb,stamp)
        if verb=="corner/start" then return start(p,q) end
        local s=index[p.key]
        if s and s==index[q.key] then act(s,p,verb:sub(8),stamp) end
    end
    if net.limit then net.limit("corner:act",6,2000) end
    net.on("corner:act",function(id,msg)
        local p=player(id)
        if not api.free(p) or type(msg)~="table" or type(msg.verb)~="string" or #msg.verb>12 then return end
        local s=index[p.key]
        if not s then
            if msg.verb=="solo" then return start(p,nil,msg.recipe) end
            if msg.verb=="invite" then
                local friend
                for _,q in players() do
                    if not index[q.key] and location(p,q) then
                        if friend then return api.tell(id,"Rosa","Face one partner to choose your cookout.") end
                        friend=q
                    end
                end
                if friend then return start(p,friend,msg.recipe) end
                return api.tell(id,"Rosa","Meet at a public counter or host an accepted Sundial visitor.")
            end
            if last[p.key] then return tell(p,last[p.key]) end
            return api.tell(id,"Rosa","Face a friend at a counter, or try /corner solo.")
        end
        if not observe(s) then return end
        local i=if s.w.cook==p.key then 1 else 2
        local x=s.seats[i]
        if not x.id then
            if msg.verb~="view" then return end
            x.id=id;x.away=nil;invalidate(s)
            return publish(s,i)
        end
        if x.id~=id then return end
        if msg.verb=="view" then return publish(s,i) end
        act(s,p,msg.verb,msg.ticket)
    end)
    set_interval(700,function()
        for s in active do publish(s) end
    end)
    return {list=list,pick=pick,leave=function(p)
        local s=index[p.key]
        if not s then return end
        for _,x in s.seats do
            if x.id==p.id and x.key==p.key then offline(s,x);publish(s);return end
        end
    end}
end
