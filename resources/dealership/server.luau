local last = {}
local function allowed(src)
    if not player(src) then return false end
    local t = now()
    if last[src] and t-last[src] < 0.5 then return false end
    last[src] = t
    return true
end
net.on("dealership:open", function(src)
    if not allowed(src) then return end
    local cash = call("online","balance",src)
    if type(cash) ~= "number" then return net.emit(src,"dealership:catalog",{error="Your wallet is unavailable. Refresh shortly."}) end
    local p = player(src)
    local nearest, distance = "Dealership", math.huge
    if p and p.pos then
        for _, d in DEALER_LOCATIONS do
            local dx,dy=p.pos.x-d.x,p.pos.y-d.y
            local meters=math.sqrt(dx*dx+dy*dy)
            if meters<distance then nearest,distance=d.name,meters end
        end
    end
    net.emit(src,"dealership:catalog",{cash=cash,cars=DEALER_CATALOG,nearby=false,dealer=nearest,
        distance=if distance<math.huge then math.floor(distance) else nil,
        purchaseEnabled=false,revision="Build 196 reference catalog"})
end)
-- Build 196 has no supported quote/committed purchase API. No debit handlers.
on("player_left",function(p) last[p.id]=nil end)
