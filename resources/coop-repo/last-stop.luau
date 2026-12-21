-- Order 004. Sightings are radio reports, never moving world objects.
-- A separate, explicit host action is the only transition into field custody.
SuncoastLastStop={}
local L=SuncoastLastStop
local routes={
    {area="Harbor loop",plate="JF 218",first="Freight gate • heading out with the early ferry traffic.",
        a="Bait counter",b="Ice house",ca="Striped awning",cb="Silver chimneys",
        clue="Under two silver stacks. I can see vapor from the roof.",right="B"},
    {area="Motel row",plate="WH 704",first="Passed the night desk. Still rolling past the bus stop.",
        a="Laundry",b="Motor court",ca="Blue neon shirt",cb="Pink neon key",
        clue="The key went dark behind it. Now the blue shirt is flashing.",right="A"},
    {area="Produce district",plate="PZ 635",first="East of the fruit market. Last van just pulled out.",
        a="Packing shed",b="Flower stall",ca="Numbered loading doors",cb="Canvas flower carts",
        clue="Just turned in by the doors marked three and four.",right="A"},
    {area="Boardwalk",plate="BG 391",first="Off the pier road. The arcade is closing up.",
        a="Arcade",b="Skate rink",ca="Painted pinball",cb="Wheel mural",
        clue="Four wheels painted on the wall. Pinball is across the street.",right="B"},
}
local function role(r,name)
    for _,m in r.members do if m.role==name or #r.members==1 then return m.key end end
end
local function validPoint(p,parking)
    if type(p)~="table" then return false end
    for _,k in (if parking then {"x","y","z","heading"} else {"x","y","z"}) do
        if type(p[k])~="number" or not (math.abs(p[k])<100000) then return false end
    end
    return true
end
function L.lot(a,b,bay,distance)
    if not validPoint(a,true) or not validPoint(b,true) or not validPoint(bay,false) then return false end
    local x,y,z=distance(a,bay),distance(b,bay),distance(a,b)
    return x>=15 and x<=80 and y>=15 and y<=80 and z>=20 and z<=90
end
function L.route(index)
    if type(index)=="number" then return routes[index] end
