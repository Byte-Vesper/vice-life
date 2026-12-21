local models=json.decode(files.read("models.json"))
local allowed={}
for _,model in models do allowed[model.model]=model end
local active, preview, pending = false,nil,nil
local lastRequest=-math.huge
local requestSerial=0
local appliedOutfit=nil
local offer,asking=nil,nil
local function note(text) if ui and ui.notify then ui.notify(text,6000) end end
local function clear()
    preview=nil;offer=nil;asking=nil
    pcall(peds.place,{})
    SendNUIMessage({type="look-preview",ready=false,message="Mannequin removed."})
end
local function close()
    if pending and pending.phase=="authorizing" then pending=nil end
    active=false;clear();SendNUIMessage({type="look-close"});SetNuiFocus(false,false)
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
    SendNUIMessage({type="look-applying",message="Checking that you are in free roam before changing your character."})
end
net.on("wardrobe:authorized",function(answer)
    if not pending or (not active and not pending.restore) or pending.phase~="authorizing" or answer.id~=pending.id then return end
    if not answer.ok then pending=nil;SendNUIMessage({type="look-applied",message=answer.message or "Character changes are unavailable."});return end
    if pending.arrival then
        local mine=me();local who=mine and player(mine.id)
        if intervened or not who or who.car or active or (input and input.overlay_busy and input.overlay_busy()) then pending=nil;return end
    end
    pending.phase="applying";pending.started=now()
    local look=current()
    if pending.model then
        if not pending.outfit or not look or look.model~=pending.model or look.preset~=pending.preset then skin.set(pending.model,pending.preset) end
    else skin.reset() end
    clear();SendNUIMessage({type="look-applying",message="Applying your confirmed character preset."})
end)
net.on("wardrobe:arrive",function(person)
    if not intervened and not returned and not active and not pending and type(person)=="table" and person.auto and allowed[person.model] then
        arrival={person=person,at=now()}
    end
end)
local function open(section)
    intervened=true;arrival=nil
    if pending and pending.arrival and pending.phase=="authorizing" then pending=nil end
    active=true
    SetNuiFocus(true,true)
    local look=if section=="fitting" and not preview and not pending then current() else nil
    local body=look and look.model and BODY_HINTS[look.model]
    local ok=pcall(SendNUIMessage,{type="look-open",section=if section=="saved" then "saved" elseif body then "fitting" else nil})
    if not ok then active=false;SetNuiFocus(false,false);return note("The wardrobe page could not open. Input focus has been released.") end
    if body then SendNUIMessage({type="look-clothing",gender=body,model=look.model,fitting=true}) end
    if preview then SendNUIMessage({type="look-preview",items=preview.outfit and preview.outfit.items or nil,ready=preview.preset~=nil,clothing=preview.outfit~=nil,message="Existing mannequin preview. Apply it or cancel."}) end
    net.emit("wardrobe:list")
