-- Face your partner to act, or use the same short verbs in chat.
-- No focus, phone, GPS, health or movement changes.
do
    local card,untilTime,lastCue,stopped=nil,0,nil,false
    local handles={}
    local function clear()
        for id in handles do pcall(target.remove,id) end
        handles={}
    end
    local function notify(title,line)
        if ui and ui.game_notice then
            local ok,shown=pcall(ui.game_notice,"card",title,line,5)
            if ok and shown then return end
        end
        if ui and ui.notify then ui.notify(title.." · "..line,4800) end
    end
    local function allowed(id,what)
        local entry=handles[id]
        return not stopped and entry and card and now()<untilTime and what and what.kind=="player"
            and what.player==card.friend and not (IsNuiFocused and IsNuiFocused())
            and not (StreetView and StreetView.muted())
    end
    local function send(verb,sample)
        if stopped then return end
        net.emit("awning:act",{action=verb,ticket=card and card.ticket,exit=card and card.exit,sample=sample})
    end
    local function pick(id,what)
        if not handles[id] then return false end
        if allowed(id,what) then
            local verb=handles[id]
            clear();send(verb)
        end
        return true
    end
    AwningTarget={owns=function(id) return handles[id]~=nil end,allowed=allowed,pick=pick}
    local function bind()
        if not card.friend or not target or not target.add or not target.remove then return end
        for _,r in card.actions do
            if r.face then
                local ok,id=pcall(target.add,{kind="player",player=card.friend,distance=4,label=r.label})
                if ok and type(id)=="number" then handles[id]=r.id end
            end
        end
    end
    local function show(v)
        local words={}
        for _,a in v.actions do table.insert(words,a.id) end
        local hint=nil
        local complete=#v.actions>0
        for _,verb in v.actions do
            local live=false
            for _,value in handles do if value==verb.id then live=true;break end end
            if not live then complete=false;break end
        end
        if complete and input and input.action_key then
            local ok,key=pcall(input.action_key,"target")
            if ok and type(key)=="string" and #key>0 and #key<=12 and not key:find("[%c~]") then
                hint="Face partner within 4 m · Target ("..(if key==" " then "Space" else key)..")"
            end
        end
        local suffix=if #words>0 then " · /awning "..table.concat(words," | ") else ""
        local text=v.line..suffix
        if hint then
            local near=v.line.." · "..hint
            if #near<=200 then text=near end
        end
        notify(v.title,text)
    end
    net.on("awning:card",function(v)
        if stopped or type(v)~="table" or type(v.actions)~="table" then return end
        local fresh=not card or card.ticket~=v.ticket or card.friend~=v.friend
        card=v;untilTime=now()+5
        if fresh or not next(handles) then clear();bind() end
        local cue=v.line.."/"..tostring(if v.seconds then math.ceil(v.seconds/5) else 0)
        if fresh or cue~=lastCue then show(v);lastCue=cue end
    end)
    register_command("awning",function(_,args)
        local verb=args and args[1] or "view"
        if verb=="help" then
            return notify("Blue awning · Practice","/awning invite, both, serious or solo. /awning free skips to discharge. No real charges.")
        end
        lastCue=nil
        send(verb,args and tonumber(args[2] or ""))
    end,{help="Wrong Level · Two-person practice rescue",usage="/awning [invite|both|solo|serious|free|help]"})
    on("tick",function()
        if card and now()>=untilTime then clear();card=nil end
    end)
    local function cleanup() stopped=true;clear();card=nil end
    on("resource_stopping",cleanup)
    on("resource_stopped",cleanup)
end
