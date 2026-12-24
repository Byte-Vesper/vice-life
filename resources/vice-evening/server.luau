-- Standalone Vice Life. The normal build owns the preserved shift transactions.
local site=EveningPoints
local near,foot=Practice.near,Practice.foot
local sessions,buttons,offers,visits={},{},{},{}
local saved,revision,busy,ready=nil,0,false,false
local render,act,refresh
local function live(s)
    if not s or sessions[s.id]~=s then return end
    local p=player(s.id)
    if p and p.key==s.key then return p end
end
local function who(k)
    for _,s in sessions do if s.key==k and live(s) then return s end end
end
-- Successful actions are represented once by the current slip.
local function tell(s,code,line)
    if not live(s) then return end
    if code=="review" or code=="near" or code=="far" or code=="busy" or code=="closed" or code=="note" or code=="print" or code=="locked" then
        net.emit(s.id,"firstnight:notice",{text=line})
    end
end
local function participant(r,k) return r and (r.a==k or r.b==k) end
local function latest(k)
    if not saved then return end
    for n=saved.count,1,-1 do
        local r=saved.runs[tostring(n)]
        if participant(r,k) then return r end
    end
end
local function other(r,k) return if r.a==k then r.b else r.a end
local function mates(r) return who(r.a),who(r.b) end
local function nearBoth(r,pt)
    local a,b=mates(r)
    return near(live(a),site[pt]) and near(live(b),site[pt])
end
local function home(r)
    if not site or not site.room then return false end
    local a,b=mates(r)
    if not a or not b or not nearBoth(r,"room") then return false end
    local ok,value=pcall(call,"vice-places","evening_at_home",a.id)
    return ok and value==true
end
local function visiting(r)
    local v=visits[r.id]
    return v and live(v.a) and live(v.b) and home(r)
end
local function clear(s) if s then s.actions={} end end
local function quarantine()
    ready=false
    busy=false
    for _,s in sessions do
        clear(s)
        tell(s,"review","Rosa is checking the record. Keep your tin. No further moves.")
    end
    print("Evening records need review")
end
local function decode(row)
    if not row or type(row.rev)~="number" or row.rev<0 then return end
    local ok,data=pcall(json.decode,row.payload)
    if not ok then return end
    local checked,good=pcall(Practice.valid,data)
    if checked and good then return data end
end
local slip=Practice.reader({
    session=function(id) local s=sessions[id] if live(s) then return s end end,
    after=function(sec,cb) set_timeout(sec*1000,cb) end,
    read=function(key,order,cb)
        db.one("SELECT rev,payload FROM shift WHERE id=1",{},function(row,err)
            local state=not err and decode(row)
            local r=state and state.runs[order]
            if not state then quarantine() return cb(nil,true) end
            if not participant(r,key) then return cb(nil,true) end
            cb(r,nil)
        end)
    end,
    tell=function(id,data)
        if data.state=="confirmed" then net.emit(id,"firstnight:slip",data)
        else tell(sessions[id],"review","No confirmed practice slip. Check with Rosa.") end
    end
})
local function commit(r,change,after)
    if not ready or busy then return end
    local nextState=json.decode(json.encode(saved))
    local n=if r then r.id else nextState.count+1
    local nextRun=if r then nextState.runs[tostring(n)] else {id=n,stop=site.revision,rev=0,phase="pickup",checked=false}
    if not r then nextState.count=n nextState.runs[tostring(n)]=nextRun end
    nextRun.rev+=1
    change(nextRun)
    if not Practice.valid(nextState) then return quarantine() end
    local pending={}
    busy=pending
    db.run("UPDATE shift SET payload=?, rev=rev+1 WHERE id=1 AND rev=?",{json.encode(nextState),revision},function(count,err)
        if busy~=pending or not ready then return end
        if err or count~=1 then return quarantine() end
        saved=nextState
        revision+=1
        busy=false
        after(nextRun)
    end)
end
local function pairTell(r,code,line,stop)
    local a,b=mates(r)
    tell(a,code,line,stop)
    tell(b,code,line,stop)
end
local function withdraw(o)
    if offers[o.from.key]==o then offers[o.from.key]=nil end
    if offers[o.to.key]==o then offers[o.to.key]=nil end
