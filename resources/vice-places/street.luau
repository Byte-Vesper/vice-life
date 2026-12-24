-- Face a friend. Use the same private choices and the same commit path as
-- City Guide. No acceptance, movement, shot or payment is inferred from a look.
local allowed={
    inviteWalk=true,inviteLane=true,accept=true,decline=true,resume=true,
    table=true,question=true,next=true,roll=true,point=true,pass=true,
    light=true,save=true,finish=true,again=true,
    clubOpen=true,clubPoint=true,clubRoll=true,clubYes=true,clubUndo=true,
    clubLater=true,clubClose=true,clubDown=true,
}
local function courier(src,other,verb,stamp)
    if not call then return end
    local ok,value=pcall(call,"coop-deliveries","street_delivery",src,other,verb,stamp)
    if ok then return value end
end
local function short(t,n)
    if #t<=n then return t end
    return t:sub(1,utf8.offset(t,0,n-2)-1).."…"
end
local function words(v,a)
    if a.action=="inviteWalk" then return "Invite to dinner and bowling" end
    if a.action=="inviteLane" then return "Invite to bowl" end
    if a.action=="accept" then return if v.title=="Sunset Doubles" then "Accept bowling invitation" else "Accept evening invitation" end
    if a.action=="point" or a.action=="roll" or a.action=="clubRoll" then
        local card=if v.role=="spare" or v.role=="both" and v.ball==2 or a.action=="clubRoll" then v.spare else v.open
        if card and card[a.choice] then
            return a.label.." · "..(if card==v.open then "leaves " else "covers ")..table.concat(card[a.choice]," ")
        end
    end
    if a.action=="clubYes" and a.choice=="remember" and #v.lines>2 then return "Replace our old Club memory" end
    return short(a.label,60)
