-- A practice room belongs to a Sundial owner. The pass can show one lamp,
-- never the lodge record, a route, a wardrobe action or a garage key.
function SundialPorch(api,atDoor,available,doorOf)
    local onEnd
    local rooms,active={},{}
    local labels={window="Window",sofa="Sofa",table="Table"}
    local function token() return random.token(16) end
    local function person(seat)
        local p=seat and player(seat.id)
        if p and p.key==seat.key then return p end
    end
    local function seat(p) return {key=p.key,id=p.id} end
    local function name(p)
        local s=if type(p.name)=="string" then p.name:gsub("%c"," ") else ""
        if s=="" or not utf8.len(s) then return "Partner" end
        return s:sub(1,(utf8.offset(s,17) or (#s+1))-1)
    end
    local function room(p)
        local r=rooms[p.key]
        if not r then
            r={lamp={spot="table",moves=0},offer=token()}
            rooms[p.key]=r
        end
        return r
    end
    -- A delayed illustration cannot reopen a retired visit. These numbers
    -- order a player's own cards only. They never authorize an action.
    local serials={}
    local function emit(p,data)
        if not p then return end
        local wire=table.clone(data)
        local n=(serials[p.id] or 0)+1
        serials[p.id]=n
        wire.serial=n
        net.emit(p.id,"porch:card",wire)
    end
    local function sameDoor(a,b)
        return a and b and a.x==b.x and a.y==b.y and a.z==b.z
    end
    local function close(s,why)
        if active[s.host.key]~=s then return end
        s.sample=nil
        active[s.host.key]=nil
        if s.guest and active[s.guest.key]==s then active[s.guest.key]=nil end
        s.room.offer=token()
        local exit={state="outside",message=why}
        emit(person(s.host),exit);emit(person(s.guest),exit)
        if onEnd then onEnd(s.exit) end
    end
    local function calm(p)
        return api.free(p) and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
    end
    local function check(s)
        if not s or active[s.host.key]~=s then return false end
        local p,q=person(s.host),person(s.guest)
        if s.pending and now()>=s.deadline then close(s,"Pass expired. Still outside.");return false end
        if not sameDoor(s.door,doorOf(s.host.key)) or (s.guest and active[s.guest.key]~=s)
            or not calm(p) or (s.guest and not calm(q)) or not atDoor(p,q) then
            close(s,"Visit ended. Back outside.");return false
        end
        return true
    end
    local function together(p,q)
        return calm(p) and api.foot(p) and (not q or (calm(q) and api.foot(q)
            and q.key~=p.key and api.dist(p.pos,q.pos)<=4 and math.abs(p.pos.z-q.pos.z)<=1.5))
    end
    local function canOffer(p,q)
        local s=active[p.key]
        return (not s or not s.guest and s.host.id==p.id) and not active[q.key]
            and together(p,q) and atDoor(p,q) and available(p,q)
    end
    local function options(s,host)
        local rows={}
        local function add(verb,label)
            table.insert(rows,{verb="porch/"..verb,label=label,stamp=s.ticket})
        end
        if s.pending then
            if host then add("close","Withdraw visit pass")
            else add("enter","Visit once · No key");add("leave","Stay outside") end
            return rows
        end
        if BorrowedLights and BorrowedLights.options(s,host,add) then
            -- Only the host may move, share or return the sample.
        elseif s.preview then
            if host then
                add("place","Put lamp by "..string.lower(labels[s.preview]))
                add("cancel","Cancel preview")
            end
        else
            for _,spot in {"window","sofa","table"} do
                if spot~=s.room.lamp.spot then
                    add(spot,(if host then "Preview" else "Suggest").." · "..labels[spot])
                end
            end
        end
        if host then add("close",if s.guest then "End visit" else "Close room card")
        else add("leave","Leave now") end
        return rows
    end
    local function publish(s,refresh)
        if not check(s) then return end
        if not refresh then s.ticket=token() end
        s.sent=now()
        local function show(who,other,host)
            local p=person(who)
            if not p then return end
            local v={state=if s.pending then "offer" else "room",role=if host then "host" else "visitor",
                ticket=s.ticket,exit=s.exit,actions={}}
            if other then v.partner=name(person(other));v.friend=other.id end
            for _,row in options(s,host) do table.insert(v.actions,row.verb:sub(7)) end
            if s.pending then
                v.seconds=math.ceil(s.deadline-now())
            else
                v.spot=s.room.lamp.spot;v.moves=s.room.lamp.moves
                if host or s.suggested then v.preview=s.preview;v.suggested=s.suggested end
                if BorrowedLights then BorrowedLights.project(s,host,v) end
            end
            emit(p,v)
        end
        show(s.host,s.guest,true)
        if s.guest then show(s.guest,s.host,false) end
    end
    local function begin(p,q)
        local door=doorOf(p.key)
        if not door or not api.point(door) or not atDoor(p,q) then return end
        local previous=active[p.key]
        if previous then
            if previous.guest or previous.host.id~=p.id then return end
            close(previous,"Private preview closed.")
        end
        local r=room(p)
        local s={room=r,host=seat(p),exit=token(),door=table.clone(door)}
        if q then
            s.guest=seat(q);s.guestName=name(q);s.pending=true;s.deadline=now()+90
            active[q.key]=s
        end
        active[p.key]=s
        r.offer=token()
        publish(s)
    end
    local function list(p,q)
        local s=active[p.key]
        if s and not check(s) then return {} end
        if s and s.guest then
            local host=s.host.key==p.key
            local mine,other=if host then s.host else s.guest,if host then s.guest else s.host
            if mine.id~=p.id or mine.key~=p.key or other.id~=q.id or other.key~=q.key then return {} end
            if not together(p,q) then return {} end
            return options(s,host),true
        end
        if not canOffer(p,q) then return {} end
        return {{verb="porch/invite",stamp=room(p).offer,label="Invite for one visit · "..name(q)}}
    end
    local function act(s,p,verb,ticket,exit)
        if not check(s) then return end
        local host=s.host.key==p.key
        local mine=if host then s.host else s.guest
        if not mine or mine.id~=p.id or mine.key~=p.key then return end
        if (verb=="close" and host or verb=="leave" and not host) and (ticket==s.ticket or exit==s.exit) then
            return close(s,"Pass closed. Back outside.")
        end
        if ticket~=s.ticket then return publish(s,true) end
        local a,b=person(s.host),person(s.guest)
        if not together(a,b) or not available(a,b) then return end
        local allowed=false
        for _,o in options(s,host) do if o.verb=="porch/"..verb then allowed=true;break end end
        if not allowed then return end
        if verb=="enter" then s.pending=nil
        elseif host and BorrowedLights and BorrowedLights.act(s,verb) then
            -- Volatile for one authorized visit only.
        elseif labels[verb] then s.preview=verb;s.suggested=not host
        elseif verb=="cancel" then s.preview=nil;s.suggested=nil
        elseif verb=="place" then
            local lamp=s.room.lamp
            lamp.spot=s.preview;lamp.moves+=1
            s.preview=nil;s.suggested=nil
        else return end
        publish(s)
    end
    local function pick(p,q,verb,stamp)
        if verb=="porch/invite" then
            if canOffer(p,q) and stamp==room(p).offer then begin(p,q) end
        else act(active[p.key],p,verb:sub(7),stamp) end
    end
    if net.limit then net.limit("porch:act",6,2000) end
    net.on("porch:act",function(id,msg)
        local p=player(id)
        if not api.free(p) or type(msg)~="table" or type(msg.verb)~="string" or #msg.verb>12 then return end
        local s=active[p.key]
        if s and not check(s) then return end
        if msg.verb=="invite" and (not s or not s.guest) then
            -- Only the active solo card may replace its preview. A fresh
            -- command from outside has no ticket or prior exit pass.
            if s and (s.ticket~=msg.ticket or s.exit~=msg.exit) then return publish(s,true) end
            if not s and (msg.ticket or msg.exit) then return end
            local q
            for _,other in players() do
                if canOffer(p,other) then
                    if q then return api.tell(id,"Sundial","Face one person to choose your visitor.") end
                    q=other
                end
            end
            if q then return begin(p,q) end
            return api.tell(id,"Sundial","Stand beside a visitor at your own door.")
        end
        if s then
            if msg.verb=="view" then return publish(s,true) end
            return act(s,p,msg.verb,msg.ticket,msg.exit)
        end
        if msg.verb=="view" and together(p) and atDoor(p) and available(p) then return begin(p) end
        emit(p,{state="outside",message="Stand at your own door or accept a new pass."})
    end)
    set_interval(650,function()
        local due={}
        for key,s in active do if s.host.key==key then table.insert(due,s) end end
        for _,s in due do
            if check(s) and now()-s.sent>=3 then publish(s,true) end
        end
    end)
    return {watchMeal=function(f) onEnd=f end,mealPass=function(p,q)
        local s=active[p.key]
        if s and s.guest and not s.pending and s.host.key==p.key and s.host.id==p.id
            and s.guest.key==q.key and s.guest.id==q.id and check(s) then return s.exit end
    end,list=list,pick=pick,leave=function(p)
        local s=active[p.key]
        if s and (s.host.id==p.id and s.host.key==p.key or s.guest and s.guest.id==p.id and s.guest.key==p.key) then
            close(s,"Visit ended. Back outside.")
        end
    end,changed=function(before,after)
        for key in before do
            if not after[key] or not sameDoor(before[key].pos,after[key].pos) then
                local s=active[key]
                if s and s.host.key==key then close(s,"Room changed. Back outside.") end
                if not after[key] then rooms[key]=nil end
            end
        end
    end}
end