end
local function cancel(o,line)
    withdraw(o)
    render(o.from) render(o.to)
    tell(o.from,"closed",line,o.pt)
    tell(o.to,"closed",line,o.pt)
end
local function offer(s,q,kind,r,pt,line)
    if not live(q) or s==q or offers[s.key] or offers[q.key] or
        not near(live(q),site[pt]) or not Practice.together(live(s),live(q)) then
        return tell(s,"near","Stand together beside the mark, on foot.",pt)
    end
    local o={from=s,to=q,kind=kind,pt=pt,run=r and r.id,rev=r and r.rev,untilTime=now()+30}
    offers[s.key]=o offers[q.key]=o
    render(s) render(q)
    tell(s,"waiting","Waiting for your partner. You can withdraw the offer.",pt)
    tell(q,"offer",line,pt)
end
local acceptLabel={
    lead="I’ll check the door and deliver",receive="I’ll collect Rosa’s tin",
    handoff="Take the tin",visit="Visit Room 8",shelf="Use the shelf for this tin",
    save="Save one roll",eat="Share both rolls",lamp="Keep the sun by the lamp",bag="Keep the sun on the bag"
}
-- No shared list indices. A ticket belongs to one presentation, session,
-- partner, offer and saved revision. A fresh list retires every old ticket.
local function pairable(s,q)
    if not live(q) or s==q or s.key==q.key or offers[q.key] then return false end
    local r=latest(q.key)
    return not r or r.phase=="done"
end
local function waiting(s)
    local r=latest(s.key)
    return r and not r.completion
end
local function freeForWork(p)
    if not foot(p) then return false end
    local ok,c=pcall(call,"coop-deliveries","city_crew",p.id)
    if ok and type(c)=="table" and c.busy then return false end
    return not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
end
local function nearby(s,pt)
    local p=live(s)
    return site and site[pt] and near(p,site[pt]) and freeForWork(p) or false
end
local function atPair(s,q,pt)
    return nearby(s,pt) and nearby(q,pt) and Practice.together(live(s),live(q))
end
local function candidates(s)
    local list={}
    for _,q in sessions do
        if pairable(s,q) and atPair(s,q,"desk") then table.insert(list,q) end
    end
    table.sort(list,function(x,y) return x.id<y.id end)
    return list
end
local function name(s)
    local p=live(s)
    if p and type(p.name)=="string" then return p.name:gsub("[%c~]"," ") end
    return "your partner"
end
local function add(s,verb,title,pt,r,q)
    if not site or not site[pt] then return end
    local key=random.token(16)
    local item={label=title,ticket=key}
    s.actions[key]={session=s,verb=verb,pt=pt,run=r and r.id,rev=r and r.rev,
        person=q,offer=offers[s.key],recipient=q and q.key}
    return item
end
local function signature(s)
    local r=latest(s.key)
    local q=r and who(other(r,s.key))
    local v={tostring(r and r.rev),tostring(q and q.epoch),tostring(offers[s.key]),tostring(s.pin),tostring(s.savedPin)}
    if site then
        for _,pt in {"desk","side","bakery","style","pool"} do
            table.insert(v,tostring(nearby(s,pt)))
            table.insert(v,tostring(q and atPair(s,q,pt)))
        end
        if not r or r.phase=="done" then
            for _,m in candidates(s) do table.insert(v,m.epoch) end
        end
    end
    return table.concat(v,"/")
end
local function onboard(s,f)
    f.title="Lunch for six"
    f.detail="Meet a friend at Rosa’s bakery. Pick up six lunches and check the painters’ entrance together."
    f.short="Rosa’s bakery"
    f.stop=site.desk
    f.here=nearby(s,"desk")
    f.choices={}
    for _,q in candidates(s) do
        local collect=add(s,"lead","Invite "..name(q),"desk",nil,q)
        local door=add(s,"receive","Invite "..name(q),"desk",nil,q)
        table.insert(f.choices,{name=name(q),collect=collect,door=door})
    end
    if #f.choices==0 then
        f.wait=if f.here then "Waiting for a friend at the bakery" else "Stand together at the bakery"
    elseif #f.choices==1 then
        f.primary=f.choices[1].collect
        f.detail="You collect Rosa’s lunch tin. "..f.choices[1].name.." checks the entrance across the lot."
    else f.detail="Choose who to invite. Each person must agree to their role." end
