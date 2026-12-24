-- A pair can compare independently of another pair. The first valid report
-- reserves PL-01 for the shelter. Only that crew can recall its paper slip.
function PorchlightBlue(api,stop,ready,resting)
    local cases,index,reported={},{},nil
    local function person(x)
        local p=x.id and player(x.id)
        if p and p.key==x.key then return p end
    end
    local function available(p)
        return p and api.free(p) and p.car==false and resting(p.key)
            and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
            and api.crew(p.id).busy==false and not (api.busy and api.busy(p))
    end
    local function place(p,q)
        if not ready() or not available(p) or not available(q) or p.key==q.key
            or math.abs(p.pos.z-q.pos.z)>1.5 or api.dist(p.pos,q.pos)>4 then return end
        local site=stop(p)
        if site and stop(q)==site then return site end
    end
    local function send(p,v)
        if p then net.emit(p.id,"blue:card",v) end
    end
    local function show(s,x)
        local v=BlueCase.card(s.w,x.role)
        v.ticket=x.ticket
        send(person(x),v)
    end
    local function publish(s,changed)
        -- Preserve an outstanding action on the other role while both
        -- partners are independently comparing their photographs.
        for _,x in s.seats do
            if not changed or x==changed then x.ticket=random.token(16) end
            show(s,x)
        end
    end
    local function close(s,line)
        cases[s]=nil
        for _,x in s.seats do
            index[x.key]=nil
            send(person(x),{stage="closed",line=line})
        end
    end
    local function observe(s)
        if s==reported then return true end
        local p,q=person(s.seats[1]),person(s.seats[2])
        if now()<s.expiry and available(p) and available(q) and api.dist(p.pos,q.pos)<=4
            and math.abs(p.pos.z-q.pos.z)<=1.5 then
            -- A step to face your friend should hide actions, not end a search.
            if not ready() or not api.foot(p) or not api.foot(q) then return false end
            if stop(p)==s.site and stop(q)==s.site then return true end
        end
        close(s,"Search closed. Meet again at the counter to retry.")
        return false
    end
    local function start(p,q)
        local site=place(p,q)
        if not site or reported or index[p.key] or index[q.key] then return end
        local s={w=BlueCase.new(),site=site,expiry=now()+90,seats={
            {id=p.id,key=p.key,role="driver"},{id=q.id,key=q.key,role="spotter"}}}
        cases[s]=true
        for _,x in s.seats do index[x.key]=s end
        publish(s)
    end
    local function seat(s,p)
        for _,x in s.seats do if x.key==p.key then return x end end
    end
    local function choose(p,verb,ticket)
        local s=index[p.key]
        if not s then
            return send(p,{stage="closed",line=if reported then "Porchlight already has this report."
                else "Face a friend at a café or market to look for Blue."})
        end
        local x=seat(s,p)
        if s==reported then
            if not person(x) then x.id=p.id;x.ticket=random.token(16) end
            if x.id==p.id then show(s,x) end
            return
        end
        if x.id~=p.id or not observe(s) then return end
        local old=s.w.stage
        if ticket~=x.ticket or not BlueCase.act(s.w,x.role,verb) then return show(s,x) end
        if s.w.stage=="closed" then return close(s,"Call passed. Both cats stay where they are.") end
        if s.w.stage=="checking" then
            reported=s
            s.due=now()+3
            for other in cases do
                if other~=s then close(other,"Porchlight already has this report.") end
            end
        end
        if old=="offer" then s.expiry=now()+300 end
        publish(s,if old==s.w.stage then x else nil)
    end
    local function list(p,q)
        if reported then return end
        local s=index[p.key]
        if not s then
            local site=not index[q.key] and place(p,q)
            if site then return {{verb="blue/start",stamp=site.x.."/"..site.y,label="Porchlight · Look for Blue"}} end
            return
        end
        if s~=index[q.key] or place(p,q)~=s.site or now()>=s.expiry then return end
        local x,y=seat(s,p),seat(s,q)
        if x.id~=p.id or y.id~=q.id then return end
        local rows={}
        for _,a in BlueCase.card(s.w,x.role).actions do
            table.insert(rows,{verb="blue/"..a.id,stamp=x.ticket,label=a.label})
        end
        return rows,true
    end
    local function pick(p,q,verb,stamp)
        if verb=="start" then return start(p,q) end
        if index[p.key] and index[p.key]==index[q.key] then choose(p,verb,stamp) end
    end
    local function leave(p)
        local s=index[p.key]
        if not s then return end
        local x=seat(s,p)
        if x.id~=p.id then return end
        x.id=nil
        if s~=reported then close(s,"Your partner left. No report sent. Meet again to retry.") end
    end
    if net.limit then net.limit("blue:act",6,2000) end
    net.on("blue:act",function(id,d)
        local p=player(id)
        if not p or not api.free(p) or type(d)~="table" or type(d.verb)~="string" or #d.verb>12 then return end
        choose(p,d.verb,d.ticket)
    end)
    set_interval(900,function()
        if reported then
            if reported.due and now()>=reported.due and BlueCase.confirm(reported.w) then
                reported.due=nil
                publish(reported)
            end
        else
            for s in cases do observe(s) end
        end
    end)
    return {list=list,pick=pick,leave=leave}
end
