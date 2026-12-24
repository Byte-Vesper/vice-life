-- Sundial Motor Lodge. The shared record stores a doorstep, two keys and
-- supper. Only server-observed positions are recorded. No interior or warp.
function Sundial(api)
    local state={rooms={},orders={},bays={},serial=0}
    local porch,mat
    local ready,writing=false,false
    local cards,invites,serial={},{},0
    local function same(id,key)
        local p=player(id)
        return p and p.key==key
    end
    local function send(id,key,title,message)
        if same(id,key) then api.tell(id,title,message) end
    end
    local function fault()
        ready=false;writing=false
        print("Sundial: storage paused. Preserve vice-places.db and check pending orders.")
    end
    local function valid(s)
        if type(s)~="table" or type(s.rooms)~="table" or type(s.bays)~="table" or type(s.orders)~="table"
            or type(s.serial)~="number" or s.serial<0 or s.serial%1~=0 then return false end
        if not CityCheckout.valid(s) then return false end
        local guests={}
        for k,h in s.rooms do
            if type(k)~="string" or type(h)~="table" or not api.point(h.pos) or type(h.lamp)~="boolean" then return false end
            if h.guest then
                if type(h.guest)~="string" or s.rooms[h.guest] or guests[h.guest] then return false end
                guests[h.guest]=true
            end
            if h.slice and (type(h.slice)~="table" or h.slice.recipient~=k and h.slice.recipient~=h.guest
                or type(h.slice.meal)~="string") then return false end
        end
        for _,b in s.bays do if not api.point(b) then return false end end
        for _,o in s.orders do
            if type(o)~="table" or type(o.meal)~="string" or type(o.number)~="number" or type(o.price)~="number"
                or o.pending and type(o.before)~="number" then return false end
        end
        return true
    end
    local function init()
        db.transaction({"CREATE TABLE IF NOT EXISTS sundial_state(id INTEGER PRIMARY KEY,payload TEXT NOT NULL)"},function(ok,err)
            if not ok or err then return fault() end
            db.one("SELECT payload FROM sundial_state WHERE id=1",{},function(row,problem)
                if problem then return fault() end
                if row then
                    local decoded,s=pcall(json.decode,row.payload)
                    if not decoded or not valid(s) then return fault() end
                    state=s
                end
                ready=true;print("Sundial: ready, last order "..state.serial)
            end)
        end)
    end
    local function copy() return json.decode(json.encode(state)) end
    local function commit(s,done,rejected)
        if not ready or writing or not valid(s) then return false end
        local ticket={}
        writing=ticket
        local ok=pcall(db.transaction,{{query="INSERT INTO sundial_state(id,payload) VALUES(1,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload",values={json.encode(s)}}},function(success,err)
            if writing~=ticket then return end
            if not success or err then fault();if rejected then rejected() end;return end
            if porch then porch.changed(state.rooms,s.rooms) end
            state=s;writing=false;if mat then mat.checkRooms() end;done()
        end)
        if not ok and writing==ticket then fault() end
        return ok
    end
    local function address(key)
        if state.rooms[key] then return key,state.rooms[key] end
        for owner,h in state.rooms do if h.guest==key then return owner,h end end
    end
    local function at(p,h)
        return h and api.foot(p) and api.dist(p.pos,h.pos)<=6
    end
    -- Inside Sundial. Never export a key, address, invitation or room record.
    provide("evening_at_home",function(id)
        if invoking()~="vice-evening" or not ready or writing then return false end
        local p=player(id)
        if not p or not p.pos then return false end
        local owner,h=address(p.key)
        return owner==p.key and at(p,h) and math.abs(p.pos.z-h.pos.z)<=1
    end)

    local function idle(p)
        return api.free(p) and not api.crew(p.id).busy
    end
    local function nearbyFriend(p,h)
        local c=api.crew(p.id)
        local q=c.partner and player(c.partner)
        if idle(p) and at(p,h) and idle(q) and q.key~=p.key and at(q,h) and api.crew(q.id).partner==p.id then return q end
    end
    local function invitation(p)
        local v=invites[p.id]
        if not v or v.to~=p.key or v.untilTime<now() then return end
        local h=state.rooms[v.from]
        if not h or h.guest or address(p.key) then return end
        local q=nearbyFriend(p,h)
        if q and q.key==v.from then return v end
    end
    local function stop(p)
        if not api.foot(p) or not idle(p) then return end
        local best,range=nil,math.huge
        for _,s in CityServices do
            if s.kind~="cafe" and s.kind~="market" then continue end
            local d=api.dist(p.pos,s.desk or s,not s.desk)
            if d<range and d<=(if s.desk then 6 else s.radius) then best=s;range=d end
        end
        return best
    end
    local retail=CityCheckout.new(api,{current=function() return state end,copy=copy,commit=commit,send=send,stop=stop,idle=idle,available=function() return ready and not writing end})
    local function checkIn(p,seq)
        local key=p.key
        local owner,h=address(key)
        local here=at(p,h)
        local guest=owner and owner~=key
        local s=stop(p)
        local o=state.orders[key]
        local sheet={seq=seq,ready=ready and not writing,busy=not idle(p),here=here==true,home=h~=nil,
            guest=guest==true,bay=state.bays[key]~=nil,foot=api.foot(p)}
        if h then
            sheet.lamp=h.lamp;sheet.shared=h.guest~=nil
            sheet.atTable=h.slice and h.slice.recipient==key and h.slice.meal or nil
            sheet.kept=h.slice~=nil
            sheet.canCollect=h.slice~=nil and h.slice.recipient~=key
            sheet.canPark=api.driver(p)~=nil and api.dist(p.pos,h.pos)<=35
        end
        local q=if h and not guest and not h.guest then nearbyFriend(p,h) else nil
        if q and not address(q.key) then sheet.invite=q.name end
        local inv=invitation(p)
        if inv then sheet.from=inv.name end
        if o then sheet.order=o.meal;sheet.number=o.number;sheet.pending=o.pending end
        if s and not o then
            sheet.place=s.name
            local sample=CityFoodSample(s)
            if sample then sheet.meal=sample.meal;sheet.price=sample.price;sheet.previewOnly=true end
        end
        serial+=1;sheet.token=serial
        cards[p.id]={key=key,token=serial,untilTime=now()+40,owner=owner,invite=q and q.key,from=inv and inv.from,keyStamp=inv and inv.stamp,
            shop=s and s.key,number=o and o.number,shared=h and h.guest,pos=table.clone(p.pos)}
        retail.describe(p,s,cards[p.id],sheet)
        net.emit(p.id,"places:house",sheet)
    end
    local function order(p,card,free)
        local id,key=p.id,p.key
        local s=stop(p)
        if retail.held(key) or state.orders[key] or not s or card.shop~=s.key then return api.tell(id,"Order unchanged","Check your order first.") end
        if not free then return api.tell(id,"Price only","Checkout needs an itemized receipt. Coffee is free.") end
        local nextState=copy();nextState.serial+=1
        nextState.orders[key]={number=nextState.serial,meal="Coffee for two",price=0,pending=false}
        commit(nextState,function() send(id,key,"Coffee for two","On the house · Take it home to share.") end)
    end

    local function pose(p,meal,ticket)
        if not api.foot(p) or not idle(p) then return end
        net.emit(p.id,"places:break",{ticket=ticket,kind=if meal=="Coffee for two" then "drink" else "meal"})
    end
    local picnic=CityPicnic and CityPicnic({
        foot=api.foot,dist=api.dist,idle=idle,tell=api.tell,stop=stop,pose=pose,coffeeStop=api.coffeeStop,coffeeTrip=api.coffeeTrip,
        ready=function() return ready and not writing end,
        order=function(key) return state.orders[key] end,
        consume=function(key,number,done,rejected)
            local o=state.orders[key]
            if not o or o.pending or o.number~=number or not ready or writing then return rejected() end
            local s=copy();s.orders[key]=nil
            if not commit(s,done,rejected) then rejected() end
        end,
    })
    local function act(p,v,data,streetCard)
        local id,key,verb=p.id,p.key,data.verb
        if data.action=="house" then return checkIn(p,data.seq) end
        local card=streetCard or cards[id]
        local owner,h=address(key)
        local function note(line) send(id,key,"Sundial · Room 8",line) end
        if not ready or writing or not idle(p) then return note("Finish other work and refresh Home & food.") end
        if verb=="closet" and at(p,h) then return net.emit(id,"places:closet",{}) end
        if verb=="doorstep" and at(p,h) and v.doorToken and data.token==v.doorToken then
            v.doorToken=nil;v.doorHint=nil
            local o=state.orders[key]
            card={owner=owner,shared=h.guest,number=o and o.number,token=data.token,key=key,untilTime=now()+1}
            if v.doorAction=="Enjoy saved supper" then verb="eat"
            elseif v.doorAction=="Serve at home" then verb="serve"
            elseif v.doorAction==(if h.lamp then "Turn porch light off" else "Turn porch light on") then verb="lamp"
            else return note("Check the current porch light.") end
        end
        if not card or card.key~=key or card.token~=data.token or now()>card.untilTime or card.owner~=owner
            or (h and card.shared~=h.guest) then return note("Refresh Home & food. No change made.") end
        cards[id]=nil
        if verb=="directions" or verb=="bay" then
            local pt=if verb=="bay" then state.bays[key] else h and h.pos
            if pt then api.route(p,v,pt,verb=="bay") end
            return
        end
        if verb=="checkout" or verb=="proof" then return retail.act(p,card,data) end
        if verb=="coffee" or verb=="buy" then return order(p,card,verb=="coffee") end
        local s=copy()
        if verb=="room" and not owner and api.foot(p) and api.dist(card.pos,p.pos)<=2 then
            s.rooms[key]={pos={x=p.pos.x,y=p.pos.y,z=p.pos.z},lamp=false}
            return commit(s,function() note("Room key ready · Your closet is at this door.") end)
        end
        if verb=="join" and not owner then
            local inv=invitation(p)
            if not inv or inv.from~=card.from or inv.stamp~=card.keyStamp then return note("Both of you need to be at the door together.") end
            s.rooms[inv.from].guest=key
            return commit(s,function()
                invites[id]=nil;note("Second key accepted. Welcome home.")
                send(inv.id,inv.from,"Keys shared","Your partner can use the door, light and table.")
            end)
        end
        if not h then return note("Stand still where you want to keep your key.") end
        if verb=="park" and api.driver(p) and api.dist(p.pos,h.pos)<=35 then
            local o=api.driver(p)
            s.bays[key]={x=o.pos.x,y=o.pos.y,z=o.pos.z}
            return commit(s,function() note("Private space saved. Your car stays under your control.") end)
        end
        if not at(p,h) then return note("Come back to your door on foot.") end
        local room=s.rooms[owner]
        if verb=="invite" and key==owner and not h.guest then
            local q=nearbyFriend(p,h)
            if not q or q.key~=card.invite or address(q.key) then return note("Your partner needs to be here without a room key.") end
            serial+=1
            invites[q.id]={from=key,to=q.key,name=p.name,id=id,untilTime=now()+90,stamp=serial}
            api.tell(q.id,"Room key offered","Face your partner by the door to accept or use Home & food.")
            return note("Key offered for 90 seconds. Stay at the door.")
        end
        if verb=="lamp" then
            room.lamp=not room.lamp
            return commit(s,function() note(if room.lamp then "Porch light on." else "Porch light off.") end)
        end
        if verb=="eat" and h.slice and h.slice.recipient==key then
            room.slice=nil
            return commit(s,function()
                note("Your partner saved you "..h.slice.meal..". Enjoy!")
                if same(id,key) then pose(player(id),h.slice.meal,"eat/"..tostring(h.slice.number)) end
            end)
        end
        if verb=="serve" then
            local o=s.orders[key]
            if not o or o.pending or o.number~=card.number then return note("Check your takeout order.") end
            if room.slice then return note("There's already a portion waiting. Save room for it.") end
            local other=if owner==key then h.guest else owner
            if other then room.slice={recipient=other,meal=o.meal,number=o.number} end
            s.orders[key]=nil
            return commit(s,function()
                if same(id,key) then pose(player(id),o.meal,"serve/"..o.number) end
                note(if other then "Your share is served. One portion saved for your partner." else "Supper at home · "..o.meal)
                if other then
                    for _,q in players() do if q.key==other then api.tell(q.id,"Something at home",o.meal.." · Your share is waiting.") end end
                end
            end)
        end
        if verb=="clearSlice" and h.slice and h.slice.recipient~=key then
            room.slice=nil
            return commit(s,function() note("Saved portion cleared. You can change keys again.") end)
        end
        if h.slice then return note("Finish the saved portion before changing keys.") end
        if verb=="leave" and key~=owner or verb=="revoke" and key==owner and h.guest then
            room.guest=nil;s.bays[h.guest]=nil
            return commit(s,function() note("Second key returned. Personal items are unchanged.") end)
        end
        if verb=="release" and key==owner and not h.guest then
            s.rooms[key]=nil;s.bays[key]=nil
            return commit(s,function() note("Room released. Your personal look and garage stay yours.") end)
        end
        note("Refresh Home & food to see what's available.")
    end
    -- The same home key rules apply on the doorstep and in the phone.
    -- Only the two people at the door can see their own offer and reply.
    if SundialPorch then
        porch=SundialPorch(api,function(p,q)
            local h=state.rooms[p.key]
            if not ready or not h or not idle(p) then return false end
            local function here(r)
                return r.car==false and api.dist(r.pos,h.pos)<=6 and math.abs(r.pos.z-h.pos.z)<=1.5
            end
            return here(p) and (not q or (q.key~=h.guest and idle(q) and here(q)))
        end,function(p,q)
            return not writing and not invitation(p) and (not q or not invitation(q))
        end,function(owner)
            local home=ready and state.rooms[owner]
            return home and home.pos
        end)
    end
    local corner=CornerCounter and CornerCounter(api,porch,stop,idle,function() return ready and not writing end)
    if WelcomeMat then
        mat=WelcomeMat(api,function() return ready and not writing end,
            function(key) return address(key) end,stop)
    end
    local blue=PorchlightBlue and PorchlightBlue(api,stop,function()
        return ready and not writing
    end,function(key) return mat and mat.resting(key) end)
    local function social(p,q,verb,stamp)
        if not ready or writing or not api.foot(p) or not api.foot(q) or p.key==q.key
            or api.dist(p.pos,q.pos)>4 or not idle(p) or not idle(q) then return end
        local rows,locked
        if picnic then rows,locked=picnic.list(p,q) end
        rows=rows or {}
        local owner,h=address(p.key)
        local function add(command,tag,label)
            table.insert(rows,{verb=command,stamp=tag,label=label})
        end
        if not locked then
            local inv=invitation(p)
            local partner=owner==p.key and not h.guest and not address(q.key) and nearbyFriend(p,h)
            if inv and inv.from==q.key and inv.id==q.id then
                rows={};locked=true
                add("join",inv.stamp,"Accept second key · Share Room 8")
                add("passKey",inv.stamp,"Decline second key")
            elseif partner and partner.id==q.id and partner.key==q.key then
                local sent=invitation(q)
                if sent and sent.from==p.key and sent.id==p.id then
                    rows={};locked=true
                    add("undoKey",sent.stamp,"Withdraw second key offer")
                else
                    add("invite",h.pos.x.."/"..h.pos.y.."/"..h.pos.z,"Offer second key · Share Room 8")
                end
            end
        end
        if porch and not locked then
            local options,exclusive=porch.list(p,q)
            if exclusive then rows={};locked=true end
            for i,option in options do table.insert(rows,i,option) end
        end
        if api.palma and not locked then
            local option=api.palma(p,q)
            if option then table.insert(rows,option) end
        end
        if corner then
            local pie,exclusive=corner.list(p,q,locked)
            if exclusive then
                for _,r in rows do
                    if r.verb=="porch/close" or r.verb=="porch/leave" then table.insert(pie,r) end
                end
                rows=pie;locked=true
            elseif pie then table.insert(rows,1,pie[1]) end
        end
        if mat and not locked then
            local options,only=mat.list(p,q)
            if only then rows={};locked=true end
            for _,opt in options or {} do table.insert(rows,opt) end
        end
        if blue and not locked then
            local items,only=blue.list(p,q)
            if only then rows={};locked=true end
            for _,item in items or {} do table.insert(rows,item) end
        end
        if not verb then return rows,locked end
        for _,row in rows do
            if row.verb~=verb or row.stamp~=stamp then continue end
            if blue and verb:sub(1,5)=="blue/" then return blue.pick(p,q,verb:sub(6),stamp) end
            if mat and verb:sub(1,4)=="mat/" then return mat.pick(p,q,verb:sub(5),stamp) end
            if api.palma and verb:sub(1,5)=="moon/" then return api.palma(p,q,verb,stamp) end
            if corner and verb:sub(1,7)=="corner/" then return corner.pick(p,q,verb,stamp) end
            if porch and verb:sub(1,6)=="porch/" then return porch.pick(p,q,verb,stamp) end
            if verb=="passKey" or verb=="undoKey" then
                invites[if verb=="passKey" then p.id else q.id]=nil
                for _,person in {p,q} do api.tell(person.id,"Room 8","Key offer closed. Access unchanged.") end
            elseif verb=="invite" or verb=="join" then
                local card={owner=owner,shared=h and h.guest,key=p.key,invite=q.key,from=q.key,
                    token=stamp,keyStamp=stamp,untilTime=now()+1}
                act(p,{}, {action="living",verb=verb,token=stamp},card)
            elseif picnic then picnic.choose(p,q,verb,stamp) end
            return
        end
    end
    local function observe(p,v)
        local owner,h=address(p.key)
        local pt=if ready and h and idle(p) and api.dist(h.pos,p.pos)<40 and math.abs(h.pos.z-p.pos.z)<=5 then h.pos else nil
        local onFoot=pt and p.car==false and api.dist(pt,p.pos)<16
        local mine=h and h.slice and h.slice.recipient==p.key
        local order=state.orders[p.key]
        local action=if mine then "Enjoy saved supper" elseif h and not h.slice and order and not order.pending then "Serve at home"
            elseif h and h.lamp then "Turn porch light off" else "Turn porch light on"
        local token=if pt then owner.."/"..tostring(h.lamp).."/"..tostring(onFoot).."/"..action else nil
        if v.doorHint~=token then
            serial+=1;v.doorHint=token;v.doorToken=if onFoot then serial else nil
            v.doorAction=if onFoot then action else nil
            net.emit(p.id,"places:door",if pt then {pos=pt,lamp=h.lamp,food=mine==true,onFoot=onFoot,token=v.doorToken,action=v.doorAction} else {})
        end
        if v.privatePin and (not h or v.privatePin.owner~=owner or not idle(p) or api.dist(p.pos,v.privatePin.pt)<=6) then
            net.emit(p.id,"places:endRoute",{key=v.privatePin.key})
            v.privatePin=nil
        end
    end
    -- Only Online issues cars. Its garage command puts the previous one
    -- away without disclosing its ID. Decline if an occupied vehicle could
    -- be that car, or if there's no clear space at the saved parking bay.
    local function atBay(p)
        return ready and idle(p) and api.foot(p) and address(p.key)~=nil and api.dist(p.pos,state.bays[p.key])<=5
    end
    local function garageClear(p)
        if not atBay(p) or not objects then return false end
        for _,q in players() do
            if q.id~=p.id and (q.car~=false or (q.zone==0 and api.dist(q.pos,p.pos)<8)) then return false end
        end
        for _,o in objects() do
            if o.kind=="vehicle" and not o.ambient then
                if o.riders~=0 or type(o.occupants)~="table" or next(o.occupants) then return false end
            end
            if o.zone==0 and (not api.point(o.pos) or api.dist(o.pos,p.pos)<8) then return false end
        end
        return true
    end
    local function review(id,args)
        if id~=0 then return end
        local count=0;local held=0
        for _ in state.rooms do count+=1 end
        for _,o in state.orders do if o.pending then held+=1 end end
        print("Sundial: ready="..tostring(ready).." rooms="..count.." held="..held.." writing="..tostring(writing))
        local n=tonumber(args[1]);local q=n and player(n)
        local o=q and state.orders[q.key]
        if not o or not o.pending then return end
        print("Sundial order #"..o.number.." held. Read-only review.")
    end
    register_command("sundial",review,{help="Console room state and meal receipt review"})
    on("resource_started",init)
    return {act=act,social=social,observe=observe,atBay=atBay,garageClear=garageClear,coffee=function(p,s)
        if ready and not writing and idle(p) then order(p,{shop=s.key},true) end
    end,leave=function(p)
        if blue then blue.leave(p) end
        if mat then mat.leave(p) end
        if porch then porch.leave(p) end
        if corner then corner.leave(p) end
        if picnic then picnic.leave(p) end
        retail.leave(p)
        cards[p.id]=nil;invites[p.id]=nil
        for id,x in invites do if x.id==p.id then invites[id]=nil end end
    end,owner=function(p) local owner=address(p.key);return owner end}
end
