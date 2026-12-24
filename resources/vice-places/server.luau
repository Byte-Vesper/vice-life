-- City Guide. Shops are destinations. Online and the existing menus own all trades.
local directory,index,counters,actors={}, {}, {}, {}
local visitors,revision,ready,writing={},0,false,false
local function point(p)
    return type(p)=="table" and type(p.x)=="number" and math.abs(p.x)<100000
        and type(p.y)=="number" and math.abs(p.y)<100000
        and type(p.z)=="number" and math.abs(p.z)<100000
end
local function metres(p,q,flat)
    if not point(p) or not point(q) then return math.huge end
    return math.sqrt((p.x-q.x)^2+(p.y-q.y)^2+(if flat then 0 else (p.z-q.z)^2))
end
local function free(p)
    return p and type(p.key)=="string" and p.key~="" and p.zone==0
        and point(p.pos) and (not p.health or p.health>0)
end
local function still(p)
    return free(p) and metres(p.velocity,{x=0,y=0,z=0})<=0.45
end
local function foot(p) return still(p) and p.car==false end
if AwningDispatch then AwningDispatch({free=free,foot=foot,dist=metres}) end
local palma
local function crew(id)
    local ok,result=pcall(call,"coop-deliveries","city_crew",id)
    return if ok and type(result)=="table" then result else {}
end
local streetMeet,lodge,lifts,activityBusy
if SecondSunset then SecondSunset({free=free,foot=foot,point=point,dist=metres,
    bindActivity=function(fn) activityBusy=fn end,
    meetup=function(...) return streetMeet(...) end,
    social=function(...) if lodge then return lodge.social(...) end end,
    tell=function(id,title,line) net.emit(id,"places:notice",{title=title,line=line}) end}) end
local function identity(p)
    local v=visitors[p.id]
    if not v or v.key~=p.key then
        v={key=p.key,nextTap=0,sendAfter=0,saveAfter=0}
        visitors[p.id]=v
    end
    return v
end
local function tell(id,title,line)
    net.emit(id,"places:notice",{title=title,line=line})
end
local function safeName(s)
    return type(s)=="string" and #s>0 and #s<=100 and not string.find(s,"[%c~]")
end
local function actorGone(key)
    local old=actors[key]
    if old then
        pcall(npc.remove,old.id)
        actors[key]=nil
    end
end
local function exact(p)
    return point(p) and type(p.heading)=="number" and p.heading>=0 and p.heading<=360
end
local function syncStaff(shop)
    local k=shop.key
    local location=counters[k]
    if not exact(location) or metres(location,shop,true)>shop.radius then actorGone(k);return end
    local a=actors[k]
    if a and a.location~=location then actorGone(k) end
    if not actors[k] then
        local dealer=shop.kind=="dealer"
        local food=shop.kind=="market" or shop.kind=="cafe"
        local ok,id=pcall(npc.create,{model=if dealer then "2c03011a2e8361ca" else "cd5b239e95b81aca",
            name=if food then "Counter host" elseif dealer then "Sales desk" else "Stylist",x=location.x,y=location.y,z=location.z,
            heading=location.heading,zone=0,invincible=true,frozen=true,
            interact=if food then "Take two coffees · Free" elseif dealer then "Browse the showroom" else "Free fitting"})
        if ok and type(id)=="number" and id>0 then actors[k]={id=id,location=location} end
    end
end
-- Door rows live in their own key namespace. Old builds only read clerk keys.
local function entrance(k) return "door:"..k end
local function refresh()
    local fresh,ordered={},{}
    local function add(k,kind,name,x,y,z,r)
        if fresh[k] then return end
        local s={key=k,kind=kind,name=name,x=x,y=y,z=z,radius=r}
        fresh[k]=s;table.insert(ordered,s)
    end
    for _,s in CityShops do add(s.key,"style",s.name,s.x,s.y,5,60) end
    local ok,rules=pcall(call,"online","dealer_rules")
    if ok and type(rules)=="table" and type(rules.locations)=="table" and type(rules.radius)=="number"
        and rules.radius>0 then
        for _,d in rules.locations do
            if #ordered>=40 then break end
            if point(d) and safeName(d.name) then
                local k="lot/"..d.name.."/"..tostring(d.x).."/"..tostring(d.y)
                add(k,"dealer",d.name,d.x,d.y,d.z,math.min(60,rules.radius))
            end
        end
    end
    for _,s in CityServices do
        fresh[s.key]=s
        if s.kind=="market" then
            -- Keep the real clerk. Reuse a surveyed point for coffee without
            -- putting another actor in the shop's robbery scene.
            local pt=counters[s.key]
            s.desk=if exact(pt) and metres(pt,s,true)<=s.radius then pt else nil
        elseif s.kind=="cafe" then
            syncStaff(s);s.desk=actors[s.key] and actors[s.key].location
        end
    end
    for k in actors do if not fresh[k] then actorGone(k) end end
    local changed=#ordered~=#directory
    for i,s in ordered do
        syncStaff(s)
        local a=actors[s.key]
        if a then s.desk=a.location end
        local door=counters[entrance(s.key)]
        if not a and exact(door) and metres(door,s,true)<=s.radius then s.door=door end
        local old=directory[i]
        if not old or old.key~=s.key or old.z~=s.z or old.desk~=s.desk or old.door~=s.door or old.radius~=s.radius then changed=true end
    end
    if changed then revision+=1 end
    index=fresh;directory=ordered
