-- Never capture input. Normal street choices and /corner use the same server ticket.
do
    local card,zone,deadline,retry,visible,stopped=nil,nil,0,0,false,false
    local function note(line)
        if ui and ui.game_notice then
            local ok,shown=pcall(ui.game_notice,"card","Rosa’s · Practice",line,5)
            if ok and shown then return end
        end
        if ui and ui.notify then ui.notify("Rosa’s · "..line,4900) end
    end
    local function muted()
        return (IsNuiFocused and IsNuiFocused()) or (StreetView and StreetView.muted())
    end
    local function paint(data)
        if not SendNUIMessage then return false end
        local ok,shown=pcall(SendNUIMessage,{type="corner",data=data})
        return ok and shown~=false
    end
    local function remove()
        if zone then pcall(target.remove,zone);zone=nil end
    end
    local function hide()
        remove()
        if visible then paint({stage="closed"});visible=false end
    end
    local function retire()
        if card and StreetView and StreetView.clearCorner then StreetView.clearCorner() end
        hide();card=nil
    end
    local function send(verb,recipe)
        if not stopped then net.emit("corner:act",{verb=verb,recipe=recipe,ticket=card and card.ticket}) end
    end
    local function can(id,what)
        return zone and id==zone and card and not stopped and now()<deadline and what and what.kind=="zone" and not muted()
    end
    CornerPickup={owns=function(id) return zone~=nil and id==zone end,allowed=can,pick=function(id,what)
        if can(id,what) then remove();send("take") end
    end}
    local function draw()
        if not card or stopped or muted() then return hide() end
        local data=table.clone(card)
        data.ticket=nil;data.desk=nil
        retry=now()+1;visible=paint(data)
        local pt=card.desk
        if pt and not zone and target and target.add and target.remove then
            local ok,id=pcall(target.add,{kind="zone",zone={x=pt.x,y=pt.y,z=pt.z,radius=1.25},distance=2,
                label="Collect Dani’s box · Practice"})
            if ok and type(id)=="number" then zone=id end
        end
    end
    local function describe(v)
        local line=v.feedback or v.line
        if v.hot then line..=" · Hot "..v.hot.." · ABC "..v.toppings[1].." / DEF "..v.toppings[2] end
        if v.orders then line..=" · Della "..v.orders[1].." · Dani "..v.orders[2] end
        local verbs={}
        for _,a in v.actions do table.insert(verbs,a.id) end
        if #verbs>0 then line..=" · /corner "..table.concat(verbs," | ") end
        note(line)
    end
    net.on("corner:card",function(v)
        if stopped or type(v)~="table" or not v.stage then return end
        if v.stage=="closed" then retire();note(v.line);return end
        local changed=not card or card.ticket~=v.ticket or card.number~=v.number
        if changed then
            remove()
            if card and card.pickup=="visit" and v.pickup~="visit" and StreetView and StreetView.clearCorner then
                StreetView.clearCorner()
            end
        end
        card=v;deadline=now()+(if v.receipt then 10 else 6)
        draw()
        if not visible and (changed or v.feedback) and not muted() then describe(v) end
    end)
    register_command("corner",function(_,args)
        if stopped then return end
        local verb=string.lower(args and args[1] or "view")
        if verb=="help" then
            if card then return describe(card) end
            return note("Face a partner at a café or market, or use /corner solo. At a counter use /corner to find a saved box.")
        end
        send(verb,args and args[2])
    end,{help="Save me a corner · Practice supper",usage="/corner [invite|solo|take|help]"})
    on("tick",function()
        if not card or stopped then return end
        if now()>=deadline then retire()
        elseif muted() then hide()
        elseif not visible and now()>=retry then draw() end
    end)
    local function stop() stopped=true;retire() end
    on("resource_stopping",stop);on("resource_stopped",stop)
end
