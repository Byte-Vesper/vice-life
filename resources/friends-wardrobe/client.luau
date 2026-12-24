local models=json.decode(files.read("models.json"))
local allowed={}
for _,model in models do allowed[model.model]=model end
local active, preview, pending = false,nil,nil
local lastRequest=-math.huge
local requestSerial=0
local appliedOutfit=nil
local offer,asking=nil,nil
-- A private draft lives in the wardrobe VM. Only an explicit review can
-- transfer it to the existing mannequin. The wearer is never the preview.
local mirror,wearTicket,savingRoom
local mirrorRevision,session,nextPlace=0,0,0
local cleaning,mirrorUsed=false,false
local faces={}
local rawSend=SendNUIMessage
local function send(message)
    message.session=session
    if not rawSend then return false end
    local ok,accepted=pcall(rawSend,message)
    return ok and accepted~=false
end
local function focused()
    if not IsNuiFocused then return true end
    local ok,held=pcall(IsNuiFocused)
    return ok and held==true
end
local function removeForm()
    if not peds or not peds.place then cleaning=false;return false end
    local ok,gone=pcall(function() return peds.place({}) end)
    cleaning=not ok or gone==false
    return not cleaning
end
local function stopMirror()
    mirror=nil;faces={};wearTicket=nil;savingRoom=nil
end
local function release()
    if pending and pending.phase=="authorizing" and not pending.restore then pending=nil end
    stopMirror()
    active=false;preview=nil;asking=nil;offer=nil
    removeForm()
    send({type="look-close"})
    if SetNuiFocus then pcall(SetNuiFocus,false,false) end
end
local function register(name,handler)
    RegisterNUICallback(name,function(data,cb)
        if type(data)~="table" or data.session~=session or not active then return cb({ok=false}) end
        if not focused() then release();return cb({ok=false}) end
        if mirror and name~="mirror" and name~="mirror-save" and name~="close" then return cb({ok=false,message="Finish your mirror preview first."}) end
        if preview and preview.ticket and name~="apply" and name~="cancel" and name~="close" then
            return cb({ok=false,message="Wear or cancel your preview first."})
        end
        handler(data,cb)
    end)
end
local function report(m,phase,line)
    if mirror~=m then return end
    m.phase=phase
    if not send({type="mirror-state",revision=m.revision,phase=phase,message=line}) then release() end
end
local function fallback(m)
    removeForm()
    report(m,"sample","Colour guide only. Try another face or retry on clear ground.")
end
local function mirrorTick()
    if savingRoom and now()-savingRoom.at>12 then
        local rev=savingRoom.revision;savingRoom=nil
        send({type="room-saved",revision=rev,data={ok=false,message="No confirmation. Reopen to check before retrying."}})
    end
    if cleaning then removeForm() end
    local m=mirror
    if not m then return end
    if not active or not focused() or now()-m.at>65 then release();return end
    if m.phase=="before" or m.phase=="sample" then return end
    if now()-m.at>16 and m.phase~="ready" then fallback(m);return end
    if m.phase=="hide" then
        if not cleaning then report(m,"before","Your current look. Your draft is still here.") end
        return
    end
    if m.phase=="queue" then
        if now()<nextPlace or cleaning then return end
        local mine=me();local who=mine and player(mine.id)
        if not who or not who.pos or who.car then fallback(m);return end
        local heading=who.heading or 0
        local angle=math.rad(heading)
        local slot={model=m.model,preset=faces[m.model],heading=(heading+(if m.side then 90 else 180))%360,
            x=who.pos.x-math.sin(angle)*3,y=who.pos.y+math.cos(angle)*3,z=who.pos.z}
        if slot.preset and m.items then slot.items=table.clone(m.items) end
        nextPlace=now()+1.25
        local ok,placed=pcall(function() return peds.place({slot}) end)
        if not ok or not placed then fallback(m);return end
        m.phase="loading";m.dressed=slot.items~=nil;m.requested=slot.preset
        m.spot=slot;m.heading=heading
        return
    end
    local ok,state,preset,missing=pcall(function()
        local state,missing=peds.states()
        return state[1],peds.presets()[1],missing and missing[1]
    end)
    if not ok or state=="failed" or missing then fallback(m);return end
    if state~="here" or type(preset)~="string" or not preset:match("^%x%x%x%x%x%x%x%x$") then
        if m.phase=="ready" then fallback(m) end
        return
    end
    if not m.dressed and m.requested and preset~=m.requested then fallback(m);return end
    faces[m.model]=faces[m.model] or preset
    if m.items and not m.dressed then m.phase="queue";return end
    if m.phase=="ready" then
        if m.preset~=preset then fallback(m) end
        return
    end
    m.preset=preset
    report(m,"ready","Private preview. Check both angles.")
