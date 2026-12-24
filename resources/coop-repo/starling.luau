-- One More Space. Version 1 records decisions on a paper deed only.
-- No vehicle identity, clock, money API or dependency on a story save.
SuncoastStarling={}
do
    local S=SuncoastStarling
    local seats={yRadio="radio",yBooth="booth"}
    local choices={yHold="hold",yCross="cross"}
    local function member(b,key)
        for i,m in b.members do if m.key==key then return i end end
    end
    function S.available(b,key)
        return b.closed and not b.job and #b.members==2 and member(b,key)~=nil
            and b.pier~=nil and (b.pier.award~=nil or b.pier.number>1)
    end
    local function current(b)
        return b.starling or {id="G11-"..b.deed,revision=0,stage="ticket",roles={},votes={}}
    end
    function S.event(b,key,action)
        local n=current(b)
        return {kind="starling",version=1,actor=key,action=action,id=n.id,revision=n.revision,stage=n.stage}
    end
    function S.apply(b,e)
        if not S.available(b,e.actor) or type(e.action)~="string" then return false end
        for k,v in S.event(b,e.actor,e.action) do if e[k]~=v then return false end end
        local n=current(b)
        local i=member(b,e.actor)
        local other=3-i
        local a=e.action
        if n.stage=="ticket" then
            if n.declined and n.declined~=i then return false end
            if a=="yDeclineNight" and not n.declined then
                n.roles={};n.declined=i
            elseif seats[a] and not n.roles[i] and n.roles[other]~=seats[a] then
                n.declined=nil;n.roles[i]=seats[a]
                if n.roles[other] then n.stage="line" end
            else return false end
        elseif n.stage=="paused" and a=="yResumeNight" then
            n.stage=n.resume;n.resume=nil
        elseif (n.stage=="line" or n.stage=="choice") and a=="yLater" then
            n.resume=n.stage;n.stage="paused";n.votes={}
        elseif n.stage=="line" then
            if a=="yWarn" and n.roles[i]=="radio" and not n.warned then n.warned=true
            elseif a=="ySlide" and n.roles[i]=="booth" and not n.advanced then n.advanced=true
            elseif a=="yPinSlide" and n.roles[i]=="booth" and n.advanced and not n.pinned then n.pinned=true
            else return false end
            if n.warned and n.pinned then n.stage="choice" end
        elseif n.stage=="choice" and choices[a] and n.votes[i]~=choices[a] then
            n.votes[i]=choices[a]
            if n.votes[other]==n.votes[i] then
                local cross=n.votes[i]=="cross"
                n.stage="filed"
                n.slip={id=n.id,choice=n.votes[i],position=if cross then "G12" else "G11",
                    outcome=if cross then "Dani marked the coupe in Hal’s auction queue." else "Mari checked the paid account. Sol drove away in the coupe.",
                    each=if cross then 1500 else 0,simulated=true}
            end
        else return false end
        n.revision+=1
        b.starling=n
        return true
    end
    function S.show(p,b,s,d,row,together)
        local n=current(b)
        local i=member(b,p.key)
        local role=n.roles[i]
        local v={id=n.id,stage=n.stage,role=role,crew={},together=together}
        d.step="starling";d.starling=v
        for k,m in b.members do
            table.insert(v.crew,{name=m.name,me=k==i,role=n.roles[k],vote=n.votes[k]})
        end
        if n.stage=="ticket" then
            s.objective=if n.declined then "Call declined. Only "..b.members[n.declined].name.." can bring it back."
                elseif role then "Waiting for your partner. Either owner can decline."
                else "Choose a seat to opt in. Both owners must agree before the call starts."
            if not n.declined or n.declined==i then
                if not role then
                    if n.roles[3-i]~="radio" then row("yRadio","Accept · Take the radio","primary") end
                    if n.roles[3-i]~="booth" then row("yBooth","Accept · Work the booth","primary") end
                end
                if not n.declined then row("yDeclineNight","Turn down the call") end
            end
        elseif n.stage=="paused" then
            s.objective="Saved at G11. Both owners can return to daylight work. You’ll decide together when you come back."
            row("yResumeNight","Return to G11","primary")
        elseif n.stage=="filed" then
            v.slip=n.slip
            s.objective=n.slip.outcome
        else
            -- The unshared slide and warning never enter the other player's packet.
            if role=="radio" or n.warned then v.radio="Please tell me you’re still in eleven." end
            if n.pinned or (role=="booth" and n.advanced) then v.slide="SOLD · Delivered by Suncoast" end
            v.warned=n.warned==true;v.pinned=n.pinned==true
            if n.stage=="line" then
                if role=="radio" and not n.warned then
                    s.objective="Radio • "..v.radio
                    row("yWarn","Relay the radio warning","primary")
                elseif role=="booth" and not n.advanced then
                    s.objective="Projection booth • The next slide is still in the carousel."
                    row("ySlide","Advance one slide","primary")
                elseif role=="booth" and not n.pinned then
                    s.objective="Tomorrow’s slide • "..v.slide
                    row("yPinSlide","Share tomorrow’s slide","primary")
                else s.objective="Your clue is in the file. Waiting for your partner." end
            else
                s.objective=if not together then "Waiting for your partner to return to this ticket. No decision by default."
                    elseif n.votes[1] and n.votes[2] then "Different calls. Talk it over or save for later. The coupe stays at G11."
                    elseif n.votes[i] then "Waiting for the other owner. You can still change your call."
                    else "Choose together. The second matching answer settles the case."
                if together then
                    local other=n.votes[3-i]
                    if n.votes[i]~="hold" then row("yHold",(if other=="hold" then "Agree · " else "").."Hold at G11 · $0") end
                    if n.votes[i]~="cross" then row("yCross",(if other=="cross" then "Agree · " else "").."Move to G12 · $1,500 each") end
                end
            end
            row("yLater","Pause together · Clear votes")
        end
        row("yHome",if n.stage=="ticket" then "File for later" else "Owner’s desk")
    end
end
