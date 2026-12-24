-- Orders 001–006. The field controller is the sole custodian of physical vehicles.
-- Only completed, simulated receipts and a verified lot can survive a reload.
SuncoastShift={}
function SuncoastShift.new(api,field)
    local self={ready=false,latest={}}
    local lockers,desks={},{}
    local practiceRuns={} -- Session-only rotation, never part of the signed ledger.
    local titles={"Two of a Kind","The Lunch Box","Paid in Full","Last Stop","White Glove","The Last Key"}
    local D=SuncoastDispatch
    local S=SuncoastSightings
    local C=SuncoastNext
    local L=SuncoastLastStop
    local V=SuncoastValet
    local N=SuncoastNight
    local T=SuncoastTransfer
    local function points(key)
        return if lockers[key] then lockers[key].rep else 0
    end
    local function contractor(key) return points(key)>=500 end
    local function specialist(key) return points(key)>=1500 end
    local function professional(key) return points(key)>=3500 end
    local function elite(key) return points(key)>=7500 end
    local function desk(key)
        if not desks[key] then desks[key]={order=1,page="calls",serial=0} end
        return desks[key]
    end
    local function browse(key,page,order)
        local d=desk(key)
        d.transfer=nil;d.page=page;d.order=order or d.order;d.serial+=1
    end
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
    local sunday=SuncoastSunday.new(api,field,contact,function(key)
        return professional(key) and lockers[key].firstValet~=nil
    end,function() self.publish() end)
    self.sunday=sunday
    local owners=SuncoastOwners.new(api,sunday,function(key)
        return elite(key) and lockers[key].firstKey~=nil
    end,contact,function() self.publish() end)
    self.owners=owners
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
        return epoch.."-"..r.serial.."-"..r.revision.."-"..r.job.phase.."-"..(r.job.round or 0)..(if r.job.serviced then "-filled" else "").."/"..(r.job.serviceSeq or 0)..(if r.job.signalSeq then "/lead"..r.job.signalSeq else "")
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
        print("Suncoast 0.9 review • order "..r.serial.." • object "..tostring(r.object or "unconfirmed"))
    end
    local function cancelDraft(r,line)
        r.stage="closed";r.ready={}
        if r.job.nextInvite and r.job.phase=="invite" then
            for _,m in r.members do
                local last=self.latest[m.key]
                if last and field.live(m.key) then browse(m.key,"receipt",last.order) end
            end
        end
        change(r,"cancelled",line)
    end
    local function seconds(t) return math.floor(math.max(0,t)) end
    local function publicReceipt(rec)
        if not rec then return nil end
        local shares={}
        for i,x in rec.shares do
            shares[i]={name=x.name,amount=x.amount,role=x.role,credits=x.credits,rep=x.rep}
        end
        return {id=rec.id,vehicle=rec.vehicle,transfer=rec.transfer,night=rec.night,valet=rec.valet,trail=rec.trail,proof=rec.proof,bend=rec.bend,order=rec.order or 1,favor=rec.favor==true,simulated=true,base=rec.base,rush=rec.rush,total=rec.total,shares=shares,
            seconds=rec.seconds,search=rec.search,route=rec.route,swaps=rec.swaps,hints=rec.hints}
    end
    function self.remember(rec)
        -- Load committed rows oldest first. One keepsake, even after replays.
        for _,x in rec.shares do
            local l=lockers[x.key] or {recent={},returns=0,standdowns=0,rep=0,latest={}}
            local bucket=if rec.order==6 then "night" elseif rec.order==5 then "valet" elseif rec.order==3 then "desk" elseif rec.order==4 then "trail" else "yard"
            local seq=rec.seq or rec.id
            if seq>(l.latest[bucket] or 0) then
                l.latest[bucket]=seq
                x.rep=D.award(rec.order,l.rep)
                l.rep+=x.rep
                if rec.order==3 then
                    l.standdowns+=1;l.firstDesk=l.firstDesk or rec.id
                else
                    l.returns+=1
                    if rec.order==6 then
                        l.nights=(l.nights or 0)+1
                        l.firstKey=l.firstKey or rec.id
                    end
                    if rec.order==5 then
                        l.valets=(l.valets or 0)+1;l.firstValet=l.firstValet or rec.id
                    end
                    if rec.order==4 then
                        l.trails=(l.trails or 0)+1
                        l.firstTrail=l.firstTrail or rec.id
                        if rec.host==x.key then l.lastSurvey=rec.survey end
                    end
                    if rec.bend then l.bend=l.bend or rec.id end
                    if rec.host==x.key and rec.lot then l.lot=rec.lot end
                end
                if rec.order==2 and rec.favor then l.drawing=l.drawing or rec.id end
                if rec.order~=3 and #rec.shares==2 then
                    if x.role=="driver" then l.driver=true elseif x.role=="spotter" then l.spotter=true end
                end
                table.insert(l.recent,1,rec)
                if #l.recent>3 then table.remove(l.recent) end
                lockers[x.key]=l;self.latest[x.key]=rec
            end
        end
    end
    local function finish(r,now)
        local j=r.job
        local rec={schema=1,vehicle=field.vehicle(r),order=j.order,simulated=true,swaps=j.swaps,hints=j.hints,host=r.host}
        if j.order==3 then
            rec.schema=2;rec.resolution="standdown";rec.file=j.file;rec.proof=D.proof(j.file)
            rec.base=600;rec.total=600;rec.rush=0;rec.seconds=seconds(now-j.started);rec.search=rec.seconds
        else
            local elapsed=math.max(0,j.arrival-j.picked)
            rec.base=1250;rec.rush=if elapsed<=300 then 150 else 0
            rec.total=rec.base+rec.rush;rec.seconds=math.ceil(elapsed)
            rec.favor=j.box~=nil;rec.bend=j.bend==true
            rec.search=seconds(j.found-j.started);rec.route=j.route or "Unpinned"
            if j.transfer then rec.transfer=j.transfer.name
            else rec.lot={target=r.target,bay=r.bay,turn=j.turn} end
            if j.order==4 then
                rec.schema=3;rec.file=j.index;rec.trail=L.proof(j.index,j.round)
                rec.survey={a=j.stopA,b=j.stopB,bay=r.bay}
            elseif j.order==5 then
                rec.schema=4;rec.file=j.file;rec.valet=V.proof(j.file)
                rec.arch=j.passed==true
            elseif j.order==6 then
                rec.schema=5;rec.file=j.file;rec.night=N.proof(j.file);rec.checkpoint=j.passed==true
            end
        end
        rec.shares=Suncoast.shares(rec.total,r.members,r.serial)
        for i,share in rec.shares do
            share.role=r.members[i].role
            share.credits=j.credits[share.key] or {}
        end
        change(r,"filing",if j.order==3 then "Mari • Filing the stand-down. Leave all vehicles untouched." else "Ellis • Car released. Filing one simulated receipt for the crew.")
        api.file(rec,function(id,err)
            if field.run~=r or j.phase~="filing" then return end
            if type(id)~="number" or id<=0 or id%1~=0 or err then
                review(r,"Receipt storage unconfirmed. Ask the host to review storage. No retry or payment.")
            else
                if j.order==3 then r.stage="closed";rec.id="D-"..id;rec.seq=id
                elseif j.order==6 then rec.id="K-"..id;rec.seq=id
                elseif j.order==5 then rec.id="P-"..id;rec.seq=id
                elseif j.order==4 then rec.id="S-"..id;rec.seq=id
                else rec.id=id end
                self.remember(rec)
                for _,m in r.members do browse(m.key,"receipt",j.order) end
                change(r,"complete",(if j.order==3 then "Mari • Stand-down #" else "Ellis • Signed slip #")..rec.id.." · $"..rec.total.." simulated crew fee · $"..rec.shares[1].amount.." each. Open the board for credits.")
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
        s.badge=D.badge(points(p.key))
        if available() then
            if sunday.show(p,s,row) then return s end
            if owners.show(p,s,row) then
                local q=s.yard.pier or s.yard.starling
                if q and (q.stage=="dock" or q.stage=="proof" or q.stage=="line" or q.stage=="choice") and field.safeFoot(p) then
                    local key=owners.deskPartner(p.key)
                    local other=key and field.live(key)
                    if field.safeFoot(other) and field.distance(p.pos,other.pos)<=4 then
                        q.partner=other.id
                        s.stamp..="-"..contact(other)
                    end
                end
                return s
            end
            local d=desk(p.key)
            local l=lockers[p.key]
            local rec=self.latest[p.key]
            s.order=d.order;s.stamp=s.stamp.."-"..d.serial
            s.returns=if l then l.returns else 0
            s.standdowns=if l then l.standdowns else 0
            s.firstDesk=l and l.firstDesk;s.bend=l and l.bend;s.firstTrail=l and l.firstTrail;s.trails=l and l.trails or 0
            s.firstValet=l and l.firstValet;s.valets=l and l.valets or 0
            s.firstKey=l and l.firstKey;s.nights=l and l.nights or 0
            s.walk=(d.order==5 and (not professional(p.key) or d.walk==true)) or (d.order==6 and (not elite(p.key) or d.practice==true))
            s.locked=(d.order==3 and not contractor(p.key)) or (d.order==4 and not specialist(p.key))
            s.award=if s.walk then 0 else D.award(d.order,points(p.key))
            s.drawing=l and l.drawing
            s.bothRoles=l and l.driver and l.spotter
            if d.page=="locker" then
                s.page="locker";s.history={}
                if l then for i,item in l.recent do s.history[i]=publicReceipt(item) end end
                s.objective=if l then "Your last three signed calls. Your wallet stays private." else "File your first return to hang a slip here."
                if s.firstKey then
                    for i=1,5 do row("again"..i,"Replay 00"..i.." · "..titles[i]) end
                end
                row("desk","Back to dispatch","primary")
                return s
            end
            if rec then s.receipt=publicReceipt(rec) end
            if d.page=="receipt" and rec then
                s.phase="complete";s.order=rec.order or 1
                if j and j.phase=="complete" then s.last=j.last end
                s.objective=if rec.order==6 then "Dani • Hang the key by your locker. The night desk is yours." elseif rec.order==3 then "Order withdrawn. The owner keeps the car." else "Handoff complete. Compare credits or take another call."
                if s.admin then
                    local q,order=C.partner(p,r,self.latest,field,owners,sunday)
                    if q then
                        s.nextPartner=true
                        row("next_"..contact(q),"Invite "..q.name.." · "..titles[order],"primary")
                        s.objective="Face "..q.name.." for "..titles[order].." or invite from this slip. Fresh approvals required."
                    end
                end
                if rec.transfer and s.admin then row("drive","Next transfer","primary") end
                row("desk",if rec.transfer then "Story calls" elseif s.nextPartner then "Browse calls" else "Another call",if rec.transfer or s.nextPartner then "normal" else "primary");row("locker","Crew locker")
                return s
            else
                if j and j.phase=="cancelled" then s.last=j.last end
                s.objective=if s.admin then "Choose a call, then invite a partner or go solo." else "Browse the calls. The host invites you. Either of you can propose changes before dispatch."
                row("sunday","Sundays Off · Mari’s desk")
                row("yard","Southside · Offers & owner’s desk")
                if d.transfer then
                    s.transfer=d.transfer
                    if s.admin and not d.transfer.roadside and (d.transfer.service or (field.canFill and T.stop(p.pos,d.transfer))) then
                        row("fuel",if d.transfer.service then "Go direct · Skip fuel stop" else "Add a fuel stop")
                    end
                    if s.admin and field.canFill and not d.transfer.service then
                        row("roadside",if d.transfer.roadside then "Switch to regular transfer" else "Take a roadside call")
                    end
                    s.objective=if d.transfer.roadside then "Mark a safe place for a stranded car. The second player handles the fuel." else "Stand where you want the car, facing the road. Leave 8 m clear around you."
                    row("story","Back to story calls")
                else
                    row("other",if d.order==1 then "View 002 · The Lunch Box" else "View 001 · Two of a Kind")
                    if d.order~=3 then row("third",if contractor(p.key) then "View 003 · Paid in Full" else "003 · Contractor preview") end
                    if d.order>=3 then row("second","View 002 · The Lunch Box") end
                    if d.order~=4 then row("fourth",if specialist(p.key) then "View 004 · Last Stop" else "004 · Specialist preview") end
                    if d.order~=5 then row("fifth",if professional(p.key) then "View 005 · White Glove" else "005 · Walk-through") end
                    if d.order~=6 then row("sixth",if elite(p.key) then "View 006 · The Last Key" else "006 · Night practice") end
                    if d.order==6 and s.admin and elite(p.key) then row("mode",if s.walk then "Switch to full recovery" else "Practise on foot") end
                    if d.order==5 and s.admin and professional(p.key) then row("mode",if s.walk then "Switch to full recovery" else "Practise on foot") end
                    if s.walk and d.order==6 then s.objective="Night practice. No car, slip, fee or rep. An Elite host can open the full shift."
                    elseif s.walk then s.objective="Walk-through only. No vehicle, fees, slip or rep. A Professional host can open the full call."
                    elseif s.locked and d.order==4 then s.objective="A Specialist can invite you. Earn "..(1500-s.badge.points).." more rep to host."
                    elseif s.locked then s.objective="A Contractor can invite you. Earn "..(500-s.badge.points).." more Suncoast rep to qualify yourself." end
                end
                row("locker","Crew locker · "..(s.returns+s.standdowns))
            end
            if s.admin and not s.locked then
                for _,q in api.players() do
                    if q.key~=p.key and q.zone==0 and #s.actions<11 then
                        row(contact(q),(if d.transfer then "Mark pickup + invite " else "Invite ")..q.name,"primary")
                    end
                end
                row("solo",if d.transfer then "Mark pickup · Solo" else "Take call solo")
            end
            if s.admin and not d.transfer then row("drive","Drive a transfer","primary") end
            return s
        end
        if not j then s.objective="The yard is busy. Finish the open field test or wait for this crew to return.";return s end
        local lead=host(p,r)
        local me=field.member(p.key)
        local now=api.now()
        s.stamp=stamp(r);s.phase=j.phase;s.number=r.serial;s.revision=r.revision;s.lead=lead
        s.walk=j.walk==true
        s.role=me.role;s.order=j.order;s.last=j.last;s.members={};s.object=r.object;s.award=if s.walk then 0 else D.award(j.order,points(p.key))
        local allReady=true
        for i,m in r.members do
            local ok=r.ready[m.key]==r.revision and field.live(m.key)~=nil
            if not ok then allReady=false end
            s.members[i]={name=m.name,role=m.role,ready=ok,me=m.key==p.key}
        end
        local phase=j.phase
        s.transfer=j.transfer
        s.vehicle=field.vehicle(r)
        if s.vehicle and me.role=="driver" then
            if r.stage=="live" and not j.before and not j.picked and j.phase~="clearing" then s.observe="before";s.scanAt=r.target
            elseif j.phase=="returned" and not j.after then s.observe="after" end
        end
        if phase=="review" then s.objective=r.warning or "Stop. Admin review required.";return s end
        if phase=="filing" then s.objective="Filing the crew receipt. Wait for confirmation.";return s end
        if j.transfer then
            T.view(s,r,p,field,row,lead,now)
            if phase=="invite" then
                local driver=field.live(r.host)
                s.inviter=driver and driver.id
            end
            SuncoastRoad.view(s,r,p,field,row,now)
            return s
        end
        if j.nextInvite and j.order<=2 and (phase=="invite" or phase=="survey") then
            s.nextCall=titles[j.order]
        end
        if phase=="invite" then
            local inviter=field.live(r.host)
            s.inviter=inviter and inviter.id;s.title=titles[j.order]
            s.objective=if lead then "Waiting for your partner to accept." else r.members[1].name.." invited you to "..titles[j.order].."."
            if not lead then row("accept","Join this crew","primary") end
            row("decline",if lead then "Withdraw invitation" else "Decline invitation","danger")
            return s
        end
        s.target=r.target;s.bay=r.bay;s.turn=j.turn
        if j.order==3 or j.order==4 then s.turn=nil end
        if j.order==4 and phase=="survey" then s.alternate=j.alternate end
        if j.order==6 and phase~="survey" and phase~="returning" and phase~="returned" and phase~="clearing" then
            N.view(s,p,r,row,field)
            if phase=="signal" and not j.walk then
                s.elapsed=seconds(now-j.picked);s.rush=now-j.picked<=300;s.route=j.via
            end
        elseif j.order==5 and phase~="survey" and phase~="returning" and phase~="returned" and phase~="clearing" then
            V.view(s,p,r,row,field)
        elseif j.order==4 and (phase=="radio" or phase=="relay" or phase=="predict" or phase=="watch" or phase=="parked" or phase=="search" or phase=="identified") then
            L.view(s,r,p,now,row,field)
        elseif phase=="evidence" or phase=="verify" or phase=="standdown" then
            D.view(s,p,r,row)
        elseif phase=="survey" then
            local both=r.target and r.bay and (j.order~=4 or j.alternate)
            if j.order==6 then
                both=both and V.lot(r.target,r.bay,j.turn,field.distance)
                s.objective=if not r.target then "Mark a clear pickup at red or reuse your last lot."
                    elseif not r.bay then "Mark the blue night desk 15–80 m from red."
                    elseif not both then "Mark a signal post off to one side. Add at least 15 m to the route."
                    elseif not allReady then "Check all three markers. Approve and meet on foot at blue."
                    else "Host • Take the night desk at blue."
            elseif j.order==5 then
                both=both and V.lot(r.target,r.bay,j.turn,field.distance)
                s.objective=if not r.target then "Mark the coupe’s parking space or reuse the last lot."
                    elseif not r.bay then "Mark the blue desk 15–80 m from red."
                    elseif not both then "Mark the wider exit off to one side. Add at least 15 m to the direct trip."
                    elseif not allReady then "Check all three markers. Both approve and meet on foot at blue."
                    else "Host • Open the appointment book at blue."
            elseif j.order==4 then
                s.objective=if not r.target then "Host • Mark a clear stop A or reuse the previous lot."
                    elseif not r.bay then "Host • Walk 15–80 m from A and mark the blue return bay."
                    elseif not j.alternate then "Host • Mark stop B, 15–80 m from blue and 20–90 m from A."
                    elseif not allReady then "Check both stops. Approve the route on foot, then meet at blue."
                    else "Host • Start the radio watch. No car spawns during the search."
            elseif j.order==3 then
                s.objective=if not both then "Host • Mark a red report site and a blue customer window 15–80 m apart, or reuse your last lot."
                    elseif not allReady then "Review the callout fee. Each person approves on foot. No car will spawn."
                    else "Host • Open the case on foot. Split the two checks, then call Mari."
            elseif not both then
                s.objective=if not r.target then "Host • Stand on a clear spawn spot and face the way the car should point." else "Host • Walk 15–80 m to a clear bay and mark the return."
            elseif not allReady then
                s.objective=if s.nextCall then s.nextCall.." · Check both spots. Approve at blue or swap roles. $625 each, +$75 fast, simulated."
                    else "Both check the lot and approve on foot. Stand at blue for dispatch."
            else s.objective="Stand still at blue. Host dispatches one car when the red spot is clear." end
            if both and r.ready[p.key]~=r.revision then row("ready","Approve terms v"..r.revision,"primary") end
            if allReady and lead and (j.order<5 or both) then row("dispatch",if j.order==6 then "Take the night desk" elseif j.order==5 then "Open appointment book" elseif j.order==3 then "Open case on foot" elseif j.order==4 then "Start radio watch" else "Dispatch one Dominator","primary") end
            if j.order<5 then
                row("switch",if j.order==1 then "Propose The Lunch Box" else "Propose Two of a Kind")
                if j.order~=3 and contractor(r.host) then row("propose3","Propose Paid in Full") end
                if j.order>=3 then row("propose2","Propose The Lunch Box") end
                if j.order~=4 and specialist(r.host) then row("propose4","Propose Last Stop") end
            end
            if lead then
                local prev=lockers[p.key]
                if not r.target and prev and prev.lot then row("reuse","Use last completed lot") end
                if j.order==4 and prev and prev.lastSurvey and not r.target then row("reusepair","Reuse both Last Stop sites") end
                row("target",if j.order==4 then "Mark stop A here" elseif j.order==3 then "Mark red report here" elseif r.target then "Move pickup here" else "Mark pickup here",if not r.target then "primary" else nil)
                if r.target then row("bay",if j.order==3 then "Mark blue window here" elseif r.bay then "Move return bay here" else "Mark return bay here",if not r.bay then "primary" else nil) end
                if j.order==4 and r.bay then row("alternate",if j.alternate then "Move stop B here" else "Mark stop B here","primary") end
                if j.order==6 and r.target and r.bay then row("turn",if j.turn then "Move signal post" else "Mark signal post here",if not both then "primary" else nil) end
                if j.order==5 and r.target and r.bay then row("turn",if j.turn then "Move service arch" else "Mark service arch here",if not both then "primary" else nil) end
                if both and j.order<3 then row("turn",if j.turn then "Move wide turn here" else "Mark optional wide turn") end
                if #r.members==2 then row("swap","Swap starting roles") end
            end
            if r.target and j.order<3 then row("check","Check pickup clearance") end
        elseif phase=="search" and j.order==2 then
            s.bay=nil;s.turn=nil
            s.objective="Walk up to the empty Dominator at red. Check file 46 before opening the back seat report."
            row("inspect","Check file 46 on foot","primary")
        elseif phase=="search" then
            S.view(s,r,me,row)
        elseif phase=="favor" then
            s.turn=nil;s.bay=nil;s.box=j.box;s.dent=j.dent;s.sticker=j.sticker
            s.objective=if j.box then "Face the car to log the old damage."
                elseif j.dent then "Face the car to return the matching box."
                else "Face the car. Return the box and log the old damage."
            if not j.box then
                row("turtle","Return turtle box");row("rocket","Return rocket box")
            end
            if not j.dent then
                row("door","Log door dent");row("bumper","Log bumper scrape")
            end
        elseif phase=="identified" then
            s.turn=nil;s.cleared=j.cleared;s.pinned=j.pinned
            s.objective="Match confirmed • Read Ellis’s note and sign beside the parked car."
            row("pickup","Sign pickup & start clock","primary")
        elseif phase=="returning" then
            s.target=nil;s.route=j.route;s.turn=if j.route=="Wide" and not j.passed then j.turn else nil
            s.elapsed=seconds(now-j.picked);s.hold=if r.holdAt then seconds(now-r.holdAt) else 0
            s.rush=(r.holdAt or now)-j.picked<=300
            s.objective=if r.holdAt then "Hold still at blue • "..math.min(4,s.hold).." / 4 s"
                elseif j.wrong then "Wrong car at blue. Bring the assigned car."
                elseif s.turn and j.order==5 then "Drive slowly through the service arch before parking at blue."
                elseif s.turn then "Wide turn pinned. Follow the bend or go straight to blue."
                else "Drive the assigned car to blue. Park inside for four seconds."
            if j.order<5 then row("direct","Pin direct return") end
            if j.order<4 then row("wide",if j.turn then "Pin wide turn" else "Recommend wide approach") end
            if not j.desk and (#r.members==2 or j.order==1) then row("intakedesk","Check in on foot at blue") end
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
        if phase~="clearing" and phase~="returned" and phase~="debrief" then row("cancel","Cancel call for free","danger") end
        return s
    end
    function self.publish()
        for _,p in api.players() do
            if field.member(p.key) or api.watching(p.id) or sunday.watching(p.key) or owners.watching(p.key) then api.send(p.id,self.snapshot(p)) end
        end
    end
    local function helper(r)
        r.job.hints+=1
        radio(r,"Mari • Read the last two digits in order. Painted plane ends 72. Walk up to the rear-lot car at red and check its slip.")
    end
    local function draft(p,action)
        local partner,nextOrder,invite
        if action:sub(1,5)=="next_" then
            local q,order=C.partner(p,field.run,self.latest,field,owners,sunday)
            if not q or "next_"..contact(q)~=action then return false,"That crew changed. Reopen dispatch." end
            nextOrder=order;invite=contact(q);action=invite
        end
        if action~="solo" then
            for _,q in api.players() do if contact(q)==action then partner=q end end
            if not partner then return false,"That player left. Refresh the board." end
        end
        local ok,why=field.act(p.id,{"open",if partner then tostring(partner.id) else "",dispatch=true})
        if not ok then return false,why end
        local r=field.run
        r.members[1].role="driver"
        local order=nextOrder or desk(p.key).order
        r.job={order=order,nextInvite=invite,phase="survey",created=api.now(),swaps=0,hints=0,credits={}}
        if order==6 then r.job.walk=not elite(p.key) or desk(p.key).practice==true end
        if order==5 then r.job.walk=not professional(p.key) or desk(p.key).walk==true end
        local transfer=not nextOrder and desk(p.key).transfer
        for _,m in r.members do browse(m.key,"calls",order) end
        if transfer then
            local set,reason=T.prepare(r,field,p,transfer,partner,change)
            if not set then
                cancelDraft(r,reason)
                desk(p.key).transfer=transfer
                return false,reason
            end
            return true
        end
        if partner then
            r.members[2].role="spotter"
            change(r,"invite",p.name.." invited "..partner.name.." to "..titles[order]..(if r.job.walk then " (on foot only)" else "").." • Face the host to join or use /recovery within 90 seconds.")
        elseif order==6 then radio(r,"Dani • You have both copies. Start at blue, read the sign at red, then come back to check the book.")
        elseif order==5 then radio(r,"Ellis • Check the booking and the old damage. The service arch adds distance.")
        elseif order==4 then radio(r,"Dani • Two stops, one car. Read the radio and pick a stop yourself. Simulated solo $1,250 plus $150 by five minutes.")
        elseif order==3 then radio(r,"Mari • Mark both stops or use your last lot. Verify on foot. Simulated $600 solo. Cancel for free.")
        else radio(r,"Mari • Mark a clear pickup and a nearby bay. Simulated solo fee $1,250 plus $150 by five minutes. Free cancellation.") end
        return true
    end
    local function operate(p,r,j,action)
        local function call(verb) return field.act(p.id,{verb,tostring(r.serial),tostring(r.revision)}) end
        local now=api.now()
        if j.transfer and (action=="repair" or action=="rightcar" or action=="rescue") then
            return SuncoastRoad.start(r,field,p,action,now)
        end
        if j.transfer and action=="refuel" then return T.fill(r,field,p,now,radio,credit) end
        if j.transfer and action=="place" then
            local ok,why=call("ready")
            if not ok then return false,why end
            ok,why=call("spawn")
            if not ok then
                if r.stage=="needs review" then review(r,why);return true end
                return false,why
            end
            j.started=now
            change(r,"boarding","Dominator #"..r.object.." is ready. Driver only. Escort takes a separate car.")
        elseif action=="accept" then
            if now-j.created>=90 or not field.live(r.host) then return false,"The invitation expired." end
            if not field.safeFoot(p) then return false,"Stand still on foot before joining." end
            if j.nextInvite then
                local owner=field.live(r.host)
                if contact(p)~=j.nextInvite or not owner or not api.admin(owner.id) then
                    cancelDraft(r,"The crew changed. Reopen dispatch.");return true
                end
                local ok,why=C.restore(r,field,self.latest[r.host])
                change(r,"survey",if ok then why else "Lot skipped. "..why.." Recheck or mark fresh spots.")
                return true
            end
            if j.transfer then
                local ok,why=call("ready");if not ok then return false,why end
                change(r,"survey","Escort ready. Leave red clear and check the space before placing the car.")
                return true
            end
            change(r,"survey",if j.order==6 then "Dani • Mark the pickup, night desk and signal. "..(if j.walk then "Both stay on foot throughout practice." else "One Tempesta, driver only. Spotter works the desk.") elseif j.order==5 then (if j.walk then "Ellis • On-foot practice only. Mark the pickup, blue desk and service arch." else "Ellis • Mark the parking space, desk and service arch. Both approve before the appointment.") elseif j.order==4 then "Dani • Survey two parking spaces and one bay. Driver relays, spotter predicts. Simulated $625 each plus $75 for a fast return." elseif j.order==3 then "Mari • One check each, on foot. $300 simulated per person. No rush, no towing. Approve separately." else "Mari • Host marks pickup and bay. Each gets a simulated $625, or $700 by five minutes. Free cancellation. Approve separately.")
        elseif action=="decline" then cancelDraft(r,"Invitation closed. No fee.")
        elseif action=="cancel" then
            if not r.object then cancelDraft(r,"Call cancelled. No fee.")
            else
                j.work=nil;r.holding=false;r.holdAt=nil
                change(r,"clearing","Stand down. Park and exit. The host can release the empty car once everyone is on foot nearby.")
            end
        elseif j.order==6 and (j.phase=="nightdesk" or j.phase=="address" or j.phase=="seal" or j.phase=="approach" or j.phase=="signal" or j.phase=="nightback" or j.phase=="debrief") then
            local ok,reason=N.act(r,p,action,field,credit,change)
            if ok and action=="done" and j.walk then practiceRuns[r.host]=(practiceRuns[r.host] or 0)+1 end
            return ok,reason
        elseif j.order==5 and (j.phase=="concierge" or j.phase=="roster" or j.phase=="exitplan" or j.phase=="walkback" or j.phase=="debrief") then
            return V.act(r,p,action,field,credit,change)
        elseif j.phase=="evidence" or j.phase=="verify" or j.phase=="standdown" then
            return D.act(p,r,action,field,credit,radio,change,finish,now)
        elseif j.order==4 and (j.phase=="radio" or j.phase=="relay" or j.phase=="predict" or j.phase=="watch" or (j.phase=="parked" and action~="place")) then
            return L.act(p,r,action,field,credit,change,now)
        elseif action=="switch" or action=="propose2" or action=="propose3" or action=="propose4" then
            j.alternate=nil
            j.order=if action=="propose4" then 4 elseif action=="propose3" then 3 elseif action=="propose2" or j.order==1 then 2 else 1
            field.revise()
            for _,m in r.members do browse(m.key,"calls",j.order) end
            radio(r,p.name.." proposed "..titles[j.order]..". Approvals cleared. Review the new file and agree again.")
        elseif action=="swap" then
            r.members[1].role,r.members[2].role=r.members[2].role,r.members[1].role
            j.swaps+=1;field.revise();radio(r,"Starting roles swapped. Review and approve the revised terms.")
        elseif action=="target" or action=="bay" then
            local ok,why=call(action);if not ok then return false,why end
            j.turn=nil;j.alternate=nil
            if j.order==4 then
                radio(r,"Dani • Route revised. Check stop A and the bay, then mark stop B. Approvals cleared.")
                return true
            end
            if j.order==3 then
                radio(r,if action=="target" then "Red plate report marked. Survey the customer window at blue." else "Blue window marked. Approve the call on foot.")
                return true
            end
            if j.order==6 then
                radio(r,if action=="target" then "Dani • Pickup marked. Mark blue, then add the signal post." else "Dani • Blue desk marked. Stand at the signal post and mark it.")
                return true
            end
            radio(r,if action=="target" then "Red pickup marked. Check the ground on both screens." else "Blue bay marked. Both review the fee and approve. Stand at blue.")
        elseif action=="alternate" then
            if not field.safeFoot(p) then return false,"Stand still at the second parking space." end
            local b={x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading}
            if not L.lot(r.target,b,r.bay,field.distance) then return false,"Stand 15–80 m from blue and 20–90 m from A. Check your heading." end
            local clear,why=field.clearance(b,p.id)
            if not clear then return false,why end
            j.alternate=b;field.revise()
            radio(r,"Dani • Both stops marked. Check them on both screens and approve the revised route.")
        elseif action=="reusepair" then
            local sites=lockers[p.key].lastSurvey
            if not field.safeFoot(p) or field.distance(p.pos,sites.a)>100 then return false,"Stand near last shift’s stop A." end
            r.target=Suncoast.copy(sites.a);r.bay=Suncoast.copy(sites.bay);j.alternate=Suncoast.copy(sites.b)
            field.revise();radio(r,"Both stops restored. Inspect both spots before approving.")
        elseif action=="turn" then
            if j.order>=5 then
                if not field.safeFoot(p) or not V.lot(r.target,r.bay,p.pos,field.distance) then
                    return false,"Choose a wider exit 12–150 m from both points that adds at least 15 m to the trip."
                end
                j.turn={x=p.pos.x,y=p.pos.y,z=p.pos.z};field.revise()
                radio(r,if j.order==6 then "Dani • Signal marked. Check the triangle, approve and meet at blue." else "Ellis • Service arch marked. Review both routes and meet at blue.");return true
            end
            if not field.safeFoot(p) or field.distance(p.pos,r.target)<10 or field.distance(p.pos,r.bay)<10 or field.distance(p.pos,r.bay)>250 then
                return false,"Stand still on foot at a clear bend, 10 m from both markers and within 250 m of blue."
            end
            j.turn={x=p.pos.x,y=p.pos.y,z=p.pos.z}
            field.revise();radio(r,"Dani • Wide turn added. Review the revised route and terms.")
        elseif action=="reuse" then
            if j.nextInvite and j.order<=2 then
                local ok,why=C.restore(r,field,self.latest[r.host])
                if not ok then return false,why end
                radio(r,why);return true
            end
            local lot=lockers[p.key].lot
            if not field.safeFoot(p) or field.distance(p.pos,lot.target)>100 then return false,"Stand on foot within 100 m of your last successful lot." end
            r.target=Suncoast.copy(lot.target);r.bay=Suncoast.copy(lot.bay);j.turn=Suncoast.copy(lot.turn)
            if j.order>=5 and not V.lot(r.target,r.bay,j.turn,field.distance) then j.turn=nil end
            field.revise();radio(r,"Previous lot restored. Check it again in both games before approving.")
        elseif action=="check" then
            local ok,why=call("check");return ok,why
        elseif action=="ready" then
            local ok,why=call("ready");if not ok then return false,why end
            radio(r,p.name.." approved the current fee, roles and lot.")
        elseif action=="dispatch" or action=="place" then
            if j.nextInvite and j.order<=2 then
                local ok,why=C.check(r,field,r)
                if not ok then
                    field.revise()
                    radio(r,why.." Approvals cleared. Check both spots again.")
                    return true
                end
            end
            if j.order==6 then
                if not j.walk and not elite(r.host) then return false,"An Elite host must take the night desk." end
                if action=="dispatch" then
                    local count=if j.walk then practiceRuns[r.host] or 0 else lockers[r.host] and lockers[r.host].nights or 0
                    return N.start(r,field,now,count,change)
                end
                if j.walk or j.phase~="admitted" or not j.address or not j.sealed or not j.via then return false,"No verified night release." end
            end
            if j.order==5 then
                if action=="dispatch" then
                    if not j.walk and not professional(r.host) then return false,"Professional host required." end
                    return V.start(r,field,now,lockers[r.host] and lockers[r.host].valets or 0,change)
                end
                if j.walk or not professional(r.host) or j.phase~="admitted" or not j.gate or not j.route then return false,"No coupe was authorized." end
            end
            if j.order==4 and action=="dispatch" then
                if not specialist(r.host) or not L.lot(r.target,j.alternate,r.bay,field.distance) then return false,"Review the Specialist route." end
                for _,m in r.members do
                    local q=field.live(m.key)
                    if not field.safeFoot(q) or r.ready[m.key]~=r.revision or field.distance(q.pos,r.bay)>8 then
                        return false,"Both approve and stand still on foot within 8 m of blue."
                    end
                end
                j.turn=nil
                L.begin(r,now,lockers[r.host].trails or 0,change)
                return true
            end
            if j.order==3 then
                if not contractor(r.host) or r.object or not r.bay or not r.target then return false,"Review the Contractor terms and survey." end
                for _,m in r.members do
                    local q=field.live(m.key)
                    if r.ready[m.key]~=r.revision or not field.safeFoot(q) or field.distance(q.pos,r.target)>100 then
                        return false,"Every member needs to approve, stand still and stay on foot within 100 m of red."
                    end
                end
                D.begin(r,now,lockers[r.host].standdowns)
                change(r,"evidence","Mari • Check the plate report at red and the receipts at blue. Stay on foot. No vehicle will spawn.")
                return true
            end
            local ok,why=call("spawn")
            if not ok then
                if r.stage=="needs review" then review(r,"Unconfirmed spawn. Stop here. No replacement. Ask the host to review.") end
                return false,why
            end
            if j.order==6 then
                change(r,"search","Dani • Confirm one Tempesta and the same number on both screens. Leave it empty for three seconds.")
                return true
            end
            if j.order==5 then
                change(r,"search","Ellis • Compare object numbers. Leave one Paragon parked and empty for three seconds. Driver checks the panel.")
                return true
            end
            if j.order==4 then
                change(r,"search","Dani • One assigned car. Compare IDs. Leave it parked and empty for three seconds. Spotter verifies the file.")
                return true
            end
            j.started=now
            if j.order==2 then
                -- Replays alternate the dispatch clue. Both clients get the same card.
                j.sticker=if r.serial%2==0 then "rocket" else "turtle"
                change(r,"search","Mari • File 46. The parent is waiting by the lot. Verify just one car on both screens. Stay on foot.")
                return true
            end
            change(r,"search","Mari • One Dominator at airport overflow. Check for duplicates. One driver only.")
        elseif action=="hint" then helper(r)
        elseif action=="photo" or action=="pin" or action=="radioPlate" then
            return S.signal(r,p,action,field,api,now,radio,credit,change)
        elseif j.order==5 and j.walk and j.phase=="search" then
            return V.panel(r,p,action,field,credit,change,now)
        elseif action=="inspect" or action=="pickup" or j.phase=="favor" or (j.order==5 and j.phase=="search") then
            local o=field.exact()
            if not o or o.riders~=0 or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) or not field.safeFoot(p) or field.distance(p.pos,o.pos)>8 then
                return false,"Stand still on foot within 8 m of the empty assigned car. Wait for a fresh vehicle report."
            end
            if j.order==1 and not S.beside(r,p,field,api) then
                return false,"Check the empty assigned car on foot at red."
            end
            if j.order>=4 then
                for _,q in api.players() do
                    if q.zone==0 and (q.car==nil or (q.car and q.car.object==r.object)) then return false,"Everyone must step out and report an empty car before the inspection." end
                end
            end
            if j.order>=4 and (not r.emptySince or now-r.emptySince<3 or not r.sampleAt or now-r.sampleAt>2 or field.distance(o.pos,r.samplePos)>0.15 or field.distance(o.pos,r.target)>8) then
                return false,"Wait for the assigned car to stay empty and still at red for three seconds."
            end
            if j.order==5 and j.phase=="search" then return V.panel(r,p,action,field,credit,change,now) end
            if j.phase=="favor" then
                if action=="turtle" or action=="rocket" then
                    if action~=j.sticker then return false,"That sticker belongs to the other family. Nothing handed over. Check the note." end
                    j.box=p.name;credit(j,p.key,"Returned the lunch box")
                    radio(r,p.name.." returned the "..j.sticker.." box to the parent.")
                elseif action=="door" then
                    j.dent=p.name;credit(j,p.key,"Recorded the old door dent")
                    radio(r,p.name.." recorded the existing left door dent. No damage charge.")
                else return false,"Ellis marked the left door on the original sheet. Check the note again." end
                if j.dent and j.box then
                    change(r,"identified","Ellis • "..j.box.." returned the box. "..j.dent.." logged the old dent. Sign when ready.")
                end
            elseif action=="inspect" then
                local ok,why=call("inspect");if not ok then return false,why end
                if j.order==2 then
                    j.found=now;credit(j,p.key,"Matched file 46")
                    change(r,"favor","Mari • Stay on foot within 8 m. Read both notes. You can split the work or do both in sequence.")
                    return true
                end
                if j.order==6 then
                    j.found=now;credit(j,p.key,"Inspected the Tempesta")
                    change(r,"identified","Ellis • Signed release matches the car. Driver signs on foot. Spotter stays at blue.")
                    return true
                end
                if j.order==4 then
                    j.found=now;credit(j,p.key,"Checked parked car")
                    change(r,"identified","Ellis • File "..j.plate.." matched. Driver signs beside the empty car.")
                    return true
                end
                S.match(r,p,now,credit,change)
            else
                local ok,why=call("intake");if not ok then return false,why end
                j.picked=now;credit(j,p.key,"Signed for pickup")
                if j.order==6 then
                    change(r,"signal","Dani • Five minutes from pickup. Driver stops at the signal. Spotter checks the open lane from blue.")
                    return true
                end
                change(r,"returning",if j.order==5 then "Ellis • Five minutes from signature. Drive alone along the booked exit. Spotter meets you at blue." else "Dani • Five minutes from now. One driver only. Partner, call the route and meet at blue. Park for four seconds.")
            end
        elseif action=="intakedesk" then
            if not field.safeFoot(p) or field.distance(p.pos,r.bay)>8 then return false,"Stand still on foot within 8 m of blue to open the intake sheet." end
            j.desk=true;credit(j,p.key,"Opened the intake sheet")
            radio(r,"Ellis • "..p.name.." checked in at blue. Still need the assigned car parked for four seconds.")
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
            local ok,why,uncertain=call("release")
            if uncertain then review(r,why);return true end
            if not ok then return false,why end
            if delivered then
                credit(j,r.holdOwner,if j.order==6 then "Brought the last key home" elseif j.order==5 then "Delivered the Paragon" else "Delivered the Dominator")
                finish(r)
            else change(r,"cancelled","Car released. Call cancelled. No payment.") end
        else return false,"Reopen the dispatch board." end
        return true
    end
    function self.act(p,verb,token)
        if not p or not p.key or p.zone~=0 or not self.ready or type(verb)~="string" or #verb>48 then return false,"Use the board in Free Roam." end
        local s=self.snapshot(p)
        if s.phase=="signal" and s.walk then field.run.job.signalRefresh=true end
        if token~=s.stamp then return false,"The call changed. Review the current board." end
        local allowed=false
        for _,a in s.actions do if a.id==verb then allowed=true;break end end
        if not allowed then return false,"That action is unavailable. Check your role and current objective." end
        if available() then
            if s.yard or verb=="yard" then
                if s.sunday then sunday.act(p,"sunExit") end
                return owners.act(p,verb)
            end
            if s.sunday or verb=="sunday" then return sunday.act(p,verb) end
            if verb=="roadside" then
                local d=desk(p.key)
                d.transfer=table.clone(d.transfer)
                d.transfer.roadside=not d.transfer.roadside
                d.serial+=1
                return true
            end
            if verb=="fuel" then
                local d=desk(p.key)
                d.transfer=table.clone(d.transfer)
                d.transfer.service=if d.transfer.service then nil else T.stop(p.pos,d.transfer)
                d.serial+=1
                return true
            end
            if verb=="drive" or verb=="story" then
                local offer=if verb=="drive" then T.offer(p.pos,field.serial) else nil
                if verb=="drive" and not offer then return false,"No stops 600 m to 4 km away. Move nearer town." end
                browse(p.key,"calls",1)
                desk(p.key).transfer=offer
                return true
            end
            if verb=="mode" then
                local d=desk(p.key)
                if d.order==6 then d.practice=not d.practice else d.walk=not d.walk end
                d.serial+=1;return true
            end
            local replay=string.match(verb,"^again([1-5])$")
            if replay then
                desk(p.key).walk=false
                browse(p.key,"calls",tonumber(replay))
                return true
            end
            if verb=="sixth" or verb=="fifth" or verb=="other" or verb=="second" or verb=="third" or verb=="fourth" or verb=="desk" or verb=="locker" then
                local d=desk(p.key)
                local selected=if verb=="sixth" then 6 elseif verb=="fifth" then 5 elseif verb=="other" then (if d.order==1 then 2 else 1) elseif verb=="fourth" then 4 elseif verb=="third" then 3 elseif verb=="second" then 2 else d.order
                browse(p.key,if verb=="locker" then "locker" else "calls",selected)
                return true
            end
            return draft(p,verb)
        end
        local r,j=current(p)
        return operate(p,r,j,verb)
    end
    function self.serviceResult(p,token,obj,result)
        return SuncoastRoad.result(field.run,field,p,token,obj,result,api.now(),radio,credit)
    end
    function self.left(p)
        owners.left(p.key)
        sunday.left(p.key)
        if p.id then contacts[p.id]=nil end
        if p.key then desks[p.key]=nil end
        local r,j=current(p)
        if not j or available() or j.phase=="filing" or j.phase=="review" then return end
        if r.stage=="on foot" then
            cancelDraft(r,"A crew member left. Inquiry closed without a fee or reputation change.")
        elseif r.stage=="survey" then
            cancelDraft(r,"Crew left before dispatch. Draft withdrawn at no cost. Start a fresh offer together.")
        else
            field.left(p.key)
            review(r,r.warning or "Crew disconnected. Stop here. Stay out of the car. Admin review required.")
        end
        self.publish()
    end
    function self.tick(now)
        sunday.tick()
        local r=field.run
        if not r or not r.job or available() then return end
        local j=r.job
        if j.phase=="filing" or j.phase=="review" then return end
        if r.stage=="needs review" then
            review(r,r.warning or "The assigned car is unavailable. Stay out. Admin review required.")
        elseif r.stage=="survey" or r.stage=="on foot" then
            for _,m in r.members do
                if not field.live(m.key) then self.left(m);return end
            end
            if j.phase=="signal" then
                local ready=N.signalReady(r,field)
                if j.signalReady~=ready or j.signalRefresh then j.signalReady=ready;j.signalRefresh=nil;self.publish() end
                return
            end
            if j.order==4 and L.tick(r,now,change) then self.publish();return end
            if j.phase=="invite" and now-j.created>=90 then cancelDraft(r,"Invitation expired. No car was requested.")
            elseif j.transfer then self.publish();return
            else return end
        elseif j.transfer then T.tick(r,field,now,change,credit,review,finish,radio)
        elseif j.phase=="search" and j.order==1 then
            if not S.tick(r,field,api,now,radio) then
                if now-j.started>=90 and j.hints==0 then helper(r) else return end
            end
        elseif j.phase=="signal" then
            self.publish();return
        elseif j.phase=="returning" then
            local o=field.exact()
            j.wrong=false
            for _,m in r.members do
                local q=field.live(m.key)
                if q and q.car and q.car.driver and q.car.object~=r.object and field.distance(q.pos,r.bay)<=4 then j.wrong=true end
            end
            if j.route=="Wide" and not j.passed and j.turn and o and o.riders==1 and type(o.quiet)=="number"
                and o.quiet<=2 and field.distance(o.pos,j.turn)<9 then
                for _,m in r.members do
                    local q=field.live(m.key)
                    if q and q.car and q.car.driver and q.car.object==r.object and field.distance(q.pos,o.pos)<=6 then
                        if j.order==5 then
                            if m.role=="driver" then
                                j.passed=true;credit(j,m.key,"Cleared service arch")
                                radio(r,"Concierge • Arch clear. Continue to blue.")
                            end
                            break
                        end
                        j.passed=true;j.bend=true;credit(j,m.key,"Took Dani’s bend")
                        radio(r,"Dani • Through the bend. Finish at blue to keep the route stamp.")
                        break
                    end
                end
            end
            if r.stage=="returned" then
                j.arrival=r.holdAt
                change(r,"returned","Ellis • Time recorded at the start of the stop. Step out and stay near the car. Host signs off after three clear seconds.")
            end
        elseif j.phase=="returned" then
            local o=field.exact()
            if o and field.distance(o.pos,r.bay)>4 then
                r.stage="live";r.holding=true;r.holdAt=nil;r.holdSample=nil;r.holdOwner=nil
                j.arrival=nil;j.after=nil;change(r,"returning","The car left the bay. Park it inside blue for a fresh four seconds.")
            end
        elseif j.phase=="clearing" then
            -- Refresh the location and the three-second clearance count.
        else return end
        self.publish()
    end
    return self
end
