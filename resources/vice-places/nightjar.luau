local Record=(function()
-- One Last Record. A deterministic, in-memory rehearsal. No world, wallet,
-- storage, UI or network calls. Only the trusted caller owns state and time.
local requests={
    Mina={door="lift",order="BMT",sleeve="Start with the horns. Leave the sound of the sea for the staff’s last dance."},
    Ink={door="marquee",order="MTB",sleeve="Start with the engine on the cover. The horns on the back belong at the end."},
}
local tracks={
    B={name="Brass",light="amber",caption="A horn answers from the balcony. Dottie sets down the last glass."},
    M={name="Motor",light="coral",caption="A low motor hums through the floor. Otis taps his heel against the door."},
    T={name="Tide",light="blue",caption="The room goes blue. A wave curls under the piano."},
}
local Record={}
function Record.trackNames(order)
    local names={}
    for i=1,#order do table.insert(names,tracks[order:sub(i,i)].name) end
    return table.concat(names," / ")
end
local function clone(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in t do out[k]=clone(v) end
    return out
end
local function key(s) return type(s)=="string" and #s>0 and #s<=96 end
local function time(t) return type(t)=="number" and t>=0 and t<1e12 end
local function role(s,id)
    if id==s.host then return "host" elseif id==s.dj then return "dj" end
end
local function ended(s) return s.phase=="closed" or s.phase=="cancelled" end
local function cancel(s,reason)
    s.phase="cancelled";s.reason=reason;s.held=0;s.absent={};s.paused=false
end
local function commit(s) s.revision+=1;return s end
function Record.new(session,host,dj,now,till)
    assert(key(session) and key(host) and key(dj) and host~=dj and time(now))
    assert(type(till)=="number" and till>=0 and till<=1e8 and till%1==0)
    return {format_version=1,session=session,host=host,dj=dj,phase="invite",revision=1,
        now=now,expires=now+60,absent={},accepted={host={},dj={}},till=till,initial=till,held=0,cost=0}
end
-- A new host process has a different monotonic clock. No previous connection
-- or deadline is evidence of attendance in this process.
function Record.restart(old,now)
    assert(time(now))
    local s=clone(old)
    s.now=now
    if ended(s) then return s end
    if s.phase=="invite" then
        cancel(s,"Invitation expired")
    else
        s.absent={host=now,dj=now}
        s.paused=true
    end
    s.expires=nil
    return commit(s)
end
function Record.tick(old,now)
    assert(time(now) and now>=old.now,"Clock must be monotonic")
    local s=clone(old);s.now=now
    if ended(s) then return s end
    if s.phase=="invite" and now>=s.expires then
        cancel(s,"Invitation expired");return commit(s)
    end
    for _,deadline in s.absent do
        if now>=deadline and not s.paused then s.paused=true;return commit(s) end
    end
    return s
end
local function turn(s)
    if s.phase=="invite" or s.phase=="open" or s.phase=="last" or s.phase=="correct" then return "dj" end
    if s.phase=="show" then return "together" end
    return "host"
end
local function running(first,last)
    for _,m in {"B","M","T"} do
        if m~=first and m~=last then return first..m..last end
    end
end
local function welcome(s,attempt)
    s.doorOK=attempt==s.signed
    -- An attempted public entrance never overrides a private request.
    s.entrance=if s.signed=="lift" then "lift" else attempt
    s.phase="open"
end
local function play(s)
    assert(s.doorOK~=nil and s.order and (s.cover=="house" or s.cost==100))
    s.musicOK=s.order==requests[s.guest].order
    s.phase="show";s.cue=1
end
local function close(s)
    local wages=if s.doorOK and s.musicOK then 900 else 600
    s.till+=200
    s.receipt={id=s.session.."/close",practice=true,arrival=s.doorOK,music=s.musicOK,
        set=s.order,cover=s.cover,opening=s.initial,relief=s.cost,deposit=200,till=s.till,
        wages=wages,each=wages/2,dance=s.order:sub(3),roofPossible=s.till>=800}
    s.phase="closed"
end

-- Host process events are distinct from player requests. The adapter must
-- bind the connection to the stable actor before reporting a drop or return.
function Record.event(old,now,event,value)
    local s=Record.tick(old,now)
    if ended(s) then return s,false end
    if event=="drop" or event=="return" then
        local r=role(s,value)
        if not r then return s,false end
        if event=="drop" then
            if s.absent[r] then return s,false end
            s.absent[r]=now+90
        else
            if not s.absent[r] then return s,false end
            s.absent[r]=nil
        end
    elseif event=="amend" then
        if not s.signed or (s.phase~="relief" and s.phase~="door" and s.phase~="open"
            and s.phase~="last" and s.phase~="correct") then return s,false end
        if (value~="lift" and value~="marquee") or value==s.signed
            or (s.guest=="Mina" and value~="lift") then return s,false end
        s.signed=value;s.amended=true;s.entrance=nil;s.doorOK=nil
        -- The sleeve has not changed. Resume any pre-show arrangement only
        -- after the new card is acknowledged, including Vic's landing hold.
        if s.phase~="relief" then
            if s.phase~="door" then s.afterWelcome=s.phase end
            s.phase="door"
        end
    else return s,false end
    return commit(s),true
end
local function apply(s,r,a,c)
    local phase=s.phase
    if ended(s) or s.absent[r] then return false end
    if a=="cancel" then cancel(s,if phase=="invite" then "No booking tonight" else "Shift cancelled");return true end
    if next(s.absent) then return false end
    if s.paused then
        if a~="resume" or r~="host" then return false end
        s.paused=false;return true
    end
    if turn(s)~="together" and r~=turn(s) then return false end
    if phase=="invite" and a=="join" then s.phase="booking"
    elseif phase=="booking" and a=="book" and requests[c] then
        s.guest=c;s.signed=requests[c].door;s.phase="staff"
    elseif phase=="staff" and a=="cover" then
        if c=="house" then s.phase="door"
        elseif (c=="Vic" or c=="Juno") and s.till>=100 then
            s.held=100;s.phase="relief"
        else return false end
        s.cover=c
    elseif phase=="relief" and a=="start" then
        -- Simulated clock-in. A reservation alone never spends the fee.
        s.cost=s.held;s.till-=s.held;s.held=0;s.phase="door"
        if s.cover=="Vic" and not s.amended then welcome(s,s.signed) end
    elseif phase=="door" and a=="welcome" then
        if s.cover=="Vic" then
            if c~="auto" then return false end
            welcome(s,s.signed)
        elseif c=="lift" or c=="marquee" then welcome(s,c)
        else return false end
        if s.afterWelcome then s.phase=s.afterWelcome;s.afterWelcome=nil end
    elseif phase=="open" and a=="first" and tracks[c] then s.first=c;s.phase="last"
    elseif phase=="last" and a=="final" and tracks[c] and c~=s.first then
        s.order=running(s.first,c)
        if s.cover=="Juno" and s.order~=requests[s.guest].order then s.phase="correct" else play(s) end
    elseif phase=="correct" and a=="correction" and (c=="take" or c=="keep") then
        if c=="take" then s.order=requests[s.guest].order end
        s.correction=c;play(s)
    elseif phase=="show" and a=="next" then
        if s.cue<3 then s.cue+=1 else close(s) end
    else return false end
    return true
end
local fields={session=true,expected_revision=true,request_id=true,action=true,choice=true}
local choices={book=true,cover=true,welcome=true,first=true,final=true,correction=true}
function Record.act(old,now,actor,msg)
    local s=Record.tick(old,now)
    local r=role(s,actor)
    if not r or s.absent[r] then return s,"unavailable" end
    if type(msg)~="table" or msg.session~=s.session or not key(msg.request_id)
        or not key(msg.action) or type(msg.expected_revision)~="number"
        or msg.expected_revision%1~=0 or msg.expected_revision<1 then return s,"invalid" end
    for k in msg do if not fields[k] then return s,"invalid" end end
    if choices[msg.action] then
        if not key(msg.choice) then return s,"invalid" end
    elseif msg.choice~=nil then return s,"invalid" end
    local seen=s.accepted[r][msg.request_id]
    if seen then
        if seen.action~=msg.action or seen.choice~=msg.choice or seen.rev~=msg.expected_revision then return s,"conflict" end
        return s,"replay"
    end
    if s.revision~=msg.expected_revision then return s,"stale" end
    if not apply(s,r,msg.action,msg.choice) then return s,"blocked" end
    s.accepted[r][msg.request_id]={action=msg.action,choice=msg.choice,rev=s.revision}
    return commit(s),"accepted"
end

-- Build views by inclusion. The request ledger and both player keys stay
-- private even when a request is replayed. A spectator only gets the current cue.
local function cue(s)
    local code=s.order:sub(s.cue,s.cue)
    local t=tracks[code]
    local line=t.caption
    if s.cue==3 then
        if code==requests[s.guest].order:sub(3) then
            line="Otis hangs the bell on its hook. Dottie takes his hand. They get the whole record."
        elseif code=="M" then line="Otis starts a motorcycle with his cuff link. Dottie steers. Neither misses a beat."
        elseif code=="B" then line="Otis conducts a brass band with a bar spoon. Dottie marches him across the floor."
        else line="Otis surfs the last wave on a serving tray. Dottie catches him at the bar." end
    end
    return {track=t.name,number=s.cue,light=t.light,caption=line}
end
function Record.view(s,actor)
    local r=role(s,actor)
    if not r or s.absent[r] then
        if s.phase=="show" and not s.paused and not next(s.absent) then return {cue=cue(s)} end
        return {}
    end
    local v={session=s.session,revision=s.revision,role=r,phase=s.phase,actions={}}
    local function add(action,choice,label)
        table.insert(v.actions,{action=action,choice=choice,label=label})
    end
    if s.receipt then v.receipt=clone(s.receipt);return v end
    v.till=s.till;v.cost=s.cost;v.held=s.held
    if s.phase=="cancelled" then v.reason=s.reason;return v end
    if next(s.absent) or s.paused then
        v.phase="paused"
        if not next(s.absent) and r=="host" then add("resume",nil,"Resume the shift") end
    else
        v.turn=turn(s);v.cover=s.cover
        if s.phase=="show" then v.cue=cue(s)
        elseif r=="host" and s.guest then
            v.card={name=s.guest,door=s.signed,amended=s.amended==true}
        elseif r=="dj" and s.guest then
            v.sleeve=requests[s.guest].sleeve
            v.first=s.first
        end
        if v.turn==r or v.turn=="together" then
            if s.phase=="invite" then add("join",nil,"Take the booth")
            elseif s.phase=="booking" then
                add("book","Mina","Mina’s homecoming");add("book","Ink","Ink’s cover party")
            elseif s.phase=="staff" then
                add("cover","house","House changer · Free")
                if s.till>=100 then
                    add("cover","Juno","Juno · Booth · $100");add("cover","Vic","Vic · Door · $100")
                end
            elseif s.phase=="relief" then add("start",nil,"Start "..s.cover.."’s shift")
            elseif s.phase=="door" then
                if s.cover=="Vic" then add("welcome","auto","Hand Vic the revised card")
                else add("welcome","lift","Side lift");add("welcome","marquee","Marquee") end
            elseif s.phase=="open" or s.phase=="last" then
                for _,k in {"B","M","T"} do
                    if k~=s.first then add(if s.first then "final" else "first",k,tracks[k].name) end
                end
            elseif s.phase=="correct" then
                v.proposal=requests[s.guest].order;v.arranged=s.order
                add("correction","take","Take Juno’s order");add("correction","keep","Play ours")
            elseif s.phase=="show" then add("next",nil,if s.cue==3 then "Close the club" else "Next record") end
        end
    end
    add("cancel",nil,if s.phase=="invite" and r=="dj" then "Pass tonight" else "Cancel shift")
    return v
end
return Record

end)()
local Sessions=(function()
-- Private Nightjar session planner. The caller authenticates seats, supplies
-- time, binds statement values and publishes current views only after commit.
-- A plan is strictly server-side, including every statement and seat key.
local Sessions={}
Sessions.schema={
    [[CREATE TABLE IF NOT EXISTS night_shifts(
        id TEXT PRIMARY KEY, format_version INTEGER NOT NULL CHECK(format_version=1),
        scene TEXT NOT NULL CHECK(scene='nightjar'), phase TEXT NOT NULL,
        revision INTEGER NOT NULL CHECK(revision>=1), host TEXT NOT NULL, dj TEXT NOT NULL,
        turn TEXT NOT NULL, state TEXT NOT NULL, CHECK(host<>dj))]],
    [[CREATE TABLE IF NOT EXISTS night_turns(
        id TEXT NOT NULL REFERENCES night_shifts(id), prior INTEGER NOT NULL,
        revision INTEGER NOT NULL, affected INTEGER NOT NULL CHECK(affected=1),
        PRIMARY KEY(id,prior), UNIQUE(id,revision), CHECK(revision>prior))]],
    [[CREATE TABLE IF NOT EXISTS night_actions(
        id TEXT NOT NULL, actor TEXT NOT NULL, request TEXT NOT NULL,
        prior INTEGER NOT NULL, intent TEXT NOT NULL,
        PRIMARY KEY(id,actor,request), UNIQUE(id,prior),
        FOREIGN KEY(id,prior) REFERENCES night_turns(id,prior))]],
    [[CREATE TABLE IF NOT EXISTS night_outcomes(
        id TEXT PRIMARY KEY REFERENCES night_shifts(id), revision INTEGER NOT NULL, receipt TEXT NOT NULL,
        FOREIGN KEY(id,revision) REFERENCES night_turns(id,revision))]],
}
Sessions.load=[[SELECT * FROM night_shifts WHERE id=?]]
Sessions.pending=[[SELECT id FROM night_shifts WHERE phase NOT IN ('closed','cancelled') ORDER BY id]]
-- A returning account needs no shift ID or saved client-side card.
Sessions.recent=[[SELECT id,phase FROM night_shifts WHERE (host=? OR dj=?) AND phase<>'cancelled'
    ORDER BY (phase<>'closed') DESC, rowid DESC LIMIT 1]]
Sessions.lookup=[[SELECT prior,intent FROM night_actions WHERE id=? AND actor=? AND request=?]]
local CREATE=[[INSERT INTO night_shifts(id,format_version,scene,phase,revision,host,dj,turn,state)
    VALUES(?,1,'nightjar',?,?,?,?,?,?)]]
local SAVE=[[UPDATE night_shifts SET phase=?,revision=?,turn=?,state=?
    WHERE id=? AND revision=? AND phase NOT IN ('closed','cancelled')]]
-- Adjacent to CREATE/SAVE on the same transaction connection. A stale writer
-- must fail even on hosts where a zero-row UPDATE counts as SQL success.
local TURN=[[INSERT INTO night_turns(id,prior,revision,affected) VALUES(?,?,?,changes())]]
local ACTION=[[INSERT INTO night_actions(id,actor,request,prior,intent) VALUES(?,?,?,?,?)]]
local CLOSE=[[INSERT INTO night_outcomes(id,revision,receipt) VALUES(?,?,?)]]
local function statement(query,...)
    return {query=query,values={...}}
end
local function terminal(s) return s.phase=="closed" or s.phase=="cancelled" end

-- Hydrate only the request under consideration. The action table owns
-- idempotency across restarts. No growth of the live state with each retry.
function Sessions.plan(record,encode,old,op,seen)
    local s,status
    local previous=if old then old.revision else 0
    if op.kind=="create" then
        assert(not old)
        s=record.new(op.id,op.host,op.dj,op.now,op.till)
        status="created"
    else
        assert(old.format_version==1 and old.session==op.id)
        local now=if terminal(old) then old.now else op.now
        if op.kind=="restart" then
            s=record.restart(old,op.now)
            status="recovered"
        elseif op.kind=="act" then
            if seen then
                local r=if op.actor==old.host then "host" elseif op.actor==old.dj then "dj" else nil
                assert(r and seen.rev<=previous)
                old=table.clone(old)
                old.accepted={host={},dj={}}
                old.accepted[r][op.msg.request_id]=seen
            end
            s,status=record.act(old,now,op.actor,op.msg)
        elseif op.kind=="refresh" then
            s=record.tick(old,now)
            status="current"
        else
            assert(op.kind=="drop" or op.kind=="return" or op.kind=="amend")
            local changed
            s,changed=record.event(old,now,op.kind,op.value)
            status=if changed then "changed" else "unchanged"
        end
    end
    local statements={}
    local payload,intent
    local host,dj=record.view(s,s.host),record.view(s,s.dj)
    if s.revision~=previous then
        assert(s.revision>previous)
        local accepted
        if status=="accepted" then
            local role=if op.actor==s.host then "host" else "dj"
            accepted=s.accepted[role][op.msg.request_id]
            assert(accepted.rev==previous)
        end
        s.accepted={host={},dj={}}
        -- Completion only needs the signed result. Remove the private
        -- arrival card, sleeve selection and transient invitation details.
        if terminal(s) then
            s={session=s.session,host=s.host,dj=s.dj,format_version=1,phase=s.phase,
                revision=s.revision,now=s.now,absent={},accepted=s.accepted,reason=s.reason,
                till=s.till,held=s.held,cost=s.cost,receipt=s.receipt}
        end
        local turn=host.turn or dj.turn or "none"
        payload=encode(s)
        if old then
            table.insert(statements,statement(SAVE,s.phase,s.revision,turn,payload,s.session,previous))
        else
            table.insert(statements,statement(CREATE,s.session,s.phase,s.revision,s.host,s.dj,turn,payload))
        end
        table.insert(statements,statement(TURN,s.session,previous,s.revision))
        if accepted then
            intent=encode(accepted)
            table.insert(statements,statement(ACTION,s.session,op.actor,op.msg.request_id,previous,intent))
        end
        if s.receipt then
            assert(accepted and s.phase=="closed")
            table.insert(statements,statement(CLOSE,s.session,s.revision,encode(s.receipt)))
        end
    end
    return {revision=s.revision,status=status,statements=statements,payload=payload,intent=intent,
        host=host,dj=dj,audience=record.view(s,"")}
end
return Sessions

end)()
-- Alpha 29 development overlay. Record and Sessions are private server
-- modules assembled by candidate.mjs. All inputs use City Guide's single-use
-- friend ticket, including the exact pair, choice and saved revision.
function Nightjar(api,getaway)
    local open,member,absences,epochs={},{},{},{}
    local leaving={}
    local ready,stopped,writer=false,false,nil
    local retryAt,bootAt,bootId=0,0,0
    local function current(key)
        for _,p in players() do
            if p.key==key and api.free(p) then return p end
        end
    end
    local function eligible(p)
        return p and api.foot(p) and not api.watching(p.id)
            and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
            and not (getaway and getaway.member(p)) and not api.busy(p)
    end
    local function available(p,q)
        return ready and not stopped and not writer and now()>=retryAt
            and eligible(p) and eligible(q) and p.key~=q.key and api.dist(p.pos,q.pos)<=4
            and not api.friend(p) and not api.friend(q)
    end
    local function seated(p)
        return p~=nil and (member[p.key]~=nil or (writer~=nil and (p.key==writer.host or p.key==writer.dj)))
    end
    local function line(v)
        if v.receipt then
            local r=v.receipt
            return "Nightjar · Practice slip",Record.trackNames(r.set).." · $"..r.each.." each · Club $"..r.till.." · No wallet change"
        end
        if v.reason then return "Nightjar",v.reason end
        if v.phase=="paused" then
            return "Nightjar · On hold",if v.actions[1] and v.actions[1].action=="resume"
                then "Both back. Face your DJ to resume." else "Waiting for the pair. The host can resume after a long break."
        end
        if v.cue then return "Nightjar · "..v.cue.number.."/3 · "..v.cue.track,v.cue.caption end
        local role=if v.role=="host" then "Host" else "DJ"
        local prompt=if v.turn==v.role then "Your turn" elseif v.turn=="host" then "Host’s turn" else "DJ’s turn"
        local detail="Face your friend to start a practice shift."
        if v.phase=="invite" then
            detail=if v.role=="host" then "Waiting for your DJ. Practice only." else "Take the booth or pass. Practice only."
        elseif v.phase=="booking" then detail="The host picks tonight’s guest. You’ll split the practice fee."
        elseif v.card then
            local door=if v.card.door=="lift" then "Side lift" else "Marquee"
            detail=v.card.name.." · "..door.." · Club $"..v.till
            if v.card.amended and v.phase=="door" then
                detail="Ink changed the entrance to the side lift. "..(if v.cover=="Vic" then "Pass the new card to Vic." else "Welcome Ink again.")
            end
            if v.phase=="relief" then detail..=" · $100 held until clock-in" end
        elseif v.proposal then
            detail="Juno suggests "..Record.trackNames(v.proposal)..". Your mix is "..Record.trackNames(v.arranged).."."
        elseif v.sleeve then
            detail=v.sleeve
            if v.first and v.phase=="last" then detail..=" Opener "..Record.trackNames(v.first)..". Pick the closer." end
            if v.phase=="door" and v.first then detail="Your mix is saved while the host checks the arrival card." end
        end
        return "Nightjar · "..role.." · "..prompt,detail
    end
    local function tell(p,v)
        local title,detail=line(v)
        api.tell(p.id,title,detail)
    end
    local function install(s)
        if s.phase=="closed" or s.phase=="cancelled" then
            open[s.session]=nil
            for _,key in {s.host,s.dj} do member[key]=nil;absences[key]=nil;leaving[key]=nil end
        else
            open[s.session]=s
            member[s.host]=s;member[s.dj]=s
        end
    end
    local function unpackRow(row)
        local s=json.decode(row.state)
        assert(row.scene=="nightjar" and row.format_version==1 and s.format_version==1)
        assert(s.session==row.id and s.revision==row.revision and s.phase==row.phase)
        assert(s.host==row.host and s.dj==row.dj and s.host~=s.dj)
        return s
    end
    local function boot()
        bootId+=1
        local stamp=bootId
        bootAt=now()+12
        local function checked(fn)
            return function(data,err)
                if stopped or stamp~=bootId then return end
                if err or not data or not pcall(fn,data) then
                    bootId+=1
                    print("Nightjar unavailable. Check the private shift store.")
                end
            end
        end
        db.transaction(Sessions.schema,checked(function()
            db.all("SELECT * FROM night_shifts WHERE phase NOT IN ('closed','cancelled')",{},checked(function(rows)
                local batch,paused,claimed={},{},{}
                for _,row in rows do
                    local s=unpackRow(row)
                    assert(not claimed[s.host] and not claimed[s.dj])
                    claimed[s.host]=true;claimed[s.dj]=true
                    local op={kind="restart",id=s.session,now=now()}
                    local plan=Sessions.plan(Record,json.encode,s,op)
                    for _,stmt in plan.statements do table.insert(batch,stmt) end
                    table.insert(paused,json.decode(plan.payload))
                end
                local function finish()
                    for _,s in paused do install(s) end
                    ready=true
                end
                if #batch==0 then finish() else db.transaction(batch,checked(finish)) end
            end))
        end))
    end
    local function publish(job,s)
        if stopped or writer~=job then return end
        writer=nil
        install(s)
        if job.departure then absences[job.departure]=nil end
        if s.receipt or s.reason then
            for _,recipient in job.recipients do
                local p=player(recipient.id)
                if api.free(p) and p.key==recipient.key and epochs[p.id]==recipient.epoch then
                    tell(p,Record.view(s,p.key))
                end
            end
        end
    end
    local function failed(job)
        if stopped or writer~=job then return end
        writer=nil;retryAt=now()+3
        if job.prior==0 then absences[job.host]=nil;absences[job.dj]=nil end
        for _,r in job.recipients do
            local p=player(r.id)
            if api.free(p) and p.key==r.key and epochs[r.id]==r.epoch then
                api.tell(r.id,"Nightjar · Save interrupted","Shift held. Face your partner again in a few seconds.")
            end
        end
    end
    local function recover(job)
        -- A queued read follows the transaction. Never resubmit an uncertain
        -- close. Reconcile the exact payload and the accepted request first.
        job.deadline=now()+8
        db.one(Sessions.load,{job.id},function(row,err)
            if stopped or writer~=job or err then return end
            if not row or row.revision==job.prior then return failed(job) end
            if row.state~=job.payload then return end
            local s=unpackRow(row)
            if not job.request then return publish(job,s) end
            db.one(Sessions.lookup,{job.id,job.actor,job.request},function(entry,problem)
                if stopped or writer~=job or problem or not entry then return end
                if entry.prior==job.prior and entry.intent==job.intent then publish(job,s) end
            end)
        end)
    end
    local function write(s,op)
        if writer or stopped or not ready or now()<retryAt then return end
        op.now=op.now or now()
        local plan=Sessions.plan(Record,json.encode,s,op)
        if #plan.statements==0 then return end
        local job={id=op.id,prior=if s then s.revision else 0,deadline=now()+8,recipients={},
            host=if s then s.host else op.host,dj=if s then s.dj else op.dj}
        if op.kind=="drop" then job.departure=op.value end
        job.payload=plan.payload
        if plan.status=="accepted" then
            job.request=op.msg.request_id;job.actor=op.actor;job.intent=plan.intent
        end
        for _,key in {job.host,job.dj} do
            local p=current(key)
            if p then table.insert(job.recipients,{id=p.id,key=key,epoch=epochs[p.id]}) end
        end
        writer=job
        local ok=pcall(db.transaction,plan.statements,function(success,err)
            if writer~=job or stopped then return end
            if not success or err then return failed(job) end
            publish(job,json.decode(job.payload))
        end)
        if not ok and writer==job then job.deadline=now() end
    end
    local function move(p,s,action,choice,request)
        write(s,{kind="act",id=s.session,actor=p.key,msg={session=s.session,expected_revision=s.revision,
            request_id=request,action=action,choice=choice}})
    end
    -- A leave may race the final save of a job or a staff clock-in. Only
    -- the same live connection can cancel this particular unfinished shift.
    local function finishLeave(key,request)
        local p,s=player(request.id),member[key]
        if not s or s.session~=request.session or epochs[request.id]~=request.epoch
            or not api.free(p) or p.key~=key then
            leaving[key]=nil
        elseif now()>=request.expires then
            leaving[key]=nil
            api.tell(p.id,"Nightjar · Still saving","Couldn’t confirm cancellation. Check /nightjar before leaving.")
        elseif not writer and now()>=retryAt and not s.absent[if key==s.host then "host" else "dj"] then
            leaving[key]=nil
            move(p,s,"cancel",nil,random.token(16))
            return true
        end
        return false
    end
    local function reconcile()
        if stopped then return end
        if not ready then
            if now()>=bootAt then pcall(boot) end
            return
        end
        for key,request in leaving do if finishLeave(key,request) then return end end
        if writer then
            if now()>=writer.deadline then pcall(recover,writer) end
            return
        end
        if now()<retryAt then return end
        for _,s in open do
            local id=s.session
            if (s.phase=="invite" or (next(s.absent) and not s.paused))
                and Record.tick(s,now()).revision~=s.revision then return write(s,{kind="refresh",id=id}) end
            for role,key in {host=s.host,dj=s.dj} do
                local p=current(key)
                if not p and not s.absent[role] then absences[key]=absences[key] or now() end
                if absences[key] and not s.absent[role] then
                    return write(s,{kind="drop",id=id,value=key,now=math.max(s.now,absences[key])})
                end
                if s.absent[role] and p and not absences[key] then
                    return write(s,{kind="return",id=id,value=key})
                end
            end
        end
    end
    -- The host can read one signed change before the first note. The
    -- ticket contains no selectable destination or client-supplied guest.
    local function newNote(s,key)
        return s.host==key and s.guest=="Ink" and not s.amended and not s.paused
            and not next(s.absent) and (s.phase=="open" or s.phase=="last" or s.phase=="correct")
    end
    local function card(p)
        local s=member[p.key]
        if s and s.phase=="invite" then
            local ok,hold=pcall(call,"vice-evening","bakery_busy",p.id)
            if ok and hold==true then return end
        end
        if not s or leaving[s.host] or leaving[s.dj] or absences[s.host] or absences[s.dj] or next(s.absent) then return end
        local q=current(if p.key==s.host then s.dj else s.host)
        if not available(p,q) then return end
        local v=Record.view(s,p.key)
        local title,detail=line(v)
        local rows,items={},{}
        if newNote(s,p.key) then
            table.insert(rows,{friend=q.id,label="Read Ink’s new message"})
            table.insert(items,{friend=q.id,key=q.key,action="night",choice="readNote"})
        end
        for _,a in v.actions do
            table.insert(rows,{friend=q.id,label=a.label})
            table.insert(items,{friend=q.id,key=q.key,action="night",choice=a.action,stamp=a.choice})
        end
        return {owner=p.key,session=s.session,revision=s.revision,items=items,
            wire={rows=rows,title=title,line=detail,night=true}}
    end
    local function invite(p,q)
        return not seated(p) and not seated(q) and available(p,q)
    end
    local function pick(p,q,item,old)
        if item.choice=="invite" then
            if invite(p,q) then write(nil,{kind="create",id=random.token(16),host=p.key,dj=q.key,till=600}) end
            return
        end
        local s=member[p.key]
        if s and member[q.key]==s and s.session==old.session and s.revision==old.revision and available(p,q) then
            if item.choice=="readNote" then
                if newNote(s,p.key) then write(s,{kind="amend",id=s.session,value="lift"}) end
                return
            end
            move(p,s,item.choice,item.stamp,old.wire.ticket)
        end
    end
    local function left(p)
        epochs[p.id]=(epochs[p.id] or 0)+1
        if not p.key then return end
        leaving[p.key]=nil
        if not seated(p) then return end
        local s=member[p.key]
        if s and s.absent[if p.key==s.host then "host" else "dj"] then return end
        absences[p.key]=absences[p.key] or now()
    end
    register_command("nightjar",function(id,args)
        local p=player(id)
        if not ready or stopped or not api.free(p) then return end
        local key,epoch=p.key,epochs[id]
        local s=member[key]
        if s then
            if args[1]=="leave" then
                leaving[key]={id=id,epoch=epoch,session=s.session,expires=now()+15}
                if not finishLeave(key,leaving[key]) then
                    api.tell(id,"Nightjar · Leaving","Waiting for the current save before cancelling this shift.")
                end
            elseif writer or now()<retryAt then
                api.tell(id,"Nightjar · Saving","Wait for the current turn to finish saving.")
            elseif next(s.absent) or absences[s.host] or absences[s.dj] then
                api.tell(id,"Nightjar · On hold","Waiting for the original pair. Use /nightjar leave to cancel.")
            elseif not card(p) then
                api.tell(id,"Nightjar · Shift saved","Finish other activities and stand together on foot within 4 m. Use /nightjar leave to cancel.")
            else tell(p,Record.view(s,key)) end
            return
        end
        if args[1]=="leave" then return end
        local function live()
            local q=player(id)
            return not stopped and api.free(q) and q.key==key and epochs[id]==epoch and not seated(q)
        end
        db.one(Sessions.recent,{key,key},function(row,err)
            if not live() or err then return end
            if not row or row.phase~="closed" then
                return api.tell(id,"One Last Record","Stand still and face a friend within 4 m to invite them.")
            end
            db.one(Sessions.load,{row.id},function(saved,problem)
                if not live() or problem or not saved then return end
                local last=unpackRow(saved)
                if last.receipt and (last.host==key or last.dj==key) then tell(p,Record.view(last,key)) end
            end)
        end)
    end,{help="Nightjar · Current assignment or last practice slip. Use /nightjar leave to cancel."})
    on("resource_started",function() if not stopped then pcall(boot) end end)
    on("player_left",left)
    on("resource_stopping",function() stopped=true;writer=nil;bootId+=1 end)
    set_interval(500,reconcile)
    return {member=seated,card=card,pick=pick,invite=invite}
end
