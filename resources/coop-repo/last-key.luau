-- The Last Key. Server-owned paper evidence, one physical checkpoint.
-- The field controller owns every vehicle operation, including cancellation.
SuncoastNight={}
local N=SuncoastNight
local calls={
    {old="14 Beacon St",address="41 Beacon St",landmark="Anchor mural",seal="F-62",void="F-26",addressSlot=2,sealSlot=1,approach=1,exit=2},
    {old="87 Palm Dr",address="87 Palm Ct",landmark="Glass buoy",seal="Q-17",void="Q-71",addressSlot=1,sealSlot=2,approach=2,exit=1},
    {old="16 East Quay",address="16 West Quay",landmark="Copper heron",seal="C-48",void="G-48",addressSlot=1,sealSlot=1,approach=2,exit=2},
    {old="39 Lantern Ln",address="93 Lantern Ln",landmark="Blue compass",seal="T-95",void="T-59",addressSlot=2,sealSlot=2,approach=1,exit=1},
}
local ways={"Canal","Ridge"}
local lanes={"East","West"}
function N.proof(file)
    local c=if type(file)=="number" then calls[file] else nil
    if not c then return nil end
    return {address=c.address,seal=c.seal,via=ways[c.approach],lane=lanes[c.exit]}
end
function N.valid(rec,distance)
    local proof=N.proof(rec.file)
    local lot=rec.lot
    if not proof or rec.order~=6 or rec.schema~=5 or type(rec.night)~="table"
        or type(lot)~="table" or not SuncoastValet.lot(lot.target,lot.bay,lot.turn,distance)
        or rec.route~=proof.via.." / "..proof.lane or rec.checkpoint~=true
        or rec.seconds<0 or rec.seconds%1~=0 or rec.search<0 or rec.search%1~=0
        or rec.base~=1250 or rec.rush~=(if rec.seconds<=300 then 150 else 0) or rec.total~=rec.base+rec.rush then return false end
    for k,v in proof do if rec.night[k]~=v then return false end end
    local drivers=0
    for _,x in rec.shares do
        if type(x)~="table" then return false end
        if x.role=="driver" then drivers+=1 end
    end
    if drivers~=1 then return false end
    rec.night=proof;rec.bend=false;rec.favor=false
    return true
end
local function at(p,point,field)
    return field.safeFoot(p) and field.distance(p.pos,point)<=8
end
local function role(r,name)
    for _,m in r.members do if #r.members==1 or m.role==name then return m.key end end