end
local function nearest(p,kind,inBlock)
    local match,best=nil,math.huge
    for _,s in directory do
        if kind and kind~=s.kind then continue end
        local d=metres(p.pos,s,true)
        if d<best and (not inBlock or d<=s.radius) then match=s;best=d end
    end
    return match
end
local function view(s)
    if not s then return nil end
    local pt=s.desk or s.door or s
    return {key=s.key,name=s.name,kind=s.kind,x=pt.x,y=pt.y,z=pt.z,staff=s.desk~=nil and s.kind~="market",door=s.door~=nil}
end
-- A directory entry describes a block. A placed door or clerk describes a floor.
local function inBlock(p,s)
    if not s or metres(p.pos,s,true)>s.radius then return false end
    local at=s.desk or s.door
    return not at or math.abs(p.pos.z-at.z)<=5
end
local function localShop(p,v)
    local chosen=v.destination and index[v.destination]
    if chosen and (chosen.kind=="style" or chosen.kind=="dealer") and inBlock(p,chosen) then return chosen end
    local best,d=nil,math.huge
    for _,s in directory do
        if inBlock(p,s) then
            local dist=metres(p.pos,s.desk or s.door or s,true)
            if dist<d then best=s;d=dist end
        end
    end
    return best
end
local function surveyShop(p,v)
    -- Allow an admin to repair a bad floor from the actual sidewalk.
    local chosen=v.destination and index[v.destination]
    if chosen and (chosen.kind=="style" or chosen.kind=="dealer") and metres(p.pos,chosen,true)<=chosen.radius then return chosen end
    return localShop(p,v) or nearest(p,nil,true)
end
local function atStop(p,s)
    if not foot(p) or not inBlock(p,s) then return false end
    local at=s.desk or s.door
    return not at or metres(p.pos,at)<=6
end
if PalmaDispatch then
    palma=PalmaDispatch({free=free,foot=foot,dist=metres,
        idle=function(p)
            return crew(p.id).busy==false and not (activityBusy and activityBusy(p))
                and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
        end,
        lot=function(p,q)
            local s=nearest(p,"dealer",true)
            if s and atStop(p,s) and atStop(q,s) then return s.key end
        end})
end
local serial=0
local function dropTrip(v)
    local t=v.trip
    if t then t.closed=true;v.trip=nil end
end
-- A café invitation is independent of employment. If either player is in
-- a crew, it must be this pair. An unavailable crew read is not consent.
local function coffeePair(p,q,c,other)
    if not free(p) or not free(q) or p.key==q.key or c.busy~=false or other.busy~=false then return false end
    return (not c.partner and not other.partner) or (c.partner==q.id and other.partner==p.id)
end
-- A meetup shares stop-level arrivals only. Both crew links must still agree.
local function tripFor(p,v,c)
    local t=v.trip
    if not t then return end
    local id=t.other[p.id]
    local q=id and player(id)
    local w=id and visitors[id]
    local other=id and crew(id)
    if t.closed or now()>t.expires or not index[t.key] or not free(q) or not w or w.key~=q.key
        or w.trip~=t or v.destination~=t.key or w.destination~=t.key or not other
        or (t.coffee and not coffeePair(p,q,c,other))
        or (not t.coffee and (c.partner~=id or c.busy or other.partner~=p.id or other.busy)) then
        dropTrip(v);return
    end
    return t,q
end
local function inspectOffer(p,v,c)
    local offer=v.offer
    if offer and now()<=offer.untilTime and c.partner==offer.from and index[offer.key] then
        local sender=player(offer.from)
        local owner=visitors[offer.from]
        local link=crew(offer.from)
        if free(sender) and sender.key==offer.owner and owner and owner.key==sender.key
            and owner.destination==offer.key and link.partner==p.id and not link.busy then return index[offer.key] end
    end
    v.offer=nil
