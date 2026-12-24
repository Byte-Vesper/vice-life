local L=SunsetLane
local Party=(function()
-- Offline, one outing. "who" and "target" are verified by the fixture host.
-- Only the calling scene knows which moments are safe for adding a chair.
local Party={}
local function editRoster(p)
    p.offer=nil
    p.generation+=1
end
function Party.new(owner)
    return {order={owner},leader=owner,generation=1,missing={}}
end
function Party.ready(p) return not next(p.missing) end
function Party.offerFor(p,who,now)
    local o=p.offer
    if o and o.to==who and now<o.untilTime then return o.kind end
end
function Party.restart(p,now)
    p.offer=nil
    -- Old process timestamps are meaningless here. Nobody auto-resumes.
    for _,k in p.order do p.missing[k]=now+90 end
end
function Party.drop(p,who,now)
    if table.find(p.order,who) and not p.missing[who] then
        p.offer=nil
        p.missing[who]=now+90
        return true
    end
    if p.offer and p.offer.to==who then p.offer=nil;return true end
    return false
end
local function remove(p,k)
    table.remove(p.order,assert(table.find(p.order,k)))
    p.missing[k]=nil
    if p.leader==k then p.leader=p.order[1] end
    editRoster(p)
end
function Party.act(p,who,now,action,target,atBoundary)
    local seated=table.find(p.order,who)
    if action=="resume" and p.missing[who] then
        p.missing[who]=nil
        return true
    end
    if action=="leave" and seated then remove(p,who);return true end
    if p.missing[who] then return false end
    if action=="release" and seated and p.missing[target] and now>=p.missing[target] then
        remove(p,target)
        return true
    end
    if not Party.ready(p) then return false end
    local offered=Party.offerFor(p,who,now)
    if action=="decline" and offered then p.offer=nil;return true end
    if action=="join" and offered=="invite" and atBoundary and not seated and #p.order<4 then
        table.insert(p.order,who)
        editRoster(p)
        return true
    end
    if action=="takeLead" and offered=="handover" and seated then
        p.leader=who
        editRoster(p)
        return true
    end
    if who~=p.leader or not target or target==who or (p.offer and p.offer.untilTime>now) then return false end
    local other=table.find(p.order,target)
    if (action=="invite" and not other and atBoundary and #p.order<4)
        or (action=="handover" and other) then
        p.offer={kind=action,to=target,untilTime=now+60}
        return true
    end
    return false
end
return Party

end)()
local Lane=(function()
-- Inject Alpha 29's unchanged SunsetLane and the offline Party rules.
local Lane={}
function Lane.new(id,key,now)
    return {format=1,id=id,rev=1,now=now,party=Party.new(key),rack=L.start("a"),votes={}}
end
local function index(s)
    if #s.party.order==1 or s.rack.turn==s.rack.first then return 1 end
    return 2
end
local function fresh(s)
    return not s.rack.done and s.rack.ball==1 and not s.rack.passed and not s.cover
end
local function clearSignals(s)
    s.pointer=nil
    s.votes={}
end
local function assign(s,who)
    local order=s.party.order
    local i,j=index(s),assert(table.find(order,who))
    order[i],order[j]=order[j],order[i]
end
local function rotate(p)
    -- Pairs alternate. With more players, give the next two the rack.
    -- A returning pair should get the other clue on their second frame.
    if #p.order==4 then p.order[1],p.order[2]=p.order[2],p.order[1] end
    for _=1,if #p.order>2 then 2 else 1 do
        table.insert(p.order,table.remove(p.order,1))
    end
end
local function role(s,seat)
    if #s.party.order==1 then return "both" end
    if seat==3 then return "caller" end
    if seat==4 then return "music" end
    local opener=if s.rack.ball==1 then index(s) else 3-index(s)
    return if seat==opener then "open" else "spare"
end
local function apply(s,op)
    local p,r=s.party,s.rack
    local who,now,a,c=op.who,op.now,op.action,op.choice
    if r.done or #p.order==0 then return false end
    if op.event=="restart" then
        Party.restart(p,now)
        clearSignals(s)
        return true
    elseif op.event=="drop" then
        if not Party.drop(p,who,now) then return false end
        s.pointer=nil
        return true
    elseif op.event then
        return false
    end
    local seated=table.find(p.order,who)
    local thrower=p.order[index(s)]
    local before=p.generation
    if Party.act(p,who,now,a,op.target,fresh(s)) then
        if before~=p.generation then
            clearSignals(s)
            if not fresh(s) and #p.order>0 and not s.cover then
                -- Never consume the absent bowler's ball or silently assign it.
                if table.find(p.order,thrower) then assign(s,thrower) else s.cover=true end
            end
        end
        return true
    end
    if not seated or not Party.ready(p) then return false end
    if s.cover then
        if a~="cover" then return false end
        assign(s,who)
        s.cover=nil
        return true
    end
    if a=="point" and role(s,seated)=="caller" and table.find(L.lines,c) then
        s.pointer=c
        return true
    end
    -- Optional jukebox. No vote or menu is needed to throw.
    if a=="music" and (c=="surf" or c=="soul") then
        s.votes[who]=c
        return true
    end
    if who~=thrower or (a~="roll" and a~="pass") or (a=="pass" and #p.order<2) then return false end
    local rack=L.move(r,r.turn,a,c)
    if not rack then return false end
    p.offer=nil
    s.pointer=nil
    if rack.frame~=r.frame then rotate(p) end
    if rack.done then clearSignals(s) end
    s.rack=rack
    return true
end
-- Commit only the returned snapshot. Time and events are host supplied.
-- A request ledger outside the snapshot handles retries at prior revisions.
function Lane.step(old,op)
    assert(old.format==1 and (op.event=="restart" or op.now>=old.now))
    if not op.event and (op.id~=old.id or op.rev~=old.rev) then return old,"stale" end
    local s=table.clone(old)
    s.party=table.clone(old.party)
    s.party.order=table.clone(old.party.order)
    s.party.missing=table.clone(old.party.missing)
    s.votes=table.clone(old.votes)
    if not apply(s,op) then return old,"blocked" end
    s.rev+=1
    s.now=op.now
    return s,"accepted"
end
function Lane.view(s,who,now)
    local r,p=s.rack,s.party
    local v={frame=r.frame,ball=r.ball,score=r.score,pins=table.clone(r.pins),done=r.done==true}
    if #p.order==0 then v.cancelled=true;return v end
    if r.done then return v end
    local i=table.find(p.order,who)
    local offer=Party.offerFor(p,who,now)
    if not i and not offer then return v end
    v.id=s.id
    v.rev=s.rev
    v.offer=offer
    if not i then return v end
    if p.missing[who] then v.resume=true;return v end
    v.leader=p.leader==who
    v.size=#p.order
    if not Party.ready(p) then
        v.waiting=true
        v.releasable={}
        for seat,k in p.order do
            if p.missing[k] and now>=p.missing[k] then table.insert(v.releasable,seat) end
        end
        return v
    end
    if s.cover then v.cover=true;return v end
    v.canInvite=v.leader and #p.order<4 and fresh(s) and (not p.offer or p.offer.untilTime<=now)
    v.mine=i==index(s)
    v.role=role(s,i)
    if v.role=="both" or v.role=="open" then v.open=L.card(r,"open") end
    if v.role=="both" or v.role=="spare" then v.spare=L.card(r,"spare") end
    v.pointer=s.pointer
    v.myVote=s.votes[who]
    local tally=0
    for _,song in s.votes do tally+=if song=="surf" then 1 else -1 end
    v.music=if tally==0 then "house" elseif tally>0 then "surf" else "soul"
    return v
end
return Lane

end)()
-- Adapter for City Guide's existing Sunset journal, per-player tickets and views.
-- One state per lane. Socket handles, watchers and rendered cards never go on disk.
function PartyLanes(api)
    local rooms,seats,watch,final,expired={},{},{},{},{}
    local pending,other=nil,nil
    local function invite(k)
        for _,s in rooms do
            if Party.offerFor(s.party,k,now())=="invite" then return s end
        end
    end
    local function occupied(k)
        return seats[k]~=nil or invite(k)~=nil or (pending~=nil and pending.keys[k]==true)
    end
    local function available(p)
        if not api.free(p) or p.car~=false or api.legacy(p) or (other and other(p)) then return false end
        if wanted and wanted.get and (wanted.get(p.id) or 0)>0 then return false end
        local c=api.crew(p)
        if not c or c.busy then return false end
        local ok,busy=pcall(call,"coop-repo","suncoast_active",p.id)
        return not (ok and busy==true)
    end
    local function here(s,p)
        return available(p) and api.dist(p.pos,s.origin)<=12
    end
    local function inReach(s,p,q)
        return here(s,p) and here(s,q) and p.key~=q.key and api.dist(p.pos,q.pos)<=12
    end
    local function nearby(s,p,q)
        return inReach(s,p,q) and api.foot(p) and api.foot(q)
    end
    local function present(s)
        for _,k in s.party.order do
            if not s.party.missing[k] and not here(s,api.find(k)) then return false end
        end
        return true
    end
    local function binding(p,s)
        return p.key.."/"..tostring(api.epoch(p.id)).."/"..s.id
    end
    local function add(v,a,c,label)
        table.insert(v.actions,{action="team"..a,choice=c or "",label=label})
    end
    local function lobby(p,v,targets)
        if v.phase~="lobby" or not available(p) or not api.site(p) or not api.foot(p) then return end
        table.insert(v.actions,1,{action="teamStart",choice="",label="Open a lane · 1–4 friends"})
        for _,s in rooms do
            local host=api.find(s.party.leader)
            if host and nearby(s,p,host) and not s.party.missing[host.key] then
                -- The spectator gets an opaque choice. No private names or keys.
                local n="w"..tostring(host.id)
                targets[n]=binding(host,s)
                add(v,"Watch",n,"Watch a nearby lane")
            end
        end
    end
    local function score(v,s)
        local r=s.rack
        v.frame=r.frame;v.ball=r.ball;v.score=r.score;v.pins=table.clone(r.pins)
        v.frames={}
        for _,f in r.frames do table.insert(v.frames,{points=f.points}) end
    end
    local roles={both="Solo",open="Opener",spare="Closer",caller="Caller",music="Jukebox"}
    local function card(p)
        local k=p.key
        local s=seats[k] or invite(k) or final[k] or watch[k]
        if not s then return end
        local v={title="Split Palm Lanes",phase="party",actions={},lines={},session="",revision=0}
        local targets={}
        if final[k]==s or watch[k]==s then
            if final[k]==s or here(s,p) then
                score(v,s)
                v.banner=if s.rack.done then "Sunset · Final score" else "Spectator"
                v.message=if s.rack.done then "Sunset sign lit · Thanks for playing." else "Watching the rack"
            else v.message="Walk back to the lane." end
            add(v,"Back",nil,"Back to Sunset")
            return v,targets
        end
        v.session=s.id;v.revision=s.rev
        local info=Lane.view(s,k,now())
        local leader=api.find(s.party.leader)
        if not seats[k] then
            if leader and nearby(s,p,leader) and present(s) then
                v.message=api.nick(leader).." invited you to bowl."
                add(v,"Join",nil,"Take my seat")
                add(v,"Decline",nil,"Another time")
            else v.message="Invitation unavailable · Meet on foot." end
            return v,targets
        end
        score(v,s)
        v.banner=tostring(#s.party.order).." / 4 seated"
        if not here(s,p) or not api.foot(p) then
            v.message="Return on foot to the same lane between jobs."
        elseif info.resume then
            v.message="Your seat is saved."
            add(v,"Resume",nil,"Resume my seat")
        elseif info.waiting or not present(s) then
            v.message="Play paused · Waiting for friends"
            for i,u in s.party.order do
                local deadline=s.party.missing[u]
                if deadline then
                    local left=math.max(0,math.ceil(deadline-now()))
                    if left>0 then table.insert(v.lines,"Seat "..i.." held · "..left.."s")
                    else add(v,"Release",tostring(i),"Release seat "..i) end
                end
            end
        elseif info.cover then
            v.message="A bowler left mid-frame. Who wants this ball?"
            add(v,"Cover",nil,"I’ll take the shot")
        else
            v.role=info.role;v.open=info.open;v.spare=info.spare;v.mine=info.mine
            v.pointer=info.pointer
            v.banner=roles[v.role].." · "..v.banner..(if info.leader then " · Lead" else "")
            v.message=if info.mine then "Your throw" elseif v.role=="caller" then "Call a line for the bowler"
                elseif v.role=="music" then "Pick the next sound" else "Waiting for the next ball"
            table.insert(v.lines,"Jukebox · "..info.music..(if info.myVote then " · You chose "..info.myVote else ""))
            if info.offer=="handover" then
                add(v,"TakeLead",nil,"Take the lead")
                add(v,"Decline",nil,"Keep the current lead")
            end
            if info.mine or v.role=="caller" then
                for _,line in L.lines do
                    if info.mine then add(v,"Roll",line,"Roll "..line) else add(v,"Point",line,"Call "..line) end
                end
                if info.mine and #s.party.order>1 and not s.rack.passed then add(v,"Pass",nil,"Hand over this ball") end
            end
            if info.canInvite then
                for _,q in players() do
                    if not occupied(q.key) and nearby(s,p,q) then
                        local n=tostring(q.id)
                        targets[n]=binding(q,s)
                        add(v,"Invite",n,"Invite "..api.nick(q))
                    end
                end
            end
            if info.leader and (not s.party.offer or s.party.offer.untilTime<=now()) then
                for _,u in s.party.order do
                    local q=api.find(u)
                    if q and nearby(s,p,q) then
                        local n=tostring(q.id)
                        targets[n]=binding(q,s)
                        add(v,"Handover",n,"Offer lead to "..api.nick(q))
                    end
                end
            end
            for _,track in {"surf","soul"} do
                if track~=info.myVote then add(v,"Music",track,"Vote for "..track) end
            end
        end
        add(v,"Leave",nil,"Leave this outing")
        return v,targets
    end
    local function audience(s,keys)
        if not s then return end
        for _,u in s.party.order do keys[u]=true end
        if s.party.offer then keys[s.party.offer.to]=true end
        for u,r in watch do if r.id==s.id then keys[u]=true end end
    end
    local function redraw(keys)
        for u in keys do api.refresh(u) end
    end
    local function install(s)
        local old=rooms[s.id]
        if old then for _,u in old.party.order do seats[u]=nil;expired[u]=nil end end
        local closed=s.rack.done or #s.party.order==0
        rooms[s.id]=if closed then nil else s
        for u,r in watch do
            if r.id==s.id then
                if s.rack.done and here(r,api.find(u)) then final[u]=s end
                watch[u]=if closed then nil else s
            end
        end
        for _,u in s.party.order do
            watch[u]=nil
            if not s.party.missing[u] then expired[u]=nil end
            if closed then final[u]=s else seats[u]=s end
        end
        if s.party.offer then watch[s.party.offer.to]=nil;final[s.party.offer.to]=nil end
    end
    local function drop(s,k)
        local nextState,status=Lane.step(s,{event="drop",who=k,now=now()})
        if status=="accepted" then
            local keys={}
            audience(s,keys)
            install(nextState)
            redraw(keys)
        end
    end
    local function away(k)
        watch[k]=nil;final[k]=nil
    end
    local function disconnect(k)
        away(k)
        if pending and pending.keys[k] then pending.gone[k]=true end
        local s=seats[k] or invite(k)
        if s and (not pending or pending.id~=s.id) then drop(s,k) end
    end
    local function tick()
        for _,s in rooms do
            if pending and pending.id==s.id then continue end
            local p=s.party
            local o=p.offer
            if o and (now()>=o.untilTime or not inReach(s,api.find(p.leader),api.find(o.to))) then
                local keys={}
                audience(s,keys)
                p.offer=nil
                redraw(keys)
            end
            for _,u in p.order do
                if not p.missing[u] and not here(s,api.find(u)) then drop(rooms[s.id],u) end
            end
            local expiredNow=false
            for u,at in rooms[s.id].party.missing do
                if now()>=at and expired[u]~=at then
                    expired[u]=at
                    expiredNow=true
                end
            end
            if expiredNow then
                local keys={};audience(rooms[s.id],keys);redraw(keys)
            end
        end
        for k,s in watch do
            if not here(s,api.find(k)) then watch[k]=nil;api.refresh(k) end
        end
    end
    local function load(saved)
        rooms={};seats={};watch={};final={};expired={};pending=nil
        for _,raw in saved do
            assert(raw.format==1 and raw.kind=="party" and not raw.rack.done and L.valid(raw.rack,"a"))
            assert(api.point(raw.origin) and #raw.party.order>=1 and #raw.party.order<=4 and table.find(raw.party.order,raw.party.leader))
            local unique={}
            for _,u in raw.party.order do
                assert(type(u)=="string" and #u>0 and not seats[u] and not unique[u] and not api.paired(u))
                unique[u]=true
            end
            local s=Lane.step(raw,{event="restart",now=now()})
            install(s)
        end
    end
    local function move(p,d,grant,choices,allowed)
        local k=p.key
        local function reject() api.refresh(k,"Lane changed · Check the current card") end
        if not grant or grant.key~=k or grant.req~=d.request_id or now()>grant.expiry or pending or api.store().writing() then return reject() end
        local fresh,targets=choices(p)
        if fresh.session~=d.session or fresh.revision~=d.expected_revision or not allowed(grant.actions,d)
            or not allowed(fresh.actions,d) or targets[d.choice]~=grant.targets[d.choice] then return reject() end
        api.retire(p.id)
        local word,c=d.action:sub(5),d.choice
        local a=word:sub(1,1):lower()..word:sub(2)
        if a=="back" then away(k);return api.refresh(k) end
        if a=="watch" then
            local q=player(tonumber(c:sub(2)))
            local room=q and seats[q.key]
            if not room or not nearby(room,p,q) then return reject() end
            watch[k]=room
            return api.refresh(k)
        end
        local old=seats[k] or invite(k)
        local s,slot
        if a=="start" then
            if occupied(k) or not available(p) or not api.foot(p) then return reject() end
            s=Lane.new(api.token(),k,now())
            s.origin={x=p.pos.x,y=p.pos.y,z=p.pos.z}
            s.kind="party";s.round=1
            slot="start"
        else
            if not old or (a~="leave" and a~="release" and a~="resume" and not present(old)) then return reject() end
            local op={id=old.id,rev=old.rev,who=k,now=now(),action=a,choice=c}
            if a=="invite" or a=="handover" then
                local q=player(tonumber(c))
                if not nearby(old,p,q) or binding(q,old)~=targets[c] then return reject() end
                op.target=q.key
            elseif a=="release" then op.target=old.party.order[tonumber(c)] end
            local result,status=Lane.step(old,op)
            if status~="accepted" then return reject() end
            s=result
            if a=="roll" then slot="ball-"..old.rack.frame.."-"..old.rack.ball end
        end
        s.phase=if s.rack.done or #s.party.order==0 then "closed" else "party"
        if s.phase=="closed" then s.origin=nil end
        local work={id=s.id,keys={},gone={}}
        audience(old,work.keys);audience(s,work.keys)
        pending=work
        local function saved()
            if pending~=work then return end
            pending=nil
            if a=="start" or a=="join" then api.discard(k) end
            for u in work.gone do s=Lane.step(s,{event="drop",who=u,now=now()}) end
            install(s)
            tick()
            local o=s.party.offer
            if o and (a=="invite" or a=="handover") then
                local q=api.find(o.to)
                if q then api.tell(q.id,"Split Palm Lanes",if a=="invite" then "Face your friend or open Sunset · 60s" else "Open Sunset to take the lead · 60s") end
            end
            redraw(work.keys)
            if s.rack.done then
                for _,u in s.party.order do
                    local q=api.find(u)
                    if q then api.tell(q.id,"Split Palm · Sunset",s.rack.score.."/30 · Six throws together") end
                end
            end
        end
        if not api.store().save(s,k,d.request_id,slot or ("turn-"..s.rev),api.tag(d),"Lane saved",s.rack.done,nil,saved) then
            pending=nil
            reject()
        end
    end
    -- The street prompt reuses the same per-player view and the same move.
    -- Only short, reversible choices are offered while facing another player.
    local function street(p)
        local s=seats[p.key] or invite(p.key)
        if not s then return end
        local v,targets=card(p)
        local rows,items={},{}
        local function push(q,a)
            if not q or not nearby(s,p,q) or api.dist(p.pos,q.pos)>4 then return end
            local label=a.label
            if a.action=="teamRoll" then
                local clue=if v.role=="spare" or v.role=="both" and v.ball==2 then v.spare else v.open
                if clue then label..=(if clue==v.open then " · leaves " else " · covers ")..table.concat(clue[a.choice]," ") end
            end
            table.insert(items,{friend=q.id,key=q.key,action=a.action,choice=a.choice,partyTargets=targets})
            table.insert(rows,{friend=q.id,label=label})
        end
        for _,a in v.actions do
            if a.action=="teamInvite" then push(player(tonumber(a.choice)),a)
            elseif a.action=="teamJoin" or a.action=="teamDecline" or a.action=="teamTakeLead" then push(api.find(s.party.leader),a)
            elseif a.action=="teamRoll" or a.action=="teamPoint" or a.action=="teamPass" or a.action=="teamCover"
                or (a.action=="teamMusic" and v.role=="music") then
                for _,u in s.party.order do
                    local q=api.find(u)
                    if q and u~=p.key and api.dist(p.pos,q.pos)<=4 then push(q,a);break end
                end
            end
        end
        if #items==0 then return false end
        local line=if v.pointer then "Called · "..v.pointer else v.message
        return {owner=p.key,session=v.session,revision=v.revision,items=items,
            wire={rows=rows,title=v.banner or v.title,line=line}}
    end
    return {lobby=lobby,card=card,occupied=occupied,move=move,load=load,away=away,tick=tick,
        disconnect=disconnect,street=street,bind=function(fn) other=fn end,
        active=function() return next(rooms)~=nil end}
end
