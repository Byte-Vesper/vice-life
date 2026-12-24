-- This resource owns data/db/friends-wardrobe.db. No bundled resource is changed.
local legacyLooks=store.get("looks") or {}
local legacyEquipped=store.get("equipped") or {}
local profiles,restoreWaiting,deferredRestore,lastSaveLook={}, {}, {}, {}
local ready=false
local function owner(id) local p=player(id);return p and p.key end
local function valid_hex(text,size) return type(text)=="string" and #text==size and text:match("^[0-9a-f]+$")~=nil end
local function label(text) return type(text)=="string" and #text>=1 and #text<=32 and not text:find("%c") end
local function outfit_ok(look)
    if look.outfit==nil or look.outfit==false then return true end
    local gender=BODY_HINTS[look.model]
    if not gender or type(look.outfit)~="table" or type(look.outfit.items)~="table" or #look.outfit.items~=3 then return false end
    local categories={}
    for _,id in look.outfit.items do local piece=GARMENTS[id]
        if not piece or (piece.gender~=0 and piece.gender~=gender) or categories[piece.category] then return false end
        categories[piece.category]=true
    end
    return categories.Tops and categories.Trousers and categories.Shoes
end
local function look_ok(look)
    return type(look)=="table" and (look.model==false or (valid_hex(look.model,16) and valid_hex(look.preset,8))) and (look.observedPreset==nil or valid_hex(look.observedPreset,8)) and outfit_ok(look)
end
local function copylook(look)
    return {model=look.model,preset=if look.model then look.preset else false,observedPreset=look.observedPreset,
        outfit=if look.outfit then {items=table.clone(look.outfit.items)} else nil}
end
local function personOK(person)
    return type(person)=="table" and label(person.name) and not person.name:find("[%c~]")
        and person.name:find("%S")~=nil and type(person.auto)=="boolean" and look_ok(person)
        and BODY_HINTS[person.model]~=nil
end
local function owns(p,look)
    if not look or not look.outfit then return true end
    for _,id in look.outfit.items do
        if GARMENTS[id].price and not (p and p.bag and p.bag.owned[id]) then return false end
    end
    return true
end
-- Store only three free catalogue IDs and a name. Never coerce a full legacy look.
local function clothingSet(items)
    if type(items)~="table" or #items~=3 then return nil end
    local gender=0
    for i,category in {"Tops","Trousers","Shoes"} do
        local piece=type(items[i])=="string" and GARMENTS[items[i]]
        if not piece or piece.category~=category or piece.price then return nil end
        if piece.gender~=0 then
            if gender~=0 and gender~=piece.gender then return nil end
            gender=piece.gender
        end
    end
    return {items[1],items[2],items[3]}
end
local function shelfOK(list)
    if list==nil then return true end
    if type(list)~="table" or #list>12 then return false end
    local seen={}
    for i,slot in list do
        if type(i)~="number" or i<1 or i>#list or i%1~=0 or type(slot)~="table"
            or not label(slot.name) or seen[slot.name] or not clothingSet(slot.items) then return false end
        seen[slot.name]=true
    end
    return true
end
local function reply(id,key,message,ok,requestId)
    if owner(id)~=key then return end
    local p=profiles[key]
    net.emit(id,"wardrobe:looks",{outfits=if p and p.loaded then p.outfits else nil,looks=if p and p.loaded then p.looks else {},person=if p and p.loaded then p.person or false else false,
        bag=if p and p.loaded then p.bag else nil,message=message,ok=ok,requestId=requestId})
end
local function restore(id,look)
    if not restoreWaiting[id] then return end
    local key=owner(id);local who=player(id);local p=key and profiles[key]
    if not p or not p.loaded then deferredRestore[id]=look;return end
    if not who or who.zone~=0 or type(look)~="table" then return end
    restoreWaiting[id]=nil;deferredRestore[id]=nil
    if p.person and p.person.auto then
        net.emit(id,"wardrobe:arrive",p.person)
        return
    end
    local saved=p.equipped
    if saved and saved.model==look.ped and (saved.preset==look.preset or (saved.observedPreset and saved.observedPreset==look.preset)) then
        print("wardrobe: restoring confirmed outfit for player #"..id)
        net.emit(id,"wardrobe:restore",saved)
    elseif saved then print("wardrobe: restore skipped because the restored character/preset differs for player #"..id) end