end
local function browse(p,v,data)
    local c=crew(p.id)
    local sheet={seq=data.seq,locations={},paired=c.partner~=nil,busy=c.busy==true,parked=v.park~=nil}
    if lifts then sheet.lift=lifts.info(p,v) end
    local invite=inspectOffer(p,v,c)
    if invite then
        sheet.invite=invite.name;sheet.token=v.offer.token
        -- Display only. Acceptance still checks the live offer and crew.
        sheet.inviteFor=math.max(0,v.offer.untilTime-now())
    end
    for _,shop in directory do
        local s=view(shop)
        s.distance=math.floor(metres(s,p.pos,true)+0.5)
        table.insert(sheet.locations,s)
    end
    sheet.services={}
    for _,s in CityServices do
        local pt=view(s);pt.sample=CityFoodSample(s);pt.distance=math.floor(metres(s,p.pos,true)+0.5)
        table.insert(sheet.services,pt)
    end
    table.sort(sheet.services,function(a,b) return a.distance<b.distance end)
    table.sort(sheet.locations,function(a,b)
        return if a.distance==b.distance then a.key<b.key else a.distance<b.distance
    end)
    local at=localShop(p,v)
    v.survey=nil
    if at then sheet.here=at.name end
    if not c.busy and foot(p) then
        if at then sheet.visit=at.key;sheet.service=at.kind end
        if ready and not writing and is_admin(p.id) then
            local site=surveyShop(p,v)
            if site and not counters[site.key] then
                serial+=1
                v.survey={key=site.key,pos=table.clone(p.pos),expires=now()+30,revision=revision,token=serial}
                sheet.survey={name=site.name,token=serial,placed=site.door~=nil}
            end
        end
    end
    local t,q=tripFor(p,v,c)
    if t then
        sheet.meeting=index[t.key].name
        sheet.partnerHere=not t.done and t.seen[q.id]==true and atStop(q,index[t.key])
        sheet.bothHere=t.done==true
    end
    if v.destination and index[v.destination] then sheet.destination=index[v.destination].name;sheet.selected=v.destination end
    sheet.canEnd=v.destination~=nil or v.parkingRoute==true or v.privatePin~=nil
    net.emit(p.id,"places:directory",sheet)
end

local function driver(p)
    if not still(p) or not p.car or not p.car.driver or not p.car.object then return end
    local o=object(p.car.object)
    if o and o.id==p.car.object and o.kind=="vehicle" and o.zone==0 and type(o.quiet)=="number"
        and o.quiet>=0 and o.quiet<=2 and metres(p.pos,o.pos)<=6 then return o end
end
local function garage(p,v,data)
    local cars={}
    local ok,list=pcall(call,"online","garage_cars",p.id)
    local known=ok and type(list)=="table"
    if known then
        for _,car in list do
            if type(car)=="table" and safeName(car.name) and type(car.paid)=="number" and car.paid>=0 then
                table.insert(cars,{name=car.name,paid=math.floor(car.paid)})
            end
            if #cars>=10 then break end
        end
    end
    local o=driver(p)
    local at=nearest(p,"dealer",true)
    local sheet={seq=data.seq,known=known,cars=cars,parked=v.park~=nil}
    if o and at and known and not crew(p.id).busy then
        for _,car in list do
            if car.model and car.model==o.model then sheet.finish=o.id;break end
        end
    end
    v.garage=nil
    if lodge and known and #cars>0 and lodge.atBay(p) then
        serial+=1
        sheet.ticket=serial
        v.garage={ticket=serial,cars=cars,expires=now()+30}
    end
    net.emit(p.id,"places:garage",sheet)
end
local function visit(p,s,exactOnly)
    if s and s.kind~="dealer" and s.kind~="style" then return tell(p.id,s.name,"Use the local service on foot.") end
    if not foot(p) then return tell(p.id,"Park and step out","Stand still on foot to visit.") end
    if not inBlock(p,s) then
        return tell(p.id,"Outside the shop","Find a stop in City Guide first.")
    end
    if exactOnly then
        local stop=if exactOnly=="door" then s.door else s.desk
        if not stop or metres(p.pos,stop)>(if exactOnly=="door" then 4 else 3) then return end
    end
    if crew(p.id).busy then return tell(p.id,"Delivery in progress","Finish the run before shopping.") end
    net.emit(p.id,"places:open",{kind=s.kind,place=s.name,key=s.key})
end
local function setPin(p,v,s,meeting)
    v.liftChoice=nil
    if v.destination~=s.key then dropTrip(v);v.offer=nil end
    v.privatePin=nil;v.parkingRoute=nil;v.destination=s.key;v.route=s.key;v.anchor=s.desk or s.door;v.settled=nil
    local dest=view(s)
    dest.sample=CityFoodSample(s)
    if lifts and not meeting then dest.lift=lifts.info(p,v) end
    net.emit(p.id,"places:route",dest)
    return true
end
local function pin(p,v,s)
    if not s then return tell(p.id,"Location changed","Refresh City Guide.") end
    if crew(p.id).busy then return tell(p.id,"Delivery GPS kept","Finish your delivery first.") end
    if lifts then lifts.stop(p.id) end
    return setPin(p,v,s)
end
local function linkTrip(id,from,v,w,s,coffee)
    dropTrip(v);dropTrip(w)
    local t={other={[id]=from,[from]=id},key=s.key,expires=now()+900,seen={},coffee=coffee}
    v.trip=t;w.trip=t
