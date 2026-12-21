-- Online returns queue acceptance. Record intent first, then observe the
-- committed balance. A gap is a hold for review, never a second debit.
function ViceCounter(api)
    local offers,watch,serial={}, {},0
    print("wardrobe: boutique ready for shop checks")
    local function cash(id)
        local ok,n=pcall(call,"online","balance",id)
        if ok and type(n)=="number" and n>=0 and n%1==0 then return n end
    end
    local function shop(id)
        local ok,s=pcall(call,"vice-places","fashion_shop",id)
        if ok and type(s)=="table" and type(s.key)=="string" then return s end
    end
    local function info(id,key,text)
        api.reply(id,key,text,false)
    end
    local function store(id,key,p,bag,after)
        return api.commit(key,p.looks,p.equipped,function(ok)
            if ok then after() else info(id,key,"Storage unconfirmed. Stop shopping and have the host check your receipt.") end
        end,nil,bag)
    end
    local function close(id,key,p,h,paid)
        if p.busy or p.blocked or p.bag.hold~=h then return false end
        local bag=table.clone(p.bag);bag.hold=nil
        if paid then
            bag.owned=table.clone(bag.owned)
            for _,item in h.items do bag.owned[item]=true end
            bag.last={number=h.number,cost=h.cost,place=h.place,items=h.items}
        end
        return store(id,key,p,bag,function()
            local message=if paid then "Receipt #"..h.number.." · $"..h.cost.." · Yours to wear. Apply when ready." else "Sale cancelled. No pieces added."
            api.reply(id,key,message,paid)
        end)
    end
    net.on("wardrobe:quote",function(id,look)
        local p,key=api.available(id)
        if not p then return end
        offers[id]=nil
        if p.bag.hold or watch[key] then return info(id,key,"A sale is awaiting review. Do not pay again.") end
        if not api.valid(look) or not look.outfit then return info(id,key,"Preview a complete outfit first.") end
        local items,cost={},0
        for _,item in look.outfit.items do
            local price=GARMENTS[item].price
            if price and not p.bag.owned[item] then table.insert(items,item);cost+=price end
        end
        if cost==0 then return api.reply(id,key,"Nothing to buy. You can wear this look.",true) end
        local s=shop(id)
        if not s then return info(id,key,"Stand still at a City Guide fitting room between jobs.") end
        local balance=cash(id)
        if not balance or balance<cost then return info(id,key,"Online balance unavailable or too low. No sale.") end
        serial+=1
        offers[id]={owner=key,shop=s.key,place=s.name,untilTime=now()+25,token=serial,cost=cost,before=balance,items=items}
        net.emit(id,"wardrobe:offer",{token=serial,cost=cost,place=s.name,before=balance,items=items})
    end)
    net.on("wardrobe:buy",function(id,token)
        local offer=offers[id]
        if not offer or offer.token~=token then return end
        offers[id]=nil
        local p,key=api.available(id)
        if not p or key~=offer.owner or p.bag.hold or watch[key] then return end
        local function unchanged()
            if api.owner(id)~=key or now()>offer.untilTime then return false end
            local s=shop(id)
            return s and s.key==offer.shop and cash(id)==offer.before
        end
        if not unchanged() then return info(id,key,"Location, balance or quote changed. Preview again.") end
        for _,item in offer.items do if p.bag.owned[item] then return info(id,key,"Your closet changed. Refresh first.") end end
        local h={number=p.bag.seq+1,cost=offer.cost,before=offer.before,items=offer.items,place=offer.place}
        local bag=table.clone(p.bag);bag.seq=h.number;bag.hold=h
        store(id,key,p,bag,function()
            if not unchanged() then return close(id,key,p,h,false) end
            local ok,accepted=pcall(call,"online","charge",id,h.cost,"Vice Life clothes #"..h.number)
            if ok and accepted==false then return close(id,key,p,h,false) end
            if not ok or accepted~=true then return info(id,key,"Payment uncertain. Check /money and ask the host. Do not retry.") end
            watch[key]={id=id,h=h,untilTime=now()+12}
            info(id,key,"Checking Online payment. Wait for your receipt.")
        end)
    end)
    set_interval(500,function()
        for key,w in watch do
            local p=api.profiles[key]
            if not p or p.blocked or api.owner(w.id)~=key or now()>w.untilTime then
                watch[key]=nil;info(w.id,key,"Sale held for host review. Check /money before any further purchase.")
            elseif not p.busy then
                local balance=cash(w.id)
                if balance==w.h.before-w.h.cost then watch[key]=nil;close(w.id,key,p,w.h,true)
                elseif balance and balance~=w.h.before then
                    watch[key]=nil;info(w.id,key,"Other wallet activity detected. Ask the host to review this sale.")
                end
            end
        end
    end)
    on("player_left",function(p) offers[p.id]=nil;if p.key then watch[p.key]=nil end end)
    register_command("boutiquereview",function(src,args)
        if src~=0 then return end
        local id=tonumber(args[1]);local key=id and api.owner(id)
        local p=key and api.profiles[key]
        local h=p and p.loaded and p.bag.hold
        if not h then return print("Boutique: no pending receipt for this connected player.") end
        print("Boutique #"..h.number.." before $"..h.before.." cost $"..h.cost.." at "..h.place.." now "..tostring(cash(id)))
        if not watch[key] and tonumber(args[2])==h.number and (args[3]=="paid" or args[3]=="void") then
            close(id,key,p,h,args[3]=="paid")
        end
    end,{help="Console review only. Verify Online records before paid or void."})
end