end
local commit
commit=function(key,looks,equipped,done,character,stock,clothes)
    local outfits=clothes or (profiles[key] and profiles[key].outfits) or {}
    local p=profiles[key]
    if not p or p.busy or p.blocked then return false end
    local bag=stock or p.bag or {owned={},seq=0}
    local person=if character~=nil then character else p.person or false
    p.busy=true
    db.transaction({{query="INSERT INTO wardrobe_profiles(owner,payload) VALUES(?,?) ON CONFLICT(owner) DO UPDATE SET payload=excluded.payload",
        values={key,json.encode({looks=looks,equipped=equipped or false,person=person,bag=bag,outfits=outfits})}}},function(ok,err)
        p.busy=false
        if ok and not err then p.outfits=outfits;p.looks,p.equipped,p.person,p.bag=looks,equipped or false,person,bag
        else p.blocked=true;print("wardrobe: database commit failed; preserve the database and investigate: "..tostring(err)) end
        if done then done(ok==true and not err,err) end
        if p.deferredEquipped and not p.blocked then
            local nextLook=p.deferredEquipped;p.deferredEquipped=nil
            commit(key,p.looks,nextLook.value,nil)
        end
    end)
    return true
end
local function notify_loaded(key)
    for _,who in players() do if who.key==key then
        reply(who.id,key,"Saved looks loaded from the wardrobe database.")
        local seen=lastSaveLook[who.id]
        if deferredRestore[who.id] then restore(who.id,deferredRestore[who.id])
        elseif seen and seen.key==key then restore(who.id,seen.look) end
    end end
