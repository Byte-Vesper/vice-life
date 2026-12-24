-- Palma’s has no screen or focus of its own. Face your partner or use chat.
do
    local card,expires,stopped,handles=nil,0,false,{}
    local function clear()
        for id in handles do pcall(target.remove,id) end
        handles={}
    end
    local function notice(title,line)
        if ui and ui.game_notice then
            local ok,shown=pcall(ui.game_notice,"card",title,line,5)
            if ok and shown then return end
        end
        if ui and ui.notify then ui.notify(title.." · "..line,4800) end
    end
    local function send(verb,example)
        if stopped then return end
        net.emit("moon:act",{action=verb,example=example,ticket=card and card.ticket})
    end
    local function allowed(id,what)
        return not stopped and handles[id] and card and now()<expires and what and what.kind=="player"
            and what.player==card.friend and not (IsNuiFocused and IsNuiFocused())
            and not (StreetView and StreetView.muted())
    end
    local function pick(id,what)
        if allowed(id,what) then
            local verb=handles[id]
            clear();send(verb)
        end
    end
    PalmaTarget={owns=function(id) return handles[id]~=nil end,allowed=allowed,pick=pick}
    local function bind(v)
        if not v.friend or not target or not target.add or not target.remove then return end
        for _,a in v.actions do
            local ok,id=pcall(target.add,{kind="player",player=v.friend,distance=4,label=a.label})
            if ok and type(id)=="number" then handles[id]=a.id end
        end
    end
    local function show(v)
        local title="Palma’s · Practice"
        if v.vin then title..=" · "..v.vin.." · "..v.role end
        local verbs={}
        for _,a in v.actions do table.insert(verbs,a.id) end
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
        local line=v.line
        if #verbs>0 then line..=" · /moon "..table.concat(verbs," | ") end
        local text=line
        if hint then
            local near=v.line.." · "..hint
            if #near<=200 then text=near end
        end
        notice(title,text)
    end
    net.on("moon:card",function(v)
        if stopped or type(v)~="table" or type(v.actions)~="table" then return end
        local changed=not card or card.ticket~=v.ticket or #card.actions~=#v.actions
        if not changed then
            for i,a in v.actions do if card.actions[i].label~=a.label then changed=true;break end end
        end
        local fresh=changed or card.line~=v.line
        card=v;expires=now()+6
        if changed or not next(handles) then clear();bind(v) end
        if v.feedback then notice("Tess · Practice",v.feedback)
        elseif fresh then show(v) end
    end)
    register_command("moon",function(_,args)
        if stopped then return end
        local verb=args and args[1] or "view"
        if verb=="help" then return notice("Keep the moon","/moon swap with your last partner, invite or solo · Add second or empty for another example. /moon options lists your choices.") end
        if verb=="options" and card then
            local lines={}
            for _,a in card.actions do table.insert(lines,a.id.." · "..a.label) end
            return notice("Palma’s · /moon",if #lines>0 then table.concat(lines," | ") else card.line)
        end
        if verb=="view" then clear();card=nil end
        send(verb,args and args[2])
    end,{help="Keep the moon · Practice repair",usage="/moon [invite|swap|solo|resume|options|help]"})
    on("tick",function() if card and now()>=expires then clear();card=nil end end)
    local function stop() stopped=true;clear();card=nil end
    on("resource_stopping",stop)
    on("resource_stopped",stop)
end
