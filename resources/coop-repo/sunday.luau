-- Sundays Off. A self-contained rehearsal at the paper counter.
-- No vehicle, clothing, ownership, XP, reputation or wallet operations.
SuncoastSunday={}
local S=SuncoastSunday
local calls={
    {client="Sunrise Bakery",result="Clean return",pay=1500,staff="June Park",job="Runner",standard="Counter pickup",
     request="I start the ovens at five. Could you bring the spare key round before I open?",
     note="M. Vega • 16 Palm Ct • blue awning. The other envelope is her cousin’s.",
     promise="June delivers the spare and brings back a signed key tag.",proof="M. Vega signed for the spare.",
     fallback="Hold the key at Ellis’s counter for pickup.",
     picks={{"Match the key tag","M. Vera · 16 Palm Ct","M. Vega · 16 Palm Ct",2},{"Choose the handoff","Blue awning","Red loading dock",1}}},
    {client="Southside Credit Union",result="Verified stand-down",pay=600,staff="Omar Vélez",job="Records clerk",standard="Send by mail",
     request="Mari withdrew the order. We need the signed release in the right file before closing.",
     note="Order 14 May • Paid 16 May • Released 17 May. File the release at Records, not Collections.",
     promise="Omar files Mari’s confirmed release. Only dispatch can withdraw an order.",proof="Records stamped the release on 17 May.",
     fallback="Mail the release to Records with the next post.",
     picks={{"Choose the release","17 May","14 May",1},{"Choose the office","Collections","Records",2}}},
    {client="Pier Nine",result="Clean return",pay=1500,staff="Kit Tran",job="Relief driver",standard="Regular shuttle",
     request="We’ve got a ferry to catch. Can you take us to the step-free entrance?",
     note="Public ferry • Gate C, ramp level • 18:10. The island launch leaves from the stairs.",
     promise="Kit delivers the party to the ferry ramp and confirms by radio.",proof="Gate C confirmed the party boarded.",
     fallback="Reserve two places on the regular accessible shuttle.",
     picks={{"Choose the sailing","Island launch · 18:00","Public ferry · 18:10",2},{"Choose the entrance","Gate C · Ramp","Gate A · Stairs",1}}},
}
local projects={
    phone={name="Second phone line",cost=1200,detail="Two offers beside the fan. Compare the bakery and the pier on the practice desk."},
    bay={name="Covered inspection bay",cost=1200,detail="Two classics under cover. Help Ellis match a pair of swapped files."},
    save={name="Save for a branch",cost=0,detail="Pin Pier Nine and Citrus Junction. Keep the whole till toward a $4,800 yard."},
}
local methods={crew="Do it ourselves",hire="Hire relief",standard="Standard service"}
local function price(choice)
    local gross=if choice=="standard" then 400 else 600
    local wage=if choice=="hire" then 125 else 0
    return gross,wage,gross-wage
end
local function index(members,key)
    for i,m in members do if m.key==key then return i end end
    return nil
end
local function bookId(members,trial)
    local keys={}
    for _,m in members do table.insert(keys,m.key) end
    table.sort(keys)
    local id=if trial then "practice/" else "chapter/"
    for _,key in keys do id..=#key..":"..key end
    return id
end
local function book(members,trial)
    return {members=members,trial=trial,rev=0,entries={},votes={},till=0,pay=0,wages=0}