end
register_command("closet",function() open("saved") end,{help="Wear a personal saved look",usage="/closet"})
register_command("wardrobe",function(_,args) open(if args and args[1]=="fitting" then "fitting" else nil) end,{help="Character mannequin previews and saved looks",usage="/wardrobe"})
RegisterNUICallback("person",function(data,cb)
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    if data.mode=="keep" then
        local look=current()
        if preview or not look or not look.model or not BODY_HINTS[look.model] then
            return cb({ok=false,message="Apply a supported character and finish any preview before saving."})
        end
        look.name=data.name;look.auto=data.auto==true
        net.emit("wardrobe:person","keep",look)
    elseif data.mode=="wear" or data.mode=="auto" or data.mode=="forget" then
        net.emit("wardrobe:person",data.mode,data.auto==true)
    else return cb({ok=false}) end
    cb({ok=true})
end)
RegisterNUICallback("close",function(_,cb) close();cb({ok=true}) end)
RegisterNUICallback("list",function(_,cb) if active then net.emit("wardrobe:list") end;cb({ok=true}) end)
RegisterNUICallback("preview",function(data,cb)
    if not active or pending or type(data)~="table" or not allowed[data.model] then return cb({ok=false}) end
    if now()-lastRequest<2 then return cb({ok=false,message="Wait two seconds between previews."}) end
    local mine=me();local p=mine and player(mine.id)
    if not p or not p.pos then return cb({ok=false,message="Waiting for your position."}) end
    lastRequest=now()
    preview=nil;SendNUIMessage({type="look-preview",ready=false,message="Checking the new mannequin request."})
    -- Place the mannequin three metres ahead. It remains local to this resource.
    local radians=math.rad(p.heading or 0)
    local spot={x=p.pos.x-math.sin(radians)*3,y=p.pos.y+math.cos(radians)*3,z=p.pos.z,heading=((p.heading or 0)+180)%360,model=data.model}
    local ok,result,why=pcall(peds.place,{spot})
    if not ok or not result then return cb({ok=false,message=tostring(why or result or "Preview unavailable")}) end
    preview={model=data.model,started=now(),preset=nil}
    SendNUIMessage({type="look-preview",ready=false,message="Making the mannequin. Look ahead of your character."})
    cb({ok=true})
end)
RegisterNUICallback("clothing",function(_,cb)
    local look=current()
    if not active or not look or not look.model or not BODY_HINTS[look.model] then return cb({ok=false,message="Choose a supported male or female character model before using clothing previews."}) end
    SendNUIMessage({type="look-clothing",model=look.model,gender=BODY_HINTS[look.model],name=allowed[look.model] and allowed[look.model].name or look.model})
    cb({ok=true})
end)
RegisterNUICallback("outfit-preview",function(data,cb)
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
    lastRequest=now();preview=nil;SendNUIMessage({type="look-preview",ready=false,clothing=true,message="Checking the new outfit preview."});local radians=math.rad(p.heading or 0)
    local ok,result,why=pcall(peds.place,{{x=p.pos.x-math.sin(radians)*3,y=p.pos.y+math.cos(radians)*3,z=p.pos.z,heading=((p.heading or 0)+180)%360,model=look.model,preset=look.preset,items=data.items}})
    if not ok or not result then return cb({ok=false,message=tostring(why or result or "Outfit preview unavailable")}) end
    preview={model=look.model,basePreset=look.preset,started=now(),preset=nil,outfit={items=table.clone(data.items)}}
    SendNUIMessage({type="look-preview",ready=false,clothing=true,message="Dressing the mannequin. Check all three garments before applying."})
    cb({ok=true})
end)
RegisterNUICallback("quote",function(data,cb)
    if not active or pending or not preview or not preview.outfit or not preview.preset or type(data)~="table" or data.checked~=true then
        return cb({ok=false,message="Check the outfit on your mannequin first."})
    end
    offer=nil;asking=preview
    net.emit("wardrobe:quote",{model=preview.model,preset=preview.basePreset,outfit=preview.outfit})
    cb({ok=true})
end)
net.on("wardrobe:offer",function(data)
    if active and preview and asking==preview and preview.outfit then
        offer={preview=preview,token=data.token,at=now()};asking=nil
        SendNUIMessage({type="look-offer",data=data})
    end
end)
RegisterNUICallback("purchase",function(data,cb)
    local last=offer;offer=nil
    if not active or pending or not last or not preview or preview~=last.preview or now()-last.at>25
        or type(data)~="table" or data.token~=last.token or data.checked~=true then
        return cb({ok=false,message="Preview and check the price again."})
    end
    net.emit("wardrobe:buy",last.token);cb({ok=true})
end)
RegisterNUICallback("cancel",function(_,cb)
    if pending and pending.phase~="authorizing" then return cb({ok=false,message="The confirmed change is already applying. Wait for its result."}) end
    pending=nil;clear();SendNUIMessage({type="look-applied",message="Preview cancelled."});cb({ok=true})
end)
RegisterNUICallback("inspect",function(_,cb)
    if not active or not preview or not preview.preset then return cb({ok=false}) end
    active=false;SendNUIMessage({type="look-close"});SetNuiFocus(false,false)
    note("Inspect the mannequin, then /wardrobe to return. The preview expires after 35 seconds.")
    cb({ok=true})
end)
RegisterNUICallback("apply",function(data,cb)
    if not active or pending or not preview or not preview.preset then return cb({ok=false,message="Wait for a ready mannequin."}) end
    if preview.outfit and (type(data)~="table" or data.checked~=true) then return cb({ok=false,message="Confirm that the mannequin shows all three garments correctly."}) end
    change({model=preview.model,preset=preview.basePreset or preview.preset,outfit=preview.outfit})
    cb({ok=true})
end)
RegisterNUICallback("base",function(_,cb)
    if not active or pending then return cb({ok=false}) end
    change({model=false,preset=false});cb({ok=true})
end)
RegisterNUICallback("save",function(data,cb)
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    local look=current()
    if not look then return cb({ok=false,message="Your character's preset is unreadable. Try again once loaded."}) end
    requestSerial+=1
    net.emit("wardrobe:save",data.name,look,requestSerial)
    print("wardrobe: save requested; garments="..(if look.outfit then #look.outfit.items else 0))
    cb({ok=true,pending=true,requestId=requestSerial})
end)
RegisterNUICallback("wear",function(data,cb)
    if not active or pending or type(data)~="table" then return cb({ok=false}) end
    -- The server echoes only this player's stored entry. No client-supplied model is applied here.
    net.emit("wardrobe:wear",data.name);cb({ok=true})
end)
RegisterNUICallback("delete",function(data,cb)
    if not active or type(data)~="table" or type(data.name)~="string" then return cb({ok=false}) end
    requestSerial+=1;net.emit("wardrobe:delete",data.name,requestSerial);cb({ok=true,pending=true,requestId=requestSerial})
end)
net.on("wardrobe:wear",function(look)
    if not active or pending or type(look)~="table" then return end
    change(look)
end)
net.on("wardrobe:looks",function(data) if active then SendNUIMessage({type="look-saved",data=data}) end end)
net.on("wardrobe:restore",function(saved)
    if active or pending or type(saved)~="table" then return end
    local look=current()
    local nativePreset=skin.preset()
    if look and look.model==saved.model and (look.preset==saved.preset or (saved.observedPreset and nativePreset==saved.observedPreset)) then change(saved,true) end
end)
set_interval(500,function()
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
        if states[1]=="here" and type(presets[1])=="string" and presets[1]~=preview.preset then
            preview.preset=presets[1]
            SendNUIMessage({type="look-preview",items=preview.outfit and preview.outfit.items or nil,ready=true,clothing=preview.outfit~=nil,message=if preview.outfit then "Inspect the mannequin. Confirm that the chosen top, trousers and shoes are all visible before applying." else "Mannequin ready. Apply this preset or cancel."})
        elseif states[1]=="failed" or now()-preview.started>35 then
            clear();SendNUIMessage({type="look-preview",ready=false,message="This preview could not be made. Try another model."})
        end
    end
    if pending and pending.phase=="applying" then
        local look=current()
        if now()-pending.started>=2 and look and look.model==pending.model and (not pending.model or look.preset==pending.preset) then
            if pending.outfit then
                local ok,taken,why=pcall(skin.outfit,{items=pending.outfit.items,replace=true})
                appliedOutfit=nil
                if ok and taken then pending.phase="dressing";pending.started=now()
                else pending=nil;SendNUIMessage({type="look-applied",message="Clothing was refused: "..tostring(why or taken)..". Check your appearance before saving."}) end
            else
                appliedOutfit=nil;pending=nil;net.emit("wardrobe:equipped",{model=look.model,preset=look.preset});SendNUIMessage({type="look-applied",message="Character preset read back successfully. You can save this look."})
            end
        elseif now()-pending.started>25 then
            pending=nil;SendNUIMessage({type="look-applied",message="The requested appearance could not be confirmed. Check your character before saving."})
        end
    elseif pending and pending.phase=="dressing" then
        local on,asked=skin.outfit_done()
        if asked==3 and on>=asked then
            appliedOutfit={model=pending.model,preset=pending.preset,observedPreset=skin.preset(),items=table.clone(pending.outfit.items)}
            net.emit("wardrobe:equipped",{model=appliedOutfit.model,preset=appliedOutfit.preset,observedPreset=appliedOutfit.observedPreset,outfit={items=table.clone(appliedOutfit.items)}})
            pending=nil;SendNUIMessage({type="look-applied",message="The game reports all three garments applied. Check the result, then save a named outfit."})
        elseif now()-pending.started>40 then
            pending=nil;SendNUIMessage({type="look-applied",message="The outfit did not finish. Saving is limited to the character preset. Check your clothes before continuing."})
        end
    elseif pending and now()-pending.started>10 then
        pending=nil;SendNUIMessage({type="look-applied",message="Free-roam authorization timed out. Try again."})
    end
end)
on("resource_started",function() net.emit("wardrobe:hello");if ui.page then ui.page({title="Character and wardrobe",rows={{id="open",label="Open character previews and saved looks"}}}) end end)
on("menu_select",function(id) if id=="open" then open() end end)
on("resource_stopped",function() clear();SetNuiFocus(false,false) end)
