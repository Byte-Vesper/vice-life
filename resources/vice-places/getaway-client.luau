-- The shop scene stays with FasterMP. Forward no coordinates, room IDs, loot,
-- object data or amounts. City Guide only gets the token of our own outing.
GetawayView={}
local stage,route,sent,wasDown,stopped=nil,nil,nil,nil,false
local nextHorn=0
local function cue(title,line)
    if ui and ui.game_notice then
        local ok,shown=pcall(ui.game_notice,"card",title,line,6)
        if ok and shown then return end
    end
    if ui and ui.notify then ui.notify(title.." · "..line,6200) end
end
local function release()
    if route and map and map.waypoint_release then pcall(map.waypoint_release,route.id) end
    route=nil
end
local function pin(pos,force)
    if route and pos and not force and route.x==pos.x and route.y==pos.y and route.z==pos.z then return true end
    release()
    if not pos then return true end
    if not map or not map.route or not map.waypoint_release then return false end
    if not force and waypoint then
        local ok,x=pcall(waypoint)
        if ok and x~=nil then return false end
    end
    local ok,done,id=pcall(map.route,pos.x,pos.y,pos.z)
    if not ok or not done or type(id)~="number" then return false end
    route={x=pos.x,y=pos.y,z=pos.z,id=id}
    return true
end
local function reset()
    stage=nil;sent=nil;wasDown=nil;nextHorn=0;release()
end
function GetawayView.active()
    return stage and stage.phase~="invite" or false
end
local function hud()
    if StreetView and StreetView.refresh then StreetView.refresh() end
end
local titles={invite="Getaway invitation",out="Getaway",pickup="Pickup",escape="On the move",
    ["return"]="Regroup",together="Meetup",closed="Getaway closed",done="Getaway complete"}
net.on("getaway:cue",function(s)
    if stopped or type(s)~="table" or type(s.token)~="string" or not titles[s.phase] then return end
    if s.phase=="done" or s.phase=="closed" then
        if stage and s.token~=stage.token then return end
        reset();hud();cue(titles[s.phase],s.line);return
    end
    if stage and stage.token~=s.token then reset() end
    stage=s;hud()
    local who=me and me()
    local role=if who and who.id==s.driver then "Driver" else "Inside"
    local placed=pin(s.pin,s.force)
    cue(titles[s.phase].." · "..role,s.line..(if placed then "" else " /getaway gps for directions."))
end)
function GetawayView.site(actor,x,y,z)
    if stopped or not stage or stage.phase~="out" or actor~=stage.runner or not now or not me or not player then return end
    local who=me();local p=who and player(who.id)
    if not p or not p.pos or (who.id~=stage.runner and who.id~=stage.driver) then return end
    local limit=if who.id==stage.runner then 35 else 120
    if (p.pos.x-x)^2+(p.pos.y-y)^2+(p.pos.z-z)^2>limit^2 then return end
    if sent and now()-sent<3 then return end
    sent=now()
    net.emit("getaway:seen",stage.token)
end
on("tick",function()
    if stopped or not stage or (stage.phase~="out" and stage.phase~="pickup") or not car or not car.horn or not now then return end
    local mine=me and me()
    if not mine or mine.id~=stage.driver then return end
    local ok,held=pcall(car.horn)
    if ok and held and wasDown==false and now()>=nextHorn then
        nextHorn=now()+8
        net.emit("getaway:signal",stage.token)
    end
    wasDown=if ok then held else nil
end)
on("resource_stopping",function() stopped=true;reset() end)