end
render=function(s)
    if not live(s) or not ready then return end
    clear(s)
    s.seq+=1
    s.signature=signature(s)
    local r,o=latest(s.key),offers[s.key]
    local q=r and who(other(r,s.key))
    local f={seq=s.seq,session=s.epoch,me=name(s),phase="ready",places={},extras={}}
    local function send()
        s.frame=f
        net.emit(s.id,"firstnight:guide",f)
    end
    if not site then
        f.phase="closed";f.title="Bakery closed";f.detail="Staff haven’t prepared this walk yet."
        return send()
    end
    if r then
        if r.completion then f.history=add(s,"history","Read my slip","side",r) end
        f.fitting=site.style
        f.canFit=nearby(s,"style")
        if r.completion and f.canFit then f.fit=add(s,"fit","Try on clothes","style",r) end
        if q and latest(q.key)==r then
            f.friend=name(q)
            if not q.pin and not s.pin and not s.savedPin then f.share=add(s,"sharePin","Share pin with "..name(q),"style",r,q) end
        end
        f.saved=s.savedPin==true
        if s.pin and s.pin.to==s and live(s.pin.from) then
            f.pin={name=name(s.pin.from),save=add(s,"savePin","Save pin","style",r,s.pin.from),
                pass=add(s,"skipPin","Dismiss","style",r,s.pin.from)}
        elseif s.pin then f.sent=true end
    end
    if o then
        local incoming=s==o.to
        local peer=if incoming then o.from else o.to
        local partner=name(peer)
        local hand=o.kind=="handoff"
        f.phase=if hand then "handoff" else "offer"
        f.active=true;f.stop=site[o.pt]
        f.title=if incoming then (if hand then "Take the tin?" else "Join "..partner.."?") else (if hand then "Tin offered" else "Invite sent")
        f.detail=if hand then (if incoming then partner.." has six lunches ready for the painters." else "You keep the tin until "..partner.." accepts.")
            elseif o.kind=="lead" or o.kind=="receive" then
                if (o.kind=="lead")~=incoming then "You collect the lunches. "..partner.." checks the entrance."
                else "You check the entrance. "..partner.." collects the lunches."
            else acceptLabel[o.kind].." with "..partner.."?"
        if incoming then
            if atPair(s,peer,o.pt) then
                f.primary=add(s,"accept",if hand then "Take the tin" elseif o.kind=="lead" or o.kind=="receive" then "Accept my role" else acceptLabel[o.kind],o.pt,nil,peer)
            else f.wait="Stand together at the mark" end
            f.secondary=add(s,"decline","Decline",o.pt,nil,peer)
        else
            f.wait="Waiting for "..partner
            f.secondary=add(s,"withdraw","Withdraw offer",o.pt,nil,peer)
        end
        return send()
    end
    if not r then onboard(s,f) return send() end
    local collecting=s.key==r.collector
    local peer=name(q)
    f.role=if collecting then "Collector" else "Door"
    f.active=not r.completion
    f.phase=r.phase
    if r.completion then
        f.title="Six lunches delivered";f.detail="Try on clothes at Hem & Haw or return to the bakery for supper."
        f.stop=site.style;f.short="Fitting room";f.primary=f.fit
        if r.phase=="off" then
            if f.canFit and not (r.prints and r.prints[s.key]) then table.insert(f.extras,add(s,"print","Keep a free shift print","style",r)) end
            if r.tin.owner==s.key and q and atPair(s,q,"pool") then
                table.insert(f.extras,add(s,"save","Share a roll and save one","pool",r,q))
                table.insert(f.extras,add(s,"eat","Share both rolls","pool",r,q))
            end
        else
            if q and atPair(s,q,"pool") and r.sun=="skip" and s.key==r.a then table.insert(f.extras,add(s,"bag","Keep the paper sun","pool",r,q)) end
            if q and not r.note and nearBoth(r,"desk") and s.returnAfter>=r.id and q.returnAfter>=r.id then table.insert(f.extras,add(s,"note","Read the painters’ note","desk",r,q)) end
            if nearby(s,"desk") then onboard(s,f);f.phase="ready";f.primary=if #f.choices==1 then f.choices[1].collect else nil end
        end
        return send()
    end
    local function step(pt,title,line,short,verb,button,needsPair)
        f.stop=site[pt];f.title=title;f.detail=line;f.short=short
        if not verb then f.wait=short
        elseif not nearby(s,pt) then f.wait="Stop at the mark on this floor"
        elseif needsPair and not atPair(s,q,pt) then f.wait="Waiting for "..peer
        else f.primary=add(s,verb,button,pt,r,if needsPair then q else nil) end
    end
    if collecting and r.phase=="pickup" then
        step("bakery","Collect the tin","Pick up the six lunches at Rosa’s counter."..(if r.checked then " The door is checked." else ""),"Rosa’s counter","take","Pick up tin")
    elseif not collecting and not r.checked then
        step("side","Find the entrance","Walk across the lot to the painters’ door. "..peer.." has lunch duty.","Painters’ entrance","check","Check entrance")
    elseif r.phase=="received" then
        if collecting then step("side","Stay together",peer.." has the tin. Stay by the door until the lunches are handed out.","Waiting for "..peer)
        else step("side","Six lunches ready","Stand together at the entrance and give the lunches to the painters.","Painters’ entrance","finish","Hand out lunches",true) end
    elseif collecting and r.checked then
        step("side","Meet "..peer,"Hand over the tin with all six lunches at the painters’ entrance.","Painters’ entrance","pass","Offer the tin",true)
    elseif collecting then step("side","You have the tin","Bring the tin to the painters’ entrance. Keep it until "..peer.." checks the door.","Waiting for "..peer)
    else step("side","Entrance checked","Stay at the door. "..peer.." will bring the tin.","Waiting for the tin") end
    if not q then f.detail="Your partner is offline. Your progress is safe.";if not f.primary then f.wait="Waiting for your partner" end end
    send()