end
local function cue(v)
    if v.phase=="lobby" then return end
    local title=v.title
    local line=v.message or v.lines[1] or ""
    if v.phase=="lane" and v.role then
        title="Frame "..v.frame.." · "..v.score.."/30"
        line=if v.mine then "Your ball" else "Partner’s ball"
        if v.ball==2 then line..=" · Up "..table.concat(v.pins," ") end
    elseif v.phase=="club" then
        if v.number then title="One Pin Club · Pin "..v.number end
        line=v.headline or v.message or ""
        if v.panel=="remember" then line="Two yeses keep this miss for your next visit." end
    elseif v.phase=="pier" and not v.message then
        title="At the pier · "..v.score.."/30"
        if v.lines[#v.lines] and v.lines[#v.lines]:find("put your pin",1,true) then line=v.lines[#v.lines] end
    end
    if v.pointer then line..=" · "..v.pointer end
    return title,short(line,180)
end
local function atBakery(id)
    local ok,value=pcall(call,"vice-evening","bakery_busy",id)
    return ok and value==true
end
function SunsetStreet(api)
    local cards={}
    local getaway=CityGetaway and CityGetaway(api)
    local night=Nightjar(api,getaway)
    if api.team then api.team.bind(function(p)
        return night.member(p) or (getaway and getaway.member(p)~=nil)
    end) end
    if api.bindActivity then
        api.bindActivity(function(p) return night.member(p) or (getaway and getaway.member(p)~=nil) or api.busy(p) end)
    end
    local bell=BellPier and BellPier(api,function(p)
        return night.member(p) or (getaway and getaway.member(p)~=nil) or api.busy(p)
    end)
    local function clear(id)
        if cards[id] then
            cards[id]=nil
            if player(id) then net.emit(id,"sunset:street",{}) end
        end
    end
    local function build(p)
        if not api.ready() or not api.foot(p) or api.watching(p.id) then return end
        if wanted and wanted.get and (wanted.get(p.id) or 0)>0 then return end
        if night.member(p) then return night.card(p) end
        local g=getaway and getaway.member(p)
        if g then
            if g.phase~="invite" then return end
            local driver=g.driver.id==p.id
            local side=if driver then g.runner else g.driver
            local q=player(side.id)
            if not q or q.key~=side.key or not getaway.ready(p,q) or now()>=g.deadline then return end
            local rows,items={},{}
            local function add(choice,label)
                table.insert(items,{friend=q.id,key=q.key,action="getaway",choice=choice,stamp=g.id})
                table.insert(rows,{friend=q.id,label=label})
            end
            if driver then add("accept","I’ll drive · Meet back here") end
            add("cancel",if driver then "Decline getaway" else "Withdraw getaway invitation")
            return {owner=p.key,items=items,wire={rows=rows}}
        end
        if api.team then
            local card=api.team.street(p)
            if card~=nil then return card or nil end
        end
        local friend,closing=api.friend(p)
        if friend==false then return end
        local near={}
        for _,q in players() do
            if p.id~=q.id and (not friend or friend==q.id)
                and not night.member(q) and (not getaway or not getaway.member(q)) and api.foot(q) and api.dist(p.pos,q.pos)<=4 and not (wanted and wanted.get and (wanted.get(q.id) or 0)>0) then near[q.id]=q end
        end
        if not next(near) then return end
        local v,targets=api.view(p)
        local rows,items={},{}
        local function push(q,a,label)
            table.insert(items,{friend=q.id,key=q.key,action=a.action,choice=a.choice,stamp=a.stamp})
            table.insert(rows,{friend=q.id,label=label,night=a.action=="night",blue=if a.action=="social" and a.choice:sub(1,5)=="blue/" then true else nil,mat=if a.action=="social" and a.choice:sub(1,4)=="mat/" then true else nil,bell=if a.action=="bell" then true else nil,palma=if a.action=="social" and a.choice:sub(1,5)=="moon/" then true else nil,corner=if a.action=="social" and a.choice:sub(1,7)=="corner/" then true else nil,porch=if a.action=="social" and a.choice:sub(1,6)=="porch/" then true else nil})
        end
        -- A time-limited reply takes priority over unrelated invitations.
        if api.social and v.phase=="lobby" and not friend then
            for _,a in v.actions do
                if a.action~="inviteLane" then continue end
                local q=near[tonumber(a.choice)]
                if not q or targets[a.choice]~=q.key or api.watching(q.id) or api.friend(q) then continue end
                local options,exclusive=api.social(p,q)
                if bell and not exclusive then
                    local extra,only=bell.list(p,q)
                    if only then options=extra;exclusive=true
                    elseif extra then
                        options=options or {}
                        for _,o in extra do table.insert(options,o) end
                    end
                end
                if not options or #options==0 or api.busy(p) or api.busy(q) then continue end
                if exclusive then rows={};items={} end
                for _,o in options do
                    push(q,{action=if o.bell then "bell" else "social",choice=o.verb,stamp=o.stamp},short(o.label,60))
                end
                if exclusive then
                    return {owner=p.key,session=v.session,revision=v.revision,items=items,wire={rows=rows}}
                end
            end
        end
        local title,line=cue(v)
        if closing then title="Evening complete";line="Face your friend to end your evening." end
        for _,a in v.actions do
            if not allowed[a.action] or closing and a.action~="finish" then continue end
            local which=friend
            if a.action=="inviteWalk" or a.action=="inviteLane" then
                which=tonumber(a.choice)
                if not near[which] or targets[a.choice]~=near[which].key then continue end
            end
            if not which or not near[which] then continue end
            -- Use the same eligible friends as a new outing. Never offer a
            -- job in the middle of dinner, a throw, a reply or a Club vote.
            if a.action=="inviteLane" and v.phase=="lobby" and not friend and not api.watching(which)
                and not (api.busy and (api.busy(p) or api.busy(near[which]))) then
                if not atBakery(p.id) and not atBakery(which) and night.invite(p,near[which]) then
                    push(near[which],{action="night",choice="invite"},"One Last Record · Invite to DJ")
                end
                if api.meetup and not api.friend(near[which]) then
                    local verb,stamp,label=api.meetup(p,near[which])
                    if verb then
                        push(near[which],{action="publicStop",choice=verb,stamp=stamp},short(label,60))
                    end
                end
                if getaway and getaway.ready(p,near[which]) and not api.friend(near[which]) then
                    push(near[which],{action="getaway",choice="invite"},"Plan a getaway · I go inside")
                end
                local row=courier(p.id,which)
                if type(row)=="table" and type(row.label)=="string" and #row.label<=60
                    and type(row.verb)=="string" and type(row.stamp)=="string" then
                    push(near[which],{action="courier",choice=row.verb,stamp=row.stamp},row.label)
                end
            end
            push(near[which],a,words(v,a))
        end
        if #items==0 and (not title or closing) then return end
        return {owner=p.key,session=v.session,revision=v.revision,items=items,
            wire={rows=rows,title=title,line=line}}
    end
    local function identical(x,y)
        if not x or not y or x.owner~=y.owner or x.session~=y.session or x.revision~=y.revision
            or #x.items~=#y.items or x.wire.title~=y.wire.title or x.wire.line~=y.wire.line then return false end
        for i,a in x.items do
            local b=y.items[i]
            if a.key~=b.key or a.friend~=b.friend or a.action~=b.action or a.choice~=b.choice or a.stamp~=b.stamp
                or x.wire.rows[i].label~=y.wire.rows[i].label then return false end
        end
        return true
    end
    local function sync(p)
        local old=cards[p.id]
        local card=build(p)
        if not card then return clear(p.id) end
        if identical(old,card) then
            if now()-old.sent<3 then return end
            card=old
        else
            card.wire.ticket=random.token(16)
            cards[p.id]=card
        end
        card.sent=now()
        net.emit(p.id,"sunset:street",card.wire)
    end
    if net.limit then net.limit("sunset:pick",4,2000) end
    net.on("sunset:pick",function(id,d)
        local p=player(id)
        local old=cards[id]
        if not old or not p or type(d)~="table" or d.ticket~=old.wire.ticket or type(d.index)~="number"
            or d.index%1~=0 or d.index<1 or d.index>#old.items then return end
        -- Retire both sides of this list, including when starting a job
        -- leaves the caller with no replacement actions.
        clear(id)
        local item=old.items[d.index]
        if now()-old.sent<=5 and identical(old,build(p)) then
            if item.action=="night" then
                night.pick(p,player(item.friend),item,old)
            elseif item.action=="getaway" then
                getaway.pick(p,player(item.friend),item.choice,item.stamp)
            elseif item.action=="bell" then
                bell.pick(p,player(item.friend),item.choice,item.stamp)
            elseif item.action=="social" then
                api.social(p,player(item.friend),item.choice,item.stamp)
            elseif item.action=="publicStop" then
                api.meetup(p,player(item.friend),item.choice,item.stamp)
            elseif item.action=="courier" then
                courier(p.id,item.friend,item.choice,item.stamp)
            else
                api.pick(p,item,old.session,old.revision)
            end
        end
        sync(p)
        local q=player(item.friend)
        if q and q.key==item.key then sync(q) end
    end)
    set_interval(750,function()
        for _,p in players() do sync(p) end
    end)
    on("player_left",function(p)
        cards[p.id]=nil
        for id,card in cards do
            for _,e in card.items do if e.friend==p.id then clear(id);break end end
        end
    end)
    on("resource_stopping",function() cards={} end)
end
