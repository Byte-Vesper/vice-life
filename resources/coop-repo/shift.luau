-- Order 001. The field controller is the sole custodian of physical vehicles.
-- Only completed, simulated receipts and a verified lot can survive a reload.
SuncoastShift={}
function SuncoastShift.new(api,field)
    local self={ready=false,latest={}}
    local epoch=tostring(os.time())
    local contacts,sequence={},0
    local function contact(p)
        local old=contacts[p.id]
        if not old or old.key~=p.key then
            sequence+=1
            contacts[p.id]={key=p.key,id="pair_"..p.id.."_"..sequence}
        end
        return contacts[p.id].id
    end
    local function available()
        local r=field.run
        return not r or ((r.stage=="released" or r.stage=="closed") and
            (not r.job or r.job.phase=="complete" or r.job.phase=="cancelled"))
    end
    local function current(p)
        local r=field.run
        if r and r.job and field.member(p.key) then return r,r.job end
    end
    local function host(p,r) return p.key==r.host and api.admin(p.id) end
    local function stamp(r)
        if not r then return epoch.."-board-"..field.serial end
        return epoch.."-"..r.serial.."-"..r.revision.."-"..r.job.phase
    end
    local function tell(p,line) api.say(p.id,line) end
    local function radio(r,line)
        r.job.last=line
        for _,m in r.members do local p=field.live(m.key);if p then tell(p,line) end end
    end
    local function credit(j,key,label)
        local list=j.credits[key] or {}
        if not table.find(list,label) then table.insert(list,label) end
        j.credits[key]=list
    end
    local function change(r,phase,line)
        r.job.phase=phase
        radio(r,line)
    end
    local function review(r,line)
        if r.job.phase=="review" then return end
        r.stage="needs review";r.holding=false;r.holdAt=nil;r.emptySince=nil
        r.warning=line
        change(r,"review",line)
        print("Suncoast 0.3 review • order "..r.serial.." • object "..tostring(r.object or "unconfirmed"))
    end
    local function cancelDraft(r,line)
        r.stage="closed";r.ready={}
        change(r,"cancelled",line)
    end
    local function seconds(t) return math.floor(math.max(0,t)) end
    local function publicReceipt(rec)
        if not rec then return nil end
        local shares={}
        for i,x in rec.shares do
            shares[i]={name=x.name,amount=x.amount,role=x.role,credits=x.credits}
        end
        return {id=rec.id,simulated=true,base=rec.base,rush=rec.rush,total=rec.total,shares=shares,
            seconds=rec.seconds,search=rec.search,route=rec.route,swaps=rec.swaps,hints=rec.hints}
    end
    function self.remember(rec)
        for _,x in rec.shares do self.latest[x.key]=rec end
    end
    local function finish(r)
        local j=r.job
        local elapsed=math.max(0,j.arrival-j.picked)
        local bonus=if elapsed<=300 then 150 else 0
        local rec={schema=1,simulated=true,base=1250,rush=bonus,total=1250+bonus,seconds=math.ceil(elapsed),
            search=seconds(j.found-j.started),route=j.route or "Unpinned",swaps=j.swaps,hints=j.hints,
            host=r.host,lot={target=r.target,bay=r.bay,turn=j.turn}}
        rec.shares=Suncoast.shares(rec.total,r.members,r.serial)
        for i,share in rec.shares do
            share.role=r.members[i].role
            share.credits=j.credits[share.key] or {}
        end
        change(r,"filing","Ellis • Car released. Filing one simulated receipt for the crew.")
        api.file(rec,function(id,err)
            if field.run~=r or j.phase~="filing" then return end
            if type(id)~="number" or err then
                review(r,"Receipt storage unconfirmed. The car is gone. Ask the host to review storage. No retry or payment.")
            else
                rec.id=id;self.remember(rec)
                change(r,"complete","Ellis • Signed slip #"..id.." · $"..rec.total.." simulated crew fee · $"..rec.shares[1].amount.." each. Open the board for credits.")
            end
            self.publish()
        end)
    end
    function self.snapshot(p)
        local r,j=current(p)
        local s={phase="board",stamp=stamp(nil),actions={},simulated=true,admin=api.admin(p.id)}
        local function row(id,label,style)
            table.insert(s.actions,{id=id,label=label,style=style or "normal"})
        end
        if not self.ready then s.objective="The receipt desk is starting up. Refresh in a moment.";return s end
        if p.zone~=0 then s.objective="Join Free Roam to take a recovery call.";return s end
        if available() then
            local rec=self.latest[p.key]
            if rec then s.receipt=publicReceipt(rec) end
            if j and j.phase=="complete" then s.phase="complete";s.last=j.last end
            if j and j.phase=="cancelled" then s.last=j.last end
            s.objective=if s.admin then "Choose a partner or take the call solo. Start on foot." else "Stand still on foot. The host can invite you from this board."
            if s.admin then
                for _,q in api.players() do
                    if q.key~=p.key and q.zone==0 and #s.actions<8 then
                        row(contact(q),"Invite "..q.name,"primary")
                    end
                end
                row("solo","Take call solo")
            end
            return s
        end
        if not j then s.objective="The yard is busy. Finish the open field test or wait for this crew to return.";return s end
        local lead=host(p,r)
        local me=field.member(p.key)
        local now=api.now()
        s.stamp=stamp(r);s.phase=j.phase;s.number=r.serial;s.revision=r.revision;s.lead=lead
        s.role=me.role;s.last=j.last;s.members={};s.object=r.object
        local allReady=true
        for i,m in r.members do
            local ok=r.ready[m.key]==r.revision and field.live(m.key)~=nil
            if not ok then allReady=false end
            s.members[i]={name=m.name,role=m.role,ready=ok,me=m.key==p.key}
        end
        local phase=j.phase
        if phase=="review" then s.objective=r.warning or "Stop. Admin review required.";return s end
        if phase=="filing" then s.objective="Filing the crew receipt. Leave the bay clear.";return s end
        if phase=="invite" then
            s.objective=if lead then "Waiting for your partner to accept." else r.members[1].name.." invited you to Two of a Kind."
            if not lead then row("accept","Join this crew","primary") end
            row("decline",if lead then "Withdraw invitation" else "Decline invitation","danger")
            return s
        end
        s.target=r.target;s.bay=r.bay;s.turn=j.turn
        if phase=="survey" then
            local both=r.target and r.bay
            if not both then
                s.objective=if not r.target then "Host • Stand on a clear spawn spot and face the way the car should point." else "Host • Walk 15–80 m to a clear bay and mark the return."
            elseif not allReady then
                s.objective="Both check the lot and approve on foot. Stand at blue for dispatch."
            else s.objective="Stand still at blue. Host dispatches one car when the red spot is clear." end
            if both and r.ready[p.key]~=r.revision then row("ready","Approve terms v"..r.revision,"primary") end
            if allReady and lead then row("dispatch","Dispatch one Dominator","primary") end
            if lead then
                local prev=self.latest[p.key]
                if not r.target and prev and prev.host==p.key and prev.lot then row("reuse","Use last completed lot") end
                row("target",if r.target then "Move pickup here" else "Mark pickup here",if not r.target then "primary" else nil)
                if r.target then row("bay",if r.bay then "Move return bay here" else "Mark return bay here",if not r.bay then "primary" else nil) end
                if both then row("turn",if j.turn then "Move wide turn here" else "Mark optional wide turn") end
                if #r.members==2 then row("swap","Swap starting roles") end
            end
            if r.target then row("check","Check pickup clearance") end
        elseif phase=="search" then
            s.bay=nil;s.turn=nil;s.cleared=j.cleared;s.pinned=j.pinned;s.hint=j.hints>0
            s.objective=if j.cleared then "Lead A cleared. Check the car at red on foot." elseif me.role=="spotter" then "Spotter • Compare the sightings with order 27. Pin a lead." else "Driver • Find the reported car at red. Check the file before entry."
            if not j.cleared then row("photo","Read painted-plane report") end
            row("pin","Pin rear lot for both");row("inspect","Check plate on foot","primary")
            if not s.hint then row("hint","Ask Mari for a hint") end
        elseif phase=="identified" then
            s.turn=nil
            s.objective="Match confirmed • Read Ellis’s note and sign beside the parked car."
            row("pickup","Sign pickup & start clock","primary")
        elseif phase=="returning" then
            s.target=nil;s.route=j.route;s.turn=if j.route=="Wide" and not j.passed then j.turn else nil
            s.elapsed=seconds(now-j.picked);s.hold=if r.holdAt then seconds(now-r.holdAt) else 0
            s.rush=(r.holdAt or now)-j.picked<=300
            s.objective=if r.holdAt then "Hold still at blue • "..math.min(4,s.hold).." / 4 s"
                elseif j.wrong then "Wrong car at blue. Bring the assigned Dominator."
                elseif s.turn then "Wide turn pinned. Follow the bend or go straight to blue."
                else "Drive the assigned car to blue. Park inside for four seconds."
            row("direct","Pin direct return")
            row("wide",if j.turn then "Pin wide turn" else "Recommend wide approach")
        elseif phase=="returned" or phase=="clearing" then
            s.target=nil;s.turn=nil
            local parked=field.exact()
            if parked then
                s.nearby=field.safeFoot(p) and field.distance(p.pos,parked.pos)<=20
                s.clear=if r.emptySince then math.min(3,seconds(now-r.emptySince)) else 0
                s.together=true
                for _,m in r.members do
                    local q=field.live(m.key)
                    if not field.safeFoot(q) or field.distance(q.pos,parked.pos)>20 then s.together=false end
                end
            end
            if phase=="returned" then
                s.elapsed=math.ceil(j.arrival-j.picked);s.rush=j.arrival-j.picked<=300
                s.objective="Arrival recorded. Everyone exit and stand within 20 m for three seconds."
            else
                s.bay=nil;s.parked=parked and parked.pos;s.objective="Cancelled. Park and exit. Stand within 20 m for three seconds."
            end
            if s.together and s.clear==3 then s.objective="Crew clear. Host can release the empty car." end
            if lead then row("release",if phase=="returned" then "Release empty car & file" else "Release empty car","primary") end
        end
        if phase~="clearing" and phase~="returned" then row("cancel","Cancel call for free","danger") end
        return s
    end
    function self.publish()
        for _,p in api.players() do
            if field.member(p.key) or api.watching(p.id) then api.send(p.id,self.snapshot(p)) end
        end
    end
    local function helper(r)
        r.job.hints+=1
        radio(r,"Mari • Read the last two digits in order. Painted plane ends 72. Walk up to the rear-lot car at red and check its slip.")
    end
    local function draft(p,action)
        local partner
        if action~="solo" then
            for _,q in api.players() do if contact(q)==action then partner=q end end
            if not partner then return false,"That player left. Refresh the board." end
        end
        local ok,why=field.act(p.id,{"open",if partner then tostring(partner.id) else ""})
        if not ok then return false,why end
        local r=field.run
        r.members[1].role="driver"
        r.job={phase="survey",created=api.now(),swaps=0,hints=0,credits={}}
        if partner then
            r.members[2].role="spotter"
            change(r,"invite",p.name.." invited "..partner.name.." • Open /recovery or F3 to answer within 90 seconds.")
        else radio(r,"Mari • Mark a clear pickup and a nearby bay. Simulated solo fee $1,250 plus $150 by five minutes. Free cancellation.") end
        return true
    end
    local function operate(p,r,j,action)
        local function call(verb) return field.act(p.id,{verb,tostring(r.serial),tostring(r.revision)}) end
        local now=api.now()
        if action=="accept" then
            if now-j.created>=90 or not field.live(r.host) then return false,"The invitation expired." end
            if not field.safeFoot(p) then return false,"Stand still on foot before joining." end
            change(r,"survey","Mari • Host marks pickup and bay. Each gets a simulated $625, or $700 by five minutes. Free cancellation. Approve separately.")
        elseif action=="decline" then cancelDraft(r,"Invitation closed. No fee.")
        elseif action=="cancel" then
            if not r.object then cancelDraft(r,"Call cancelled. No fee.")
            else
                r.holding=false;r.holdAt=nil
                change(r,"clearing","Stand down. Park and exit. The host can release the empty car once everyone is on foot nearby.")
            end
        elseif action=="swap" then
            r.members[1].role,r.members[2].role=r.members[2].role,r.members[1].role
            j.swaps+=1;field.revise();radio(r,"Starting roles swapped. Review and approve the revised terms.")
        elseif action=="target" or action=="bay" then
            local ok,why=call(action);if not ok then return false,why end
            j.turn=nil
            radio(r,if action=="target" then "Red pickup marked. Check the ground on both screens." else "Blue bay marked. Both review the fee and approve. Stand at blue.")
        elseif action=="turn" then
            if not field.safeFoot(p) or field.distance(p.pos,r.target)<10 or field.distance(p.pos,r.bay)<10 or field.distance(p.pos,r.bay)>250 then
                return false,"Stand still on foot at a clear bend, 10 m from both markers and within 250 m of blue."
            end
            j.turn={x=p.pos.x,y=p.pos.y,z=p.pos.z}
            field.revise();radio(r,"Dani • Wide turn added. Review the revised route and terms.")
        elseif action=="reuse" then
            local lot=self.latest[p.key].lot
            if not field.safeFoot(p) or field.distance(p.pos,lot.target)>100 then return false,"Stand on foot within 100 m of your last successful lot." end
            r.target=Suncoast.copy(lot.target);r.bay=Suncoast.copy(lot.bay);j.turn=Suncoast.copy(lot.turn)
            field.revise();radio(r,"Previous lot restored. Check it again in both games before approving.")
        elseif action=="check" then
            local ok,why=call("check");return ok,why
        elseif action=="ready" then
            local ok,why=call("ready");if not ok then return false,why end
            radio(r,p.name.." approved the current fee, roles and lot.")
        elseif action=="dispatch" then
            local ok,why=call("spawn")
            if not ok then
                if r.stage=="needs review" then review(r,"Unconfirmed spawn. Stop here. No replacement. Ask the host to review.") end
                return false,why
            end
            j.started=now
            change(r,"search","Mari • One Dominator assigned. Check both screens for duplicates. Use the report cards for plate digits. No passengers on this run.")
        elseif action=="hint" then helper(r)
        elseif action=="photo" then
            j.cleared=true;credit(j,p.key,"Cleared plate 72")
            radio(r,p.name.." cleared the painted-plane sighting. Plate 72 is reversed. Leave that car alone.")
        elseif action=="pin" then
            j.pinned=true;credit(j,p.key,"Pinned the rear lot")
            radio(r,p.name.." pinned the rear lot at red. Approach on foot.")
        elseif action=="inspect" or action=="pickup" then
            local o=field.exact()
            if not o or o.riders~=0 or type(o.quiet)~="number" or o.quiet>2 or not field.safeFoot(p) or field.distance(p.pos,o.pos)>8 then
                return false,"Stand still on foot within 8 m of the empty assigned car. Wait for a fresh vehicle report."
            end
            if action=="inspect" then
                local ok,why=call("inspect");if not ok then return false,why end
                j.found=now;credit(j,p.key,"Matched plate 27")
                change(r,"identified","Ellis • File ends 27. Left door was dented already. Read the sheet before signing. Condition scoring is off.")
            else
                local ok,why=call("intake");if not ok then return false,why end
                j.picked=now;credit(j,p.key,"Signed for pickup")
                change(r,"returning","Dani • Five minutes from now. One driver only. Partner, call the route and meet at blue. Park for four seconds.")
            end
        elseif action=="direct" or action=="wide" then
            j.route=if action=="wide" then "Wide" else "Direct"
            j.passed=false;credit(j,p.key,"Called the route")
            radio(r,p.name..(if action=="direct" then " pinned a direct run to blue." elseif j.turn then " marked the wide turn, then blue." else " recommends a wide approach to blue. No intermediate turn surveyed."))
        elseif action=="release" then
            local delivered=j.phase=="returned"
            if delivered then
                local o=field.exact()
                if not o or field.distance(o.pos,r.bay)>4 then return false,"The car left the bay. Wait for a new parking hold." end
            end
            local ok,why=call("release");if not ok then return false,why end
            if delivered then
                credit(j,r.holdOwner,"Delivered the Dominator")
                finish(r)
            else change(r,"cancelled","Car released. Call cancelled. No payment.") end
        else return false,"Reopen the dispatch board." end
        return true
    end
    function self.act(p,verb,token)
        if not p or not p.key or p.zone~=0 or not self.ready or type(verb)~="string" or #verb>48 then return false,"Use the board in Free Roam." end
        local s=self.snapshot(p)
        if token~=s.stamp then return false,"The call changed. Review the current board." end
        local allowed=false
        for _,a in s.actions do if a.id==verb then allowed=true;break end end
        if not allowed then return false,"That action is unavailable. Check your role and current objective." end
        if available() then return draft(p,verb) end
        local r,j=current(p)
        return operate(p,r,j,verb)
    end
    function self.left(p)
        if p.id then contacts[p.id]=nil end
        local r,j=current(p)
        if not j or available() or j.phase=="filing" or j.phase=="review" then return end
        if r.stage=="survey" then
            cancelDraft(r,"Crew left before dispatch. Draft withdrawn at no cost. Start a fresh offer together.")
        else
            field.left(p.key)
            review(r,r.warning or "Crew disconnected. Stop here. Stay out of the car. Admin review required.")
        end
        self.publish()
    end
    function self.tick(now)
        local r=field.run
        if not r or not r.job or available() then return end
        local j=r.job
        if j.phase=="filing" or j.phase=="review" then return end
        if r.stage=="needs review" then
            review(r,r.warning or "The assigned car is unavailable. Stay out. Admin review required.")
        elseif r.stage=="survey" then
            for _,m in r.members do
                if not field.live(m.key) then self.left(m);return end
            end
            if j.phase=="invite" and now-j.created>=90 then cancelDraft(r,"Invitation expired. No car was requested.")
            else return end
        elseif j.phase=="search" and now-j.started>=90 and j.hints==0 then helper(r)
        elseif j.phase=="returning" then
            local o=field.exact()
            j.wrong=false
            for _,m in r.members do
                local q=field.live(m.key)
                if q and q.car and q.car.driver and q.car.object~=r.object and field.distance(q.pos,r.bay)<=4 then j.wrong=true end
            end
            if j.route=="Wide" and j.turn and o and field.distance(o.pos,j.turn)<9 then j.passed=true end
            if r.stage=="returned" then
                j.arrival=r.holdAt
                change(r,"returned","Ellis • Time recorded at the start of the stop. Step out and stay near the car. Host signs off after three clear seconds.")
            end
        elseif j.phase=="returned" then
            local o=field.exact()
            if o and field.distance(o.pos,r.bay)>4 then
                r.stage="live";r.holding=true;r.holdAt=nil;r.holdSample=nil;r.holdOwner=nil
                j.arrival=nil;change(r,"returning","The car left the bay. Park it inside blue for a fresh four seconds.")
            end
        elseif j.phase=="clearing" then
            -- Refresh the location and the three-second clearance count.
        else return end
        self.publish()
    end
    return self
end