end
refresh=function(r)
    local a,b=mates(r)
    render(a) render(b)
end
local function accept(o)
    local s,q=o.from,o.to
    local p,t=live(s),live(q)
    if not p or not t or now()>=o.untilTime or not Practice.together(p,t)
        or not near(p,site[o.pt]) or not near(t,site[o.pt]) then return cancel(o,"Offer closed. Meet again at the mark.") end
    local r=o.run and saved.runs[tostring(o.run)]
    if o.run and (not r or o.rev~=r.rev or latest(s.key)~=r or latest(q.key)~=r) then
        return cancel(o,"This step has changed. Review it again.")
    end
    if o.pt=="room" and (not home(r) or (o.kind~="visit" and not visiting(r))) then
        return cancel(o,"Room access ended. The public table is open.")
    end
    withdraw(o)
    if o.kind=="lead" or o.kind=="receive" then
        for _,m in {s,q} do local last=latest(m.key) if last and last.phase~="done" then return cancel(o,"Finish the current shift first.") end end
        return commit(nil,function(n)
            n.a=s.key n.b=q.key n.collector=if o.kind=="lead" then s.key else q.key
        end,function(n)
            s.reviewed=false q.reviewed=false s.before=nil q.before=nil
            refresh(n)
            tell(who(n.collector),"pickup","Collect the sun tin at the desk.","bakery",true)
            tell(who(other(n,n.collector)),"door","At the delivery mark, type /evening check to check the entrance.","side")
        end)
    elseif o.kind=="handoff" and r.phase=="carry" and r.checked and r.tin.owner==s.key then
        return commit(r,function(n) n.tin.owner=q.key n.phase="received" end,function(n)
            refresh(n)
            pairTell(n,"received","The new holder types /evening deliver at delivery to give six lunches to the painters. Keep Rosa’s two extra rolls.","side")
        end)
    elseif o.kind=="visit" and r.a==s.key and r.phase=="off" then
        visits[r.id]={a=s,b=q,shelf=false}
        refresh(r)
        return pairTell(r,"visit","Room 8 visit accepted. The shelf needs separate permission.","room")
    elseif o.kind=="shelf" and r.a==s.key and r.tin.owner==q.key then
        visits[r.id].shelf=true
        refresh(r)
        return pairTell(r,"granted","Shelf access for this tin only.","room")
    elseif (o.kind=="save" or o.kind=="eat") and r.phase=="off" and r.tin.owner==s.key and r.tin.place=="hand" then
        return commit(r,function(n)
            n.phase="done" n.supper=o.pt n.sun="skip"
            n.tin.rolls=if o.kind=="save" then 1 else 0
        end,function(n)
            refresh(n)
            pairTell(n,"supper",if n.tin.rolls==1 then "One roll saved. Offer to keep the paper sun, or call it a night."
                else "Supper shared. Offer to keep the paper sun, or call it a night.",o.pt)
        end)
    elseif r.phase=="done" and s.key==r.a and (o.kind=="bag" or o.kind=="lamp") and r.sun=="skip" then
        return commit(r,function(n) n.sun=o.kind end,function(n)
            refresh(n) pairTell(n,"sun","The paper sun is yours to remember. Rejoin one at a time for the painters’ note at the desk.")
        end)
    end
    cancel(o,"That offer is no longer current.")