end
if CityLift then
    lifts=CityLift({
        free=free,foot=foot,dist=metres,still=still,session=identity,crew=crew,tell=tell,
        busy=function(p) return activityBusy and activityBusy(p) end,
        shop=function(k) return index[k] end,
        clear=function(v)
            dropTrip(v);v.privatePin=nil;v.parkingRoute=nil;v.destination=nil;v.offer=nil
            v.liftChoice=nil;v.route=nil;v.anchor=nil;v.settled=nil
        end,
        depart=function(p,q,s)
            local v,w=identity(p),identity(q)
            if pin(q,w,s) then
                v.offer=nil;v.liftChoice=nil
                linkTrip(p.id,q.id,v,w,s)
                tell(p.id,s.name,"Both aboard. Your driver has the route.")
            end
        end,
    })
end
local function share(p,v,key)
    local s=key and index[key]
    local c=crew(p.id)
    local partner=c.partner and player(c.partner)
    if not s or v.destination~=key then return tell(p.id,"Pick a place first","Only public stops can be shared.") end
    if not free(partner) or c.busy or partner.key==p.key then
        return tell(p.id,"Meetup unavailable","Form a delivery crew between jobs.")
    end
    if lifts and (lifts.active(p.id) or lifts.active(partner.id)) then
        return tell(p.id,"Pickup active","Cancel the pickup before sharing another route.")
    end
    if v.sendAfter>now() then return tell(p.id,"Just sent","Give your partner a moment.") end
    serial+=1;v.sendAfter=now()+12
    identity(partner).offer={owner=p.key,from=p.id,key=key,untilTime=now()+90,token=serial}
    tell(partner.id,s.name,"Face your partner to accept or use City Guide → Places & crew.")
    tell(p.id,"Meetup sent",s.name)
end
local function addressPin(p,v,pt,bay)
    if lifts then lifts.stop(p.id) end
    dropTrip(v);v.destination=nil;v.route=nil;v.parkingRoute=nil;v.offer=nil
    local name=if bay then "My parking bay" else "Sundial · Room 8"
    local key=if bay then "private-bay" else "private-door"
    v.privatePin={owner=lodge.owner(p),pt=pt,key=key}
    net.emit(p.id,"places:route",{kind="home",name=name,x=pt.x,y=pt.y,z=pt.z,key=key})
end
-- Suggest a public café only when neither player has directions in use.
-- Keep the stop server-side until the named guest accepts face-to-face.
local function canPlan(p)
    local v=identity(p)
    if v.route or v.privatePin or v.parkingRoute or (v.offer and now()<=v.offer.untilTime)
        or (v.trip and not v.trip.closed and not v.trip.done and now()<v.trip.expires)
        or (lifts and lifts.active(p.id)) or (activityBusy and activityBusy(p)) then return false end
    return true
end
local function coffeeStop(p,q)
    if not foot(p) or not foot(q) or metres(p.pos,q.pos)>4
        or not coffeePair(p,q,crew(p.id),crew(q.id)) or not canPlan(p) or not canPlan(q) then return end
    local best,d=nil,math.huge
    for _,s in CityServices do
        if s.kind~="cafe" or index[s.key]~=s then continue end
        if atStop(p,s) or atStop(q,s) then return end
        local range=metres(p.pos,s.desk or s,true)
        if range<d then best=s;d=range end
    end
    return best
end
local function coffeeTrip(p,q,key)
    local s=coffeeStop(p,q)
    if not s or s.key~=key then return end
    local v,w=identity(p),identity(q)
    -- Both checks and both writes run in this single server callback.
    setPin(p,v,s,true);setPin(q,w,s,true)
    linkTrip(p.id,q.id,v,w,s,true)
    for _,id in {p.id,q.id} do tell(id,s.name,"Coffee run · Meet on foot. No job or fare.") end
end
if Sundial then
    lodge=Sundial({busy=function(p) return activityBusy and activityBusy(p) end,palma=palma,point=point,free=free,dist=metres,foot=foot,crew=crew,tell=tell,driver=driver,route=addressPin,
        coffeeStop=coffeeStop,coffeeTrip=coffeeTrip})
end
-- Look up one actual car, never a client-supplied model, price or command.
local function browseCar(p,v,data)
    local id=data.object
    if type(id)~="number" or id%1~=0 or id<1 or id>2147483647 or not data.seq then return end
    if now()<(v.lookupAfter or 0) then return end
    v.lookupAfter=now()+1
    local function reply(name)
        net.emit(p.id,"places:model",{seq=data.seq,object=id,name=name})
    end
    if not foot(p) or crew(p.id).busy or (wanted and wanted.get and (wanted.get(p.id) or 0)>0) then return reply() end
    local o=object(id)
    if not o or o.id~=id or o.zone~=0 or o.kind~="vehicle" or metres(p.pos,o.pos)>4
        or type(o.quiet)~="number" or not (o.quiet>=0 and o.quiet<=2) or type(o.model)~="string" then return reply() end
    local ok,catalog=pcall(call,"online","dealer_catalog")
    if ok and type(catalog)=="table" then
        for _,item in catalog do
            if type(item)=="table" and type(item.model)=="string" and item.model:lower()==o.model:lower()
                and type(item.name)=="string" and #item.name<=80 and item.name:match("^[%w][%w _%-]*$") then
                return reply(item.name)
            end
        end
    end
    reply()