end
function N.start(r,field,now,count,change)
    local j=r.job
    if r.stage~="survey" or j.phase~="survey" or r.object or not SuncoastValet.lot(r.target,r.bay,j.turn,field.distance) then
        return false,"Survey red, blue and a separate signal post."
    end
    for _,m in r.members do
        if r.ready[m.key]~=r.revision or not at(field.live(m.key),r.bay,field) then return false,"Everyone must approve and meet on foot at blue." end
    end
    j.started=now;j.file=count%#calls+1
    change(r,"nightdesk",if #r.members==1 then "Dani • Work both copies. Read the sign at red, then check the book at blue." else "Dani • My last shift. The tow sheet and the night book disagree. Driver, check the sign at red. Keep the desk staffed at blue.")
    return true
end
local function atSignal(r,field)
    local j=r.job
    local p=field.live(role(r,"driver"))
    if j.walk then return at(p,j.turn,field)==true end
    local o=field.exact()
    if not (p and p.car and p.car.driver and p.car.object==r.object and o and o.riders==1
        and type(o.quiet)=="number" and o.quiet>=0 and o.quiet<=2 and field.stopped(p) and field.point(p.pos)
        and field.distance(p.pos,o.pos)<=6 and field.distance(o.pos,j.turn)<=6) then return false end
    for _,q in field.players() do
        if q.zone==0 and q.key~=p.key and (q.car==nil or (q.car and q.car.object==r.object)) then return false end
    end
    return true
end
N.signalReady=atSignal
function N.view(s,p,r,row,field)
    local j=r.job
    local c=calls[j.file]
    if not c then return end
    local driver=role(r,"driver")==p.key
    local desk=role(r,"spotter")==p.key
    local phase=j.phase
    local n={via=j.via,lane=j.lane,seal=j.sealed and c.seal or nil,address=j.address and c.address or nil}
    s.night=n
    s.target=nil;s.turn=nil;s.bay=nil
    if phase=="nightdesk" then
        if driver then s.target=r.target else s.bay=r.bay end
        n.line="Tow sheet · "..c.old.."   /   Check the enamel sign."
        s.objective=if driver then "Driver • Walk to red and radio the sign." else "Spotter • Stay at blue. Wait for the street report."
        if driver then row("sign","Read sign at red","primary") end
    elseif phase=="address" then
        s.bay=if desk then r.bay else nil
        if not desk then s.target=r.target end
        n.line=c.landmark.." · "..c.address.."   /   Tow sheet · "..c.old
        s.objective=if desk then "At blue, select the address the driver just verified." else "Stay at red. The spotter checks the night book at blue."
        if desk then for i=1,2 do row("address"..i,if i==c.addressSlot then c.address else c.old) end end
    elseif phase=="seal" then
        if driver then s.target=r.target else s.bay=r.bay end
        n.line=if desk or j.relayed then "Signed release · "..c.seal.."   /   Void · "..c.void else "Ask the desk for the signed code. One envelope is void."
        s.objective=if driver then "Driver • At red, match the signed release code." else "Spotter • Read the signed code to your driver."
        if desk and not driver and not j.relayed then row("readback","Radio the signed code","primary") end
        if driver then for i=1,2 do row("seal"..i,"Envelope "..(if i==c.sealSlot then c.seal else c.void)) end end
    elseif phase=="approach" then
        if desk then s.bay=r.bay end
        n.line=ways[3-c.approach].." approach closed for resurfacing."
        s.objective=if desk then "Spotter • At blue, book the open approach to the signal post." else "Back away from red. Wait for the spotter to book the route."
        if desk then for i,v in ways do row("via"..i,v.." approach") end end
    elseif phase=="admitted" then
        s.target=r.target
        n.line="Release verified. Keep the marked space clear."
        s.objective="Both stand still on foot 8–100 m from red. Host checks both screens before placing one Tempesta."
        if s.lead and not j.walk then row("place","Clear lot · Place one Tempesta","primary") end
    elseif phase=="search" or phase=="identified" then
        s.target=r.target
        n.line="Tempesta • Assigned #"..tostring(r.object).."   /   Driver only"
        s.objective=if not driver then "Spotter • Stay at blue. Watch for the driver’s signal." elseif phase=="search" then "Wait three seconds beside the empty car. Check the assigned number." else "Sign by the empty car, then drive alone to the signal post."
        if driver then
            if phase=="search" then row("inspect","Check assigned car","primary") else row("pickup","Sign pickup & start clock","primary") end
        end
    elseif phase=="signal" then
        local stopped=atSignal(r,field)
        if driver then s.turn=j.turn else s.bay=r.bay end
        n.stopped=stopped==true
        n.line=if stopped then "Signal open · "..lanes[3-c.exit].." lane closed for the tide." else "Second leg locked until the driver stops at the signal."
        s.objective=if not stopped then (if driver then (if j.walk then "Walk to the signal and stand still." else "Stop the Tempesta within 6 m of the signal. Stay in the driver’s seat.") else "Wait at blue while the driver stops at the signal post.")
            elseif desk then "Choose the open lane while the driver stays stopped." else "Hold still. The spotter is checking the lane lights."
        if stopped and desk then for i,v in lanes do row("lane"..i,"Open "..v.." lane") end end
    elseif phase=="nightback" then
        s.bay=r.bay
        n.line="Final leg cleared · Return both copies to Dani."
        s.objective="Meet on foot at blue. The spotter closes the practice shift."
        if desk then row("nightfinish","Return practice keys","primary") end
    elseif phase=="debrief" then
        n.line="Practice complete · Both legs clear."
        s.objective="Dani • I’d trust you with the night desk. The real key stays here until an Elite return."
        row("done","Finish walk-through","primary")
    end
end
function N.act(r,p,a,field,credit,change)
    local j=r.job;local c=calls[j.file]
    if not c then return false,"Refresh the night desk." end
    local driver=role(r,"driver")==p.key
    local desk=role(r,"spotter")==p.key
    if j.phase=="signal" and desk then
        if not atSignal(r,field) or (#r.members>1 and not at(p,r.bay,field)) then return false,"Driver must stay stopped at the signal and spotter at blue." end
        if a~="lane"..c.exit then return false,"That lane is flooded. Check the lamp again." end
        j.lane=lanes[c.exit];j.route=j.via.." / "..j.lane;j.passed=true
        credit(j,role(r,"driver"),"Stopped at the signal");credit(j,p.key,"Opened "..j.lane.." lane")
        change(r,if j.walk then "nightback" else "returning","Dani • "..j.lane.." lane open. Bring the key home to blue.")
        return true
    end
    if r.stage~="survey" or r.object then return false,"Check the current night shift." end
    if j.phase=="nightdesk" and driver and a=="sign" then
        if not at(p,r.target,field) then return false,"Read the sign within 8 m of red on foot." end
        credit(j,p.key,"Read the street sign")
        change(r,"address","Driver • "..c.landmark.." at "..c.address..". The tow sheet is stale.")
    elseif j.phase=="address" and desk then
        if not at(p,r.bay,field) then return false,"Check the night book at blue." end
        if a~="address"..c.addressSlot then return false,"That’s the old tow sheet. Use the enamel sign." end
        j.address=true;credit(j,p.key,"Corrected the address")
        change(r,"seal","Dani • One envelope was voided. Read the signed code from the desk to the driver.")
    elseif j.phase=="seal" and desk and a=="readback" and not j.relayed then
        if not at(p,r.bay,field) then return false,"Radio the signed copy from blue." end
        j.relayed=true;credit(j,p.key,"Radioed the signed code")
        change(r,"seal","Desk • Signed release "..c.seal..". Disregard the void copy.")
    elseif j.phase=="seal" and driver then
        if not at(p,r.target,field) then return false,"Open the envelope on foot beside red." end
        if a~="seal"..c.sealSlot then return false,"Voided release. The keys stay sealed. Ask the desk for the signed code." end
        j.sealed=true;credit(j,p.key,"Verified release "..c.seal)
        change(r,"approach","Dani • Keys cleared. Book the first leg at blue.")
    elseif j.phase=="approach" and desk then
        if not at(p,r.bay,field) then return false,"Book your approach at the blue desk." end
        if a~="via"..c.approach then return false,"That road is closed. Read the traffic report." end
        j.via=ways[c.approach];credit(j,p.key,"Booked "..j.via.." approach")
        change(r,if j.walk then "signal" else "admitted",if j.walk then "Dani • On foot only. Driver to the signal, spotter at blue." else "Dani • Keep red clear. Host confirms the parking spot.")
    elseif j.phase=="nightback" and j.walk and desk then
        for _,m in r.members do if not at(field.live(m.key),r.bay,field) then return false,"Return together on foot at blue." end end
        change(r,"debrief","Practice logged on the desk blotter only. No payment, slip or rep.")
    elseif j.phase=="debrief" and j.walk and a=="done" then
        r.stage="closed";change(r,"cancelled","Night desk closed. Practice left the locker unchanged.")
    else return false,"Use the current night desk action." end
    return true
end
