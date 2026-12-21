-- Ellis's gate book. All names, appointments and scratches are case notes.
-- There are no world, wallet, damage, persistence or vehicle APIs in this file.
SuncoastValet={}
local V=SuncoastValet
local book={
    {hotel="The Marlin",guest="R. Sol",time="18:40",other="18:10",gate="Palm",decoy="Pearl",line=2,
        detail="The valet caught the low wall just below the left headlight.",damage=1},
    {hotel="Coral House",guest="J. Bell",time="21:05",other="21:50",gate="Orchid",decoy="Ocean",line=1,
        detail="A luggage cart grazed the panel above the rear wheel.",damage=3},
    {hotel="Hotel Mirador",guest="C. Lane",time="17:15",other="17:45",gate="East",decoy="West",line=2,
        detail="The attendant’s belt buckle left a line below the door handle.",damage=2},
    {hotel="Villa Alba",guest="M. Vale",time="20:30",other="20:00",gate="Canal",decoy="Cove",line=1,
        detail="The porter found paint transfer on the corner below the grille.",damage=1},
}
local panels={"Front bumper","Driver’s door","Rear quarter"}
function V.proof(file)
    if type(file)~="number" then return nil end
    local c=book[file]
    if not c then return nil end
    return {hotel=c.hotel,guest=c.guest,time=c.time,gate=c.gate,panel=panels[c.damage],deduction=0}
end
local function valid(p)
    if type(p)~="table" then return false end
    for _,k in {"x","y","z"} do
        if type(p[k])~="number" or not (math.abs(p[k])<100000) then return false end
    end
    return true
end
function V.lot(a,b,t,distance)
    if not valid(a) or type(a.heading)~="number" or not (math.abs(a.heading)<100000) or not valid(b) or not valid(t) then return false end
    local ab,at,tb=distance(a,b),distance(a,t),distance(t,b)
    return ab>=15 and ab<=80 and at>=12 and tb>=12 and at<=150 and tb<=150 and at+tb-ab>=15
end
local function role(r,p,name)
    for _,m in r.members do
        if m.key==p.key then return #r.members==1 or m.role==name end
    end
    return false
end
local function at(p,mark,field)
    return field.safeFoot(p) and field.distance(p.pos,mark)<=8
end
function V.start(r,field,now,count,change)
    if r.stage~="survey" or r.object or not V.lot(r.target,r.bay,r.job.turn,field.distance) then
        return false,"Survey the pickup, desk and wider exit first."
    end
    for _,m in r.members do
        if r.ready[m.key]~=r.revision or not at(field.live(m.key),r.bay,field) then return false,"Both approve and stand on foot within 8 m of blue." end
    end
    local j=r.job
    j.started=now;j.file=count%#book+1
    change(r,"concierge","Ellis • We’re collecting a Paragon. Present the right booking before asking for the keys.")
    return true
end
function V.view(s,p,r,row,field)
    local j=r.job
    local c=book[j.file]
    if not c then return end
    local driver,spotter=role(r,p,"driver"),role(r,p,"spotter")
    local d={hotel=c.hotel,guest=c.guest,time=c.time,walk=j.walk,route=j.route,checked=j.checked}
    s.valet=d
    local phase=j.phase
    if phase=="returning" or phase=="returned" or phase=="clearing" then return end
    if phase=="concierge" or phase=="roster" or phase=="exitplan" then
        s.target=nil;s.turn=nil
        if phase=="concierge" then
            s.objective=if driver then "Driver • Present Ellis’s appointment at blue." else "Spotter • Wait at blue for the driver’s booking."
            if driver then row("present","Show appointment","primary") end
        elseif phase=="roster" then
            s.objective=if spotter then "Spotter • Match the appointment time and choose the approved entrance." else "Spotter has the guest list. Stay by the blue desk."
            if spotter then
                for i=1,2 do
                    local label=if i==c.line then c.time.." · "..c.gate else c.other.." · "..c.decoy
                    row("entry"..i,label.." gate")
                end
            end
        else
            s.objective=if spotter then "Spotter • Book a way out. The service arch is wider but adds a checkpoint." else "Spotter is choosing the exit. Stay at blue."
            d.extra=math.floor(field.distance(r.target,j.turn)+field.distance(j.turn,r.bay)-field.distance(r.target,r.bay))
            if spotter then row("courtyard","Direct · Courtyard");row("service","Wide · Service arch") end
        end
    elseif phase=="admitted" then
        s.bay=nil;s.turn=nil
        s.objective="Check red on both screens. Stand still on foot 8–100 m away. Only the host places the empty coupe."
        if s.lead and not j.walk then row("place","Confirm clear · Place one Paragon","primary") end
    elseif phase=="search" then
        s.bay=nil;s.turn=nil;d.note=c.detail
        s.objective=if driver then "Driver • Stand within 8 m of red. Match the old scrape to the panel." else "Keep red clear. The driver checks the damage record."
        if driver then for i,name in panels do row("panel"..i,name) end end
    elseif phase=="identified" then
        s.turn=nil
        s.objective=if driver then "Driver • Sign beside the empty coupe, then drive alone." else "Stay out of the car. Meet the driver at blue."
        if driver then row("pickup","Sign pickup & start clock","primary") end
    elseif phase=="walkback" then
        s.target=nil;s.turn=if j.route=="Wide" and not j.passed then j.turn else nil
        if s.turn then
            s.objective="Driver • Walk to the service arch and check in on foot. Spotter heads to blue."
            if driver then row("arch","Check the service arch","primary") end
        else
            s.objective="Meet on foot at blue. The spotter closes the practice inspection."
            if spotter then row("walkfinish","Review practice result","primary") end
        end
    elseif phase=="debrief" then
        s.bay=nil;s.target=nil;s.turn=nil
        s.objective="Practice complete. The old scrape costs $0. No signed slip, reputation or payment."
        row("done","Finish walk-through","primary")
    end
    if j.gate then d.gate=c.gate end
    if j.checked then d.panel=panels[c.damage] end