end
local saveDoor
local function act(p,v,data)
    local id=p.id
    local kind=data.action
    if (kind=="house" or kind=="living") and lodge then return lodge.act(p,v,data) end
    if kind=="coffee" and lodge then
        local s=index[data.key]
        if s and s.kind=="market" and s.desk and v.market==s.desk and foot(p)
            and metres(p.pos,s.desk)<=3 and not crew(p.id).busy then lodge.coffee(p,s) end
        return
    end
    if kind=="lift" and lifts then return lifts.act(p,v,data) end
    if kind=="model" then return browseCar(p,v,data) end
    if kind=="directory" then return browse(p,v,data) end
    if kind=="garage" then return garage(p,v,data) end
    if kind=="route" and type(data.key)=="string" then return pin(p,v,index[data.key]) end
    if kind=="nearest" and (data.kind=="dealer" or data.kind=="style") then return pin(p,v,nearest(p,data.kind,false)) end
    if kind=="entrance" then return saveDoor(p,v,data) end
    if kind=="end" and (v.destination or v.parkingRoute or v.privatePin) then
        if lifts then lifts.stop(id) end
        local t,q=tripFor(p,v,crew(id))
        if t and not t.done then tell(q.id,index[t.key].name,"Meetup ended. Your directions are yours to keep.") end
        dropTrip(v);v.privatePin=nil;v.destination=nil;v.route=nil;v.parkingRoute=nil;v.offer=nil
        net.emit(id,"places:endRoute",{reset=true})
        return tell(id,"City Guide","Stop cleared.")
    end
    if kind=="visit" then
        local s=if data.key then index[data.key] else localShop(p,v)
        return visit(p,s,if data.door==true then "door" else false)
    end
    if kind=="meet" then return share(p,v,data.key) end
    if kind=="accept" then
        local s=inspectOffer(p,v,crew(id))
        if s and v.offer.token==data.token then
            local from=v.offer.from
            if pin(p,v,s) then
                v.offer=nil
                local w=visitors[from]
                linkTrip(id,from,v,w,s)
                tell(from,s.name,"Your partner accepted the meetup.")
            end
            return
        end
        return tell(id,"Meetup expired","Ask your partner for another pin.")
    end
    if kind=="parking" then
        if not v.park then return tell(id,"No parking pin","Park, stop for a moment, then step out.") end
        if crew(id).busy then return tell(id,"Delivery GPS kept","Finish your delivery first.") end
        if lifts then lifts.stop(id) end
        net.emit(id,"places:route",{name="Last parking spot",kind="park",x=v.park.x,y=v.park.y,z=v.park.z})
        dropTrip(v);v.privatePin=nil;v.destination=nil;v.route=nil;v.parkingRoute=true;v.offer=nil
        return
    end
    if kind=="retrieve" and lodge then
        local offer=v.garage
        v.garage=nil
        if not offer or offer.ticket~=data.ticket or offer.expires<now() or type(data.slot)~="number"
            or data.slot%1~=0 or not offer.cars[data.slot] or now()<(v.carAfter or 0) then
            return tell(id,"Garage unchanged","Return to My garage for a fresh list.")
        end
        local chosen=offer.cars[data.slot]
        if not chosen.name:match("^[%w _%-]+$") or string.lower(chosen.name)=="save" then return end
        local ok,list=pcall(call,"online","garage_cars",id)
        if not ok or type(list)~="table" then return tell(id,"Garage unavailable","Check Online first.") end
        for _,car in list do
            if car.name==chosen.name and car.paid==chosen.paid then
                if not lodge.garageClear(p) then
                    return tell(id,"Garage unchanged","Stand by your clear bay. Everyone must be out of their cars and 8 m away.")
                end
                v.carAfter=now()+20
                return net.emit(id,"places:retrieve",{ticket=offer.ticket,slot=data.slot,name=chosen.name})
            end
        end
        return tell(id,"Garage changed","Check your car list again.")
    end
    if kind=="finish" then
        local o=driver(p)
        local s=nearest(p,"dealer",true)
        if not o or o.id~=data.object or not s or crew(id).busy or v.saveAfter>now() then
            return tell(id,"Finish unchanged","Park your garage car at a dealer and check again.")
        end
        local ok,list=pcall(call,"online","garage_cars",id)
        if ok and type(list)=="table" then
            for _,car in list do
                if car.model and car.model==o.model then
                    v.saveAfter=now()+8
                    -- Online's own command checks the exact issued car and owns the write.
                    return net.emit(id,"places:save",{object=o.id})
                end
            end
        end
        tell(id,"Finish unchanged","Check that this is your Online garage car.")
    end
