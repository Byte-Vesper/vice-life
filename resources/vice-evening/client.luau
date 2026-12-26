-- The native F3 page is an entry point only. Only this pane owns its focus.
local frame,slip,shown,stopped,opening,wasActive,walking,lastLine,phoneUp
local view,incarnation,seq,expiry,ownedMarker=0,nil,0,0,false
-- A shortcut may leave the guide for another resource or just show a notice.
-- Only a fresh menu selection can consume this hint. Never poll for a child
-- closing or reclaim focus when another overlay releases it.
local returnPages={dealer="places",record="places",sunset="places",fitting="places",
    recovery="work",deliveries="work",wardrobe="me",saved="me"}
local lastShortcut
-- Within one open view each directory read supersedes the last one.
local directoryRequest,directoryReady=0,false
local function post(t)
    if stopped or not SendNUIMessage then return false end
    local ok,res=pcall(SendNUIMessage,t)
    return ok and res~=false
end
local function key()
    if input and input.action_key then
        local ok,k=pcall(input.action_key,"spawn")
        if ok and type(k)=="string" and #k>0 and #k<=12 and not k:find("[%c~]") then return if k==" " then "Space" else k end
    end
    return "Menu"
end
local function blocked()
    return phoneUp or (IsTitleOverlayOpen and IsTitleOverlayOpen()) or (map and map.is_open and map.is_open())
        or (IsNuiFocused and IsNuiFocused()) or (input and input.overlay_busy and input.overlay_busy())
end
local function clearMark()
    if ownedMarker and marker and marker.clear then marker.clear("evening") end
    ownedMarker=false
end
local function close()
    opening=nil;lastShortcut=nil
    directoryRequest,directoryReady=0,false
    if shown then
        shown=false;view+=1;lastLine=nil
        if SetNuiFocus then pcall(SetNuiFocus,false,false) end
        post({type="close"})
    end
end
local function page()
    local current=frame and (frame.active or frame.history~=nil or frame.here) or false
    if current==wasActive or not ui or not ui.page then return end
    wasActive=current
    local rows={{id="hub",label="Open Vice Life"},{id="work",label="Work"},{id="places",label="Places · City Guide"},{id="me",label="Me"}}
    if current then table.insert(rows,1,{id="now",label="Continue · Lunch for six"}) end
    ui.page({title="Vice Life",rows=rows})
end
local function open(where)
    if stopped then return end
    if where~="hub" and lastShortcut and where~=lastShortcut.page then lastShortcut=nil end
    opening=where;expiry=now()+2
end
local function deliver()
    return post({type="frame",frame=frame,slip=slip,key=key()})
end
local function emit(type,text)
    if shown then post({type=type,text=text})
    elseif ui and ui.notify then ui.notify(text,3200) end
end
local function direction(f)
    clearMark()
    if not f then return end
    if f.active or (walking=="shop" and not f.history) or (walking=="bakery" and f.here) then walking=nil end
    local stop=if walking=="shop" then f.fitting else f.stop
    if stop and (f.active or f.here or walking) and marker and marker.set then
        marker.set("evening",{x=stop.x,y=stop.y,z=stop.z,colour="blue",scale=0.8})
        ownedMarker=true
    end
end
net.on("firstnight:guide",function(f)
    if type(f)~="table" or type(f.seq)~="number" or type(f.session)~="string" then return end
    if incarnation and incarnation~=f.session then return end
    if f.seq<=seq then return end
    incarnation=f.session;seq=f.seq;frame=f
    if not f.history then slip=nil end
    direction(f)
    page();deliver()
end)
net.on("firstnight:slip",function(r)
    if frame and frame.history and type(r)=="table" and r.practice and r.state=="confirmed" then
        slip=r;post({type="slip",slip=r})
    end
end)
net.on("firstnight:notice",function(m) if type(m)=="table" then emit("note",m.text) end end)
net.on("firstnight:open",function() open("now") end)
net.on("firstnight:fit",function(section)
    walking=nil;clearMark()
    close()
    local ok,v=pcall(call,"friends-wardrobe","evening_fit",section)
    if not ok or v~=true then emit("note","Fitting unavailable. Keep your current look.") end
end)
local choices={hub=true,work=true,places=true,me=true,now=true}
on("menu_select",function(id) if choices[id] then open(id) end end)
local commands={deliveries="deliveries",recovery="recovery",wardrobe="wardrobe",fitting="wardrobe fitting",saved="closet",dealer="showroom",
    garage="garage",balance="money",cash="change",sunset="sunset",record="nightjar",
    delivery="job delivery",taxi="job taxi",status="coop status",receipt="coop receipt",yard="yard"}
