-- Explicit vehicle custody lab. Separate from paper receipts and never pays money.
-- API reads are cooperative-game claims, not authoritative vehicle condition proof.
SuncoastField={}
-- The plate is a visual cue only. The shared object and crew still control custody.
local function fleetProps(r)
    local j=r.job
    if not j then return nil end
    local suffix=if j.order==1 then 27 elseif j.order==2 then 46 else j.order
    j.assignedPlate=j.plate or string.format("SC%03d %02d",r.serial%1000,suffix)
    local props={plate=j.assignedPlate}
    if j.transfer and j.transfer.roadside then props.fuel=0
    elseif j.transfer and j.transfer.service then props.fuel=0.25 end
    return props
end
local function whole(v,limit)
    return type(v)=="number" and v>=0 and v<=limit and v%1==0
end
-- Only copy the small, optional display fields. Legacy slips need no migration.
function SuncoastField.report(v)
    if type(v)~="table" or type(v.plate)~="string" or #v.plate>8 or not v.plate:match("^[A-Z0-9 ]+$") then return nil end
    local report={plate=v.plate,seen=v.seen==true}
    for _,k in {"before","after"} do
        if whole(v[k],100) then report[k]=v[k] end
    end
    if report.before and report.after then
        for _,k in {"windows","doors"} do
            if whole(v[k],8) then report[k]=v[k] end
        end
    end
    if type(v.station)=="string" and SuncoastTransfer.valid(v.station) then report.station=v.station end
    return report