end
local function handle(id,data)
    local p=player(id)
    if id<=0 or not free(p) or type(data)~="table" or type(data.action)~="string" then return end
    if data.seq~=nil and (type(data.seq)~="number" or not (data.seq>=0 and data.seq<1e9)) then return end
    if data.key~=nil and (type(data.key)~="string" or #data.key>200) then return end
    local v=identity(p)
    local read=data.action=="directory" or data.action=="garage"
    local lane=if read then "readAfter" else "nextTap"
    if (v[lane] or 0)>now() then return end
    v[lane]=now()+0.22
    refresh()
    act(p,v,data)
end
-- Resolve a public stop in the same visitor session the phone uses. The
-- street list holds the route or invitation stamp on the server, never on a peer.
streetMeet=function(p,q,verb,stamp)
    if lifts and (lifts.active(p.id) or lifts.active(q.id)) then return end
    local v=visitors[p.id]
    if not v or v.key~=p.key or not (v.offer or v.destination) or not foot(p) or not foot(q)
        or p.key==q.key or metres(p.pos,q.pos)>4 then return end
    local a,b=crew(p.id),crew(q.id)
    if a.busy or b.busy or a.partner~=q.id or b.partner~=p.id then return end
    local offered=inspectOffer(p,v,a)
    if offered then
        local token=v.offer.token
        if not verb then return "accept",token,"Set GPS · "..offered.name end
        if verb=="accept" and stamp==token then handle(p.id,{action="accept",token=token}) end
        return
    end
    local s=index[v.destination]
    if not s or v.sendAfter>now() or v.trip and not v.trip.closed and now()<=v.trip.expires then return end
    if not verb then return "meet",s.key,"Share stop · "..s.name end
    if verb=="meet" and stamp==s.key then handle(p.id,{action="meet",key=s.key}) end
end
net.on("places:ask",handle)
net.on("places:hello",function(id)
    local p=player(id)
    if free(p) then identity(p).revision=-1 end
end)
on("npc_interact",function(id,n)
    local p=player(id)
    if not free(p) then return end
    for k,a in actors do
        if a.id==n then
            refresh()
            if actors[k]==a then
                local s=index[k]
                if lodge and (s.kind=="market" or s.kind=="cafe") and foot(p) and metres(p.pos,s.desk)<=3 then
                    lodge.coffee(p,s)
                else visit(p,s,"staff") end
            end
            return
        end
    end
end)

-- A parking pin is a memory of the curb, never a tracker on a moving car.
local function onRecovery(id)
    local ok,active=pcall(call,"coop-repo","suncoast_active",id)
    return ok and active==true
end
local function observe(p,v)
    local recovery=nil
    local function quiet()
        if recovery==nil then recovery=onRecovery(p.id) end
        return recovery
    end
    if lodge then
        lodge.observe(p,v)
        local spot
        if p.car==false then
            for _,shop in CityServices do
                if shop.kind=="market" and shop.desk and metres(shop.desk,p.pos)<10 then spot=shop;break end
            end
        end
        if spot and (crew(p.id).busy or quiet()) then spot=nil end
        if v.market~=(spot and spot.desk) then
            v.market=spot and spot.desk
            net.emit(p.id,"places:counter",if spot then view(spot) else false)
        end
    end
    local o=driver(p)
    if o then
        v.last={pos=table.clone(o.pos),id=o.id,model=o.model,at=now()}
    elseif p.car==false and v.last then
        local last=v.last;v.last=nil
        local parked=object(last.id)
        if parked and parked.kind=="vehicle" and parked.zone==0 and parked.model==last.model
            and now()-last.at<=5 and metres(parked.pos,last.pos)<2 and metres(p.pos,last.pos)<=8 then
            v.park=last.pos
        end
    elseif p.car and (not p.car.driver or not still(p) or (v.last and p.car.object~=v.last.id)) then
        v.last=nil
    end
    local s=localShop(p,v)
    local c=if s or v.trip or v.route or v.parkingRoute or v.offer then crew(p.id) else {}
    if p.car~=false or c.busy or (s and quiet()) then s=nil end
    -- One opportunity on the third Free Roam sample. Drop it if play has begun.
    if (v.arrivalSamples or 0)<3 then
        v.arrivalSamples=(v.arrivalSamples or 0)+1
        if v.arrivalSamples==3 and foot(p) and not (s or v.route or v.trip or v.park or v.destination or v.offer or v.market)
            and not (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
            and not (activityBusy and activityBusy(p)) then
            local member=crew(p.id)
            if member.arrival and not member.invited and not quiet() then net.emit(p.id,"places:arrival",{}) end
        end
    end
    local key=s and s.key
    if v.near~=key or (key and v.revision~=revision) then
        v.near=key;v.revision=revision;v.settled=nil
        net.emit(p.id,"places:near",{shop=view(s)})
    end
    -- Two still samples. Riding through the block or stepping out briefly
    -- must not finish a trip, share an arrival or open a menu.
    if not c.busy and (v.route or v.trip or v.parkingRoute) and quiet() then v.settled=nil;return end
    local t,q=tripFor(p,v,c)
    if t and q and onRecovery(q.id) then v.settled=nil;return end
    if c.busy then v.offer=nil end
    if v.parkingRoute and (c.busy or metres(p.pos,v.park)<=6) then
        if c.busy then net.emit(p.id,"places:endRoute",{reset=true}) end
        v.parkingRoute=nil
    end
    local routed=v.route and index[v.route]
    if v.route and (c.busy or not routed or v.anchor~=(routed.desk or routed.door)) then
        net.emit(p.id,"places:endRoute",{key=v.route,changed=not c.busy})
        if not routed then v.destination=nil end
        v.route=nil
    end
    local service=index[v.destination]
    if service and service.kind~="style" and service.kind~="dealer" then
        s=service;key=service.key
    end
    if not key or (not v.route and not t) or not atStop(p,s) then v.settled=nil;return end
    if not v.settled then v.settled=now();return end
    if now()-v.settled<0.8 then return end
    local mine=v.route==key
    if mine then
        net.emit(p.id,"places:endRoute",{key=key,kind=s.kind,paired=t~=nil,arrived=true,name=s.name,staff=s.desk~=nil,door=s.door~=nil})
        v.route=nil
    end
    if t and not t.done and t.key==key then
        local first=not t.seen[p.id]
        t.seen[p.id]=true
        if t.seen[q.id] and atStop(q,s) then
            t.done=true
            local cue=if s.kind=="salon" then "Both here · Look for the barber chair" elseif s.kind=="cafe" or s.kind=="market" then "Both here · Face each other for coffee" else "Both here · Visit this stop"
            tell(p.id,s.name,cue)
            tell(q.id,s.name,cue)
        elseif first then
            tell(q.id,s.name,"Your partner reached the stop.")
        end
    end
end
set_interval(1000,function()
    if lifts then lifts.tick() end
    for _,p in players() do
        if free(p) then
            observe(p,identity(p))
        elseif visitors[p.id] then
            local v=visitors[p.id]
            dropTrip(v)
            if v.market then net.emit(p.id,"places:counter",false) end
            if v.destination or v.park or v.privatePin then net.emit(p.id,"places:endRoute",{reset=true}) end
            if lodge then lodge.leave(p);net.emit(p.id,"places:door",{}) end
            visitors[p.id]=nil
            net.emit(p.id,"places:near",{})
        end
    end
end)
set_interval(15000,refresh)
on("player_left",function(p)
    if lifts then lifts.stop(p.id) end
    if lodge then lodge.leave(p) end
    if visitors[p.id] then dropTrip(visitors[p.id]) end
    visitors[p.id]=nil
    for _,v in visitors do if v.offer and v.offer.from==p.id then v.offer=nil end end
end)
on("resource_stopping",function()
    for k in actors do actorGone(k) end
end)

-- Optional street-level staff. Only coordinates chosen on foot by an admin persist.
local function failure()
    ready=false;writing=false
    print("places: counters unavailable. Directory remains available.")
end
on("resource_started",function()
    refresh()
    local ok=pcall(db.transaction,{"CREATE TABLE IF NOT EXISTS shop_counters(place TEXT PRIMARY KEY,x REAL,y REAL,z REAL,heading REAL)"},function(done,err)
        if not done or err then return failure() end
        local read=pcall(db.all,"SELECT place,x,y,z,heading FROM shop_counters",{},function(rows,problem)
            if problem or type(rows)~="table" then return failure() end
            for _,r in rows do
                if type(r.place)~="string" or not exact(r) then return failure() end
                counters[r.place]={x=r.x,y=r.y,z=r.z,heading=r.heading}
            end
            ready=true;refresh()
            print("places: City Guide ready, "..#directory.." locations, "..#rows.." storefront records")
        end)
        if not read then failure() end
    end)
    if not ok then failure() end
end)
local function writePoint(p,shop,k,remove,door)
    local id=p.id
    local pt={x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading}
    local batch=if remove then {{query="DELETE FROM shop_counters WHERE place=?",values={k}}}
        else {{query="INSERT INTO shop_counters(place,x,y,z,heading) VALUES(?,?,?,?,?) ON CONFLICT(place) DO UPDATE SET x=excluded.x,y=excluded.y,z=excluded.z,heading=excluded.heading",values={k,pt.x,pt.y,pt.z,pt.heading}}}
    local key=p.key;writing=true
    local function failed()
        failure()
        local current=player(id)
        if current and current.key==key then
            tell(id,shop.name,"Save unconfirmed. Check storage before trying again.")
        end
    end
    local ok=pcall(db.transaction,batch,function(done,err)
        if not done or err then return failed() end
        writing=false
        counters[k]=if remove then nil else pt
        refresh()
        local current=player(id)
        if current and current.key==key then
            if door then
                return tell(id,shop.name,if remove then "Entrance cleared. Use the block pin." else "Entrance saved. New directions use this door.")
            end
            tell(id,shop.name,if remove then "Counter removed." elseif shop.kind=="market" then "Coffee point saved. Target the spot for two coffees." elseif actors[k] then "Counter saved. Step back and face the clerk." else "Spot saved. Use City Guide until the clerk loads.")
        end
    end)
    if not ok then failed() end
end
-- Confirmation binds to the admin, stop, directory revision and pavement
-- shown when the menu opened. Coordinates never come from a phone payload.
saveDoor=function(p,v,data)
    local ref=v.survey
    if not ref or ref.token~=data.token then return tell(p.id,"Refresh places","Choose the entrance again.") end
    v.survey=nil
    local s=index[ref.key]
    if not is_admin(p.id) or not ready or writing or not foot(p) or crew(p.id).busy
        or now()>ref.expires or ref.revision~=revision or not s or counters[ref.key]
        or s~=surveyShop(p,v) or metres(p.pos,ref.pos)>2 or not exact({x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading}) then
        return tell(p.id,"Entrance unchanged","Stand still and refresh Places & crew.")
    end
    local mode=data.mode
    if mode~=(if s.door then "move" else "set") and not (s.door and mode=="clear") then return end
    writePoint(p,s,entrance(s.key),mode=="clear",true)
end
local function staff(p,mode,food)
    local id=p.id
    if not is_admin(id) or not foot(p) then return tell(id,"Staff setup","An admin must stand still on foot.") end
    if not ready or writing then return tell(id,"Setup unavailable","Wait for storage and try again.") end
    refresh()
    local shop=nearest(p,nil,true)
    if food then
        shop=nil
        for _,s in CityServices do
            local d=metres(p.pos,s,true)
            if s.kind~="salon" and d<=s.radius and (not shop or d<metres(p.pos,shop,true)) then shop=s end
        end
    end
    if not shop or not exact({x=p.pos.x,y=p.pos.y,z=p.pos.z,heading=p.heading}) then
        return tell(id,"Outside a shop","Stand inside a listed shop block.")
    end
    local k=shop.key
    if mode=="staff" and counters[k] then return tell(id,"Counter already set",shop.name.." · /places move to relocate.") end
    if mode~="staff" and not counters[k] then return tell(id,"No counter here","Use /places staff first.") end
    writePoint(p,shop,k,mode=="remove",false)
end
register_command("places",function(id,args)
    if id<=0 then
        local n,d=0,0;for _ in actors do n+=1 end;for _,s in directory do if s.door then d+=1 end end
        return print("places: ready="..tostring(ready).." locations="..#directory.." staffed="..n.." entrances="..d.." saving="..tostring(writing))
    end
    local p=player(id)
    if not free(p) then return end
    local cmd=string.lower(args[1] or "")
    if cmd=="counter" then
        local mode=string.lower(args[2] or "staff")
        if mode=="staff" or mode=="move" or mode=="remove" then return staff(p,mode,true) end
        return
    end
    if cmd=="staff" or cmd=="move" or cmd=="remove" then return staff(p,cmd) end
    local v=identity(p)
    if cmd=="dealer" or cmd=="style" then return handle(id,{action="nearest",kind=cmd}) end
    if cmd=="visit" or cmd=="parking" then return handle(id,{action=cmd}) end
    if cmd=="share" then return handle(id,{action="meet",key=v.destination}) end
    if cmd=="join" and v.offer then return handle(id,{action="accept",token=v.offer.token}) end
    tell(id,"City Guide","/places dealer, style, visit, parking, share or join")
end,{help="Visit a dealer or fitting room, meet your partner or return to your parking spot",usage="/places [dealer|style|visit|parking|share|join]"})

-- Public venue only. No customer data or charge authority crosses this export.
if provide then
    -- An actual measured fashion desk. Do not promote a route, door, or
    -- approximate block to a counter and never return the location by reference.
    provide("fashion_counter",function(id)
        local p=player(id)
        if not ready or writing or not foot(p) or crew(id).busy or (activityBusy and activityBusy(p)) then return end
        local s=localShop(p,identity(p))
        if not s or s.kind~="style" or not exact(s.desk) or not atStop(p,s)
            or metres(p.pos,s.desk)>3 or math.abs(p.pos.z-s.desk.z)>1.5 then return end
        local d=s.desk
        return {key=s.key,name=s.name,x=d.x,y=d.y,z=d.z}
    end)
    provide("fashion_shop",function(id)
        local p=player(id)
        if not foot(p) or crew(id).busy then return end
        local shop=localShop(p,identity(p))
        if shop and shop.kind=="style" and atStop(p,shop) then return {key=shop.key,name=shop.name} end
    end)
end
