-- Nell's booth. Votes and pointed clues are private, volatile and scoped to
-- this exact visit. A restart drops them. The only shared state is in PinBook.
local L=SunsetLane
local function latest(s)
    if not s.a or not s.b or not s.rack.done then return end
    for i=#s.rack.frames,1,-1 do
        local f=s.rack.frames[i]
        if #f.left==1 then
            -- Alpha 17 didn't store the return seat. Never guess from parity.
            if f.returnedBy=="a" or f.returnedBy=="b" then
                return i,f.left[1],s[f.returnedBy]
            end
            return
        end
    end
end
local function newCard(s)
    local i,pin,k=latest(s)
    if not i then return end
    local lo,hi=s.a,s.b
    if hi<lo then lo,hi=hi,lo end
    return {lo=lo,hi=hi,card=random.token(16)},{origin=s.id,round=s.round,score=s.rack.score,rules=1,frame=i,pin=pin,by=if k==lo then "lo" else "hi"}
end
local function button(v,a,c,label)
    table.insert(v.actions,{action="club"..a,choice=c or "",label=label})
end
local function note(v,text) table.insert(v.lines,text) end
local function face(v,kind)
    return {session=v.session,revision=v.revision,phase="club",title="The One Pin Club",
        friend=v.friend,panel=kind,lines={},actions={}}
end
local function press(v,m)
    v.headline=if m.result=="hit" then "Local pin retires after two nights on the job" else "Diner hires its first employee with no arms"
end
local function punch(v,m)
    v.result=m.result;v.original=m.score
    v.number=m.pin
    v.message=if m.result=="hit" then "Clean hit! Make a wish." else "Still standing! Nell hired the pin."
    note(v,if m.result=="hit" then "Nell · Took you two nights to blow it out." else "Nell · I had to give it a job. It’s here more than I am.")
    note(v,"Original "..m.score.."/30 · Bonus only")
end