end

act=function(h,id,what)
    local s=h.session
    if s.id~=id or not ready or not live(s) then return end
    if busy then return tell(s,"busy","Saving the last step. Try again in a moment.",h.pt) end
    local verb=h.verb
    if not site or not site[h.pt] then return end
    local p=live(s)
    if not near(p,site[h.pt]) then return tell(s,"far","Stand still at the mark on the same floor.",h.pt) end
    if h.person then
        if not what or what.kind~="player" or what.player~=h.person.id or not live(h.person) then return end
    end
    local o=offers[s.key]
    if o then
        if verb=="accept" and s==o.to then return accept(o) end
        if (verb=="decline" and s==o.to) or (verb=="withdraw" and s==o.from) then
            return cancel(o,"Offer closed. Nothing changed hands.")
        end
        return
    end
    local r=latest(s.key)
    if h.run and (not r or h.run~=r.id or h.rev~=r.rev or r.stop~=site.revision) then return end
    if verb=="lead" or verb=="receive" then
        local partner=what and what.player and sessions[what.player]
        if not s.reviewed or not live(partner) or not what or what.kind~="player" then return end
        local last=latest(partner.key)
        if last and last.phase~="done" then return tell(s,"occupied","That partner has an unfinished shift.","desk") end
        return offer(s,partner,verb,nil,"desk",if verb=="lead" then "Practice only, no pay. Type /evening door at the desk to agree to check the entrance and deliver six lunches."
            else "Six lunches, practice only. You collect the sun tin. No pay.")
    elseif verb=="closet" or verb=="fit" then
        return net.emit(id,"firstnight:fit",if verb=="fit" then "fitting" else "saved")
    end
    if not r or not participant(r,s.key) then return end
    local q=who(other(r,s.key))
    if verb=="history" and r.completion then
        if s.before then s.before=nil render(s) end
        return slip(id,tostring(r.id))
    end
    if verb=="older" and s.earlier and r.completion then
        local prev=saved.runs[tostring(s.earlier)]
        if not participant(prev,s.key) or not prev.completion or prev.id>=r.id then return end
        s.before=prev.id
        render(s)
        return slip(id,tostring(prev.id))
    end
    if verb=="office" then
        return tell(s,"wrong","The office is closed. Look for the ladder at the side entrance.","side")
    elseif verb=="check" and not r.checked and s.key~=r.collector then
        return commit(r,function(n) n.checked=true end,function(n)
            refresh(n)
            tell(s,"checked","Side entrance confirmed. Receive the tin here.","side")
            tell(q,"cue",if n.tin then "Stand together at delivery and type /evening pass to offer the tin." else "Side door confirmed. Collect the sun tin first.",if n.tin then "side" else "bakery")
        end)
    elseif verb=="take" and r.phase=="pickup" and s.key==r.collector then
        return commit(r,function(n)
            n.tin={id="SUN-"..n.id,owner=s.key,place="hand",lunches=6,rolls=2}
            n.phase="carry"
        end,function(n)
            refresh(n)
            pairTell(n,"carry",n.tin.id.." · Meet at delivery. Once the entrance is checked, the holder types /evening pass beside their partner.","side")
        end)
    elseif verb=="pass" and r.checked and r.phase=="carry" and r.tin.owner==s.key then
        return offer(s,q,"handoff",r,"side","Take "..r.tin.id.." for the painters? Type /evening receive here. The two extra rolls stay in the tin.")
    elseif verb=="finish" and r.phase=="received" and r.tin.owner==s.key and r.checked then
        if not nearBoth(r,"side") then return tell(s,"near","Wait for your partner at delivery.","side") end
        return commit(r,function(n)
            n.phase="off" n.tin.lunches=0
            n.completion="SIX-"..n.id
            n.slips={[n.a]=n.completion.."-A",[n.b]=n.completion.."-B"}
        end,function(n)
            refresh(n)
            pairTell(n,"off","Six delivered. Two rolls for you. Hem & Haw is here. Return to the desk for supper.","pool")
            for _,k in {n.a,n.b} do local m=who(k) if m then slip(m.id,tostring(n.id)) end end
        end)
    elseif verb=="print" and r.phase=="off" then
        return commit(r,function(n) n.prints=n.prints or {} n.prints[s.key]=true end,function(n)
            refresh(n) tell(s,"print","Hem & Haw · Shift print kept on paper. No charge.","pool")
        end)
    elseif verb=="note" and r.phase=="done" and not r.note and q and nearBoth(r,"desk")
        and s.returnAfter>=r.id and q.returnAfter>=r.id then
        return commit(r,function(n) n.note=true end,function(n)
            refresh(n) pairTell(n,"note","From the sign painters · Thanks for finding the side door. We saved you a spot in the shade.")
        end)
    end
    if verb=="visit" and r.a==s.key and home(r) then return offer(s,q,"visit",r,"room","Join supper at Room 8? This visit gives no shelf access.") end
    if verb=="visit" then return tell(s,"public","No room visit available. Meet at the pool table.","pool") end
    local guest=visiting(r)
    if h.pt=="room" and not guest then return tell(s,"public","Visit ended. The pool table is open.","pool") end
    if verb=="grant" and r.a==s.key then return offer(s,q,"shelf",r,"room","Use this shelf for your numbered tin during this visit?") end
    if (verb=="endVisit" or verb=="revoke") and r.a==s.key then
        if verb=="endVisit" then visits[r.id]=nil else visits[r.id].shelf=false end
        refresh(r)
        return pairTell(r,"revoked","Shelf access ended. A stored tin is available to its holder at the desk.","desk")
    end
    if verb=="bag" or verb=="lamp" then
        return offer(s,q,verb,r,h.pt,if verb=="bag" then "Keep the paper sun on the breakfast bag?" else "Keep the paper sun by the lamp?")
    end
    if r.phase~="off" or r.tin.owner~=s.key then return end
    if verb=="save" or verb=="eat" then
        return offer(s,q,verb,r,h.pt,if verb=="save" then "Share one roll and save one?" else "Share both rolls tonight?")
    end
    local permitted=guest and (s.key==r.a or visits[r.id].shelf)
    if verb=="store" then
        if not permitted then return tell(s,"locked","A visit gives no shelf rights. Ask the host first.","room") end
        if site.full then return tell(s,"full","Shelf full. You still have the tin.","room") end
        return commit(r,function(n) n.home=r.a n.tin.place="shelf" end,function(n)
            refresh(n) pairTell(n,"stored","The tin is on the shelf. Only its holder may take it.","room")
        end)
    elseif r.tin.place=="shelf" and ((verb=="recover" and not permitted) or (verb=="takeBack" and permitted)) then
        return commit(r,function(n) n.home=nil n.tin.place="hand" end,function(n)
            refresh(n) tell(s,"recovered",n.tin.id.." returned with both rolls.","pool")
        end)
    end