end
function L.proof(index,rounds)
    local c=L.route(index)
    if not c then return nil end
    local registration=routes[(index-rounds)%#routes+1].plate
    return {area=c.area,plate=registration,stop=c.right,name=if c.right=="A" then c.a else c.b,rounds=rounds}
end
function L.begin(r,now,previous,change)
    local j=r.job
    j.started=now;j.round=0;j.index=previous%#routes
    j.stopA=r.target;j.stopB=j.alternate
    L.next(r,now,change,"Dani • Picking up the radio trail.")
end
function L.next(r,now,change,line)
    local j=r.job
    j.index=j.index%#routes+1
    j.round+=1;j.plate=L.proof(j.index,j.round).plate;j.radioAt=now+6;j.deadline=nil;j.choice=nil;j.reporter=nil
    r.target=j.stopA
    change(r,"radio",line.." Watch the next update. No car yet.")
end
function L.view(s,r,p,now,row,field)
    local j=r.job
    local c=routes[j.index]
    local driver=role(r,"driver")==p.key
    local spotter=role(r,"spotter")==p.key
    local phase=j.phase
    s.runSheet={area=c.area,plate=j.plate,round=j.round,first=c.first,a=c.a,b=c.b}
    local sheet=s.runSheet
    s.bay=nil;s.turn=nil
    if phase=="radio" or phase=="relay" or phase=="predict" then
        s.alternate=j.stopB
        if spotter then sheet.signA=c.ca;sheet.signB=c.cb end
        if phase=="radio" then
            sheet.remaining=math.max(0,math.ceil(j.radioAt-now))
            s.objective="First sighting received. Listen for Dani’s second report."
        else
            if driver or phase=="predict" then sheet.clue=c.clue end
            if phase=="relay" then
                s.objective=if driver then "Driver • Relay the new sighting to the route desk." else "Spotter • Read the two stop signs. Wait for the driver’s update."
                if driver then row("relay","Relay Dani’s update","primary") end
            else
                s.objective=if spotter then "Match Dani’s latest clue to a stop. The driver has 75 seconds once you pin it." else "The spotter is comparing both stops. Wait for the pin."
                if spotter then row("stopa","A · "..c.a);row("stopb","B · "..c.b) end
            end
        end
    elseif phase=="watch" then
        sheet.chosen=j.choice
        sheet.remaining=math.max(0,math.ceil(j.deadline-now))
        sheet.distance=if field.safeFoot(p) then math.floor(field.distance(p.pos,r.target)) else nil
        s.objective=if driver then "Driver • Stop on foot 8–24 m from red. Keep the parking space clear." else "Stay clear of red. Driver checks from 8–24 m away."
        if driver then row("watch","Check the stop on foot","primary") end
    elseif phase=="parked" then
        sheet.chosen=j.choice
        s.objective="Parked and empty on Dani’s report. Check red on both screens. Everyone stand still on foot 8–100 m away."
        if s.lead then row("place","Confirm clear • Place one Dominator","primary");row("reroute","Blocked stop · Get a new report") end
    elseif phase=="search" then
        sheet.chosen=j.choice
        s.objective=if spotter then "Verify one empty car at red. Stand beside it after three still seconds." else "Leave the car empty for the spotter to check the file."
        if spotter then row("inspect","Check parked car · "..j.plate,"primary") end
    elseif phase=="identified" then
        sheet.chosen=j.choice
        s.bay=r.bay
        s.objective=if driver then "Sign beside the empty car. Then drive alone to blue." else "Driver signs. Travel separately and check in at blue."
        if driver then row("pickup","Sign pickup & start clock","primary") end
    end
end
function L.tick(r,now,change)
    local j=r.job
    if j.phase=="radio" and now>=j.radioAt then
        change(r,"relay","Dani • Second report in. Driver has the latest sighting.")
    elseif j.phase=="watch" and now>=j.deadline then
        L.next(r,now,change,"Dani • Missed that stop. I’ve got another lead.")
    elseif j.phase~="radio" and j.phase~="watch" then return false end
    return true
end
function L.act(p,r,action,field,credit,change,now)
    local j=r.job
    local c=routes[j.index]
    if r.object or r.stage~="survey" or not field.safeFoot(p) then return false,"Stand still on foot before taking the report." end
    for _,m in r.members do
        if not field.live(m.key) or r.ready[m.key]~=r.revision then return false,"Keep both crew members in Free Roam." end
    end
    if action=="relay" and role(r,"driver")==p.key and j.phase=="relay" then
        credit(j,p.key,"Relayed Dani’s update")
        change(r,"predict",p.name.." sent the latest radio report. Compare it with the stop signs.")
    elseif (action=="stopa" or action=="stopb") and role(r,"spotter")==p.key and j.phase=="predict" then
        j.choice=if action=="stopa" then "A" else "B"
        j.reporter=p.key
        r.target=if j.choice=="A" then j.stopA else j.stopB
        j.deadline=now+75
        change(r,"watch",p.name.." pinned stop "..j.choice..". Approach on foot and leave red clear.")
    elseif action=="watch" and role(r,"driver")==p.key and j.phase=="watch" then
        if now>=j.deadline then L.next(r,now,change,"Dani • Too late for that stop.");return true end
        local d=field.distance(p.pos,r.target)
        if d<8 or d>24 then return false,"Watch from 8–24 m away, still and on foot." end
        if j.choice~=c.right then
            L.next(r,now,change,"Dani • Wrong stop. That car kept going.")
        else
            credit(j,j.reporter,"Predicted the stop")
            credit(j,p.key,"Confirmed the sighting")
            change(r,"parked","Dani • "..j.plate.." pulled in. Driver walked away. Host, check the space before placing a car.")
        end
    elseif action=="reroute" and j.phase=="parked" then
        L.next(r,now,change,"Dani • Skipping the blocked space.")
    else return false,"Review the latest sighting." end
    return true
end