end
-- Fold only confirmed steps. Money and approved projects are always derived.
local function reduce(b,e)
    if type(e)~="table" or e.schema~=1 or b.closed or type(e.who)~="number" or not b.members[e.who] then return false end
    if e.kind=="file" then
        local i=#b.entries+1
        if e.call~=i or not calls[i] or not methods[e.choice] or not b.members[e.desk] or e.confirmed~=#b.members then return false end
        local c=calls[i]
        local gross,wage,net=price(e.choice)
        local label=if e.choice=="hire" then c.staff elseif e.choice=="crew" then "Crew" else c.standard
        table.insert(b.entries,{client=c.client,result=c.result,service=label,pay=c.pay,each=c.pay/#b.members,gross=gross,wage=wage,net=net,
            desk=b.members[e.desk].name,choice=e.choice,driver=b.members[if #b.members==2 then 3-e.desk else 1].name})
        b.lastDesk=e.desk
        b.till+=net;b.pay+=c.pay;b.wages+=wage
    elseif #b.entries==3 and e.kind=="propose" then
        if not projects[e.project] or b.project==e.project or projects[e.project].cost>b.till then return false end
        b.project=e.project;b.votes={}
    elseif #b.entries==3 and e.kind=="sign" then
        if not b.project or b.project~=e.project or b.votes[e.who] then return false end
        b.votes[e.who]=true
        if b.votes[1] and (#b.members==1 or b.votes[2]) then
            b.till-=projects[b.project].cost;b.closed=true
        end
    else return false end
    b.rev+=1
    return true
end
local function loadRecord(books,row,codec)
    local e=codec.decode(row.payload)
    local b=books[row.crew]
    if not b then
        if type(e)~="table" or type(e.members)~="table" or type(e.trial)~="boolean" or e.kind~="file" then return false end
        local n=0
        for i,m in e.members do
            if (i~=1 and i~=2) or type(m)~="table" or type(m.key)~="string" or m.key=="" or type(m.name)~="string" then return false end
            n+=1
        end
        if not e.members[1] or n<1 or (n==2 and e.members[1].key==e.members[2].key) or bookId(e.members,e.trial)~=row.crew then return false end
        b=book(e.members,e.trial);b.id=row.id;books[row.crew]=b
    elseif e.members~=nil or e.trial~=nil then return false end
    return b.rev+1==row.rev and reduce(b,e)
end
local schema="CREATE TABLE IF NOT EXISTS sunday_journal(id INTEGER PRIMARY KEY AUTOINCREMENT,crew TEXT NOT NULL,rev INTEGER NOT NULL,payload TEXT NOT NULL,UNIQUE(crew,rev))"
local selectRows="SELECT id,crew,rev,payload FROM sunday_journal WHERE id>? ORDER BY id LIMIT 32"
local insertRow="INSERT INTO sunday_journal(crew,rev,payload) VALUES(?,?,?)"
function S.new(api,field,contact,qualified,refresh)
    local self={}
    local books,pages,pending,issues={},{},{},{}
    local state="loading"
    local run
    local serial=0
    local epoch=tostring(os.time())
    local function bump() serial+=1 end
    local function stop(reason)
        state="review";print("Suncoast • Sunday ledger paused • "..reason);refresh()
    end
    local onReady
    function self.source(id)
        for _,b in books do if b.id==id then return b end end
    end
    function self.finished(key)
        local result={}
        if state=="ready" then
            for _,b in books do if b.closed and index(b.members,key) then table.insert(result,b) end end
            table.sort(result,function(a,b) return a.id<b.id end)
        end
        return result
    end
    local function read(after)
        api.db.all(selectRows,{after},function(rows,err)
            if err or type(rows)~="table" then return stop("history unavailable") end
            for _,row in rows do
                local ok,good=pcall(loadRecord,books,row,api.json)
                if not ok or not good or type(row.id)~="number" or row.id<=after or row.id%1~=0 then return stop("check saved shifts") end
                after=row.id
            end
            if #rows==32 then return read(after) end
            state="ready";bump();print("Suncoast • Sunday desk ready • paper accounts only");refresh()
            if onReady then onReady() end
        end)
    end
    function self.load(ready)
        onReady=ready
        api.db.transaction({schema},function(ok,err)
            if not ok or err then return stop("storage unavailable") end
            read(0)
        end)
    end
    local function write(id,b,e,callback)
        if pending[id] or issues[id] or (books[id] and books[id]~=b) then return false,"Refresh the signed book." end
        e.schema=1
        if b.rev==0 then e.members=b.members;e.trial=b.trial end
        local nextBook=Suncoast.copy(b)
        if not reduce(nextBook,e) then return false,"Check the latest signed terms." end
        local token={};pending[id]=token;bump()
        local function saved(rowId,err)
            if pending[id]~=token then return end
            pending[id]=nil
            if err or type(rowId)~="number" or rowId<1 or rowId%1~=0 then
                issues[id]=true
                print("Suncoast • Sunday entry unconfirmed. Read the journal before retrying.")
                callback(nil)
            else
                nextBook.id=b.id or rowId;books[id]=nextBook
                callback(nextBook)
            end
            bump();refresh()
        end
        local ok=pcall(function() api.db.insert(insertRow,{id,nextBook.rev,api.json.encode(e)},saved) end)
        if not ok then saved(nil,true) end
        return true
    end
    local function page(key,id,trial)
        pages[key]={id=id,trial=trial}
    end
    local function member(key) return run and index(run.b.members,key) end
    local function leave()
        local members=run.b.members
        run=nil;bump()
        -- The partner's board may have been idle longer than the normal watch window.
        for _,m in members do
            pages[m.key]=nil
            local p=field.live(m.key)
            if p then api.wake(p.id) end
        end
    end
    function self.busy() return run~=nil end
    function self.watching(key) return member(key)~=nil or pages[key]~=nil end
    function self.left(key)
        if not key then return end
        pages[key]=nil
        if member(key) then leave();refresh() end
    end
    function self.tick()
        if not run then return end
        if run.step=="invite" and api.now()-run.at>=90 then leave();refresh();return end
        for _,m in run.b.members do
            if not field.live(m.key) then leave();refresh();return end
        end
    end
    local function presented(b,p,step)
        local d={step=step,trial=b.trial,entries=Suncoast.copy(b.entries),pay=b.pay,each=b.pay/#b.members,
            till=b.till,wages=b.wages,count=#b.entries,crew={},closed=b.closed,project=b.project}
        for i,m in b.members do
            table.insert(d.crew,{name=m.name,me=m.key==p.key,signed=b.votes[i]==true})
        end
        if b.project then
            local t=projects[b.project]
            d.projectName=t.name;d.cost=t.cost;d.detail=t.detail
        end
        return d
    end
    local function listBooks(p)
        local results={}
        for id,b in books do
            if index(b.members,p.key) then table.insert(results,{id=id,b=b}) end
        end
        table.sort(results,function(a,b) return a.b.id>b.b.id end)
        return results
    end
    local function otherName(b,key)
        for _,m in b.members do if m.key~=key then return m.name end end
        return "Solo"
    end
    local function lobby(p,s,row,d)
        local trial=d.trial or not qualified(p.key)
        s.sunday={step="lobby",trial=trial,qualified=qualified(p.key)}
        s.objective=if not s.admin then "An admin can invite you. Your saved books are available here." elseif trial then "Try all three calls at any rank. Practice saves separately from Mari’s chapter." else "Mari left you the counter after White Glove. Choose a partner or work both sides."
        if state~="ready" then
            s.objective=if state=="loading" then "Opening the Sunday books…" else "Sunday storage needs review. Regular dispatch is still available."
        else
            if s.admin then
                if qualified(p.key) then row("sunMode",if trial then "Open Mari’s chapter" else "Use practice book") end
                for _,q in api.players() do
                    if q.zone==0 and q.key and q.key~=p.key and #s.actions<7 then
                        row("sun_"..contact(q),"Invite "..q.name,"primary")
                    end
                end
                row("sunSolo","Work both sides solo")
            end
            local items=listBooks(p)
            local offset=d.offset or 0
            for n=offset+1,math.min(#items,offset+4) do
                local b=items[n].b
                row("sunBook"..b.id,(if b.trial then "Practice" else "Sunday").." · "..otherName(b,p.key).." · "..#b.entries.."/3")
            end
            if #items>4 then row("sunMore",if offset+4>=#items then "First books" else "More books") end
        end
        row("sunExit","Back to dispatch")
    end
    local function ledger(p,s,row,d,b)
        local w=presented(b,p,if b.closed then "complete" elseif #b.entries==3 then "project" else "saved")
        s.sunday=w
        if d.compare then
            w.step="compare";w.compare=d.compare
            local old=b.entries[d.compare]
            s.objective="Compare "..old.client.." with another choice. Filed receipts stay as signed."
            w.options={}
            for _,method in {"crew","hire","standard"} do
                local _,_,net=price(method)
                table.insert(w.options,{name=methods[method],net=net,till=b.till+net-old.net,current=method==old.choice})
            end
            row("sunReturn","Return to signed book","primary")
        elseif not b.closed and #b.entries==3 then
            local i=index(b.members,p.key)
            s.objective=if not b.project then "Pick a trial project. Everyone signs the same proposal before the till changes."
                elseif b.votes[i] then "Your signature is saved. You can leave and play other calls. Changes clear all signatures."
                else "Review the price and vote. Changing the project clears every signature."
            if b.project and not b.votes[i] then row("sunSign","Sign · "..w.projectName.." · $"..w.cost,"primary") end
            for _,id in {"phone","bay","save"} do
                local item=projects[id]
                if b.project~=id and b.till>=item.cost then row("sunPlan_"..id,item.name.." · $"..item.cost) end
            end
        elseif b.closed then
            s.objective="Mari • Go on home. I’ll take next Sunday off."
            if b.project=="phone" then
                w.preview=if d.pick=="a" then "Bakery held for review. Pier Nine returns to the board." elseif d.pick=="b" then "Pier Nine held for review. The bakery returns to the board." else "Line 1 · Bakery, early key   /   Line 2 · Pier Nine, accessible ride"
                row("sunA","Preview bakery offer");row("sunB","Preview pier offer")
            elseif b.project=="bay" then
                w.preview=if d.pick=="a" then "Check the paint notes again. The jackets were switched." elseif d.pick=="b" then "Ellis • Correct. Blue 82 and cream 28. Both files are back with their cars." else "Blue coupe ends 82. Cream ends 28. File A says cream 82. File B says blue 28."
                row("sunA","Keep both files");row("sunB","Exchange file jackets")
            else
                w.preview=if d.pick=="a" then "Pier Nine · Waterfront booth beside the ferry landing." elseif d.pick=="b" then "Citrus Junction · Inland yard by the packing shed." else "Both sites pinned. Another $"..(4800-b.till).." on paper to reach the branch price."
                row("sunA","Scout Pier Nine on paper");row("sunB","Scout Citrus Junction")
            end
        else
            s.objective="Invite the same partner in the same mode to resume, or work solo for a one-person book."
        end
        if b.closed and not d.compare then row("yard","Vega family · Southside offers","primary") end
        if not d.compare then
            for i,e in b.entries do row("sunCompare"..i,"Compare · "..e.client) end
        end
        row("sunLobby","Other books");row("sunExit","Back to dispatch")
    end
    local function counter(p,s,row,i)
        local b=run.b
        local w=presented(b,p,run.step)
        s.sunday=w
        local desk=run.desk==i
        local driver=#b.members==1 or not desk
        for n,m in w.crew do
            m.role=if #b.members==1 then "Both roles" elseif n==run.desk then "Desk" else "Driver"
            m.signed=run.signed[n]==true
        end
        local c=calls[#b.entries+1]
        w.client=c.client;w.request=c.request;w.result=c.result;w.fee=c.pay;w.share=c.pay/#b.members
        w.staff=c.staff;w.job=c.job;w.standard=c.standard;w.promise=c.promise;w.fallback=c.fallback
        if run.step=="invite" then
            s.objective=if p.key==run.host then "Waiting for your partner. Invitation expires in 90 seconds." else "Join "..run.name.." at the counter? All pay, staff and purchases are simulated."
            if p.key~=run.host then row("sunAccept","Take the second seat","primary") end
            row("sunPause",if p.key==run.host then "Withdraw invitation" else "Decline invitation")
            return
        end
        if run.choice then
            w.method=run.choice;w.gross,w.wage,w.net=price(run.choice)
            w.service=if run.choice=="crew" then "Crew" elseif run.choice=="hire" then c.staff else c.standard
        end
        if desk or run.sent then w.note=c.note end
        if run.step=="offer" then
            s.objective=if desk then "Desk • Choose how to handle the request. The driver checks the handoff." else "Driver • Check the terms while the desk chooses a service."
            if desk then
                row("sunCrew","Do it ourselves · +$600","primary")
                row("sunHire","Hire "..c.staff.." · +$475")
                row("sunStandard",c.standard.." · +$400")
            end
            if #b.members==2 and p.key==run.host then row("sunSwap","Swap desk & driver") end
        elseif run.step=="task" then
            if run.choice=="crew" then
                local pick=c.picks[run.part]
                w.question=pick[1]
                s.objective=if driver then "Driver • "..pick[1]..". Use the desk note." else "Desk • Share the file with the driver by radio or voice."
                if desk and not driver and not run.sent then row("sunRadio","Radio the client note","primary") end
                if driver then row("sunA",pick[2]);row("sunB",pick[3]) end
            elseif run.choice=="hire" then
                w.note=c.proof
                s.objective=if driver then "Driver • Check the helper’s confirmation before approving the $125 wage." else "Waiting for the driver to check the helper’s report."
                if driver then row("sunProof","Verify "..c.staff.."’s report","primary") end
            else
                w.note=c.fallback
                s.objective=if driver then "Driver • Confirm the regular arrangement with the customer." else "Waiting for the driver to confirm standard service."
                if driver then row("sunProof","Confirm · "..c.standard,"primary") end
            end
            row("sunBack","Back · Change service")
        elseif run.step=="review" then
            w.note=if run.choice=="standard" then c.fallback else c.proof
            s.objective=if run.signed[i] then "Your copy is signed. Waiting for your partner." else "Check both amounts. The last signature saves this call."
            if not run.signed[i] then row("sunFile","Sign call "..(#b.entries+1).." of 3","primary") end
            row("sunBack","Back · Clear signatures")
        end
        row("sunPause","Leave counter · Keep filed calls")
    end
    function self.show(p,s,row)
        local i=member(p.key)
        local d=pages[p.key]
        if not i and not d and not run then return false end
        s.phase="board";s.page="sunday";s.stamp=epoch.."-sun-"..serial
        local id=if i then run.id elseif d then d.id else nil
        if run and not i then
            s.objective="A crew is using the counter. Check back when the clerk is free."
            s.sunday={step="busy"};return true
        end
        if id and (issues[id] or pending[id]) then
            s.sunday={step=if issues[id] then "reviewStorage" else "saving"}
            s.objective=if issues[id] then "Save not confirmed. Ask the host to review the Sunday journal. No retry." else "Filing one entry. Wait for the signed copy."
            row("sunExit","Back to dispatch")
        elseif i then
            counter(p,s,row,i)
        elseif id and books[id] and index(books[id].members,p.key) then
            ledger(p,s,row,d,books[id])
        else
            lobby(p,s,row,d)
        end
        return true
    end
    local function open(p,verb)
        if state~="ready" or not api.admin(p.id) or not field.safeFoot(p) then return false,"Host must stand still on foot in Free Roam." end
        local members={{name=p.name,key=p.key}}
        if verb~="sunSolo" then
            local q
            for _,candidate in api.players() do
                if candidate.key and "sun_"..contact(candidate)==verb then q=candidate;break end
            end
            if not q or p.key==q.key or not field.safeFoot(q) then return false,"Partner must stand still on foot in Free Roam." end
            table.insert(members,{name=q.name,key=q.key})
        end
        local trial=pages[p.key].trial==true or not qualified(p.key)
        local id=bookId(members,trial)
        if pending[id] or issues[id] then return false,"Check the status of the last save with the host." end
        local b=books[id] or book(members,trial)
        if #b.entries==3 then page(p.key,id,trial);bump();return true end
        local nextDesk=if #members==2 and b.lastDesk then 3-b.lastDesk else 1
        run={id=id,b=b,host=p.key,name=p.name,at=api.now(),desk=nextDesk,
            step=if #members==2 then "invite" else "offer",signed={}}
        for _,m in members do pages[m.key]=nil end
        bump();refresh()
        return true
    end
    local function actOnCall(p,verb)
        local a=run;local b=a.b;local id=a.id;local i=index(b.members,p.key)
        local num=#b.entries+1
        if verb=="sunAccept" then
            if api.now()-a.at>=90 or not field.safeFoot(p) or not field.safeFoot(field.live(a.host)) then return false,"Invitation expired or crew unavailable." end
            a.step="offer"
        elseif verb=="sunSwap" then a.desk=3-a.desk
        elseif verb=="sunCrew" or verb=="sunHire" or verb=="sunStandard" then
            a.choice=if verb=="sunCrew" then "crew" elseif verb=="sunHire" then "hire" else "standard"
            a.part=1;a.step="task"
        elseif verb=="sunRadio" then a.sent=true
        elseif verb=="sunBack" then
            a.step="offer";a.signed={};a.choice=nil;a.sent=nil
        elseif verb=="sunProof" then a.step="review"
        elseif verb=="sunA" or verb=="sunB" then
            if calls[num].picks[a.part][4]~=(if verb=="sunA" then 1 else 2) then return false,"That does not match the client note. Check with the desk." end
            a.part+=1
            if a.part>2 then a.step="review" end
        elseif verb=="sunFile" then
            for _,m in b.members do if not field.live(m.key) then return false,"Wait for your partner." end end
            a.signed[i]=true
            if #b.members==1 or (a.signed[1] and a.signed[2]) then
                return write(id,b,{kind="file",call=num,choice=a.choice,who=i,desk=a.desk,confirmed=#b.members},function(nextBook)
                    if run~=a then return end
                    if not nextBook or num==3 then
                        for _,m in b.members do page(m.key,id,b.trial) end
                        run=nil
                    else
                        a.b=nextBook;a.signed={};a.choice=nil;a.sent=nil;a.step="offer"
                        if #b.members==2 then a.desk=3-a.desk end
                    end
                end)
            end
        else return false,"Refresh the counter." end
        bump();return true
    end
    function self.act(p,verb)
        -- The shift adapter has checked the current stamp and per-player action list.
        if verb=="sunExit" or verb=="sunPause" then
            if member(p.key) then leave() else pages[p.key]=nil;bump() end
            refresh();return true
        end
        if member(p.key) then return actOnCall(p,verb) end
        local d=pages[p.key]
        if verb=="sunday" or verb=="sunLobby" then page(p.key,nil,not qualified(p.key))
        elseif verb=="sunMore" then
            local n=(d.offset or 0)+4;d.offset=if n>=#listBooks(p) then 0 else n
        elseif verb=="sunMode" then d.trial=not d.trial
        elseif verb=="sunSolo" or string.sub(verb,1,4)=="sun_" then return open(p,verb)
        elseif string.sub(verb,1,7)=="sunBook" then
            for _,item in listBooks(p) do
                if "sunBook"..item.b.id==verb then page(p.key,item.id,item.b.trial);break end
            end
        elseif verb=="sunReturn" then d.compare=nil
        elseif string.sub(verb,1,10)=="sunCompare" then d.compare=tonumber(string.sub(verb,11))
        elseif verb=="sunA" or verb=="sunB" then d.pick=if verb=="sunA" then "a" else "b"
        elseif verb=="sunSign" or string.sub(verb,1,8)=="sunPlan_" then
            local b=books[d.id]
            local e={who=index(b.members,p.key)}
            if verb=="sunSign" then e.kind="sign";e.project=b.project
            else e.kind="propose";e.project=string.sub(verb,9) end
            return write(d.id,b,e,function() end)
        else return false,"Refresh your Sunday book." end
        bump();return true
    end
    return self
end
