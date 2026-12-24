-- A break belongs to two live connections. An invitation reserves no food,
-- money or world objects. The existing Sundial record owns packed orders.
function CityPicnic(api)
    local offers,again={},{}
    local function same(side)
        local p=player(side.id)
        if p and p.key==side.key then return p end
    end
    local function clear(x)
        if offers[x.host.id]==x then offers[x.host.id]=nil end
        if offers[x.guest.id]==x then offers[x.guest.id]=nil end
    end
    local function inform(x,line)
        for _,s in {x.host,x.guest} do
            if same(s) then api.tell(s.id,"Break for two",line) end
        end
    end
    local function both(p,q)
        return p and q and api.foot(p) and api.foot(q) and p.key~=q.key and api.dist(p.pos,q.pos)<=4
            and api.idle(p) and api.idle(q)
            and (not wanted or not wanted.get or (wanted.get(p.id)==0 and wanted.get(q.id)==0))
    end
    local function source(p,q)
        local o=api.order(p.key)
        if o then
            if o.pending then return end
            return "order/"..o.number,o.meal,o.number
        end
        local shop=api.stop(p)
        if shop and shop==api.stop(q) then return "stop/"..shop.key,"Coffee for two" end
    end
    local function outing(p,q)
        if not api.coffeeStop or api.order(p.key) then return end
        return api.coffeeStop(p,q)
    end
    local function live(x)
        local p,q=same(x.host),same(x.guest)
        if now()>=x.untilTime or not p or not q or not both(p,q) then return false end
        if x.cafe then
            local s=outing(p,q)
            return s and s.key==x.cafe
        end
        return source(p,q)==x.source
    end
    local function invalidate(x)
        clear(x);inform(x,if x.cafe then "Coffee invite ended. Directions unchanged." else "Invitation ended. Nothing was served.")
    end
    local function expire()
        for id,x in offers do
            if x.host.id==id and not live(x) then invalidate(x) end
        end
    end
    local function leave(p)
        local x=offers[p.id]
        if x then clear(x) end
        again[p.id]=nil
    end
    local function proposals(p,q)
        if not api.ready() or not both(p,q) then return end
        local x=offers[p.id]
        if x then
            if x~=offers[q.id] or not live(x) then return end
            if x.cafe then
                if x.host.id==p.id then return {{verb="withdrawRun",stamp=x.token,label="Withdraw coffee invite"}},true end
                return {{verb="joinRun",stamp=x.token,label="Set both GPS · "..x.meal},
                    {verb="skipRun",stamp=x.token,label="Maybe later · Keep directions"}},true
            end
            if x.host.id==p.id then return {{verb="withdraw",stamp=x.token,label="Withdraw food offer"}},true end
            return {{verb="share",stamp=x.token,label="Accept · "..x.meal.." · Free"},
                {verb="pass",stamp=x.token,label="No thanks"}},true
        end
        if offers[q.id] or now()<(again[p.id] or 0) or now()<(again[q.id] or 0) then return end
        local stamp,meal,n=source(p,q)
        if not stamp then
            local s=outing(p,q)
            if s then return {{verb="planRun",stamp=s.key,label="Coffee run · "..s.name}} end
            return
        end
        return {{verb="offer",stamp=stamp,label=if n then "Share "..meal.." · #"..n else "Offer coffee here · Free"}}
    end
    local function choose(p,q,verb,stamp)
        local list=proposals(p,q)
        local found=false
        for _,row in list or {} do if verb==row.verb and stamp==row.stamp then found=true end end
        if not found then return end
        if verb=="planRun" then
            local s=outing(p,q)
            if not s or s.key~=stamp then return end
            local x={host={id=p.id,key=p.key},guest={id=q.id,key=q.key},untilTime=now()+45,
                token=random.token(16),cafe=s.key,meal=s.name}
            offers[p.id]=x;offers[q.id]=x
            api.tell(p.id,s.name,"If they accept, both GPS pins change. Face them to withdraw.")
            api.tell(q.id,s.name,"Coffee run? Face your friend to set both GPS pins or pass. 45 seconds.")
            return
        end
        if verb=="offer" then
            local which,meal,n=source(p,q)
            local x={host={id=p.id,key=p.key},guest={id=q.id,key=q.key},untilTime=now()+45,
                token=random.token(16),meal=meal,number=n,source=which}
            offers[p.id]=x;offers[q.id]=x
            api.tell(p.id,meal,"Offered for 45 seconds. Stay together on foot.")
            api.tell(q.id,meal,"Face your friend to accept or pass. No charge.")
            return
        end
        local x=offers[p.id]
        clear(x)
        again[p.id]=now()+3;again[q.id]=now()+3
        if x.cafe then
            if verb=="joinRun" then return api.coffeeTrip(q,p,x.cafe) end
            return inform(x,"Maybe later. Directions unchanged.")
        end
        if verb~="share" then return inform(x,"Maybe later. Nothing was served.") end
        local function enjoyed()
            for _,side in {x.host,x.guest} do
                local who=same(side)
                if who then
                    again[side.id]=now()+12
                    api.tell(side.id,x.meal,if x.number then "Shared order #"..x.number.." · Enjoy!" else "On the house · Enjoy!")
                    if both(same(x.host),same(x.guest)) then api.pose(who,x.meal,x.token) end
                end
            end
        end
        if not x.number then return enjoyed() end
        -- Only acknowledge consumption after the same confirmed order has
        -- been removed by a successful transaction. Never retry a write.
        api.consume(x.host.key,x.number,enjoyed,function()
            inform(x,"Serving unconfirmed. Check Home & food before trying again.")
        end)
    end
    set_interval(850,expire)
    return {list=proposals,choose=choose,leave=leave}
end