end
local function unpin(pin)
    if not pin then return end
    for _,m in {pin.from,pin.to} do if m.pin==pin then m.pin=nil end end
end
local function decide(id,d)
    local s=sessions[id]
    if not ready or not live(s) or type(d)~="table" or type(d.ticket)~="string" then return end
    local h=s.actions[d.ticket]
    if not h or h.session~=s or d.session~=s.epoch or d.seq~=s.seq or h.offer~=offers[s.key] then
        if s.frame then net.emit(id,"firstnight:guide",s.frame) end
        return
    end
    local q=h.person
    if busy or (q and (not live(q) or q.key~=h.recipient)) then return render(s) end
    local r=latest(s.key)
    if h.run and (not r or r.id~=h.run or r.rev~=h.rev) then return render(s) end
    local v=h.verb
    clear(s)
    if v=="history" then
        if r and r.completion then slip(id,tostring(r.id)) end
        return render(s)
    end
    if v=="sharePin" or v=="savePin" or v=="skipPin" then
        if not r or not q or latest(q.key)~=r then return render(s) end
        if v=="sharePin" and not s.pin and not q.pin then
            local p={from=s,to=q,expires=now()+45}
            s.pin=p;q.pin=p
        elseif s.pin and s.pin.to==s and s.pin.from==q then
            if v=="savePin" and now()<s.pin.expires then s.savedPin=true;q.savedPin=true end
            unpin(s.pin)
        end
        return refresh(r)
    end
    if v=="decline" or v=="withdraw" then
        if h.offer then cancel(h.offer,"Offer closed.") end
        return
    end
    if not nearby(s,h.pt) or (q and not atPair(s,q,h.pt)) then return render(s) end
    if v=="lead" or v=="receive" then
        if waiting(s) or not pairable(s,q) then return render(s) end
        s.reviewed=true
    end
    if v=="fit" and (not r or not r.completion) then return render(s) end
    act(h,id,if q then {kind="player",player=q.id} else {kind="zone"})
    if not busy and not next(s.actions) then render(s) end