local function handle(d)
    if not shown or stopped or type(d)~="table" or d.view~=view then return false end
    if d.kind=="close" then close();return true end
    if d.kind=="walk" and frame and not frame.active and d.seq==frame.seq and d.session==frame.session then
        if d.id=="shop" and frame.history and frame.fitting then walking="shop"
        elseif d.id=="bakery" and frame.phase=="ready" and frame.stop then walking="bakery"
        elseif d.id=="clear" then walking=nil
        else return false end
        direction(frame);close();return true
    end
    if d.kind=="command" and commands[d.id] then
        -- A Start press can arrive after a new delivery frame but before the
        -- page has painted the warning. Keep the current job and menu intact.
        if frame and frame.active and (d.id=="taxi" or d.id=="delivery" or d.id=="yard") then return false end
        close()
        if returnPages[d.id] and incarnation then
            lastShortcut={page=returnPages[d.id],id=d.id}
        end
        execute(commands[d.id]);return true
    end
    if d.kind=="route" and frame and frame.active then return false end
    if d.kind=="list" or d.kind=="route" then
        if type(d.request)~="number" or d.request%1~=0 or d.request<1 then return false end
        if d.kind=="list" then
            if d.request<=directoryRequest then return false end
            directoryRequest,directoryReady=d.request,false
        elseif not directoryReady or d.request~=directoryRequest then return false end
        local ok,r=pcall(call,"vice-places","guide_board",d.kind,d.key,view,d.request)
        if ok and r==true then
            if d.kind=="route" then close() end
            return true
        end
        return false
    end
    if d.kind~="pick" or not frame or d.seq~=frame.seq or d.session~=frame.session or type(d.ticket)~="string" then return false end
    net.emit("firstnight:controls",{seq=d.seq,session=d.session,ticket=d.ticket})
    return true
end
provide("guide_result",function(whichView,locations,request)
    if invoking()~="vice-places" or not shown or whichView~=view or directoryReady
        or directoryRequest==0 or request~=directoryRequest or type(locations)~="table" then return false end
    directoryReady=post({type="directory",view=view,request=request,locations=locations})
    return directoryReady
end)
RegisterNUICallback("choose",function(d,cb)
    local ok,value=pcall(handle,d)
    cb({ok=ok and value==true})
end)
local nextCheck=0
on("phone_state",function(n)
    phoneUp=n~=-1
    if phoneUp and shown then close() end
end)
on("tick",function()
    if stopped or now()<nextCheck then return end
    nextCheck=now()+0.16
    if opening then
        if now()>expiry then opening=nil;lastShortcut=nil;emit("note","Close the other menu and open Vice Life again.")
        elseif not blocked() and (not IsNuiReady or IsNuiReady()) then
            local where,hint=opening,lastShortcut;opening=nil;lastShortcut=nil
            if SetNuiFocusKeepInput then SetNuiFocusKeepInput(false) end
            if SetNuiFocus and SetNuiFocus(true,true)~=false then
                shown=true;view+=1
                if not post({type="open",page=where,view=view,frame=frame,slip=slip,key=key(),highlight=hint}) then close() end
            end
        end
    end
    if shown and IsNuiFocused and not IsNuiFocused() then close() end
    local line=""
    if not shown and frame and (frame.active or frame.here or frame.pin or walking) and not blocked() then
        local s=if walking=="shop" then frame.fitting else frame.stop
        line=if walking=="shop" then "Hem & Haw" else frame.short or frame.title
        local mine=me and me()
        local p=mine and player(mine.id)
        local at=p and p.pos
        if frame.pin and not frame.active and not walking then line=frame.pin.name.." shared a fitting room pin"
        elseif at and s then
            local d=math.floor(math.sqrt((at.x-s.x)^2+(at.y-s.y)^2+(at.z-s.z)^2)+0.5)
            if d>=3 then line..=" · "..d.." m" elseif walking=="shop" and frame.fit then line="Try on clothes" elseif frame.primary then line=frame.primary.label end
        end
    end
    if line~=lastLine and post({type="direction",text=line,key=key()}) then lastLine=line end
end)
on("resource_started",function()
    if phone and phone.state then
        local ok,n=pcall(phone.state)
        phoneUp=ok and type(n)=="number" and n~=-1
    end
    page();net.emit("firstnight:hello",{})
end)
on("nui_unloaded",function() close();lastLine=nil end)
on("resource_stopping",function() close();clearMark();stopped=true end)
