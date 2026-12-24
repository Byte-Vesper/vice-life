local active,native,session=false,false,math.random(1,900000000)
local canType=type(input)=="table" and type(input.text)=="function"
    and type(input.capture)=="function" and type(input.typed)=="function"
    and type(input.pressed)=="function" and type(IsNuiFocused)=="function"
    and type(SetNuiFocusKeepInput)=="function"

-- Some hosts deliver Escape but no text while the web cursor is up.
-- Read only catalog keys via the local game resource during active search.
local keys,modifiers={},{}
local pending=""
if canType and type(input.has_key)=="function" and type(input.down)=="function" then
    for _,key in {"ctrl","rcontrol","alt","ralt","lwin","rwin"} do
        if input.has_key(key) then table.insert(modifiers,key) end
    end
    local alphabet="abcdefghijklmnopqrstuvwxyz0123456789"
    for i=1,#alphabet do
        local key=string.sub(alphabet,i,i)
        if input.has_key(key) then table.insert(keys,key) end
    end
    if input.has_key("space") then table.insert(keys,"space") end
end
local function catalogKey()
    for _,key in modifiers do if input.down(key) then return "" end end
    local edit=""
    for _,key in keys do
        if input.pressed(key) then edit..=if key=="space" then " " else key end
    end
    return edit
end

-- Keep game controls blocked throughout the handoff. Only the current
-- showroom page can ask for native text. No search input goes to the server.
local function releaseText()
    if not native then return end
    native=false;pending=""
    SetNuiFocusKeepInput(false)
    input.text(false)
    input.capture(false)
end
-- Scopes are only for ordering replies. The server supplies the identity
-- and keeps the Online garage ticket private. Never retry a confirmation.
local sequence,submitted,checkAt,attempt=0,nil,nil,0
local function catalog()
    net.emit("dealership:open",{session=session})
end
local function checkLater()
    if not checkAt and attempt<4 then checkAt=now()+2^(attempt+1) end
end
local function status()
    net.emit("dealership:status",{session=session})
end
local function checkReceipt()
    if not active or not checkAt or now()<checkAt then return end
    attempt+=1;checkAt=nil
    if sequence==0 and not submitted then catalog() else status() end
    if attempt>0 then checkLater() end
    if submitted and attempt==4 then
        SendNUIMessage({type="dealer-check-needed",session=session,quote=submitted})
    end
end
net.on("dealership:catalog",function(state)
    if not active or type(state)~="table" or state.session~=session or type(state.seq)~="number"
        or not (state.seq>sequence) then return end
    local trade=state.trade
    if submitted then
        -- Even an identical old car, action and amount is not this offer.
        if state.declined==submitted then
            state.trade=nil
            submitted=nil
        elseif not trade or trade.offer~=submitted then
            return
        elseif trade.status=="committed" then
            submitted=nil
        end
    end
    sequence=state.seq
    if submitted or (state.trade and state.trade.status~="committed") or state.error then
        checkLater()
    else
        checkAt=nil;attempt=0
    end
    SendNUIMessage({type="dealer-state",state=state})
end)

local function close(unloaded)
    if not active then return end
    active=false
    releaseText()
    SetNuiFocus(false,false)
    if not unloaded then SendNUIMessage({type="dealer-close"}) end
end
local function open(query)
    if active then close() end
    sequence,submitted,checkAt,attempt=0,nil,nil,0
    session+=1
    if type(SetNuiFocusKeepInput)=="function" then SetNuiFocusKeepInput(false) end
    if SetNuiFocus(true,true)==false then return end
    active=true
    if SendNUIMessage({type="dealer-loading",query=query or "",session=session,canType=canType})==false then
        close();return
    end
    catalog();checkLater()
end
RegisterNUICallback("typing",function(data,cb)
    if not canType or not active or type(data)~="table" or data.session~=session
        or type(data.enabled)~="boolean" or not IsNuiFocused() then return cb({ok=false}) end
    if data.enabled and not native then
        -- FasterMP routes input.typed() to its modal text owner only when
        -- the web page no longer consumes the game's keyboard events.
        native=true
        input.capture(true)
        input.text(true)
        if SetNuiFocus(false,true)~=true or SetNuiFocusKeepInput(true)~=true then
            releaseText();SetNuiFocus(true,true)
            return cb({ok=false})
        end
        input.typed() -- discard the command that opened this edit
    elseif not data.enabled and native then
        releaseText()
        SetNuiFocus(true,true) -- restore normal controller keyboard navigation
    end
    cb({ok=true})
end)
on("tick",function()
    checkReceipt()
    if not active or not canType then return end
    if not IsNuiFocused() then close();return end
    if not native then return end
    local text=input.typed()
    local back=input.pressed("escape") or string.find(text,"\27",1,true)~=nil
    local edit=""
    local previous=pending
    pending=""
    if not back then
        -- The reference vehicle names use only ASCII. Bound pasted edits.
        edit=string.gsub(string.sub(text,1,160),"[^%w_ ()\b]","")
        if edit=="" then
            if input.pressed("backspace") then edit="\b" else pending=catalogKey() end
        end
        -- Wait a frame for the real text message. Merge a different next
        -- character in order but do not replay the same delayed character.
        if previous~="" and string.lower(string.sub(edit,1,#previous))~=previous then
            edit=string.sub(previous..edit,1,160)
        end
    end
    if not back and edit=="" then return end
    if SendNUIMessage({type="dealer-edit",session=session,back=back,edit=edit})==false then close() end
end)
register_command("showroom",function(_,args)
    open(if args then table.concat(args," ") else "")
end,{help="Browse vehicles and your /money balance. Try /showroom dominator.",usage="/showroom [vehicle name]"})
on("menu_select",function(row) if row=="showroom" then open() end end)
RegisterNUICallback("close",function(_,cb) close();cb({ok=true}) end)
RegisterNUICallback("refresh",function(_,cb)
    if active then catalog();checkLater() end
    cb({ok=true})
end)
RegisterNUICallback("quote",function(data,cb)
    if not active or type(data)~="table" or data.session~=session or type(data.request)~="number"
        or (data.action~="buy" and data.action~="sell") or type(data.name)~="string" or #data.name>128 then return cb({ok=false}) end
    net.emit("dealership:quote",{action=data.action,name=data.name,request=data.request,session=session})
    cb({ok=true})
end)
RegisterNUICallback("confirm",function(data,cb)
    if not active or type(data)~="table" or data.session~=session or type(data.quote)~="string" or #data.quote>256 then return cb({ok=false}) end
    if submitted then return cb({ok=false}) end
    submitted=data.quote;attempt=0;checkAt=nil;checkLater()
    net.emit("dealership:confirm",{quote=data.quote,session=session})
    cb({ok=true}) -- A forwarded request is never reported as a completed purchase.
end)
RegisterNUICallback("status",function(_,cb)
    if not active then return cb({ok=false}) end
    status();cb({ok=true})
end)
net.on("dealership:quote",function(data)
    if active and type(data)=="table" and data.session==session then SendNUIMessage({type="dealer-quote",data=data}) end
end)
on("nui_unloaded",function() close(true) end)
on("resource_stopping",close)
on("resource_stopped",close)
