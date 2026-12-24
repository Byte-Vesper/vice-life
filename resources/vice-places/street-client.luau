-- The game and FasterMP own the robbery. Only listen to their published
-- client site pulse. Never forward it or infer money from an object's state.
local sites,handles={},{}
local ticket,untilTime,coffee,stopped,quiet=nil,0,nil,false,false
local function coord(n) return type(n)=="number" and math.abs(n)<100000 end
local function position()
    local mine=me()
    local p=mine and player(mine.id)
    local pt=p and p.pos
    if pt and coord(pt.x) and coord(pt.y) and coord(pt.z) then return pt end
end
local function nearby()
    local pt=position()
    local best,short=nil,32^2
    for id,s in sites do
        if s.expires<=now() then sites[id]=nil
        elseif pt and math.abs(pt.z-s.z)<=7 then
            local d=(pt.x-s.x)^2+(pt.y-s.y)^2
            if d<short then best,short=s,d end
        end
    end
    return best
end
local function notice(title,line)
    if ui and ui.game_notice then
        local ok,shown=pcall(ui.game_notice,"card",title,line,5)
        if ok and shown then return end
    end
    if ui and ui.notify then ui.notify(title.." · "..line,4800) end
end
local function remove(id)
    if target and target.remove then pcall(target.remove,id) end
    handles[id]=nil
end
local function clearFriends()
    for id,h in handles do if h.friend then remove(id) end end
    ticket=nil;untilTime=0
end
local function hideCoffee()
    if coffee then remove(coffee);coffee=nil end
end
local function muted()
    if stopped then return true end
    return (GetawayView and GetawayView.active()) or (next(sites)~=nil and nearby()~=nil)
end
local function update()
    local value=muted()
    if quiet~=value then
        quiet=value
        if quiet then clearFriends();hideCoffee() end
        if StreetView.changed then StreetView.changed(quiet) end
    end
end
net.on("sixm:robbery",function(kind,actor,x,y,z,loot,room,slid)
    if stopped or kind~="site" or not coord(x) or not coord(y) or not coord(z)
        or type(room)~="number" or room==0 or room%1~=0 then return end
    if GetawayView then GetawayView.site(actor,x,y,z) end
    local key=tostring(room).."/"..math.floor(x).."/"..math.floor(y)
    local n=0
    for id,s in sites do if s.expires<=now() then sites[id]=nil else n+=1 end end
    if n>=64 and not sites[key] then return end
    sites[key]={x=x,y=y,z=z,expires=now()+5,
        used=if type(loot)=="table" then math.min(#loot,64) else 0,
        opened=if type(slid)=="table" then math.min(#slid,32) else 0}
    update()
end)
register_command("shopcheck",function()
    local s=nearby()
    if not s then return notice("Shop sync","No recent shared shop signal here.") end
    notice("Shop sync · Nearby","Shared changes "..s.used.." · Moving parts "..s.opened.." · No payout data")
end,{help="Check a nearby native shop signal on this PC",usage="/shopcheck"})
local function add(spec,entry)
    if not target or not target.add or not target.remove then return end
    local ok,id=pcall(target.add,spec)
    if ok and type(id)=="number" then handles[id]=entry;return id end
end
local counter
local function counterView(pt)
    counter=pt
    hideCoffee()
    if not pt or muted() then return end
    coffee=add({kind="zone",zone={x=pt.x,y=pt.y,z=pt.z,radius=1.25},distance=2,
        label="Take two coffees · Free"},{counter=pt.key})
end
local function refreshMute()
    local was=quiet
    update()
    if was and not quiet and counter then counterView(counter) end
end
net.on("places:counter",counterView)
net.on("sunset:street",function(v)
    if stopped or type(v)~="table" then return end
    if not v.ticket or muted() then return clearFriends() end
    untilTime=now()+5
    if ticket==v.ticket then return end
    clearFriends();ticket=v.ticket;untilTime=now()+5
    for i,r in v.rows do
        add({kind="player",player=r.friend,label=r.label,distance=4},{friend=r.friend,index=i,night=v.night or r.night,porch=r.porch,corner=r.corner,palma=r.palma,bell=r.bell,mat=r.mat,blue=r.blue})
    end
    if v.title and v.line and not (IsNuiFocused and IsNuiFocused()) then notice(v.title,v.line) end
end)
local function allowed(id,what)
    local h=handles[id]
    if not h or muted() or not what then return false end
    if (h.night or h.porch or h.palma or h.corner or h.bell or h.mat or h.blue) and IsNuiFocused and IsNuiFocused() then return false end
    if h.porch and StreetView.porchCovered and StreetView.porchCovered() then return false end
    if h.counter then return what.kind=="zone" end
    return h.friend and ticket~=nil and now()<untilTime and what.kind=="player" and what.player==h.friend
end
local function selectAction(id,what)
    local h=handles[id]
    if not h then return false end
    if not allowed(id,what) then return true end
    if h.counter then net.emit("places:ask",{action="coffee",key=h.counter})
    else
        local stamp=ticket
        clearFriends()
        net.emit("sunset:pick",{ticket=stamp,index=h.index})
    end
    return true
end
local nextCheck=0
on("tick",function()
    if stopped or now()<nextCheck then return end
    nextCheck=now()+0.25
    if quiet or next(sites) then refreshMute() end
    if ticket and now()>=untilTime then clearFriends() end
end)
on("resource_stopping",function()
    stopped=true;clearFriends();hideCoffee();sites={};counter=nil
end)
StreetView={porchReady=function(friend,count)
    if not friend or not ticket or now()>=untilTime or count<1 then return false end
    local n=0
    for _,h in handles do
        if h.porch and h.friend==friend then n+=1 end
    end
    return n==count
end,clearBlue=function()
    for id,h in handles do if h.blue then remove(id) end end
end,clearMat=function()
    for id,h in handles do if h.mat then remove(id) end end
end,clearBell=function()
    for id,h in handles do if h.bell then remove(id) end end
end,clearCorner=function()
    for id,h in handles do if h.corner then remove(id) end end
end,clearPorch=function()
    for id,h in handles do if h.porch then remove(id) end end
end,refresh=refreshMute,muted=muted,owns=function(id) return handles[id]~=nil end,allowed=allowed,pick=selectAction}