end
net.on("firstnight:controls",decide)
local function join(p)
    if not ready or not Practice.key(p.key) then return end
    if sessions[p.id] and sessions[p.id].key==p.key then return end
    local s={key=p.key,id=p.id,seq=0,epoch=random.token(16),actions={},returnAfter=0}
    sessions[p.id]=s
    local r=latest(s.key)
    if r and r.phase=="done" then s.returnAfter=r.id end
    for _,m in sessions do if m==s or signature(m)~=m.signature then render(m) end end
end
on("player_joined",join)
on("player_left",function(p)
    local s=sessions[p.id]
    if not s or s.key~=p.key then return end
    sessions[p.id]=nil;clear(s);unpin(s.pin)
    local o=offers[s.key]
    if o then cancel(o,"Partner disconnected.") end
    for _,m in sessions do if signature(m)~=m.signature then render(m) end end
end)
net.on("firstnight:hello",function(id)
    local p=player(id)
    if p then join(p) end
    local s=sessions[id]
    if live(s) then render(s) end
end)
register_command("evening",function(id)
    local s=sessions[id]
    if live(s) then render(s);net.emit(id,"firstnight:open",{}) end
end,{help="Open your current step",usage="/evening"})
provide("bakery_busy",function(id)
    if invoking()~="vice-places" then return false end
    local s=sessions[id]
    return ready and live(s) and (offers[s.key]~=nil or waiting(s)==true or nearby(s,"desk")) or false
end)
set_interval(500,function()
    if not ready or busy then return end
    for _,m in sessions do
        local o=offers[m.key]
        if o and (now()>=o.untilTime or not live(o.from) or not live(o.to)) then cancel(o,"Offer expired.") end
        if m.pin and now()>=m.pin.expires then unpin(m.pin) end
        if signature(m)~=m.signature then render(m) end
    end
end)
db.transaction({"CREATE TABLE IF NOT EXISTS shift(id INTEGER PRIMARY KEY CHECK(id=1),rev INTEGER NOT NULL,payload TEXT NOT NULL)",
    [[INSERT OR IGNORE INTO shift VALUES(1,0,'{"schema":1,"count":0,"runs":{}}')]]},function(ok,err)
    if err or not ok then return quarantine() end
    db.one("SELECT rev,payload FROM shift WHERE id=1",{},function(row,why)
        saved=not why and decode(row)
        if not saved then return quarantine() end
        revision=row.rev
        ready=true
        for _,p in players() do join(p) end
        print("Evening practice ready · private pair · standalone UI")
    end)
end)
