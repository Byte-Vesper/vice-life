-- Southside. Paper deeds, counter jobs and capital improvements share a single
-- append-only record. This module has no access to Online or the field controls.
SuncoastOwners={}
local O=SuncoastOwners
local PRICE=12000
local names={"Twin Palms","Blue Hour","Pine & Tide","Sunset Motor Club"}
local stock={
    phone={name="Second phone line",cost=1200,detail="Choose between two callers before taking a job."},
    bay={name="Covered inspection bay",cost=1200,detail="Unlock Ellis’s mismatched classics at the counter."},
    pier={name="Pier Nine",cost=4800,detail="Deliver the sign, then mark the safe ferry entrance.",branch=true,
        note="The west gate has steps. Load by the east ramp.",a="West gate",b="East ramp",correct=2},
    grove={name="Citrus Junction",cost=4800,detail="Carry the keys, then mark the correct packing shed.",branch=true,
        note="The tower reads 17. The road to 71 doubles back.",a="Shed 17",b="Shed 71",correct=1}
}
local calls={
    {name="Before the ovens",pay=1500,client="Sunrise Bakery",request="A spare key is due before the first batch. The receipt says Vega, side gate.",
        a="Vega · side gate",b="Vera · shop door",correct=1,staff="June Park",proof="June • Vega signed at the side gate.",regular="Leave it at the counter"},
    {name="The release copy",pay=600,client="Southside Credit Union",request="Mari already withdrew this order. Take the stamped release to Records, dated 17 May.",
        a="Collections · 14 May",b="Records · 17 May",correct=2,staff="Omar Vélez",proof="Omar • Records accepted Mari’s signed release.",regular="Send it by mail"},
    {name="Last ferry",pay=1500,client="Pier Nine",request="The customer needs the step-free route. The south gate has stairs. The north ramp is open.",
        a="North ramp",b="South stairs",correct=1,staff="Kit Tran",proof="Kit • Both riders reached the ramp.",regular="Book the regular shuttle"},
    {name="Under cover",pay=1500,client="Ellis’s classics",request="Two jackets got swapped. Blue ends in 82. The cream coupe is 28.",
        a="Blue 28 · Cream 82",b="Blue 82 · Cream 28",correct=2,staff="Omar Vélez",proof="Omar • Both corrected files stamped.",regular="Schedule a counter review"},
    {name="Missed Connection",pay=600,client="Pier Nine",request="Mari says stand down. Join the island copy marked 36 to the mechanic’s matching half.",
        a="Mainland 63",b="Mainland 36",correct=2,staff="June Park",proof="June • Both halves matched at Pier Nine.",regular="Hold both copies at the booth"},
    {name="Wrong Grove",pay=1500,client="Citrus Junction",request="Use the tower painted 17, regardless of the road name.",
        a="Tower 17",b="Tower 71",correct=1,staff="Kit Tran",proof="Kit • Reached tower 17 with the keys.",regular="Arrange shed pickup"}
}
local methods={crew={fee=600,wage=0},hire={fee=600,wage=125},regular={fee=400,wage=0}}
local function who(b,key)
    for i,m in b.members do if m.key==key then return i end end
end
local function valid(m)
    return type(m)=="table" and type(m.name)=="string" and type(m.key)=="string" and #m.key>0
end
local function total(b)
    local n=0
    for _,m in b.members do n+=m.pledge end
    return n
end
local function reset(b)
    for _,m in b.members do m.signed=false end
    b.terms+=1
end
local function signed(b,votes)
    for _,m in b.members do
        if votes then
            if not votes[m.key] then return false end
        elseif not m.signed then return false end
    end
    return true
end
local function addMember(b,m)
    table.insert(b.members,{key=m.key,name=m.name,pledge=0,balance=6000,signed=false})
end
local function owns(all,key,trial)
    for _,b in all do
        if b.closed and b.trial==trial and who(b,key) then return true end
    end
    return false
end
local function eligible(source,hasKey)
    if not source or not source.closed then return false end
    if source.trial then return true end
    for _,m in source.members do if hasKey(m.key) then return true end end
    return false
end
local function primary(b) return b.count%3+1 end
local function unlocked(b,n)
    return n==primary(b) or (b.built.phone and n==primary(b)%3+1)
        or (n==4 and b.built.bay) or (n==5 and b.built.pier) or (n==6 and b.built.grove)