end
function SuncoastField.new(api)
    local self={run=nil,serial=0}
    local MODEL="01a1ae9ab2380f78" -- Dominator, build 196 public vehicle catalog.
    local PARAGON="d97cb42a0c5cc67d" -- Paragon, public FasterMP vehicle catalog.
    local TEMPESTA="c5dfeb180225a12a" -- Tempesta, FasterMP peds/vehicles.txt
    local function modelFor(r)
        if r.job and r.job.order==6 then return TEMPESTA end
        return if r.job and r.job.order==5 then PARAGON else MODEL
    end
    local function distance(a,b)
        if not a or not b then return math.huge end
        return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
    end
    local function atBay(r,pos)
        if r.job and r.job.transfer then
            return (pos.x-r.bay.x)^2+(pos.y-r.bay.y)^2<=25^2
        end
        return distance(pos,r.bay)<=4
    end
    self.atBay=atBay
    local function point(p)
        if type(p)~="table" then return false end
        for _,k in {"x","y","z"} do if type(p[k])~="number" or p[k]~=p[k] or math.abs(p[k])>=100000 then return false end end
        return true
    end
    local function stopped(p) return point(p.velocity) and distance(p.velocity,{x=0,y=0,z=0})<=0.3 end
    local function live(key)
        for _,p in api.players() do if p.key==key and p.zone==0 then return p end end
    end
    local function member(key)
        if self.run then for _,m in self.run.members do if m.key==key then return m end end end
    end
    local function say(text)
        if self.run and self.run.job then return end -- Dispatch owns the crew's prompts.
        for _,p in api.players() do if member(p.key) then api.say(p.id,text) end end
    end
    local function safeFoot(p) return p and p.zone==0 and point(p.pos) and p.car==false and stopped(p) end
    local CLEARANCE=8
    local function describe(o)
        if o.kind=="ped" then return if o.driving then "traffic" else "pedestrian" end
        if o.kind=="vehicle" then
            if o.riders and o.riders>0 then return "occupied vehicle" end
            if o.parked then return "parked vehicle" end
            return "vehicle"
        end
        return "shared object"
    end
    -- Only a player surveying their own feet can be excluded. The actual
    -- spawn always checks everyone again, including the host.
    local function clearance(at,excludeId,returnBay)
        local radius=if returnBay then 4 else CLEARANCE
        local nearest,kind,unknown=radius,nil,nil
        local function measure(pos,label)
            if not point(pos) then unknown=unknown or label;return end
            local d=distance(at,pos)
            if d<nearest then nearest=d;kind=label end
        end
        for _,q in api.players() do
            if q.zone==0 and (not excludeId or q.id~=excludeId) and not (returnBay and member(q.key)) then measure(q.pos,"player") end
        end
        for _,o in api.objects() do
            if o.zone~=0 then continue end
            if not point(o.pos) and type(o.id)=="number" then
                -- The snapshot can age out. Recheck just this ID before
                -- treating a missing position as a world-wide obstruction.
                local current=api.object(o.id)
                if not current then continue end
                if current.id==o.id then
                    if current.zone~=0 then continue end
                    o=current
                end
            end
            measure(o.pos,describe(o))
        end
        if returnBay then
            if kind or unknown then return false,"Blue bay blocked or unverified. Leave 4 m clear and check again." end
            return true
        end
        if kind then
            return false,string.format("Red spot blocked by %s %.1f m away (need %.0f m clear). Wait for it to pass or move just the target.",kind,nearest,CLEARANCE)
        end
        if unknown then
            return false,"Cannot verify clearance. A Free Roam "..unknown.." has no readable position. Check again shortly. Its distance is unknown."
        end
        return true,"Red spot clear within 8 m in the server snapshot. Check both screens before spawning."
    end
    local function exact()
        local r=self.run;if not r or not r.object then return nil end
        local o=api.object(r.object)
        if not o or o.id~=r.object or o.kind~="vehicle" or o.model~=modelFor(r) or o.ambient~=false or o.zone~=0 or not point(o.pos) then return nil end
        local owner=api.player(o.owner)
        if not owner or not member(owner.key) or owner.zone~=0 then return nil end
        return o,owner
    end
    local function revise()
        self.run.revision+=1;self.run.ready={}
    end
    -- Both the standalone exercise and the dispatch board use the same validators.
    self.member=member
    self.live=live
    self.distance=distance
    self.safeFoot=safeFoot
    self.stopped=stopped
    self.canFill=type(api.fill)=="function"
    self.fill=api.fill
    function self.vehicle(r)
        local j=r.job
        if not j.assignedPlate or not r.object then return nil end
        local v={plate=j.assignedPlate,seen=j.plateSeen==true}
        if j.serviced then v.station=j.transfer.service.name end
        if j.before then v.before=j.before.body end
        if j.after then v.after=j.after.body end
        if j.before and j.after then
            -- Some models report absent windows as broken from the factory.
            local bits=bit32.band(j.after.parts,bit32.bnot(j.before.parts))
            v.windows=0;v.doors=0
            for i=0,7 do
                v.windows+=bit32.extract(bits,i)
                v.doors+=bit32.extract(bits,i+8)
            end
        end
        return v
    end
    -- Only the assigned driver can supply both observations. Reports never
    -- influence release, vehicle identity, the rush clock, fees or reputation.
    function self.reading(p,serial,id,slot,body,parts,plate)
        local r=self.run
        if not p or not r or not r.job or r.serial~=serial or not id or r.object~=id or p.zone~=0 then return false end
        local m=member(p.key)
        local j=r.job
        if not m or m.role~="driver" or (slot~="before" and slot~="after") or j[slot] or not j.assignedPlate then return false end
        if type(body)~="number" or not (body>=0 and body<=1) or not whole(parts,65535) then return false end
        if plate~=nil and (type(plate)~="string" or #plate>8 or plate:gsub(" ","")~=j.assignedPlate:gsub(" ","")) then return false end
        local o=exact()
        if not o or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) or not point(p.pos)
            or distance(p.pos,o.pos)>12 or not stopped(p) then return false end
        if p.car~=false and (not p.car or p.car.object~=id or not p.car.driver) then return false end
        if slot=="before" then
            if r.stage~="live" or j.phase=="clearing" or j.phase=="review" or j.picked or not r.target or distance(o.pos,r.target)>12 then return false end
        elseif r.stage~="returned" or j.phase~="returned" or not atBay(r,o.pos) then return false end
        j[slot]={body=math.floor(body*100+0.5),parts=parts}
        if plate then j.plateSeen=true end
        return true
    end
    self.point=point
    self.players=api.players
    self.clearance=clearance
    self.exact=exact
    self.revise=revise
    -- A surviving network ID says nothing about the local copies or seats.
    -- The leave event has no seat data, so protect either crew member.
    local function stopAssigned(reason)
        local r=self.run
        if not r or not r.object or (r.stage~="live" and r.stage~="returned") then return false end
        r.stage="needs review";r.holding=false;r.holdAt=nil;r.holdSample=nil;r.holdOwner=nil
        r.emptySince=nil;r.sampleAt=nil;r.samplePos=nil
        r.warning=reason.." Stop this test. Park and exit normally if seated. Stay out of car #"..r.object..". No re-entry, deletion or replacement. Admin review required."
        say(r.warning)
        return true
    end
    function self.left(key)
        local r=self.run
        if not member(key) then return false end
        if r.stage=="survey" then r.ready[key]=nil;return false end
        return stopAssigned("A crew member disconnected.")
    end
    function self.joined(p)
        if member(p.key) and not self.run.job and self.run.warning then api.say(p.id,self.run.warning) end
    end
    function self.view()
        local r=self.run;if not r then return "No field lab. An admin can open one with /suncoastfield open <partner ID or name>." end
        if r.warning then return "FIELD LAB "..r.serial.." · needs review · "..r.warning end
        local approvals={}
        for _,m in r.members do table.insert(approvals,m.name..(if live(m.key) then "" else " (offline)")..(if r.ready[m.key]==r.revision then " · ready" else "")) end
        return "FIELD LAB "..r.serial.." · "..r.stage.." · version "..r.revision.." · "..table.concat(approvals,", ")..". Assigned object: "..tostring(r.object or "none")..". No payments, damage scoring, blue paint or plate customization."
    end
    function self.act(src,args)
        local p=api.player(src);if not p or p.zone~=0 then return false,"Use the field lab in Free Roam." end
        local verb=string.lower(args[1] or "status")
        if verb=="status" then
            if self.run and not member(p.key) and not api.admin(src) then return false,"This lab belongs to another crew." end
            return true,self.view()
        end
        if verb=="open" then
            if not api.admin(src) then return false,"An admin opens the vehicle test." end
            if self.run and self.run.stage~="released" and self.run.stage~="closed" then return false,"A field lab is already open. Never spawn a second target to recover a missing one." end
            if not safeFoot(p) then return false,"Stand still on foot in Free Roam before opening the lab." end
            local target=string.lower(table.concat(args," ",2));local partner=nil
            if target~="" then
                for _,q in api.players() do if tostring(q.id)==target or string.lower(q.name)==target then
                    if partner then return false,"Use a unique partner ID." end;partner=q
                end end
                if not partner or partner.key==p.key or not safeFoot(partner) then return false,"Partner must be connected, still and on foot in Free Roam." end
            end
            self.serial+=1
            self.run={serial=self.serial,revision=1,stage="survey",host=p.key,members={{key=p.key,name=p.name}},ready={}}
            if partner then table.insert(self.run.members,{key=partner.key,name=partner.name}) end
            if not args.dispatch then say("Vehicle lab opened. Walk a clear lot first. Host marks target and bay; all members approve this lab separately. Keep your approach car accessible.") end
            return true,self.view()
        end
        local r=self.run
        if not r or not member(p.key) then return false,"Only this lab's crew can act." end
        if r.warning then return false,r.warning end
        if verb=="check" then
            if r.stage~="survey" or not r.target then return false,"Mark a red target first. This check is for the survey stage." end
            return clearance(r.target)
        end
        if verb=="target" or verb=="bay" then
            if p.key~=r.host or not api.admin(src) or r.stage~="survey" then return false,"The host surveys before spawning." end
            if not safeFoot(p) or type(p.heading)~="number" or p.heading~=p.heading then return false,"Stand still on foot with a readable heading." end
            local other=r[if verb=="target" then "bay" else "target"]
            if other and (distance(p.pos,other)<15 or distance(p.pos,other)>80) then return false,"Use a walkable lot: target and bay must be 15–80 metres apart." end
            if verb=="target" then
                local clear,reason=clearance(p.pos,src)
                if not clear then return false,reason.." Proposed spot skipped. Existing markers and approvals kept." end
            end
            r[verb]={x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading};revise()
            say(verb.." survey point recorded. Confirm clear ground in both games; this is not an automatic road-safety survey. Approvals cleared.")
            return true,self.view()
        end
        if verb=="ready" then
            if r.stage~="survey" or not r.target or not r.bay then return false,"Survey both spots before approving." end
            if tonumber(args[2])~=r.serial or tonumber(args[3])~=r.revision then return false,"Review the current field lab, then /suncoastfield ready "..r.serial.." "..r.revision end
            if not safeFoot(p) or distance(p.pos,r.target)>100 then return false,"Approve while still, on foot and near the surveyed lot." end
            r.ready[p.key]=r.revision;return true,self.view()
        end
        if verb=="spawn" then
            if r.job and r.job.order==6 and (r.job.walk or r.job.phase~="admitted" or not r.job.sealed or not r.job.address or not r.job.via) then return false,"Night release unavailable." end
            if r.job and r.job.order==5 and (r.job.walk or r.job.phase~="admitted" or not r.job.gate) then return false,"No live vehicle clearance." end
            if p.key~=r.host or not api.admin(src) or r.stage~="survey" or r.object or r.spawnAttempted then return false,"One host-requested spawn is allowed per lab." end
            if not r.target or not r.bay or tonumber(args[2])~=r.serial or tonumber(args[3])~=r.revision then return false,"Review and supply the field lab number and current version to spawn." end
            for _,m in r.members do
                local q=live(m.key)
                if not q then return false,m.name.." must be connected in Free Roam." end
                if r.ready[m.key]~=r.revision then return false,m.name.." needs /suncoastfield ready "..r.serial.." "..r.revision end
                if not safeFoot(q) then return false,m.name.." must stand still on foot with a readable position and speed." end
                local d=distance(q.pos,r.target)
                if d>100 or d<CLEARANCE then return false,string.format("%s is %.1f m from red. Stand 8–100 m away.",m.name,d) end
            end
            local clear,reason=clearance(r.target)
            if not clear then
                if r.job then return false,reason.." Leave red clear before placement." end
                return false,reason.." Use /suncoastfield check."
            end
            r.spawnAttempted=true;r.stage="spawning"
            local ok,id=pcall(api.spawn,src,modelFor(r),{handoff=true,at={r.target.x,r.target.y,r.target.z},heading=r.target.heading,props=fleetProps(r)})
            if not ok or type(id)~="number" then r.stage="needs review";return false,"Spawn was not confirmed. No automatic retry. Close this test only after accounting for any car." end
            r.object=id;r.stage="live"
            say("Assigned Dominator object "..id..". Confirm one copy on each PC. Text identity is this object ID, not its paint or plate. Use inspect on foot beside it.")
            return true,self.view()
        end
        if verb=="inspect" then
            local o=exact()
            if r.stage~="live" or not o or not safeFoot(p) or distance(p.pos,o.pos)>8 then return false,"Inspect the exact assigned target on foot within 8 metres; never substitute a look-alike." end
            r.inspected=true;say(p.name.." inspected assigned object "..r.object..". One driver only. Meet your partner at the bay.")
            return true,self.view()
        end
        if verb=="intake" then
            if r.stage~="live" or not r.inspected then return false,"Inspect the assigned car before starting a physical intake hold." end
            r.holding=true;r.holdAt=nil;return true,"Intake armed. Hold the assigned car stationary in the bay for four seconds. Either partner can arm it. No money will change."
        end
        if verb=="release" then
            if not api.admin(src) or p.key~=r.host or (r.stage~="live" and r.stage~="returned") then return false,"The host releases only the accounted-for assigned vehicle." end
            local o=exact()
            if not o or type(o.quiet)~="number" or o.quiet>2 or o.riders~=0 or not r.emptySince or api.now()-r.emptySince<3 or not r.sampleAt or api.now()-r.sampleAt>2 or distance(o.pos,r.samplePos)>0.15 then return false,"Cannot confirm a fresh, empty, stationary assigned car for three seconds. Leave it in place and investigate." end
            for _,m in r.members do local q=live(m.key);if not safeFoot(q) or distance(q.pos,o.pos)>20 then return false,"Both crew members must be connected, still and on foot within 20 metres. Nobody is ejected." end end
            for _,q in api.players() do if q.zone==0 and (q.car==nil or (q.car and q.car.object==r.object)) then return false,"An occupant or unreadable seat report blocks release." end end
            local ran,removed=pcall(api.remove,r.object)
            if not ran or not removed then return false,"Release not confirmed. Stop here and ask the host to review. Do not spawn a replacement.",true end
            r.stage="released";r.holding=false;say("Assigned empty target released. Your approach vehicle was untouched. No payout or reputation change.")
            return true,self.view()
        end
        if verb=="close" then
            if p.key~=r.host or not api.admin(src) then return false,"The host closes the field lab." end
            if r.object and api.object(r.object) then return false,"Account for and safely release the target first." end
            if r.stage=="needs review" then return false,"An uncertain spawn needs host inspection before a resource reload, not a blind retry." end
            r.stage="closed";r.holding=false;return true,self.view()
        end
        return false,"Use /suncoastfield status, open <partner>, target, bay, check, ready <lab> <version>, spawn <lab> <version>, inspect, intake, release or close."
    end
    function self.tick(at)
        local r=self.run;if not r then return end
        if r.stage=="survey" then for _,m in r.members do if not live(m.key) then r.ready[m.key]=nil end end end
        if not r.object or (r.stage~="live" and r.stage~="returned") then return end
        local o,owner=exact()
        if not o then return stopAssigned("Target identity or custody is unavailable.") end
        for _,m in r.members do
            if not live(m.key) then return stopAssigned("A crew member left Free Roam.") end
        end
        local empty=o.riders==0
        if empty and r.job and (r.job.order>=4 or r.job.transfer) then
            for _,q in api.players() do
                if q.zone==0 and (q.car==nil or (q.car and q.car.object==r.object)) then empty=false;break end
            end
        end
        if type(o.quiet)=="number" and o.quiet>=0 and o.quiet<=2 and empty then
            if not r.emptySince or not r.sampleAt or at-r.sampleAt>2 or distance(o.pos,r.samplePos)>0.15 then r.emptySince=at end
        else r.emptySince=nil end
        r.sampleAt=at;r.samplePos={x=o.pos.x,y=o.pos.y,z=o.pos.z}
        if not r.holding or r.stage~="live" then return end
        local driver=owner
        if r.job then
            -- A driver swap doesn't necessarily transfer network ownership.
            driver=nil
            for _,q in api.players() do
                if q.zone==0 and q.car and q.car.object==r.object and q.car.driver then
                    if driver or not member(q.key) then driver=nil;break end
                    driver=q
                end
            end
        end
        if type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) or not atBay(r,o.pos) or not driver or not stopped(driver) or not driver.car or driver.car.object~=r.object or not driver.car.driver or (r.job and (not point(driver.pos) or distance(driver.pos,o.pos)>6 or not o.riders or o.riders<1)) then r.holdAt=nil;r.holdOwner=nil;r.holdSample=nil;return end
        if r.job and (r.job.order==6 or (r.job.order==5 and r.job.route=="Wide")) and not r.job.passed then
            r.holdAt=nil;r.holdOwner=nil;r.holdSample=nil;return
        end
        if r.job and (r.job.order>=4 or r.job.transfer) and (o.riders~=1 or member(driver.key).role~="driver") then
            r.holdAt=nil;r.holdOwner=nil;r.holdSample=nil;return
        end
        if r.job and r.job.transfer and (at-r.job.picked<r.job.transfer.metres/70
            or (r.job.transfer.service and (not r.job.serviced or at-r.job.serviced<r.job.transfer.service.remaining/70))) then
            r.holdAt=nil;r.holdOwner=nil;r.holdSample=nil;return
        end
        if not r.holdSample or at-r.holdSample>2 then r.holdAt=at;r.holdOwner=driver.key end
        r.holdSample=at
        if r.holdOwner~=driver.key then r.holdAt=at;r.holdOwner=driver.key end
        if at-r.holdAt>=4 then r.stage="returned";r.holding=false;say("Four-second field intake confirmed for object "..r.object..". Test result only: condition and rewards remain simulated. Everyone exits before host release.") end
    end
    function self.removed(id)
        local r=self.run
        if r and r.object==id then return stopAssigned("The assigned target was removed.") end
        return false
    end
    function self.marks(key)
        if not member(key) then return nil end
        local r=self.run
        if r.job or r.stage=="closed" or r.stage=="released" or r.stage=="needs review" then return nil end
        return {target=r.target,bay=r.bay,object=r.object,stage=r.stage}
    end
    return self
end