end
register("mirror",function(data,cb)
    if pending or preview then return cb({ok=false,message="Finish the current change or cancel its preview first."}) end
    local rev=data.revision
    if type(rev)~="number" or rev%1~=0 or rev<1 or rev>1000000 then return cb({ok=false}) end
    if savingRoom then return cb({ok=false,message="Waiting for the wardrobe."}) end
    if data.mode=="details" then
        if not mirror or rev~=mirror.revision then return cb({ok=false}) end
        stopMirror();removeForm();return cb({ok=true})
    end
    if data.mode=="review" then
        local m=mirror
        if not m or rev~=m.revision or m.phase~="ready" then return cb({ok=false}) end
        mirrorTick()
        if mirror~=m or m.phase~="ready" then return cb({ok=false}) end
        preview={model=m.model,preset=m.preset,basePreset=faces[m.model],started=now(),ticket=rev,
            outfit=if m.items then {items=table.clone(m.items)} else nil}
        stopMirror()
        if not send({type="look-preview",review=rev,ready=true,clothing=m.items~=nil,items=m.items,
            message="Review the mannequin. Wear now changes your appearance only."}) then release();return cb({ok=false}) end
        return cb({ok=true})
    end
    if rev<=mirrorRevision or (data.mode~="draft" and data.mode~="before") then return cb({ok=false}) end
    local record=type(data.model)=="string" and allowed[data.model]
    local body=record and BODY_HINTS[data.model]
    if not body or (record.category~="Women" and record.category~="Men") then return cb({ok=false,message="Choose another face."}) end
    local items=data.items
    if items~=nil then
        if type(items)~="table" or #items~=3 then return cb({ok=false}) end
        for i,name in {"Tops","Trousers","Shoes"} do
            local item=GARMENTS[items[i]]
            if not item or item.price or item.category~=name or (item.gender~=0 and item.gender~=body) then
                return cb({ok=false,message="Choose three free pieces that fit this face."})
            end
        end
        items={items[1],items[2],items[3]}
    end
    wearTicket=nil;mirrorRevision=rev;offer=nil;asking=nil;mirrorUsed=true
    local hiding=data.mode=="before"
    -- Turning an existing mannequin keeps its randomly chosen face and clothing.
    -- If the host cannot move it, queue the exact same preset again.
    local last=mirror
    if not hiding and last and last.phase=="ready" and last.model==data.model
        and last.side~=(data.side==true) and peds and peds.move and last.spot
        and ((not last.items and not items) or (last.items and items and table.concat(last.items)==table.concat(items))) then
        local spot=last.spot
        local ok,moved=pcall(peds.move,1,{x=spot.x,y=spot.y,z=spot.z,heading=(last.heading+(if data.side then 90 else 180))%360})
        if ok and moved then
            last.side=data.side==true;last.revision=rev;last.at=now()
            last.phase="loading"
            return cb({ok=true})
        end
    end
    mirror={model=data.model,items=items,side=data.side==true,revision=rev,at=now(),phase=if hiding then "hide" else "queue"}
    if hiding then removeForm() end
    cb({ok=true})
end)
-- Save from the confirmed local mannequin, never from browser-supplied item data.
register("mirror-save",function(data,cb)
    local m=mirror
    if not m or savingRoom or data.revision~=m.revision or m.phase~="ready" or not m.items
        or (data.kind~="outfit" and data.kind~="id") or data.confirm~=true
        or type(data.name)~="string" or #data.name>32 or not data.name:find("%S") then
        return cb({ok=false,message="Check your draft and use a short name."})
    end
    mirrorTick()
    if mirror~=m or m.phase~="ready" or (data.kind=="id" and data.checked~=true) then return cb({ok=false}) end
    requestSerial+=1
    local payload={id=requestSerial,name=data.name,items=table.clone(m.items),kind=data.kind}
    if data.kind=="id" then
        payload.model=m.model;payload.preset=faces[m.model];payload.auto=data.auto==true;payload.checked=true
    end
    savingRoom={id=requestSerial,revision=m.revision,at=now(),session=session}
    net.emit("wardrobe:sundial",payload)
    cb({ok=true})
end)
net.on("wardrobe:sundial-result",function(data)
    local waiting=savingRoom
    if not waiting or type(data)~="table" or waiting.id~=data.id then return end
    savingRoom=nil
    if not active or not mirror or waiting.session~=session or waiting.revision~=mirror.revision then return end
    if not focused() then release();return end
    if not send({type="room-saved",revision=waiting.revision,data=data}) then release() end
end)
local function note(text) if ui and ui.notify then ui.notify(text,6000) end end
local function clear()
    local priorFit=preview and preview.fit
    preview=nil;offer=nil;asking=nil
    removeForm()
    send({type="look-preview",fit=priorFit,ready=false,message="Mannequin removed."})
