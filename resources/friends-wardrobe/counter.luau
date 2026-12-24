-- This candidate has no custom settlement authority. Quote by piece,
-- keep existing holds intact and retire all pre-upgrade buy actions.
function ViceCounter(api)
    local function review(id,p,key)
        if not p.bag.hold then return false end
        api.reply(id,key,"Order held for review. No second payment or item.",false)
        return true
    end
    net.on("wardrobe:quote",function(id,look)
        local p,key=api.available(id)
        if not p or review(id,p,key) then return end
        if not api.valid(look) or not look.outfit then return api.reply(id,key,"Check a complete outfit first.",false) end
        local cost=0
        for _,item in look.outfit.items do
            if not p.bag.owned[item] then cost+=GARMENTS[item].price or 0 end
        end
        api.reply(id,key,if cost==0 then "No new pieces needed." else
            "Outfit tag · $"..cost.." · Fitting only. No payment or ownership change.",cost==0)
    end)
    net.on("wardrobe:buy",function(id)
        local p,key=api.available(id)
        if not p or review(id,p,key) then return end
        api.reply(id,key,"Fittings only. Checkout needs an itemized receipt.",false)
    end)
    register_command("boutiquereview",function(id,args)
        if id~=0 then return end
        local who=tonumber(args[1])
        local key=who and api.owner(who)
        local p=key and api.profiles[key]
        local h=p and p.loaded and p.bag.hold
        if h then print("Boutique #"..h.number.." held. Read-only review.") end
    end,{help="Inspect a held order without changing it."})
end