function OnePinClub(api)
    local menus,visits={},{}
    local function reset() menus={};visits={} end
    local function clear(s)
        if not s then return end
        visits[s.id]=nil
        if s.a then menus[s.a]=nil end
        if s.b then menus[s.b]=nil end
    end
    local function pause(s,k)
        menus[k]=nil
        if s then
            local was=visits[s.id]
            clear(s)
            if was and was.later then visits[s.id]={later=true} end
        end
    end
    local book=SunsetPinBook(function()
        reset()
        api.redraw()
    end)
    local function memory(s)
        return s and s.a and s.b and book.find(s.a,s.b)
    end
    local function prompt(s,v,r)
        if not s or not s.a or not s.b then return end
        local onPier=false
        for _,a in v.actions do if a.action=="finish" then onPier=true end end
        if onPier and not book.sealed(s.id) and s.phase=="pier" and v.finished and s.rack.done and latest(s)
            and (not r or r.data.origin~=s.id or r.data.round~=s.round) then return "remember" end
        if s.phase=="diner" and not v.message and r and r.data.kept then return "result" end
        if s.phase~="lane" or not v.role or not r or r.data.origin==s.id then return end
        if r.data.result then return "result" end
        if s.round==1 and s.rack.frame==1 and s.rack.ball==1 and not s.rack.passed then return "offer" end
    end
    local function file(v,k,m)
        local rec=m.id and book.owned(k,m.id)
        if rec then
            local t=face(v,if m.confirm then "remove" elseif rec.data.kept then "clip" else "file")
            if m.confirm then
                t.message="Forget this pin for both people?"
                note(t,"The Club keepsake goes too. Bowling scores and postcards stay.")
                button(t,"Erase",rec.card,"Forget for both")
                button(t,"Cancel",nil,"Keep it")
            else
                if rec.data.kept then
                    punch(t,rec.data);press(t,rec.data)
                    note(t,"Private booth copy · Vice City Chronicle")
                else
                    t.message="Private stub · "..string.upper(rec.card:sub(-5))
                    note(t,"Only you and this friend can open the booth together.")
                end
                if rec.data.kept then button(t,"Down",rec.card,"Take down for both") end
                button(t,"Trash",rec.card,"Forget this memory…")
                button(t,"Close",nil,"Put it away")
            end
            return t
        end
        local t=face(v,"files")
        t.message="Your private stubs"
        note(t,"Only this pair can see a keepsake. Either can remove it.")
        for _,id in book.list(k) do
            local row=book.owned(k,id)
            local name=if row.data.kept then "Chronicle" else "Stub"
            button(t,"File",id,name.." · "..string.upper(id:sub(-5)))
        end
        button(t,"Close",nil,"Back to Sunset")
        return t
    end
    local function decorate(p,s,v)
        local k=p.key
        if not book.ready() then
            note(v,"Booth closed · Regular bowling is open.")
            return v
        end
        local menu=menus[k]
        if menu and menu.files then return file(v,k,menu) end
        if not s then
            if #book.list(k)>0 then button(v,"Files",nil,"Nell’s booth · My stubs") end
            return v
        end
        local r=memory(s)
        local b=visits[s.id] or {}
        local kind=prompt(s,v,r)
        if r and s.phase=="diner" and not v.message and not r.data.result and r.data.origin~=s.id and not b.later then
            note(v,"Nell · You two still arguing about that pin? I left an envelope at the lanes.")
        end
        if r and not b.live then
            if r.data.origin==s.id and r.data.round==s.round then note(v,"Nell · I put your pin aside for another outing.") end
            button(v,"Trash",r.card,"Forget our Club memory…")
        end
        if not kind or b.later then return v end
        if kind=="offer" and b.live then
            local t=face(v,"bonus")
            local caller=r[r.data.by]==k
            if caller then
                t.number=r.data.pin
                t.message="You threw last time. Call the pin."
                note(t,"One pin is up. Your friend has the return lines.")
                button(t,"Point",nil,"Point to pin "..t.number)
            else
                t.message="One ball · You’re throwing"
                note(t,"Your friend has the pin number. Ask them to point.")
                t.spare=L.card(s.rack,"spare")
                for _,l in L.lines do button(t,"Roll",l,"Roll "..l) end
            end
            if b.point then t.pointer="Pin "..r.data.pin end
            t.role=if caller then "caller" else "bowler"
            button(t,"Later",nil,"Back to regular bowling")
            button(t,"Trash",r.card,"Forget this memory…")
            return t
        end
        if not menu or not menu.open then
            local label=if kind=="remember" then "Nell · Remember one pin?"
                elseif kind=="offer" then "Nell · Free one-pin rematch"
                elseif r.data.kept then "Booth · Our clipping" else "Nell · Bonus result"
            button(v,"Open",kind,label)
            return v
        end
        local t=face(v,kind)
        if kind=="remember" then
            local i,n=latest(s)
            t.number=n
            t.message="Frame "..i.." · One pin stayed up"
            note(t,"Nell · Want me to set that one aside for next time?")
            note(t,"Two yeses save this pin, your score and who threw. Your vote is private.")
            if r then note(t,"This replaces your previous stub and any clipping together.") end
        elseif kind=="offer" then
            t.message="Nell · I saved you one stubborn pin."
            note(t,"Trade places. One calls it, one rolls. Free, with no change to your game.")
        else
            punch(t,r.data)
            if r.data.kept then
                t.panel="clip";press(t,r.data)
                note(t,"Vice City Chronicle · Only the two of you have a copy.")
                button(t,"Down",r.card,"Take down for both")
            else note(t,"Keep a private booth clipping? It takes two yeses.") end
        end
        if kind~="result" or not r.data.kept then
            local label=if kind=="remember" then "Remember this pin" elseif kind=="offer" then "Count me in" else "Keep a private clipping"
            if b.yes and b.yes[k] then
                note(t,"You opted in. You can change your mind.")
                button(t,"Undo",nil,"Withdraw my yes")
            else button(t,"Yes",kind,label) end
        end
        button(t,"Close",nil,if kind=="remember" then "Back to the pier" else "Back to bowling")
        if kind~="result" then button(t,"Later",nil,"Pass for this outing") end
        if r then button(t,"Trash",r.card,"Forget this memory…") end
        return t
    end
    local function act(p,s,a,c)
        local k=p.key
        local r=memory(s)
        local b=s and visits[s.id] or {}
        local function update(noteText) api.refresh(k,noteText) end
        local function write(rec,m,result)
            local seal
            if rec and not m then
                for _,owner in {rec.lo,rec.hi} do
                    local game=api.current(owner)
                    if game and game.id==rec.data.origin then seal=game.id end
                end
            end
            local function done()
                local current=api.current(k)
                if current and current.id==(s and s.id) then clear(current) end
                for _,owner in {rec.lo,rec.hi} do
                    if menus[owner] and menus[owner].id==rec.card then menus[owner]=nil end
                end
                menus[k]=nil
                if result=="result" and s and current and current.id==s.id and current.rev==s.rev
                    and current.a and current.b and api.active(current,current.a) and api.active(current,current.b) then
                    menus[current.a]={open=true};menus[current.b]={open=true}
                end
                -- Refresh each owner's own view, without broadcasting the pair.
                api.refresh(rec.lo)
                api.refresh(rec.hi)
            end
            if not rec or not book.write(rec,m,done,seal) then update("Nell is filing a stub. Refresh shortly.") end
        end
        if a=="clubFiles" then menus[k]={files=true};return update() end
        if a=="clubFile" or a=="clubTrash" then
            if not book.owned(k,c) then return update() end
            if a=="clubTrash" and s then clear(s);api.publish(s) end
            menus[k]={files=true,id=c,confirm=a=="clubTrash"}
            return update()
        end
        if a=="clubDown" then
            local rec=book.owned(k,c)
            if rec and rec.data.kept then
                local m=table.clone(rec.data);m.kept=nil
                return write(rec,m)
            end
            return update()
        end
        if a=="clubErase" then
            local rec=book.owned(k,c)
            if rec then return write(rec,nil) end
            return update()
        end
        if a=="clubClose" or a=="clubCancel" then
            menus[k]=nil
            if b.yes then b.yes[k]=nil end
            return update()
        end
        if not s or not s.a or not s.b then return update() end
        visits[s.id]=b
        if a=="clubOpen" then
            menus[k]={open=true}
            return update()
        elseif a=="clubLater" then
            clear(s);visits[s.id]={later=true}
            return api.publish(s)
        elseif a=="clubUndo" then
            if b.yes then b.yes[k]=nil end
            return update()
        elseif a=="clubPoint" then
            b.point=true
            return api.publish(s)
        elseif a=="clubRoll" then
            if not r or not b.live or r.data.result or r[r.data.by]==k or r.data.origin==s.id then return update() end
            local m=table.clone(r.data)
            m.result=if table.find(L.card(s.rack,"spare")[c],m.pin) then "hit" else "miss"
            m.played=s.id
            return write(r,m,"result")
        elseif a~="clubYes" then return update() end
        if b.kind~=c then b.kind=c;b.yes={} end
        b.yes[k]=true
        if not (b.yes[s.a] and b.yes[s.b]) then return update() end
        b.yes=nil;b.kind=nil
        if c=="remember" then
            local rec,m=newCard(s)
            return write(rec,m)
        elseif c=="offer" and r and r.data.origin~=s.id and not r.data.result then
            b.live=true
            return api.publish(s)
        elseif c=="result" and r and r.data.result and not r.data.kept then
            local m=table.clone(r.data);m.kept=true
            return write(r,m,"result")
        end
        update()
    end
    local function away(k)
        local s=api.current(k)
        local vote=s and visits[s.id]
        if vote and vote.yes then vote.yes[k]=nil end
        menus[k]=nil
    end
    local function advanced(s,nextGame)
        if s then
            local old=visits[s.id]
            clear(s)
            if old and old.later and nextGame.phase~="closed" and nextGame.phase==s.phase and nextGame.round==s.round then visits[s.id]={later=true} end
        end
    end
    return {decorate=decorate,act=act,clear=clear,away=away,reset=reset,pause=pause,advanced=advanced,
        busy=book.busy,ready=book.ready}
end