end
local function close()
    release()
end
local function current()
    local mine=me();if not mine or not player(mine.id) then return nil end
    local model=skin.current()
    if not model then return {model=false,preset=false} end
    local preset=skin.preset()
    -- Scripted clothes can make the native preset unreadable or change its key.
    -- Keep the known base preset and the exact garment IDs from the completed apply.
    if appliedOutfit and appliedOutfit.model==model then
        local on,asked=skin.outfit_done()
        if asked==#appliedOutfit.items and on>=asked then
            return {model=model,preset=appliedOutfit.preset,outfit={items=table.clone(appliedOutfit.items)}}
        end
        appliedOutfit=nil
    end
    if not preset then return nil end
    return {model=model,preset=preset}
end
local arrival,intervened,returned=nil,false,false
local function change(look,restore,automatic)
    requestSerial+=1
    pending={model=look.model,preset=look.preset,outfit=look.outfit,started=now(),phase="authorizing",id=requestSerial,restore=restore==true,arrival=automatic==true}
    net.emit("wardrobe:authorize",{id=requestSerial,arrival=automatic==true,model=look.model,preset=look.preset,outfit=look.outfit})
    send({type="look-applying",message="Checking that you are in free roam before changing your character."})
end
net.on("wardrobe:authorized",function(answer)
    if not pending or (not active and not pending.restore) or pending.phase~="authorizing" or answer.id~=pending.id then return end
    if active and not focused() and not pending.restore then release();return end
    if not answer.ok then pending=nil;send({type="look-applied",message=answer.message or "Character changes are unavailable."});return end
    if pending.arrival then
        local mine=me();local who=mine and player(mine.id)
        if intervened or not who or who.car or active or (input and input.overlay_busy and input.overlay_busy()) then pending=nil;return end
    end
    pending.phase="applying";pending.started=now()
    local look=current()
    if pending.model then
        if not pending.outfit or not look or look.model~=pending.model or look.preset~=pending.preset then skin.set(pending.model,pending.preset) end
    else skin.reset() end
    clear();send({type="look-applying",message="Applying your confirmed character preset."})
end)
net.on("wardrobe:arrive",function(person)
    if not intervened and not returned and not active and not pending and type(person)=="table" and person.auto and allowed[person.model] then
        arrival={person=person,at=now()}
    end
end)
local function open(section)
    intervened=true;arrival=nil
    if pending and pending.arrival and pending.phase=="authorizing" then pending=nil end
    if active then release() end
    session+=1;mirrorRevision=0;wearTicket=nil
    active=true
    local ok,held=pcall(function()
        if IsNuiReady and not IsNuiReady() then return false end
        return SetNuiFocus(true,true)
    end)
    if not ok or held==false then release();return note("Wardrobe is loading. Try again in a moment.") end
    local direct=section=="shop"
    if direct then section="fitting" end
    local look=if section=="fitting" and not preview and not pending then current() else nil
    local body=look and look.model and BODY_HINTS[look.model]
    local room=if (direct and body) or section=="saved" or preview or pending then nil elseif section=="fitting" then "dress" else "face"
    local ok=send({type="look-open",room=room,gender=body,section=if section=="saved" then "saved" elseif body then "fitting" else nil})
    if not ok then release();return note("The wardrobe page could not open. Input focus has been released.") end
    if body then send({type="look-clothing",gender=body,model=look.model,fitting=true,equipped=look.outfit and look.outfit.items}) end
    if preview then preview.fit=nil;send({type="look-preview",review=preview.ticket,items=preview.outfit and preview.outfit.items or nil,ready=preview.preset~=nil,clothing=preview.outfit~=nil,message="Existing mannequin preview. Apply it or cancel."}) end
    net.emit("wardrobe:list")