end
local function invitee(j,key) return j and j.friend and j.friend.key==key end
local function terms(b)
    return {price=PRICE,rev=b.terms,crew=names[b.sign]}
end
local function same(b,t)
    return t and t.price==PRICE and t.rev==b.terms and t.crew==names[b.sign]
end
-- Replay and live commands use the same validation. Only recorded decisions
-- cross the storage boundary. Shares, charges, votes and net fees are derived.
local function apply(all,b,source,e,hasKey)
    if type(e)~="table" or e.schema~=1 or type(e.actor)~="string" or not source or not source.closed then return false end
    local k=e.kind
    if k=="open" then
        if b or not eligible(source,hasKey) or not who(source,e.actor) or e.price~=PRICE then return false end
        b={id=source.id,trial=source.trial,members={},original=#source.members,terms=1,sign=1,creator=e.actor}
        for _,m in source.members do
            if owns(all,m.key,b.trial) then return false end
            addMember(b,m)
        end
        return b
    end
    if not b then return false end
    local i=who(b,e.actor)
    local m=b.members[i]
    if not b.closed then
        if not m or not same(b,e.terms) then return false end
        if k=="withdraw" then return "void" end
        if k=="name" and b.creator==e.actor then
            b.sign=b.sign%#names+1;reset(b)
        elseif k=="nominate" and b.creator==e.actor then
            if #b.members>=4 or not valid(e.person) or who(b,e.person.key) or owns(all,e.person.key,b.trial) then return false end
            addMember(b,e.person);reset(b)
        elseif k=="drop" and b.creator==e.actor and type(e.slot)=="number" and e.slot>b.original and b.members[e.slot] then
            table.remove(b.members,e.slot);reset(b)
        elseif k=="pledge" then
            if type(e.amount)~="number" or e.amount<0 or e.amount>PRICE or e.amount%250~=0 or e.amount==m.pledge then return false end
            m.pledge=e.amount;reset(b)
        elseif k=="fund" and m.balance==6000 and not m.signed then
            m.balance=PRICE
        elseif k=="retract" and m.signed then m.signed=false
        elseif k=="sign" and not m.signed and m.balance>=m.pledge and total(b)==PRICE then
            if e.amount~=m.pledge or not eligible(source,hasKey) then return false end
            for _,payer in b.members do if owns(all,payer.key,b.trial) then return false end end
            m.signed=true
            if signed(b) then
                for _,payer in b.members do
                    if payer.balance<payer.pledge then return false end
                    payer.balance-=payer.pledge
                end
                b.closed=true;b.till=0;b.count=0;b.built={};b.projects={};b.receipts={}
            end
        else return false end
        return b
    end
    local j=b.job
    if k=="starling" then return if SuncoastStarling.apply(b,e) then b else false end
    if k=="pier" then return if SuncoastRival.apply(b,e) then b else false end
    if not m and not invitee(j,e.actor) then return false end
    if k=="take" and m and not j and unlocked(b,e.call) then
        b.job={call=e.call,lead=e.actor,number=b.count+1}
    elseif k=="invite" and j and j.lead==e.actor and not j.method and not j.friend then
        if not valid(e.person) or e.person.key==e.actor then return false end
        j.friend=e.person
    elseif k=="join" and invitee(j,e.actor) and not j.joined then j.joined=true
    elseif k=="cancel" and j and (m or invitee(j,e.actor)) then
        b.job=nil
    elseif k=="service" and j and j.lead==e.actor and not j.method and methods[e.method] and (not j.friend or j.joined) then
        j.method=e.method
    elseif k=="proof" and j and j.method and not j.checked then
        if e.actor~=(if j.joined then j.friend.key else j.lead) then return false end
        if e.answer~=(if j.method=="crew" then calls[j.call].correct else 0) then return false end
        j.checked=true
    elseif k=="post" and j and j.lead==e.actor and j.checked and e.number==j.number then
        local c=calls[j.call];local method=methods[j.method]
        local pay=c.pay/(if j.joined then 2 else 1)
        local slip={number=j.number,call=j.call,service=j.method,fee=method.fee,wage=method.wage,
            net=method.fee-method.wage,pay=pay,staff=if j.method=="hire" then c.staff else nil,
            lead=j.lead,friend=if j.joined then j.friend.key else nil,verified=true}
        for _,owner in b.members do
            if owner.key==j.lead or owner.key==slip.friend then owner.balance+=pay end
        end
        b.till+=slip.net;b.count=j.number;b.job=nil
        table.insert(b.receipts,1,slip)
        if #b.receipts>3 then table.remove(b.receipts) end
    elseif k=="plan" and m and not b.reserve then
        local p=stock[e.project]
        if not p or b.built[e.project] or p.cost~=e.cost or p.cost>b.till or (b.plan and b.plan.id==e.project) then return false end
        b.plan={id=e.project,cost=p.cost,votes={}}
    elseif k=="vote" and m and b.plan and not b.plan.votes[e.actor] then
        local p=b.plan
        if e.project~=p.id or p.cost~=e.cost or p.cost>b.till or b.built[p.id] then return false end
        p.votes[e.actor]=true
        if signed(b,p.votes) then
            if stock[p.id].branch then b.reserve={id=p.id,cost=p.cost,leg=0}
            else
                b.till-=p.cost;b.built[p.id]=true;table.insert(b.projects,p.id)
            end
            b.plan=nil
        end
    elseif k=="cancelPlan" and m and (b.plan or b.reserve) then
        b.plan=nil;b.reserve=nil
    elseif k=="carry" and m and b.reserve and b.reserve.leg==0 then
        b.reserve.leg=1;b.reserve.courier=e.actor
    elseif k=="route" and m and b.reserve and b.reserve.leg==1 then
        local t=b.reserve
        if (#b.members>1 and e.actor==t.courier) or e.answer~=stock[t.id].correct or t.cost>b.till or b.built[t.id] then return false end
        b.till-=t.cost;b.built[t.id]=true;table.insert(b.projects,t.id);b.reserve=nil
    else return false end
    return b
end
local schema="CREATE TABLE IF NOT EXISTS southside_log(seq INTEGER PRIMARY KEY,book INTEGER NOT NULL,body TEXT NOT NULL)"
local selectRows="SELECT seq,book,body FROM southside_log WHERE seq>? ORDER BY seq LIMIT 32"
local insertRow="INSERT INTO southside_log(seq,book,body) VALUES(?,?,?)"
function O.new(api,sunday,hasKey,contact,refresh)
    local self={}
    local all,views,guest={},{},{}
    local state,seq,pending="loading",0,nil
    local stamp=tostring(os.time()).."-Y-"
    local function pause()
        state="review";pending=nil
        print("Suncoast • Southside paused • keep the journal and review before retrying.")
        refresh()
    end
    local function stage(id,e)
        return apply(all,Suncoast.copy(all[id]),sunday.source(id),e,hasKey)
    end
    local function commit(id,nextBook)
        if nextBook=="void" then all[id]=nil
        else
            local prior=all[id]
            if nextBook.closed and not (prior and prior.closed) then nextBook.deed=seq+1 end
            if nextBook.closed and nextBook.count>(if prior and prior.closed then prior.count else 0) then
                local r=nextBook.receipts[1]
                if r.friend and not who(nextBook,r.friend) then
                    guest[r.friend]={deed=nextBook.deed,number=r.number,name=calls[r.call].name,pay=r.pay}
                end
            end
            all[id]=nextBook
        end
        seq+=1
    end
    local function load()
        api.db.all(selectRows,{seq},function(rows,err)
            if err or type(rows)~="table" then return pause() end
            for _,row in rows do
                if row.seq~=seq+1 then return pause() end
                local ok,b=pcall(function() return stage(row.book,api.json.decode(row.body)) end)
                if not ok or not b then return pause() end
                commit(row.book,b)
            end
            if #rows==32 then return load() end
            state="ready"
            print("Suncoast • Southside ready • paper deeds only • entries "..seq)
            refresh()
        end)
    end
    function self.load()
        api.db.transaction({schema},function(ok,err)
            if not ok or err then return pause() end
            load()
        end)
    end
    local function page(key,id,tab)
        views[key]={id=id,tab=tab or "home"}
    end
    function self.left(key) if key then views[key]=nil end end
    function self.watching(key) return views[key]~=nil end
    function self.deskPartner(key)
        local v=views[key]
        local b=v and (v.tab=="pier" or v.tab=="starling") and all[v.id]
        if not b or #b.members~=2 or not who(b,key) then return end
        local other=b.members[3-who(b,key)].key
        local w=views[other]
        if w and w.tab==v.tab and w.id==v.id then return other end
    end
    function self.idle() return state=="ready" and pending==nil end
    function self.status()
        return "Southside • "..(if pending then "filing" else state).." • entries "..seq.." • paper only"
    end
    local function save(id,e)
        if not self.idle() then return false,"Wait for the office to finish filing." end
        e.schema=1
        local nextBook=stage(id,e)
        if not nextBook then return false,"The terms or evidence do not match. Check the latest copy." end
        local token={};pending=token
        local function done(row,err)
            if pending~=token then return end
            if err or row~=seq+1 then return pause() end
            pending=nil;commit(id,nextBook)
            -- Notify only after a confirmed write. Never announce balances or owners publicly.
            for _,player in api.players() do
                if player.key and player.key~=e.actor and player.zone==0 then
                    if e.kind=="starling" and who(nextBook,player.key) then
                        local n=nextBook.starling
                        if n.stage=="ticket" and not n.declined then
                            api.say(player.id,"Starling • Pink ticket in /recovery → Southside. Your partner took a seat.")
                        elseif n.stage=="filed" then
                            api.say(player.id,"Starling • "..n.slip.id.." filed. Paper only.")
                        end
                    elseif e.kind=="pier" and who(nextBook,player.key) then
                        local q=nextBook.pier
                        if e.action=="yRelay" then
                            api.say(player.id,"Pier Nine • Fuel dock confirmed. File the signed handoff in Southside.")
                        elseif e.action=="yApprove" and not q.votes[player.key] then
                            api.say(player.id,"Pier Nine • Partner signed. Check the offer in /recovery → Southside.")
                        elseif e.revision~=q.rev and q.id==e.invitation then
                            api.say(player.id,"Pier Nine • Terms changed. Review the new offer before signing.")
                        end
                    elseif e.person and e.person.key==player.key then
                        api.say(player.id,if e.kind=="invite" then "Southside guest job • /recovery → Southside. One call only." else "Proposed owner • Review the paper offer in /recovery → Southside.")
                    elseif e.kind=="open" and who(nextBook,player.key) then
                        api.say(player.id,"Vega family offer • Open /recovery → Southside to review.")
                    elseif e.kind=="sign" and nextBook.closed and who(nextBook,player.key) then
                        api.say(player.id,"Paper deed filed. Open /recovery → Southside for your owner’s desk.")
                    end
                end
            end
            local b=all[id]
            local v=views[e.actor]
            if v and v.id==id then
                if not b then page(e.actor)
                elseif e.kind=="open" or e.kind=="post" or e.kind=="cancel" or e.kind=="nominate" or e.kind=="sign" then
                    page(e.actor,id)
                end
            end
            refresh()
        end
        local ok=pcall(function() api.db.insert(insertRow,{seq+1,id,api.json.encode(e)},done) end)
        if not ok then done(nil,true) end
        return true
    end
    local function label(b)
        return names[b.sign].." · "..(if b.trial then "Practice" else "Chapter").." #"..b.id
    end
    local function directory(p,s,d,row)
        d.step="directory";d.guest=guest[p.key]
        s.objective="Finish a Sunday book to open the family’s offer. Chapter crews also need an Elite member with The Last Key."
        local ids={}
        for id,b in all do
            if who(b,p.key) or invitee(b.job,p.key) then table.insert(ids,id) end
        end
        table.sort(ids)
        for _,id in ids do
            local b=all[id]
            local prefix=if not who(b,p.key) then "Guest call" elseif b.closed then "Owner’s desk" else "Review offer"
            row("yVisit"..id,prefix.." · "..label(b),"primary")
            if SuncoastStarling.available(b,p.key) then
                row("yStar"..id,"Pink ticket · "..label(b))
            end
            if b.pier and SuncoastRival.available(b,p.key) then
                row("yPier"..id,"Pier Nine · "..b.pier.id.." · "..label(b))
            end
        end
        for _,book in sunday.finished(p.key) do
            if not all[book.id] and eligible(book,hasKey) then
                local ok=true
                for _,m in book.members do if owns(all,m.key,book.trial) then ok=false end end
                if ok then
                    local other="Solo"
                    for _,m in book.members do if m.key~=p.key then other=m.name end end
                    row("yOpen"..book.id,(if book.trial then "Practice offer" else "Vega offer").." · "..other.." #"..book.id,"primary")
                end
            end
        end
        if #s.actions>0 then s.objective="Open an envelope or return to your desk. No charge until every proposed owner signs the same copy." end
    end
    local function people(p,b,row,invite)
        for _,q in api.players() do
            if q.zone==0 and q.key and q.key~=p.key and (invite or (not who(b,q.key) and not owns(all,q.key,b.trial))) and type(q.name)=="string" and q.id then
                row((if invite then "yHelp_" else "yAdd_")..contact(q),(if invite then "Invite for this job · " else "Propose owner · ")..q.name)
            end
        end
    end
    local function offer(p,b,s,d,row,tab)
        d.step="offer";d.total=total(b);d.terms=b.terms
        local m=b.members[who(b,p.key)]
        d.charge=m.pledge;d.after=m.balance-m.pledge
        s.objective="Adjust your own pledge. A change of name, roster or split clears every signature."
        if tab=="cancel" then
            s.objective="Decline this offer for everyone? No paper funds will move. Your Sunday book stays filed."
            row("yVoid","Decline this offer","danger");row("yHome","Keep reviewing")
        elseif tab=="roster" and b.creator==p.key then
            s.objective="Propose up to four permanent owners. Every person must sign, including anyone paying $0."
            if #b.members<4 then people(p,b,row,false) end
            for n=b.original+1,#b.members do row("yDrop"..n,"Remove · "..b.members[n].name) end
            row("yName","Change crew name");row("yHome","Return to terms")
        else
            if m.signed then
                s.objective="Your signature is saved. You can take other jobs while the remaining owners review."
                row("yRetract","Withdraw my signature")
            elseif d.after<0 then
                s.objective="Your paper savings are short. Reduce your pledge or add 24 sample deposits of $250."
                row("yFund","Simulate 24 more deposits · +$6,000","primary")
            elseif d.total==PRICE then
                row("ySign","Sign my copy · $"..m.pledge,"primary")
                s.objective="Review the final split. The last signature transfers all paper contributions and issues the deed."
            end
            local remaining=PRICE-d.total+m.pledge
            if remaining>=0 and remaining~=m.pledge then row("yRest","Cover the rest · $"..remaining) end
            if m.pledge~=6000 then row("yHalf","Pledge $6,000") end
            if m.pledge>0 then row("yLess","−$250");row("yZero","Pledge $0") end
            if m.pledge<PRICE then row("yMore","+$250") end
            if b.creator==p.key then row("yRoster","Name & proposed owners") end
            row("yDecline","Decline…")
        end
    end
    local function project(p,b,s,d,row)
        d.step="projects"
        local plan=b.plan or b.reserve
        if plan then
            local item=stock[plan.id]
            d.project=item.name;d.cost=plan.cost;d.detail=item.detail
            if b.reserve then
                d.leg=plan.leg
                s.objective="Opening Day • The price is held. Cancel to release it in full."
                if plan.leg==0 then row("yCarry","Bring the sign & spare keys","primary")
                elseif #b.members>1 and plan.courier==p.key then s.objective="Your supply leg is saved. A different owner must check the entrance."
                else
                    d.detail=item.note
                    row("yGate1",item.a);row("yGate2",item.b)
                end
            else
                s.objective="Every owner has one vote. Changing the proposal clears all votes."
                if not plan.votes[p.key] then row("yVote","Approve · $"..item.cost,"primary") end
            end
            row("yStopPlan","Cancel project · Release hold")
        else s.objective="Choose a project you can cover. Only the yard pays." end
        d.catalog={}
        for _,id in {"phone","bay","pier","grove"} do
            local item=stock[id]
            table.insert(d.catalog,{name=item.name,cost=item.cost,built=b.built[id]==true})
            if not b.reserve and not b.built[id] and b.till>=item.cost and (not b.plan or b.plan.id~=id) then row("yPlan_"..id,item.name.." · $"..item.cost) end
        end
        row("yHome","Owner’s desk")
    end
    local function workplace(p,b,s,d,row,tab)
        local j=b.job
        if tab=="starling" and SuncoastStarling.available(b,p.key) then
            local key=self.deskPartner(p.key)
            local together=false
            s.stamp..="-"..contact(p)
            if key then
                for _,other in api.players() do
                    if other.key==key and other.zone==0 then
                        s.stamp..="-"..contact(other);together=true;break
                    end
                end
            end
            return SuncoastStarling.show(p,b,s,d,row,together)
        end
        if tab=="pier" and SuncoastRival.available(b,p.key) then
            return SuncoastRival.show(p,b,s,d,row)
        end
        if tab=="projects" and not d.visitor then return project(p,b,s,d,row) end
        if tab=="deed" and not d.visitor then
            d.step="deed";s.objective="Ellis • The name is fresh paint. That bent spoon on hook 01 stays right there."
            row("yHome","Owner’s desk","primary");return
        end
        if not j then
            d.step="desk";d.slips={}
            s.objective="Mari • The counter is yours. Take a paper call or decide what to build next."
            for _,r in b.receipts do
                table.insert(d.slips,{number=r.number,name=calls[r.call].name,service=r.service,staff=r.staff,wage=r.wage,
                    fee=r.fee,net=r.net,pay=r.pay,crew=if r.friend then 2 else 1})
            end
            for n,c in calls do
                if unlocked(b,n) then row("yTake"..n,c.name.." · $"..c.pay.." crew","primary") end
            end
            if SuncoastRival.available(b,p.key) then
                row("yPier"..b.id,"Competing offers · Pier Nine")
            end
            if SuncoastStarling.available(b,p.key) then row("yStar"..b.id,"After hours · Pink ticket") end
            row("yProjects","Projects & branches");row("yDeed","Read signed deed")
            return
        end
        local c=calls[j.call]
        local lead=j.lead==p.key
        local helper=invitee(j,p.key)
        d.step="job";d.job=j.number;d.call=c.name;d.client=c.client;d.request=c.request;d.pay=c.pay
        d.staff=c.staff;d.proof=c.proof;d.regular=c.regular;d.method=j.method;d.checked=j.checked
        d.friend=j.friend and j.friend.name;d.joined=j.joined;d.lead=b.members[who(b,j.lead)].name
        s.objective="The lead chooses the service. One handoff, one receipt."
        if j.friend and not j.joined then
            s.objective="Waiting for "..j.friend.name..". This invitation is for one job only."
            if helper then row("yJoin","Join for $"..(c.pay/2).." on paper","primary") end
        elseif not j.method then
            if lead then
                if not j.friend then people(p,b,row,true) end
                row("yCrew","Handle the favor · +$600","primary")
                row("yHire","Hire "..c.staff.." · +$475")
                row("yRegular",c.regular.." · +$400")
            end
        elseif not j.checked then
            local checker=if j.joined then helper else lead
            s.objective=if checker then "Verify the handoff before filing." else "Waiting for the handoff check."
            if checker then
                if j.method=="crew" then row("yMatch1",c.a);row("yMatch2",c.b)
                else row("yProof",if j.method=="hire" then "Verify helper report" else "Confirm arrangement","primary") end
            end
        else
            s.objective="Verified. The lead can now file both receipts."
            if lead then row("yPost","File this job once","primary") end
        end
        row("yCancel","Cancel job · No pay")
    end
    function self.show(p,s,row)
        local v=views[p.key]
        if not v then return false end
        local d={price=PRICE}
        s.phase="board";s.page="yard";s.yard=d
        s.stamp=stamp..seq.."-"..tostring(v.id).."-"..v.tab.."-"..state..(if pending then "-wait" else "")
        local b=all[v.id]
        local i=b and who(b,p.key)
        if not self.idle() then
            d.step="wait"
            s.objective=if state=="review" then "Southside needs review. Keep the journal. Other calls remain open." elseif pending then "Filing one entry. Wait for confirmation." else "Opening Southside…"
        elseif not b or (not i and not invitee(b.job,p.key)) then
            directory(p,s,d,row)
        else
            d.name=names[b.sign];d.trial=b.trial;d.book=b.id
            if i then
                d.members={};d.balance=b.members[i].balance
                for _,m in b.members do
                    table.insert(d.members,{name=m.name,pledge=m.pledge,me=m.key==p.key,signed=m.signed,voted=b.plan and b.plan.votes[m.key]==true})
                end
                if b.closed then
                    d.deed=b.deed;d.till=b.till;d.held=if b.reserve then b.reserve.cost else 0
                    d.count=b.count;d.built={}
                    for _,key in b.projects do table.insert(d.built,stock[key].name) end
                    workplace(p,b,s,d,row,v.tab)
                else offer(p,b,s,d,row,v.tab) end
            else
                d.visitor=true
                workplace(p,b,s,d,row,v.tab)
            end
            row("yList","Other envelopes")
        end
        row("yExit","Back to dispatch")
        return true
    end
    function self.act(p,verb)
        -- The adapter validates this player's exact current action list and stamp.
        local key=p.key
        if verb=="yard" or verb=="yList" then page(key);return true end
        if verb=="yExit" then views[key]=nil;return true end
        if not self.idle() then return false,"Wait for confirmation." end
        local night=tonumber(string.match(verb,"^yStar(%d+)$") or "")
        if night and all[night] and SuncoastStarling.available(all[night],key) then page(key,night,"starling");return true end
        local pier=tonumber(string.match(verb,"^yPier(%d+)$") or "")
        if pier and all[pier] and SuncoastRival.available(all[pier],key) then page(key,pier,"pier");return true end
        local visit=string.match(verb,"^yVisit(%d+)$")
        if visit then page(key,tonumber(visit));return true end
        local opening=string.match(verb,"^yOpen(%d+)$")
        if opening then
            local id=tonumber(opening)
            page(key,id)
            return save(id,{actor=key,kind="open",price=PRICE})
        end
        local v=views[key];local id=v.id;local b=all[id]
        if not b then return false,"Refresh the envelope." end
        local tabs={yHome="home",yDeed="deed",yRoster="roster",yProjects="projects",yDecline="cancel"}
        if tabs[verb] then page(key,id,tabs[verb]);return true end
        if v.tab=="starling" and SuncoastStarling.available(b,key) then
            return save(id,SuncoastStarling.event(b,key,verb))
        end
        if v.tab=="pier" and SuncoastRival.available(b,key) then
            return save(id,SuncoastRival.event(b,key,verb))
        end
        local e={actor=key}
        if not b.closed then e.terms=terms(b) end
        local kinds={yRetract="retract",yVoid="withdraw",yName="name",yFund="fund",ySign="sign",yCancel="cancel",
            yJoin="join",yPost="post",yVote="vote",yStopPlan="cancelPlan",yCarry="carry"}
        local services={yCrew="crew",yHire="hire",yRegular="regular"}
        local answers={yMatch1=1,yMatch2=2,yProof=0,yGate1=1,yGate2=2}
        local slot=string.match(verb,"^yDrop(%d+)$")
        local job=string.match(verb,"^yTake(%d+)$")
        local plan=string.match(verb,"^yPlan_(%a+)$")
        local selectPerson=string.match(verb,"^y%a+_(pair_.+)$")
        if selectPerson then
            e.kind=if string.sub(verb,1,5)=="yAdd_" then "nominate" else "invite"
            for _,q in api.players() do
                if q.zone==0 and q.key and contact(q)==selectPerson then e.person={name=q.name,key=q.key};break end
            end
        elseif slot then e.kind="drop";e.slot=tonumber(slot)
        elseif job then e.kind="take";e.call=tonumber(job)
        elseif services[verb] then e.kind="service";e.method=services[verb]
        elseif answers[verb] then
            e.kind=if string.sub(verb,1,5)=="yGate" then "route" else "proof";e.answer=answers[verb]
        elseif plan then e.kind="plan";e.project=plan;e.cost=stock[plan].cost
        elseif kinds[verb] then
            e.kind=kinds[verb]
            if verb=="yVote" then e.project=b.plan.id;e.cost=b.plan.cost end
            if verb=="ySign" then e.amount=b.members[who(b,key)].pledge end
            if verb=="yPost" then e.number=b.job.number end
        elseif not b.closed then
            local old=b.members[who(b,key)].pledge
            local amounts={yRest=PRICE-total(b)+old,yHalf=6000,yLess=old-250,yMore=old+250,yZero=0}
            e.kind="pledge";e.amount=amounts[verb]
        end
        return save(id,e)
    end
    return self
end
