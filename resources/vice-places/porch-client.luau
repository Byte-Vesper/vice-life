-- This card never takes focus. FasterMP's player target and /porch own input.
do
    local view,expires,visible,stopped=nil,0,false,false
    local retryAt,checkAt,lastSerial=0,0,0
    local lastKey,deadline,needsNotice
    local function probe(f)
        if type(f)~="function" then return nil end
        local ok,value=pcall(f)
        if ok then return value end
    end
    local function covered()
        if stopped or (StreetView and StreetView.muted()) then return true end
        if probe(IsNuiFocused) or probe(IsTitleOverlayOpen) or probe(input and input.overlay_busy)
            or probe(map and map.is_open) or probe(phone and phone.native_open)
            or probe(hud and hud.visible)==false then return true end
        local n=probe(phone and phone.state)
        return type(n)=="number" and n>=0
    end
    if StreetView then StreetView.porchCovered=covered end
    local function keyFor(v)
        if not (StreetView and StreetView.porchReady and input and input.action_key)
            or not StreetView.porchReady(v.friend,#v.actions) then return nil end
        local ok,key=pcall(input.action_key,"target")
        if ok and type(key)=="string" and #key>0 and #key<=12 and not key:find("[%c~]") and utf8.len(key) then
            if key==" " then return "Space" end
            if key:find("%S") then return key end
        end
    end
    local function note(line)
        if ui and ui.game_notice then
            local ok,shown=pcall(ui.game_notice,"card","Sundial",line,5)
            if ok and shown then return end
        end
        if ui and ui.notify then ui.notify("Sundial · "..line,4800) end
    end
    local function paint(data)
        if not SendNUIMessage then return false end
        local ok,result=pcall(SendNUIMessage,{type="porch",data=data})
        return ok and result~=false
    end
    local function hide()
        if visible then paint({state="outside"});visible=false end
        lastKey=nil
    end
    local function retire()
        if view and StreetView and StreetView.clearPorch then StreetView.clearPorch() end
        hide();view=nil;deadline=nil;needsNotice=false
    end
    local function describe(v)
        local line=if v.state=="offer" then "One visit with "..v.partner.." · No key"
            else "Lamp by "..v.spot..(if v.preview then " · Try "..v.preview else "")
        if v.sample then
            local name=({lights="Window",bed="Headboard",high="Higher hook"})[v.sample]
            line=(if v.shared then "Shared" else "Private").." · Café lights · "..name
        end
        note(line.." · /porch "..table.concat(v.actions," | "))
    end
    local function draw(key)
        lastKey=key;retryAt=now()+1
        -- Project display fields only. Keep the peer ID, ticket and pass in Luau.
        local v=view
        visible=paint({state=v.state,role=v.role,partner=v.partner,target=key,
            sample=v.sample,shared=v.shared,spot=v.spot,preview=v.preview,suggested=v.suggested,
            seconds=if deadline then math.max(0,math.ceil(deadline-now())) else nil,actions=v.actions})
        if not visible and needsNotice then describe(v) end
        needsNotice=false
    end
    net.on("porch:card",function(v)
        if stopped or type(v)~="table" or type(v.serial)~="number" or v.serial<=lastSerial then return end
        if v.state=="outside" then
            lastSerial=v.serial
            retire()
            if v.message and not covered() then note(v.message) end
        elseif (v.state=="offer" or v.state=="room") and v.ticket and type(v.actions)=="table" then
            local fresh=not view or view.ticket~=v.ticket
            if fresh then needsNotice=true end
            lastSerial=v.serial
            local t=now()
            if v.state=="offer" then
                local untilTime=t+(v.seconds or 0)
                deadline=if fresh or not deadline then untilTime else math.min(deadline,untilTime)
            else deadline=nil end
            view=v;expires=math.min(t+6,deadline or math.huge)
            if t>=expires then retire();return end
            if covered() then hide();return end
            draw(keyFor(v))
        end
    end)
    register_command("porch",function(_,args)
        if stopped then return end
        if view and now()>=expires then retire() end
        local verb=string.lower(args and args[1] or "view")
        if verb=="help" then
            if view then return describe(view) end
            return note("At your own door use /porch or face a friend. /porch invite offers one visit.")
        end
        net.emit("porch:act",{verb=verb,ticket=view and view.ticket,exit=view and view.exit})
    end,{help="Sundial · One visit or a lamp preview",usage="/porch [invite|enter|leave|close|help]"})
    on("tick",function()
        if not view or stopped then return end
        local t=now()
        if t>=expires then retire();return end
        if t<checkAt then return end
        checkAt=t+0.1
        if covered() then hide();return end
        local key=keyFor(view)
        if (visible and key~=lastKey) or (not visible and t>=retryAt) then draw(key) end
    end)
    local function stop() stopped=true;retire() end
    on("resource_stopping",stop);on("resource_stopped",stop)
end