end
register_command("closet",function() open("saved") end,{help="Wear a personal saved look",usage="/closet"})
register_command("wardrobe",function(_,args) open(if args and args[1]=="fitting" then "fitting" else nil) end,{help="Character mannequin previews and saved looks",usage="/wardrobe"})
register("person",function(data,cb)
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    if data.mode=="keep" then
        local look=current()
        if preview or not look or not look.model or not BODY_HINTS[look.model] then
            return cb({ok=false,message="Apply a supported character and finish any preview before saving."})
        end
        look.name=data.name;look.auto=data.auto==true
        net.emit("wardrobe:person","keep",look)
    elseif data.mode=="wear" or data.mode=="auto" or data.mode=="forget" then
        wearTicket=nil
        if data.mode=="wear" then requestSerial+=1;wearTicket=requestSerial end
        net.emit("wardrobe:person",data.mode,data.auto==true,wearTicket)
    else return cb({ok=false}) end
    cb({ok=true})
end)
register("close",function(_,cb) close();cb({ok=true}) end)
register("list",function(_,cb) if active then net.emit("wardrobe:list") end;cb({ok=true}) end)
register("preview",function(data,cb)
    if not active or pending or type(data)~="table" or not allowed[data.model] then return cb({ok=false}) end
    if now()-lastRequest<2 then return cb({ok=false,message="Wait two seconds between previews."}) end
    local mine=me();local p=mine and player(mine.id)
    if not p or not p.pos then return cb({ok=false,message="Waiting for your position."}) end
    lastRequest=now()
    preview=nil;send({type="look-preview",ready=false,message="Checking the new mannequin request."})
    -- Place the mannequin three metres ahead. It remains local to this resource.
    local radians=math.rad(p.heading or 0)
    local spot={x=p.pos.x-math.sin(radians)*3,y=p.pos.y+math.cos(radians)*3,z=p.pos.z,heading=((p.heading or 0)+180)%360,model=data.model}
    local ok,result,why=pcall(peds.place,{spot})
    if not ok or not result then return cb({ok=false,message=tostring(why or result or "Preview unavailable")}) end
    cleaning=false;wearTicket=nil
    preview={model=data.model,started=now(),preset=nil}
    send({type="look-preview",ready=false,message="Making the mannequin. Look ahead of your character."})
    cb({ok=true})
end)
register("clothing",function(_,cb)
    local look=current()
    if not active or not look or not look.model or not BODY_HINTS[look.model] then return cb({ok=false,message="Choose a supported male or female character model before using clothing previews."}) end
    send({type="look-clothing",equipped=look.outfit and look.outfit.items,model=look.model,gender=BODY_HINTS[look.model],name=allowed[look.model] and allowed[look.model].name or look.model})
    cb({ok=true})
end)
register("outfit-preview",function(data,cb)
    if type(data.fit)~="number" or data.fit%1~=0 or data.fit<1 then return cb({ok=false}) end
    if not active or pending or type(data)~="table" or type(data.items)~="table" or #data.items~=3 then return cb({ok=false}) end
    local look=current();local gender=look and BODY_HINTS[look.model]
    if not look or not gender then return cb({ok=false,message="This character needs a known body tag and readable preset."}) end
    local seen={}
    for _,id in data.items do
        local piece=GARMENTS[id]
        if not piece or (piece.gender~=0 and piece.gender~=gender) or seen[piece.category] then return cb({ok=false,message="Choose one top, one pair of trousers and one pair of shoes for this body."}) end
        seen[piece.category]=true
    end
    if not seen.Tops or not seen.Trousers or not seen.Shoes then return cb({ok=false}) end
    if now()-lastRequest<2 then return cb({ok=false,message="Wait two seconds between previews."}) end
    local mine=me();local p=mine and player(mine.id);if not p or not p.pos then return cb({ok=false}) end
    lastRequest=now();preview=nil;send({type="look-preview",fit=data.fit,ready=false,clothing=true,message="Checking the new outfit preview."});local radians=math.rad(p.heading or 0)
    local ok,result,why=pcall(peds.place,{{x=p.pos.x-math.sin(radians)*3,y=p.pos.y+math.cos(radians)*3,z=p.pos.z,heading=((p.heading or 0)+180)%360,model=look.model,preset=look.preset,items=data.items}})
    if not ok or not result then return cb({ok=false,message=tostring(why or result or "Outfit preview unavailable")}) end
    cleaning=false;wearTicket=nil
    preview={model=look.model,fit=data.fit,basePreset=look.preset,started=now(),preset=nil,outfit={items=table.clone(data.items)}}
    send({type="look-preview",fit=data.fit,ready=false,clothing=true,message="Dressing the mannequin. Check all three garments before applying."})
    cb({ok=true})
end)
register("quote",function(data,cb)
    if not active or pending or not preview or not preview.outfit or not preview.preset or type(data)~="table" or data.checked~=true then
        return cb({ok=false,message="Check the outfit on your mannequin first."})
    end
    offer=nil;asking=preview
    net.emit("wardrobe:quote",{model=preview.model,preset=preview.basePreset,outfit=preview.outfit})
    cb({ok=true})
end)
register("purchase",function(_,cb)
    cb({ok=false,message="Fitting only. Checkout is unavailable."})
end)
register("cancel",function(data,cb)
    if data.fit and (not preview or preview.fit~=data.fit) then return cb({ok=false}) end
    if pending and pending.phase~="authorizing" then return cb({ok=false,message="The confirmed change is already applying. Wait for its result."}) end
    pending=nil;wearTicket=nil;clear();send({type="look-applied",message="Preview cancelled."});cb({ok=true})
end)
register("inspect",function(_,cb)
    if not active or not preview or not preview.preset then return cb({ok=false}) end
    active=false;send({type="look-close"});SetNuiFocus(false,false)
    note("Inspect the mannequin, then /wardrobe to return. The preview expires after 35 seconds.")
    cb({ok=true})
end)
register("apply",function(data,cb)
    if not active or pending or not preview or not preview.preset then return cb({ok=false,message="Wait for a ready mannequin."}) end
    if preview.fit and data.fit~=preview.fit then return cb({ok=false}) end
    if preview.ticket and data.review~=preview.ticket then return cb({ok=false}) end
    if preview.outfit and (type(data)~="table" or data.checked~=true) then return cb({ok=false,message="Confirm that the mannequin shows all three garments correctly."}) end
    change({model=preview.model,preset=preview.basePreset or preview.preset,outfit=preview.outfit})
    cb({ok=true})
end)
register("base",function(_,cb)
    if not active or pending then return cb({ok=false}) end
    change({model=false,preset=false});cb({ok=true})
end)
register("save",function(data,cb)
    if preview and preview.ticket then return cb({ok=false,message="Wear or cancel your preview before saving."}) end
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    local look=current()
    if not look then return cb({ok=false,message="Your character's preset is unreadable. Try again once loaded."}) end
    requestSerial+=1
    net.emit("wardrobe:save",data.name,look,requestSerial)
    print("wardrobe: save requested; garments="..(if look.outfit then #look.outfit.items else 0))
    cb({ok=true,pending=true,requestId=requestSerial})
end)
register("wear",function(data,cb)
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    -- The server echoes only this player's stored entry. No client-supplied model is applied here.
    requestSerial+=1;wearTicket=requestSerial
    net.emit("wardrobe:wear",data.name,wearTicket);cb({ok=true})
end)
register("delete",function(data,cb)
    if not active or type(data)~="table" or type(data.name)~="string" then return cb({ok=false}) end
    requestSerial+=1;net.emit("wardrobe:delete",data.name,requestSerial);cb({ok=true,pending=true,requestId=requestSerial})
end)
net.on("wardrobe:wear",function(look,ticket)
    if not wearTicket or ticket~=wearTicket or mirror then return end
    wearTicket=nil
    if active and not focused() then release();return end
    if not active or pending or type(look)~="table" then return end
    change(look)
end)
net.on("wardrobe:looks",function(data) if active then send({type="look-saved",data=data}) end end)
net.on("wardrobe:restore",function(saved)
    if mirrorUsed or active or pending or type(saved)~="table" then return end
    local look=current()
    local nativePreset=skin.preset()
    if look and look.model==saved.model and (look.preset==saved.preset or (saved.observedPreset and nativePreset==saved.observedPreset)) then change(saved,true) end
end)
set_interval(500,function()
    if active and not focused() then release();return end
    mirrorTick()
    if arrival and not intervened then
        local meNow=me();local who=meNow and player(meNow.id)
        if now()-arrival.at>35 or active or pending then arrival=nil
        elseif now()-arrival.at>=2 and who and who.pos and not who.car and not (IsNuiFocused and IsNuiFocused())
            and not (input and input.overlay_busy and input.overlay_busy()) then
            local person=arrival.person;arrival=nil;returned=true
            local worn=current()
            if person.outfit or not worn or worn.model~=person.model or worn.preset~=person.preset then
                change(person,true,true)
            end
        end
    end
    if preview then
        local states=peds.states()
        local presets=peds.presets()
        if preview.ticket and (states[1]~="here" or presets[1]~=preview.preset) then clear()
        elseif states[1]=="here" and type(presets[1])=="string" and presets[1]~=preview.preset then
            preview.preset=presets[1]
            send({type="look-preview",fit=preview.fit,items=preview.outfit and preview.outfit.items or nil,ready=true,clothing=preview.outfit~=nil,message=if preview.outfit then "Inspect the mannequin. Confirm that the chosen top, trousers and shoes are all visible before applying." else "Mannequin ready. Apply this preset or cancel."})
        elseif states[1]=="failed" or now()-preview.started>35 then
            clear();send({type="look-preview",ready=false,message="This preview could not be made. Try another model."})
        end
    end
    if pending and pending.phase=="applying" then
        local look=current()
        if now()-pending.started>=2 and look and look.model==pending.model and (not pending.model or look.preset==pending.preset) then
            if pending.outfit then
                local ok,taken,why=pcall(skin.outfit,{items=pending.outfit.items,replace=true})
                appliedOutfit=nil
                if ok and taken then pending.phase="dressing";pending.started=now()
                else pending=nil;send({type="look-applied",message="Clothing was refused: "..tostring(why or taken)..". Check your appearance before saving."}) end
            else
                appliedOutfit=nil;pending=nil;net.emit("wardrobe:equipped",{model=look.model,preset=look.preset});send({type="look-applied",message="Character preset read back successfully. You can save this look."})
            end
        elseif now()-pending.started>25 then
            pending=nil;send({type="look-applied",message="The requested appearance could not be confirmed. Check your character before saving."})
        end
    elseif pending and pending.phase=="dressing" then
        local on,asked=skin.outfit_done()
        if asked==3 and on>=asked then
            appliedOutfit={model=pending.model,preset=pending.preset,observedPreset=skin.preset(),items=table.clone(pending.outfit.items)}
            net.emit("wardrobe:equipped",{model=appliedOutfit.model,preset=appliedOutfit.preset,observedPreset=appliedOutfit.observedPreset,outfit={items=table.clone(appliedOutfit.items)}})
            pending=nil;send({type="look-applied",message="The game reports all three garments applied. Check the result, then save a named outfit."})
        elseif now()-pending.started>40 then
            pending=nil;send({type="look-applied",message="The outfit did not finish. Saving is limited to the character preset. Check your clothes before continuing."})
        end
    elseif pending and now()-pending.started>10 then
        pending=nil;send({type="look-applied",message="Free-roam authorization timed out. Try again."})
    end
end)
on("resource_started",function() net.emit("wardrobe:hello") end)
on("menu_select",function(id) if id=="open" then open() end end)
on("resource_stopping",release)
on("nui_unloaded",release)
on("resource_stopped",release)

-- Existing saved looks and the free fitting own their own UI, preview and Back.
provide("evening_fit",function(section)
    if invoking()~="vice-evening" or (section~="saved" and section~="fitting") then return false end
    open(if section=="fitting" then "shop" else section)
    return true
end)