end
function V.act(r,p,a,field,credit,change)
    local j=r.job
    local c=book[j.file]
    if not c or r.object or r.stage~="survey" then return false,"Refresh the gate book." end
    if a=="done" and j.phase=="debrief" then
        r.stage="closed";change(r,"cancelled","Walk-through closed. No changes to the locker.");return true
    end
    if a=="arch" and j.walk and j.phase=="walkback" then
        if not at(p,j.turn,field) then return false,"Stand still within 8 m of the service arch." end
        j.passed=true;change(r,"walkback","Ellis • Arch checked. Walk to the blue desk.");return true
    elseif a=="walkfinish" and j.walk and j.phase=="walkback" then
        for _,m in r.members do
            if not at(field.live(m.key),r.bay,field) then return false,"Everyone needs to be on foot at blue." end
        end
        change(r,"debrief","Ellis • Practice only. Your appointment and inspection matched.");return true
    end
    if not at(p,r.bay,field) then return false,"Stand still on foot within 8 m of the blue desk." end
    if a=="present" and j.phase=="concierge" then
        credit(j,p.key,"Presented appointment")
        change(r,"roster","Concierge • Two bookings under "..c.guest..". Which entrance is on your line?")
    elseif j.phase=="roster" and (a=="entry1" or a=="entry2") then
        if a~="entry"..c.line then return false,"That entrance is for the other booking. Compare the time on Ellis’s card." end
        j.gate=true;credit(j,p.key,"Cleared "..c.gate.." gate")
        change(r,"exitplan","Concierge • You’re on the list. The courtyard is tight. We can open the service arch.")
    elseif j.phase=="exitplan" and (a=="courtyard" or a=="service") then
        j.route=if a=="service" then "Wide" else "Direct"
        credit(j,p.key,if a=="service" then "Booked service arch" else "Booked courtyard")
        change(r,if j.walk then "search" else "admitted",if j.walk then "Walk to red for a paper inspection. No car will appear." else "Concierge • One empty Paragon is cleared for collection. Check the space first.")
    else return false,"Use the current desk action." end
    return true
end
function V.panel(r,p,a,field,credit,change,now)
    local j=r.job;local c=book[j.file]
    if not c or j.phase~="search" or not role(r,p,"driver") or not at(p,r.target,field) then return false,"Driver, stand still on foot within 8 m of red." end
    if a~="panel"..c.damage then return false,"That panel was clear on arrival. Check the valet note again." end
    if j.walk then
        if r.object or r.stage~="survey" then return false,"Practice paused." end
    else
        local ok,reason=field.act(p.id,{"inspect"})
        if not ok then return false,reason end
    end
    j.checked=true;j.found=now;credit(j,p.key,"Logged pre-existing scrape")
    change(r,if j.walk then "walkback" else "identified","Ellis • "..panels[c.damage].." marked before pickup. No deduction.")
    return true
end
