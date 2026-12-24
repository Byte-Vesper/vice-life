-- The Second Sunset • two willing friends or a solo lane. No economy, private
-- address, vehicle, chat transcript or delivery membership is stored here.
function SecondSunset(api)
    local L=SunsetLane
    local games,member,awake,missing,album,stops={},{},{},{},{},{}
    local handsets={}
    local invites,tickets,pointers,questions,watching={},{},{},{},{}
    local store,nell,desk,publish,loadClerk,club,team
    local generation,routed,goodbyes={},{},{}
    local function nowKey(key)
        for _,p in players() do if p.key==key and api.free(p) then return p end end
    end
    local function same(id,key)
        local p=player(id)
        if api.free(p) and p.key==key then return p end
    end
    local function crew(p)
        local ok,c=pcall(call,"coop-deliveries","city_crew",p.id)
        if ok and type(c)=="table" and type(c.busy)=="boolean" then return c end
    end
    local function eligible(p)
        if not api.foot(p) then return false end
        local c=crew(p)
        return not c or not c.busy
    end
    local function together(p,q)
        return p and q and p.key~=q.key and eligible(p) and eligible(q) and api.dist(p.pos,q.pos)<=12
    end
    local function nick(p)
        -- Truncate at a character boundary so a long player name cannot break F3.
        local name=tostring(p.name or "Friend"):gsub("[%c~]","")
        return name:sub(1,(utf8.offset(name,16) or (#name+1))-1)
    end
    local function chair(s,k)
        if s.a==k then return "a" elseif s.b==k then return "b" end
    end
    local function partner(s,k) return s[L.other(chair(s,k))] end
    local function current(k) return games[member[k]] end
    local function paired(s) return s.a~=nil and s.b~=nil end
    local function each(s,fn)
        for _,side in {"a","b"} do if s[side] then fn(s[side]) end end
    end
    local function active(s,k)
        if current(k)~=s then return false end
        local p=nowKey(k)
        return p and awake[k]==p.id and eligible(p)
    end
    local function phasePlace(s)
        if s.phase=="lane" then return "lanes" elseif s.phase=="pier" then return "pier" else return "diner" end
    end
    local titles={diner="Little Wake Diner",lanes="Split Palm Lanes",pier="Public pier"}
    local function night()
        local ok,t=pcall(function() return world.get() end)
        if ok and type(t)=="table" and type(t.hour)=="number" then return t.hour>=18 or t.hour<6 end
        return false
    end
    local function onSite(p,place)
        return not stops[place] or api.dist(p.pos,stops[place])<=8
    end
    local function offerFor(p)
        local i=invites[p.key]
        if not i then return end
        local q=same(i.id,i.from)
        if i.untilTime>now() and i.to==p.id and not current(i.from) and not team.occupied(i.from) and not current(p.key) and together(p,q) then return i,q end
        invites[p.key]=nil
    end
    local function discard(key)
        invites[key]=nil
        for k,i in invites do if i.from==key then invites[k]=nil end end
    end
    local function safeID() return random.token(16) end
    local function booking(s)
        if not s then return "",0 end
        return s.id,s.rev
    end
    local function heading(s)
        if s.phase=="lane" then return "Sunset Doubles" end
        return titles[phasePlace(s)]
    end
    local function regular(p)
        local k=p.key
        local s=current(k)
        local id,rev=booking(s)
        local v={title="The Second Sunset",session=id,revision=rev,phase="lobby",actions={},lines={},album=album[k]}
        local targets={}
        local function add(a,c,label)
            table.insert(v.actions,{action=a,choice=c,label=label})
        end
        local function line(x) table.insert(v.lines,x) end
        if not store.ready() then
            v.message="Lane paused · Check with the host"
            if s then v.score=s.rack.score;v.pins=s.rack.pins end
            return v,targets
        end
        if not s then
            if not eligible(p) then v.message="Stand still on foot between jobs.";return v,targets end
            local i,q=offerFor(p)
            if i then
                v.title=if i.scene=="lane" then "Sunset Doubles" else "The Second Sunset"
                line(nick(q).." invited you as a friend")
                line(if i.scene=="lane" then "5 min · Free · Split Palm" else "15–20 min · Free · Diner to pier")
                line("Meet here or at the public stop")
                add("accept",i.token,"Count me in")
                add("decline",i.token,"Another night")
                return v,targets
            end
            line(if album[k] then "Nell · Same walk again?" else "Borrowed shoes · No charge")
            local c=crew(p)
            local near={}
            for _,q2 in players() do
                if together(p,q2) and not current(q2.key) and not team.occupied(q2.key) then table.insert(near,q2) end
            end
            table.sort(near,function(x,y)
                if c and (x.id==c.partner or y.id==c.partner) then return x.id==c.partner and y.id~=c.partner end
                return x.id<y.id
            end)
            for j=1,math.min(4,#near) do
                local friend=near[j]
                local n=tostring(friend.id)
                targets[n]=friend.key
                add("inviteLane",n,"5 min · Bowl with "..nick(friend))
                add("inviteWalk",n,"Evening with "..nick(friend))
            end
            if #near==0 then line("Meet a friend on foot within 12 m") end
            add("solo","lane","Practice alone · 5 min")
            add("solo","diner","Solo evening · 15–20 min")
            if album[k] then add("forget","","Put my postcard away") end
            return v,targets
        end
        local side=chair(s,k)
        local other=partner(s,k)
        local q=other and nowKey(other)
        local spot=phasePlace(s)
        local r=s.rack
        v.phase=s.phase;v.title=heading(s);v.venue=titles[spot]
        v.score=r.score;v.frames=r.frames;v.round=s.round
        v.friend=q and nick(q) or (other and "Seat held" or nil)
        if s.phase=="lane" then v.frame=r.frame;v.ball=r.ball;v.pins=r.pins end
        if other and s.phase=="pier" and s[side.."OK"] then add("withdraw","","Withdraw shared display") end
        if other and missing[other] then v.grace=math.max(0,math.ceil(missing[other]-now())) end
        local function exit()
            if s.phase=="pier" and (not other or not active(s,other)) then v.shared=false end
            if other and v.grace==0 and active(s,k) then add("alone","","Continue solo · Release seat") end
            if awake[k] then add("pause","","Pause my seat") end
            add("leave","","Leave this outing")
            return v,targets
        end
        if not eligible(p) then v.message="Stop on foot between jobs.";return exit() end -- No world input while occupied.
        if not active(s,k) then
            v.message="Saved · Ready to pick up here?"
            add("resume","","Resume my seat")
            return exit()
        end
        if other and not active(s,other) then
            v.message=if v.grace and v.grace>0 then "Seat held · "..v.grace.."s remaining" else "Waiting for your friend"
            return exit()
        end
        if stops[spot] then
            local d=math.floor(api.dist(stops[spot],p.pos))
            line(titles[spot].." · "..d.." m")
            local c=crew(p)
            if c and not c.busy and d>8 then add("route",spot,"Set public meeting pin") end
        end
        if s.phase~="pier" then add("skip","","Skip to the pier") end
        if s.phase=="pier" and s.rack.done then v.finished=true end
        if (other and not together(p,q)) or not onSite(p,spot) or (other and not onSite(q,spot)) then
            v.message=if stops[spot] then "Meet within 8 m of the stop" else "Meet on foot within 12 m"
            return exit()
        end
        if s.phase=="lane" then
            local openSide=if r.ball==1 then r.turn else L.other(r.turn)
            local role=if not other then "both" elseif openSide==side then "open" else "spare"
            v.role=role
            v.mine=not other or r.turn==side
            if role~="spare" then v.open=L.card(r,"open") end
            if role~="open" then v.spare=L.card(r,"spare") end
            local hint=pointers[s.id]
            if hint and hint.rev==s.rev and hint.untilTime>now() then v.pointer=hint.text end
            v.message=if v.mine then "Your throw · Pick a line" else "Their throw · Point out a line"
            if v.mine then
                for _,l in L.lines do add("roll",l,"Roll "..l) end
                if other and not r.passed then add("pass","","Hand over this ball") end
            end
            if other then for _,l in L.lines do add("point",l,"Point · "..l) end end
        elseif s.phase=="diner" then
            line("Nell · The booth still wobbles.")
            if side=="a" or not other then
                add("table","booth","Take the wobbly booth")
                add("table","rail","Sandwiches at the rail")
            else line("Your friend picks the table") end
            add("next","","Pass on supper")
        elseif s.phase=="menu" then
            line(if s.table=="booth" then "Two menus · One short table leg" else "Two sandwiches by the water")
            if side=="b" or not other then
                add("question","car","Flip the car card")
                add("question","home","Flip the house card")
            else line("Your friend has the menu") end
            add("next","","Pass on the question")
        elseif s.phase=="talk" then
            line(questions[s.id] or "Nell folded the menu away.")
            line("Answer each other or pass.")
            add("next","","Borrow shoes · Start bowling")
            add("next","pass","Pass and play")
        elseif s.phase=="pier" then
            v.finished=r.done==true
            v.sign=s.lit==true
            v.shared=not not (other and s.aOK and s.bOK)
            line(if r.done then "Marquee stars · "..r.score.." / 30" else "Every road ends at the water")
            line(if s.lit then "Nell · You caught the second one." else "Wait by the rail or watch the view")
            if not s.lit and night() then add("light","","Nell, switch on the sign") end
            if not s[side.."Card"] then add("save","","Keep a private view") end
            if other and not s[side.."OK"] then add("display","","Offer a shared scorecard") end
            if not s[side.."Play"] then add("again","","Rematch · Reverse openers")
            else line("Waiting on the rematch") end
            add("finish","","End my evening")
        end
        return exit()
    end

    local function choices(p)
        if store.ready() then
            local card,bindings=team.card(p)
            if card then return card,bindings end
        end
        local v,targets=regular(p)
        if store.ready() and eligible(p) then
            v=club.decorate(p,current(p.key),v)
            team.lobby(p,v,targets)
        end
        return v,targets
    end

    -- Every rendered turn gets a one-use ticket bound to the receiving socket,
    -- its stable owner, the exact revision and the nearby names on that card.
    local function show(p,note)
        if not api.free(p) then return end
        local v,targets=choices(p)
        local screen=handsets[p.id]
        if screen and screen.owner==p.key then
            screen.serial+=1
            v.handset=screen.id;v.serial=screen.serial
        end
        v.request_id=safeID()
        v.notice=note
        tickets[p.id]={key=p.key,req=v.request_id,targets=targets,expiry=now()+90,actions=v.actions}
        net.emit(p.id,"sunset:view",v)
    end
    local function refresh(k,note)
        local p=nowKey(k)
        if p and watching[p.id]==k then show(p,note) end
    end
    publish=function(s,note)
        each(s,function(k) refresh(k,note) end)
    end
    club=OnePinClub({current=current,active=active,refresh=refresh,publish=publish,redraw=function()
        for id,k in watching do if same(id,k) then refresh(k) end end
    end})
    local function release(k)
        routed[k]=nil
        local p=nowKey(k)
        if p then net.emit(p.id,"sunset:clear",{}) end
    end
    local function hold(k)
        club.pause(current(k),k)
        awake[k]=nil
        missing[k]=missing[k] or now()+90
        local s=current(k)
        if s then
            pointers[s.id]=nil;questions[s.id]=nil
            release(k)
            publish(s,"Play paused · Turn saved")
        end
    end
    local function forgetSeat(s,k)
        s[chair(s,k)]=nil
        s.aOK=nil;s.bOK=nil;s.aPlay=nil;s.bPlay=nil
        if not s.a and not s.b then s.phase="closed" end
    end
    local function tag(d) return table.concat({d.session,tostring(d.expected_revision),d.action,d.choice},"/") end
    local function accepted(p,d,original)
        local k=p.key
        local a,c=d.action,d.choice
        local s=original and json.decode(json.encode(original))
        local new=not s
        local slot,score,card,ask
        local receipt="Turn saved"
        if new and a=="forget" then
            s={id=safeID(),format=1,rev=0,phase="closed",round=0}
            card={removed=true};receipt="Postcard put away"
        elseif new then
            local i,q=offerFor(p)
            if a=="accept" and (not i or i.token~=c) then return show(p,"That invitation expired") end
            local duo=a=="accept"
            s={id=safeID(),format=1,rev=0,phase=if duo then i.scene else c,round=1,
                a=if duo then q.key else k,b=if duo then k else nil,rack=L.start("a"),starter="a"}
            receipt="Borrowed shoes · Free"
            slot="start"
        elseif a=="roll" or a=="pass" then
            local r=s.rack
            local nextRack=L.move(r,if paired(s) then chair(s,k) else r.turn,a,c)
            if not nextRack then return show(p,"Turn changed") end
            if a=="roll" then
                slot=table.concat({"ball",s.round,r.frame,r.ball},"/")
                receipt="Frame "..r.frame.." · "..(nextRack.score-r.score).." down · "..nextRack.score.."/30"
            else receipt="Ball passed · Same pins" end
            s.rack=nextRack
            if nextRack.done then s.phase="pier";score=true end
        elseif a=="table" then
            s.table=c;s.phase="menu";receipt="Nell sets out the menus"
        elseif a=="question" then
            s.phase="talk"
            ask=if c=="car" then "Which car would you buy back?" else "Where would we live if we quit the yard?"
            receipt="Menu flipped"
        elseif a=="next" then s.phase="lane";receipt="Two lanes under the old marquee"
        elseif a=="skip" then s.phase="pier";receipt="Meet at the public rail"
        elseif a=="save" then
            card={art=if s.lit then "orange" else "water",score=s.rack.done and s.rack.score or nil}
            s[chair(s,k).."Card"]=true;receipt="Your private postcard is saved"
        elseif a=="light" then s.lit=true;receipt="The sign lights the harbor"
        elseif a=="display" or a=="withdraw" then
            s[chair(s,k).."OK"]=a=="display"
            if a=="withdraw" then s.aOK=nil;s.bOK=nil end
            receipt=if a=="withdraw" then "Back to the harbor view" else "Display needs both friends"
        elseif a=="again" then
            s[chair(s,k).."Play"]=true
            if not paired(s) or (s.aPlay and s.bPlay) then
                s.round+=1;s.starter=L.other(s.starter);s.rack=L.start(s.starter);s.phase="lane"
                s.aPlay=nil;s.bPlay=nil;s.aCard=nil;s.bCard=nil;s.aOK=nil;s.bOK=nil;s.lit=nil
                receipt="Fresh rack · Openers reversed"
            else receipt="Rematch offered" end
        elseif a=="leave" or a=="finish" then
            forgetSeat(s,k);receipt="Seat released"
        elseif a=="alone" then
            forgetSeat(s,partner(s,k));receipt="One chair · Both cards"
        else return end
        s.rev+=1
        slot=slot or "revision/"..s.rev
        -- A join may commit after somebody disconnects, even on the same socket ID.
        local seats={}
        if new then
            each(s,function(key)
                local person=nowKey(key)
                if person then seats[key]={id=person.id,generation=generation[person.id]} end
            end)
        end
        local function committed()
            local previous=games[s.id]
            if previous then
                club.advanced(previous,s)
                goodbyes[s.id]=nil
                if a=="finish" and paired(previous) and s.phase=="pier" then
                    goodbyes[s.id]={key=k,id=p.id,untilTime=now()+90}
                end
                each(previous,function(key)
                    if not chair(s,key) then
                        member[key]=nil;awake[key]=nil;missing[key]=nil
                        release(key);refresh(key,"Seat released")
                    end
                end)
            end
            if s.phase~="closed" then games[s.id]=s else games[s.id]=nil end
            if card then
                if card.removed then album[k]=nil else album[k]=card end
            end
            pointers[s.id]=nil;questions[s.id]=ask
            each(s,function(key)
                member[key]=s.id
                if new then
                    club.away(key)
                    discard(key)
                    local person=nowKey(key)
                    local offered=seats[key]
                    if person and offered and person.id==offered.id and generation[person.id]==offered.generation and eligible(person) then awake[key]=person.id;missing[key]=nil
                    else awake[key]=nil;missing[key]=now()+90 end
                end
                if previous and phasePlace(previous)~=phasePlace(s) then release(key) end
            end)
            if a=="forget" then refresh(k,receipt)
            elseif a=="save" then refresh(k,receipt);local other=partner(s,k);if other then refresh(other) end
            else publish(s,receipt) end
        end
        if not store.save(s,k,d.request_id,slot,tag(d),receipt,score,card,committed) then
            if same(p.id,k) then show(p,"Lane busy · Refresh the card") end
        end
    end
    local function allowed(actions,d)
        for _,v in actions do if v.action==d.action and v.choice==d.choice then return true end end
        return false
    end
    local function valid(d)
        if type(d)~="table" or type(d.expected_revision)~="number" or d.expected_revision<0 or d.expected_revision%1~=0 then return false end
        for _,key in {"request_id","session","action","choice"} do
            if type(d[key])~="string" or #d[key]>64 or not d[key]:match("^[%w_-]*$") then return false end
        end
        for k in d do
            if k~="request_id" and k~="session" and k~="expected_revision" and k~="action" and k~="choice" then return false end
        end
        return #d.request_id==32
    end
    local function intent(id,d)
        local p=player(id)
        if not api.free(p) or not valid(d) or not store.ready() then return end
        local k=p.key
        local grant=tickets[id]
        if d.action:sub(1,4)=="team" then return team.move(p,d,grant,choices,allowed) end
        local s=current(k)
        local sid,rev=booking(s)
        if not grant or grant.key~=k or d.request_id~=grant.req or sid~=d.session or rev~=d.expected_revision or now()>grant.expiry then
            return store.replay(k,d.request_id,function(old)
                if not same(id,k) or watching[id]~=k then return end
                local note="Card changed · Check the new turn"
                if old then
                    if old.intent~=tag(d) then note="Request already used"
                    elseif member[k]==old.id then note=old.receipt
                    else note="Already recorded" end
                end
                refresh(k,note)
            end)
        end
        if store.writing() then return show(p,"Saving · Check again") end
        local fresh=choices(p)
        if not allowed(grant.actions,d) or not allowed(fresh.actions,d) then return show(p,"That choice is no longer available") end
        tickets[id]=nil
        local a,c=d.action,d.choice
        if a:sub(1,4)=="club" then
            if club.busy() then return show(p,"Nell is filing a stub. Refresh shortly.") end
            return club.act(p,s,a,c)
        end
        if a=="inviteWalk" or a=="inviteLane" then
            local q=player(tonumber(c))
            if not together(p,q) or q.key~=grant.targets[c] or current(q.key) or team.occupied(q.key) or offerFor(q) then return show(p,"Friend unavailable") end
            discard(k)
            invites[q.key]={from=k,id=id,to=q.id,scene=if a=="inviteWalk" then "diner" else "lane",token=safeID(),untilTime=now()+60}
            api.tell(q.id,"A free outing with "..nick(p),"Face them to accept or use City Guide · 60s")
            refresh(q.key)
            return show(p,"Invited · Stay close for 60s")
        elseif a=="decline" then
            local i=invites[k];invites[k]=nil;refresh(i.from,"Another night")
            return show(p,"Maybe another night")
        elseif a=="resume" then
            awake[k]=id;missing[k]=nil
            return publish(s,"Seat resumed")
        elseif a=="pause" then return hold(k)
        elseif a=="route" then
            local pt=stops[c]
            net.emit(id,"sunset:route",{handset=handsets[id] and handsets[id].id,ticket=d.request_id,x=pt.x,y=pt.y,z=pt.z,place=c})
            show(p,"Public pin · Close to walk")
            routed[k]=c
            return
        elseif a=="point" then
            local card=if fresh.role=="open" then fresh.open else fresh.spare
            local word=if fresh.role=="open" then " leaves " else " covers "
            pointers[s.id]={rev=s.rev,untilTime=now()+45,text=c..word..table.concat(card[c]," ")}
            return publish(s)
        end
        accepted(p,d,s)
    end

    team=PartyLanes({
        free=api.free,foot=api.foot,point=api.point,dist=api.dist,tell=api.tell,crew=crew,find=nowKey,nick=nick,
        token=safeID,refresh=refresh,tag=tag,discard=discard,store=function() return store end,
        legacy=function(p) return current(p.key) or offerFor(p) end,
        epoch=function(id) return generation[id] or 0 end,paired=current,
        site=function(p) return onSite(p,"lanes") end,retire=function(id) tickets[id]=nil end,
    })
    if SunsetStreet then
        SunsetStreet({
            pier=function() return stops.pier end,
            team=team,ready=function() return store and store.ready() end,
            watching=function(id) return watching[id]~=nil end,
            bindActivity=api.bindActivity,social=api.social,meetup=api.meetup,foot=api.foot,dist=api.dist,view=choices,free=api.free,point=api.point,tell=api.tell,
            busy=function(p)
                if current(p.key) or team.occupied(p.key) then return true end
                local c=crew(p)
                if c and c.busy then return true end
                local ok,busy=pcall(call,"coop-repo","suncoast_active",p.id)
                return ok and busy==true
            end,
            friend=function(p)
                local s=current(p.key)
                if s then
                    local key=partner(s,p.key)
                    if key then
                        local q=nowKey(key)
                        return if q then q.id else false
                    end
                    local last=goodbyes[s.id]
                    if last and last.untilTime>=now() and same(last.id,last.key) then return last.id,true end
                    return false
                end
                local invite=offerFor(p)
                return invite and invite.id
            end,
            pick=function(p,item,sid,rev)
                local token=safeID()
                tickets[p.id]={key=p.key,req=token,targets=item.partyTargets or {[tostring(item.friend)]=item.key},
                    expiry=now()+1,actions={item}}
                intent(p.id,{session=sid,expected_revision=rev,request_id=token,action=item.action,choice=item.choice})
            end,
        })
    end

    local function cleanup()
        if desk then pcall(target.remove,desk);desk=nil end
        if nell then pcall(npc.remove,nell);nell=nil end
    end
    loadClerk=function()
        cleanup()
        local pt=stops.lanes
        if pt and npc and npc.create and target and target.add then
            local ok,n=pcall(npc.create,{model="cd5b239e95b81aca",name="Nell",x=pt.x,y=pt.y,z=pt.z,
                heading=pt.heading,zone=0,invincible=true,frozen=true})
            if not ok or type(n)~="number" or n<=0 then return end
            nell=n
            local made,t=pcall(target.add,{kind="npc",npc=nell,bucket=0,distance=3,label="Ask Nell for a lane"})
            if made and type(t)=="number" then desk=t else cleanup() end
        end
    end
    local function loaded(rows,cards,places)
        local byId,owners,books,sites,lanes={},{},{},{},{}
        for _,row in rows do
            local s=json.decode(row.payload)
            assert(row.id==s.id and s.format==1 and s.rev==row.revision and type(row.receipt)=="string")
            if s.kind=="party" then table.insert(lanes,s);continue end
            assert(s.a or s.b)
            assert(s.phase=="diner" or s.phase=="menu" or s.phase=="talk" or s.phase=="lane" or s.phase=="pier")
            local r=s.rack
            assert(L.valid(r,s.starter))
            assert((r.done and s.phase=="pier") or ((r.turn=="a" or r.turn=="b") and not r.done))
            each(s,function(k) assert(type(k)=="string" and not owners[k]);owners[k]=s.id end)
            byId[s.id]=s
        end
        for _,row in cards do
            local item=json.decode(row.payload)
            if not item.removed then books[row.owner]={art=item.art,score=item.score} end
        end
        for _,row in places do
            local pt=json.decode(row.payload)
            if titles[row.place] and api.point(pt) and type(pt.heading)=="number" then sites[row.place]=pt end
        end
        games=byId;member=owners;album=books;stops=sites
        team.load(lanes)
        club.reset();goodbyes={}
        invites={};tickets={};pointers={};questions={};awake={};missing={}
        for key in member do missing[key]=now()+90 end
        loadClerk()
    end
    store=SunsetStore({load=loaded,blocked=function()
        for id,k in watching do if same(id,k) then refresh(k,"Read only · Close safely");release(k) end end
    end})
    if net.limit then net.limit("sunset:move",8,2000);net.limit("sunset:read",8,2000) end
    net.on("sunset:read",function(id,data)
        if id<=0 then return end
        local p=player(id)
        local h=type(data)=="table" and data.handset
        if type(h)~="number" or h<1 or h>2147483647 or h%1~=0 then h=nil end
        handsets[id]=nil
        if not api.free(p) then return net.emit(id,"sunset:close",{handset=h}) end
        if h then handsets[id]={id=h,owner=p.key,serial=0} end
        watching[id]=p.key
        show(p)
    end)
    net.on("sunset:move",intent)
    net.on("sunset:away",function(id)
        local k=watching[id]
        if k then team.away(k);routed[k]=nil;club.away(k) end
        watching[id]=nil;tickets[id]=nil;handsets[id]=nil
    end)
    on("target_selected",function(id,t,what)
        local p=player(id)
        if desk and t==desk and what and what.kind=="npc" and what.npc==nell and eligible(p)
            and api.dist(p.pos,stops.lanes)<=3 then net.emit(id,"sunset:open",{}) end
    end)
    on("resource_stopping",cleanup)
    local function disconnect(id,k)
        team.disconnect(k)
        for sid,g in goodbyes do if g.id==id then goodbyes[sid]=nil end end
        tickets[id]=nil;watching[id]=nil;handsets[id]=nil;discard(k)
        club.pause(current(k),k)
        if member[k] and awake[k]==id then hold(k) end
    end
    on("player_left",function(p)
        generation[p.id]=(generation[p.id] or 0)+1
        disconnect(p.id,p.key)
    end)
    local function closeCard(id)
        net.emit(id,"sunset:close",{handset=handsets[id] and handsets[id].id})
    end
    set_interval(1000,function()
        for sid,g in goodbyes do if g.untilTime<now() then goodbyes[sid]=nil end end
        if store.ready() then team.tick() end
        for key,i in invites do if now()>=i.untilTime then invites[key]=nil;refresh(key,"Invitation expired");refresh(i.from,"Invitation expired") end end
        for id,k in watching do
            local p=same(id,k)
            local c=p and crew(p)
            if not p or (c and c.busy) or p.car~=false then
                if player(id) and player(id).key==k then closeCard(id) end
                disconnect(id,k)
            end
        end
        for k,id in awake do
            local p=same(id,k)
            local c=p and crew(p)
            if not p or (c and c.busy) then
                if player(id) and player(id).key==k then closeCard(id) end
                disconnect(id,k)
            elseif stops[phasePlace(current(k))] and onSite(p,phasePlace(current(k))) then
                if routed[k] then release(k) end
            end
        end
    end)
    register_command("sunsetspot",function(id,args)
        if id==0 then
            local count=0;for _ in games do count+=1 end
            print("Sunset ready="..tostring(store.ready()).." open="..count.." writing="..tostring(store.writing()).." clerk="..tostring(desk~=nil).." club="..tostring(club.ready()))
            return
        end
        local p=player(id)
        local which=args[1]
        if not is_admin(id) or not eligible(p) or not titles[which] or next(games) or team.active() or not store.ready() then return end
        if args[2]~="public" and args[2]~="clear" then
            return api.tell(id,"Public stop","Use /sunsetspot "..which.." public only on checked public pavement.")
        end
        local k=p.key
        local pt=if args[2]=="clear" then {} else {x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading or 0}
        if not store.survey(which,pt,function()
            stops[which]=if pt.x then pt else nil
            if which=="lanes" then loadClerk() end
            if same(id,k) then api.tell(id,titles[which],if pt.x then "Public stop saved" else "Use the travel card anywhere") end
        end) then api.tell(id,"Saving","Try again when ready") end
    end,{help="Host only · Set one surveyed public Sunset stop while no outing is open"})
end
