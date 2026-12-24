-- The booklet is a passive view. Use the existing partner targets or chat.
do
    local card,deadline,visible,stopped=nil,0,false,false
    local function muted()
        return (IsNuiFocused and IsNuiFocused()) or (StreetView and StreetView.muted())
    end
    local function paint(data)
        if not SendNUIMessage then return false end
        local ok,sent=pcall(SendNUIMessage,{type="bell",data=data})
        return ok and sent~=false
    end
    local function hide()
        if visible then paint({stage="closed"});visible=false end
    end
    local function retire()
        if card and StreetView and StreetView.clearBell then StreetView.clearBell() end
        hide();card=nil
    end
    local function note(line)
        if ui and ui.game_notice then
            local ok,shown=pcall(ui.game_notice,"card","Gus’s book · Practice",line,6)
            if ok and shown then return end
        end
        if ui and ui.notify then ui.notify(line,5500) end
    end
    local function describe(v)
        local line=v.line
        if v.spots then
            for _,s in v.spots do line..=" · "..s.verb.." "..s.place.." · "..s.sign end
        end
        if v.tension then line..=" · Tension "..v.tension end
        if v.pull then line..=" · Pull "..string.format("%+d",v.pull) end
        if v.page then line..=" · "..v.page.name.." · "..v.page.spot end
        local verbs={}
        for _,a in v.actions do table.insert(verbs,a.id) end
        if #verbs>0 then line..=" · /bell "..table.concat(verbs," | ") end
        note(line)
    end
    local function draw()
        if not card or stopped or muted() then return hide() end
        local data=table.clone(card)
        data.ticket=nil
        visible=paint(data)
    end
    net.on("bell:card",function(v)
        if stopped or type(v)~="table" or not v.stage then return end
        if v.stage=="closed" then retire();if not muted() then note(v.line) end;return end
        local changed=not card or card.ticket~=v.ticket or card.id~=v.id
        if v.page then retire() end
        card=v;deadline=now()+(if v.page then 12 else 6)
        draw()
        if not visible and changed and not muted() then describe(v) end
    end)
    register_command("bell",function(_,args)
        if stopped then return end
        local verb=string.lower(args and args[1] or "view")
        if verb=="help" then
            if card then return describe(card) end
            return note("/bell invite · /bell skiff · /bell solo [skiff] · /bell to rejoin")
        end
        net.emit("bell:act",{verb=verb,route=args and args[2],ticket=card and card.ticket})
    end,{help="Past the bell · Fishing practice",usage="/bell [invite|skiff|solo|help]"})
    local retry=0
    on("tick",function()
        if not card or stopped then return end
        if now()>=deadline then retire()
        elseif muted() then hide()
        elseif not visible and now()>=retry then retry=now()+1;draw() end
    end)
    local function stop() stopped=true;retire() end
    on("resource_stopping",stop);on("resource_stopped",stop)
end
