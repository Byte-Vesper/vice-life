-- This card does not own the mouse, a route or a key binding.
do
    local view,expires,visible,stopped,retry=nil,0,false,false,0
    local function quiet()
        return (IsNuiFocused and IsNuiFocused()) or (StreetView and StreetView.muted())
    end
    local function paint(data)
        if not SendNUIMessage then return false end
        local ok,r=pcall(SendNUIMessage,{type="mat",data=data})
        return ok and r~=false
    end
    local function hide()
        if visible then paint({stage="closed"});visible=false end
    end
    local function note(line)
        if ui and ui.game_notice then
            local ok,r=pcall(ui.game_notice,"card","Porchlight · Pockets",line,7)
            if ok and r then return end
        end
        if ui and ui.notify then ui.notify(line,6500) end
    end
    local function describe()
        local actions={}
        for _,a in view.actions do table.insert(actions,a.id) end
        note(view.line..(if view.note then " "..view.note else "")..
            (if #actions>0 then " · /pockets "..table.concat(actions," | ") else ""))
    end
    local function draw(fresh)
        if not view or quiet() then return hide() end
        local data=table.clone(view)
        data.ticket=nil
        retry=now()+1
        visible=paint(data)
        if fresh and not visible then describe() end
    end
    local function close()
        hide();view=nil
        if StreetView and StreetView.clearMat then StreetView.clearMat() end
    end
    net.on("mat:card",function(v)
        if stopped or type(v)~="table" then return end
        if v.stage=="closed" then
            close()
            if v.line and not quiet() then note(v.line) end
        elseif v.practice and v.ticket and type(v.actions)=="table" then
            if view and v.ticket~=view.ticket then close() end
            view=v;expires=now()+12;draw(true)
        end
    end)
    register_command("pockets",function(_,args)
        if stopped then return end
        local verb=string.lower(args and args[1] or "view")
        if verb=="help" then
            if view then return describe() end
            return note("Face a friend at a café, market or shared door. Try /pockets invite or solo. /pockets recalls the card. Use /pockets leave to step down at rest.")
        end
        net.emit("mat:act",{verb=verb,ticket=view and view.ticket})
    end,{help="Porchlight · Pockets",usage="/pockets [invite|solo|help|leave]"})
    on("tick",function()
        if stopped or not view then return end
        if now()>=expires or quiet() then hide()
        elseif not visible and SendNUIMessage and now()>=retry then draw() end
    end)
    local function stop() stopped=true;close() end
    on("resource_stopping",stop)
    on("resource_stopped",stop)
end