end
local function load(id)
    local key=owner(id);if not key or not ready then return nil end
    if profiles[key] then return profiles[key] end
    local p={loaded=false,busy=false,blocked=false};profiles[key]=p
    db.one("SELECT payload FROM wardrobe_profiles WHERE owner=?",{key},function(row,err)
        if err then p.blocked=true;reply(id,key,"Wardrobe database could not be read. Host review is required.",false);return end
        local data
        if row then
            local ok,result=pcall(json.decode,row.payload)
            if ok then data=result end
        else data={looks=legacyLooks[key] or {},equipped=legacyEquipped[key] or false} end
        local valid=type(data)=="table" and type(data.looks)=="table" and #data.looks<=12
        if valid then for _,look in data.looks do if not label(look.name) or not look_ok(look) then valid=false;break end end end
        if valid and data.equipped and not look_ok(data.equipped) then valid=false end
        if valid then valid=shelfOK(data.outfits);if valid then p.outfits=data.outfits or {} end end
        if valid and data.person and not personOK(data.person) then valid=false end
        if valid then
            p.bag=data.bag or {owned={},seq=0}
            local bag=p.bag
            valid=type(bag)=="table" and type(bag.owned)=="table" and type(bag.seq)=="number" and bag.seq>=0
                and bag.seq%1==0 and (not bag.hold or (type(bag.hold)=="table" and type(bag.hold.items)=="table"
                and type(bag.hold.before)=="number" and type(bag.hold.cost)=="number" and bag.hold.number==bag.seq))
            if valid then
                for id,flag in bag.owned do if not GARMENTS[id] or not GARMENTS[id].price or flag~=true then valid=false end end
                for _,entry in data.looks do if not owns(p,entry) then valid=false end end
                if not owns(p,data.person) or not owns(p,data.equipped) then valid=false end
            end
        end
        if not valid then p.blocked=true;reply(id,key,"Stored wardrobe data needs host review. It has been preserved.",false);return end
        if row then p.looks,p.equipped,p.loaded,p.person=data.looks,data.equipped or false,true,data.person or false;notify_loaded(key)
        else
            commit(key,data.looks,data.equipped,function(ok)
                if ok then p.loaded=true;print("wardrobe: migrated "..#data.looks.." cached looks into its database");notify_loaded(key)
                else reply(id,key,"Wardrobe migration could not commit. Existing looks have been preserved.",false) end
            end)
        end
    end)
    return p
end
local function available(src,requestId)
    local key=owner(src);local p=load(src)
    if not key then return nil end
    if not p or not p.loaded or p.blocked or p.busy then
        reply(src,key,if p and p.blocked then "Wardrobe storage needs host review. No changes were saved." else "Wardrobe storage is loading or busy. Refresh shortly.",false,requestId)
        return nil
    end
    return p,key
end
-- Only explicit, individually stamped confirmation can reach this event.
net.on("wardrobe:sundial",function(src,request)
    if type(request)~="table" or type(request.id)~="number" or request.id%1~=0 then return end
    local who=player(src);local key=owner(src)
    if not who or not key then return end
    local p=profiles[key]
    local function result(ok,message)
        if owner(src)~=key then return end
        net.emit(src,"wardrobe:sundial-result",{id=request.id,ok=ok,message=message,
            outfits=if ok then p.outfits else nil,person=if ok then p.person or false else nil})
    end
    if who.zone~=0 or not p or not p.loaded or p.busy or p.blocked then
        return result(false,"Wardrobe unavailable. Check Free Roam and try later.")
    end
    local items=clothingSet(request.items)
    if not items or not label(request.name) or request.name:find("~") or not request.name:find("%S") then
        return result(false,"Use a short name and three matching free pieces.")
    end
    local person=nil
    local shelf=table.clone(p.outfits or {})
    local detail
    if request.kind=="outfit" then
        if #shelf>=12 then return result(false,"Your twelve outfit spaces are full.") end
        for _,v in shelf do
            if v.name:lower()==request.name:lower() then return result(false,"That name is taken. Choose a different name.") end
        end
        table.insert(shelf,{name=request.name,items=items})
        detail="Outfit saved. Your character and ID are unchanged."
    elseif request.kind=="id" and request.checked==true then
        person={name=request.name,auto=request.auto,model=request.model,preset=request.preset,outfit={items=items}}
        if not personOK(person) or not owns(p,person) then return result(false,"The outfit does not match this character.") end
        detail=if person.auto then "My ID saved for your next join." else "My ID saved for manual use."
    else return result(false,"Confirm the fit before saving your ID.") end
    if not commit(key,p.looks,p.equipped,function(ok)
        result(ok,if ok then detail else "Save unconfirmed. Check your closet before retrying.")
    end,person,nil,shelf) then result(false,"Wardrobe busy. Try again later.") end
end)
if ViceCounter then ViceCounter({profiles=profiles,owner=owner,available=available,reply=reply,commit=commit,valid=look_ok}) end
-- Keep the anchor independent of the twelve named looks. No account rename.
net.on("wardrobe:person",function(src,mode,data,ticket)
    local p,key=available(src)
    local who=player(src)
    if not p or not who or who.zone~=0 then return end
    local person=p.person
    if mode=="wear" and person then return net.emit(src,"wardrobe:wear",person,ticket) end
    local result
    if mode=="keep" and personOK(data) and owns(p,data) then
        person=copylook(data);person.name=data.name;person.auto=data.auto
        result=if person.auto then "Character saved. Reconnect will use this look." else "Character saved. Use Wear to switch back."
    elseif mode=="auto" and person and type(data)=="boolean" then
        person=table.clone(person);person.auto=data
        result=if data then "Automatic return enabled." else "Automatic return off. Your saved character stays here."
    elseif mode=="forget" and person then
        person=false;result="Character unpinned. Your looks and current clothes are unchanged."
    else return reply(src,key,"Choose a supported character and name first.",false) end
    commit(key,p.looks,p.equipped,function(ok)
        reply(src,key,if ok then result else "Character save unconfirmed. Keep your previous profile.",ok)
    end,person)
end)
net.on("wardrobe:list",function(src) local p,key=available(src);if p then reply(src,key) end end)
net.on("wardrobe:authorize",function(src,request)
    local p=player(src)
    if not p or type(request)~="table" or type(request.id)~="number" or request.id%1~=0 then return end
    local why=nil
    if p.zone~=0 then why="Character changes are available in free roam only. Leave story mode first."
    elseif request.arrival then
        local profile=load(src)
        local person=profile and profile.person
        if not person or not person.auto or profile.blocked or profile.busy or p.car~=false or p.health and p.health<=0
            or request.model~=person.model or request.preset~=person.preset or not look_ok(request) or not owns(profile,request) then why="Automatic return skipped. Choose Wear when ready." end
    elseif not look_ok(request) then why="The look does not match the model, preset and clothing catalog."
    elseif request.outfit then
        local profile=load(src)
        if not owns(profile,request) then why="Preview first, then buy the new pieces at a fitting room." end
        if not profile or not profile.loaded or profile.busy or profile.blocked then why="Wardrobe storage is not ready to save an outfit yet. Refresh shortly." end
    end
    net.emit(src,"wardrobe:authorized",{id=request.id,ok=why==nil,message=why})
end)
net.on("wardrobe:save",function(src,name,look,requestId)
    local p,key=available(src,requestId);if not p then return end
    if not label(name) or not look_ok(look) or not owns(p,look) then return reply(src,key,"Enter a name of 1–32 bytes and finish applying a valid look first.",false,requestId) end
    local list=table.clone(p.looks);local index=nil
    for i,item in list do if item.name==name then index=i;break end end
    if not index and #list>=12 then return reply(src,key,"Twelve looks are already saved. Replace a name or delete one.",false,requestId) end
    local entry=copylook(look);entry.name=name
    if index then list[index]=entry else table.insert(list,entry) end
    commit(key,list,p.equipped,function(ok)
        print("wardrobe: database save "..(if ok then "committed" else "failed").." for player #"..src.."; slots="..#list)
        reply(src,key,if ok then "Saved to the wardrobe database." else "The database did not confirm this save. Host review is required.",ok,requestId)
    end)
end)
net.on("wardrobe:delete",function(src,name,requestId)
    local p,key=available(src,requestId);if not p then return end
    if not label(name) then return reply(src,key,"That saved-slot name is invalid.",false,requestId) end
    local list=table.clone(p.looks)
    local found=false
    for i,entry in list do if entry.name==name then table.remove(list,i);found=true;break end end
    if not found then return reply(src,key,"That slot is already absent. The list has been refreshed.",false,requestId) end
    commit(key,list,p.equipped,function(ok)
        print("wardrobe: database deletion "..(if ok then "committed" else "failed").." for player #"..src)
        reply(src,key,if ok then "Saved slot deleted. Your current appearance is unchanged." else "Deletion could not be confirmed. Host review is required.",ok,requestId)
    end)
end)
net.on("wardrobe:wear",function(src,name,ticket)
    local p,key=available(src);if not p or not label(name) then return end
    for _,entry in p.looks do if entry.name==name then net.emit(src,"wardrobe:wear",entry,ticket);return end end
    reply(src,key,"That saved look is unavailable.",false)
end)
net.on("wardrobe:hello",function(src)
    local key=owner(src)
    if key then
        restoreWaiting[src]=true;load(src)
        local seen=lastSaveLook[src]
        if seen and seen.key==key then restore(src,seen.look) end
    end
end)
net.on("wardrobe:equipped",function(src,look)
    local key=owner(src);local who=player(src);local p=load(src)
    if not key or not who or who.zone~=0 or not p or not p.loaded or p.blocked or not look_ok(look) or not owns(p,look) then return end
    local value=if look.outfit then copylook(look) else false
    restoreWaiting[src]=nil;deferredRestore[src]=nil
    if p.busy then p.deferredEquipped={value=value} else commit(key,p.looks,value,nil) end
end)
net.on("save:look",function(src,look)
    local key=owner(src)
    if key and type(look)=="table" then
        lastSaveLook[src]={key=key,look={ped=look.ped,preset=look.preset}}
        restore(src,look)
    end
end)
on("player_joined",function(p) load(p.id) end)
on("player_left",function(p) restoreWaiting[p.id]=nil;deferredRestore[p.id]=nil;lastSaveLook[p.id]=nil end)
register_command("wardrobestorage",function(src)
    if src~=0 then return end
    db.scalar("SELECT COUNT(*) FROM wardrobe_profiles",function(count,err)
        print("wardrobe: database profiles="..tostring(count).." error="..tostring(err))
    end)
end,{help="Server console wardrobe database check"})
db.transaction({"CREATE TABLE IF NOT EXISTS wardrobe_profiles(owner TEXT PRIMARY KEY,payload TEXT NOT NULL)"},function(ok,err)
    ready=ok==true and not err
    if not ready then return print("wardrobe: database initialization failed: "..tostring(err)) end
    print("wardrobe: private SQLite storage ready")
    for _,who in players() do load(who.id) end
end)
