-- The city's directory uses its own Settings-style game-phone screen.
-- A food stop opens a preview. Check the nearby counter or opt into directions separately.
CityPhone={}
local NAME="viceguide"
local function short(s,n)
    s=tostring(s):gsub("[%c~]"," ")
    local ok,k=pcall(utf8.offset,s,n+1)
    if not ok then return "City Guide" end
    return if k then string.sub(s,1,k-1) else s
end
local function range(d)
    if d<1000 then return d.." m" end
    return string.format("%.1f km",d/1000)
end
function CityPhone.new(api)
    local id,opened,closed=nil,false,false
    local seq,deadline,waiting=0,0,nil
    local actions,allow={},0
    -- Build 198 reports home tile focus separately from rows in an open app.
    -- Drain events even when another page owns the keyboard. Never replay a
    -- selection made on a covered screen when focus returns.
    local paused=false
    local function covered()
        for _,probe in {input and input.overlay_busy,IsNuiFocused,IsTitleOverlayOpen,map and map.is_open} do
            if probe then
                local ok,v=pcall(probe)
                if not ok or v then return true end
            end
        end
        return false
    end
    local function leaving(n)
        return n==-1 or n==5 or n==14 or n==13 or n==0 or n==4
    end
    local function unavailable()
        if not phone.state then return false end
        local ok,n=pcall(phone.state)
        return not ok or leaving(n)
    end
    local paired,routing=false,nil
    local lastPage="directory"
    local outings={}
    local requestedAt,expiring=0,nil
    local function pinNote(subject)
        -- Read the native pin locally. Never upload a waypoint or assume
        -- that an absent reading means there is no personal destination.
        if waypoint then
            local ok,x,y=pcall(waypoint)
            if ok and type(x)=="number" and type(y)=="number" then
                return subject.." replaces your pin"
            end
        end
        return subject.." can replace your pin"
    end
    local function show(rows)
        expiring=nil
        local words={}
        actions={}
        for i,row in rows do
            if i>11 then break end
            if row.expiry then
                if now()>=row.expiry then
                    row={"Meetup expired · Ask for a new one"}
                else expiring={at=row.expiry,rows=rows} end
            elseif row.offerExpiry and now()>=row.offerExpiry then
                row={"No GPS change"}
            end
            words[i]=short(row[1],37)
            actions[i]=row[2]
        end
        allow=now()+0.32
        phone.screen_list(NAME,words)
    end
    local function waitFor(action)
        lastPage=action;seq+=1;waiting=action;requestedAt=now();deadline=requestedAt+4
        show({{if action=="garage" then "Checking your cars…" elseif action=="house" then "Checking home & food…" else "Checking locations..."}})
        api.ask({action=action,seq=seq})
    end
    local function home()
        if api.cancelPending then api.cancelPending() end
        routing=nil;waitFor("directory")
    end
    local function again(message)
        show({{message or "Check the notification"},{"Back to places",home}})
    end
    local function row(text,data)
        return {text,function()
            routing=if data.action=="route" then data.key else nil
            api.ask(data)
            again(if data.action=="meet" then "Check the meetup notification" elseif data.action=="end" then "Check the stop notification" elseif data.action=="accept" then "Checking the meetup…" else "Checking directions…")
        end}
    end
    local function rideRow(rows,lift)
        local function add(label,verb)
            table.insert(rows,{label,function()
                api.ask({action="lift",verb=verb,token=lift.token})
                again("Check the pickup notification")
            end})
        end
        if lift.ask then
            add("Ask for pickup · Share this curb","ask")
        elseif lift.driver and not lift.accepted then
            add("Pick up for "..short(lift.name,25),"drive")
            add("Decline ride · Keep GPS","pass")
            table.insert(rows,{pinNote("Pickup")})
        else
            add("Cancel pickup · "..short(lift.name,20),"cancel")
        end
    end
    local function routed(place,ok)
        if paused or not opened or routing~=place.key or not routing then return end
        routing=nil
        if not ok then return again("No new pin · Check your map") end
        local rows={{"GPS · "..short(place.name,26)},{"Back to places",home}}
        if place.sample then table.insert(rows,{place.sample.meal.." $"..place.sample.price.." for 2 · Price only"}) end
        if place.lift then rideRow(rows,place.lift) end
        if paired then table.insert(rows,row("Send to partner",{action="meet",key=place.key})) end
        table.insert(rows,{if place.kind=="salon" then "Find the chair · Use game controls" elseif place.kind=="market" or place.kind=="cafe" then "On foot · Face a friend for coffee" elseif place.staff then "Step out and meet the clerk" elseif place.door then "On foot · Look for the shop sign" else "Park nearby · Visit from sidewalk"})
        show(rows)
    end
    local function locations(kind,s,first)
        local picked={}
        local places=if kind=="salon" or kind=="cafe" or kind=="market" then s.services else s.locations
        for _,pt in places do if pt.kind==kind then table.insert(picked,pt) end end
        local rows={}
        local food=kind=="cafe" or kind=="market"
        if food then
            table.insert(rows,{"Meals for two · Prices only"})
            table.insert(rows,{"Free coffee · View a stop first"})
        end
        local last=first+(if food then 5 else 7)
        for i=first,math.min(last,#picked) do
            local pt=picked[i]
            local item=food and pt.sample
            local title=short(pt.name,24).." · "..range(pt.distance)
            if item then
                local amount="$"..item.price
                local d=range(pt.distance)
                title=item.place.." · "..item.meal.." "..amount.." · "..d
                if utf8.len(title)>37 then
                    title=item.place.."  "..item.meal.." "..amount.."  "..d:gsub(" ","")
                end
            end
            if food then
                table.insert(rows,{title,function()
                    local card={{short(pt.name,37)}}
                    if item then table.insert(card,{item.meal.." $"..item.price.." for 2 · Price only"}) end
                    table.insert(card,{"Coffee for two · Free at the stop"})
                    table.insert(card,{"Back to shops",function() locations(kind,s,first) end})
                    if pt.distance<=30 then table.insert(card,{"Check nearby counter",function() waitFor("house") end}) end
                    table.insert(card,row("Replace my GPS pin",{action="route",key=pt.key}))
                    show(card)
                end})
            else
                table.insert(rows,row(title,{action="route",key=pt.key}))
            end
        end
        if #picked==0 then table.insert(rows,{"No stops here · Try another list"}) end
        local step=last-first+1
        if first>1 then table.insert(rows,{"Previous",function() locations(kind,s,first-step) end}) end
        if last<#picked then table.insert(rows,{"More",function() locations(kind,s,first+step) end}) end
        if #picked>0 then
            if #rows<10 then table.insert(rows,{pinNote("New GPS")})
            else rows[#rows][1]="More · Stops can replace GPS" end
        end
        table.insert(rows,{"Back to places",home})
        show(rows)
    end
    local function setup(s)
        local function confirm(mode)
            local function submit()
                api.ask({action="entrance",token=s.survey.token,mode=mode})
                again("Check the entrance notification")
            end
            show({{short(s.survey.name or s.here,37)},
                {if mode=="clear" then "Return to a block pin for everyone?" else "Clear level pavement by the door?"},
                {"Go back",home},
                {if mode=="clear" then "Clear shared entrance" else "Save my spot for everyone",submit}})
        end
        local placed=s.survey.placed
        local rows={{short(s.survey.name or s.here,37)},{"Admin · Shared shop directions"},{"Back to places",home},
            {if placed then "Move entrance here" else "Set entrance here",function() confirm(if placed then "move" else "set") end}}
        if placed then table.insert(rows,{"Clear entrance",function() confirm("clear") end}) end
        show(rows)
    end
    local function evening()
        local function back() SunsetEvening.dismiss();home() end
        local function render(all,ticket)
            if not opened or paused then return end
            local function sheet(first)
                local function submit(row)
                    if SunsetEvening.play(row[2],ticket) then
                        show({{"Waiting for reply…"},{row[1]},{"Close outing card",back}})
                    end
                end
                local lines={}
                for j=first,math.min(first+6,#all) do
                    local row=all[j]
                    if row[2] then
                        table.insert(lines,{row[1],function()
                            if row[1]:match("^Release seat ") or row[1]=="Leave this outing" or row[1]=="Skip to the pier" or row[1]=="Continue solo · Release seat" then
                                show({{"Keep playing",function() sheet(first) end},{row[1],function() submit(row) end}})
                            else submit(row) end
                        end})
                    else table.insert(lines,{row[1]}) end
                end
                if first+7<=#all then table.insert(lines,{"More · "..(math.floor((first-1)/7)+2).."/"..math.ceil(#all/7),function() sheet(first+7) end}) end
                if first>1 then table.insert(lines,{"Previous",function() sheet(first-7) end}) end
                table.insert(lines,{"Refresh my turn",evening})
                table.insert(lines,{"Close outing card",back})
                show(lines)
            end
            sheet(1)
        end
        show({{"Reading your saved card…"},{"Try again",evening},{"Close outing card",back}})
        SunsetEvening.phone(render,function()
            if opened and not paused then
                show({{"No reply · Check your turn"},{"Try again",evening},{"Close outing card",back}})
            end
        end)
    end
    local function directory(s)
        paired=s.paired;routing=nil;outings=s.services or {}
        local rows={}
        local function add(entry) table.insert(rows,entry) end
        local activeRide=s.lift and not s.lift.ask
        if s.busy then
            add({"On delivery · GPS protected"})
        elseif activeRide then
            rideRow(rows,s.lift)
            -- Accepting a different route cancels the ride. Never show
            -- overlapping acceptance actions as if both could be kept.
            if s.invite then add({"Finish pickup to review meetup"}) end
        elseif s.invite then
            local offer=row("Meet at "..short(s.invite,26),{action="accept",token=s.token})
            -- Bound the lifetime to the original request, so a delayed
            -- directory response never grants additional time.
            if type(s.inviteFor)=="number" then offer.expiry=requestedAt+s.inviteFor end
            add(offer)
            add({pinNote("Meetup"),offerExpiry=offer.expiry})
        end
        if s.services and not s.busy then
            for _,p in s.services do
                if p.sample and p.distance<=30 then
                    add({"Check nearby counter",function() waitFor("house") end})
                    break
                end
            end
        end
        if s.visit and not s.busy then
            add({(if s.service=="style" then "Try on · " else "Browse · ")..short(s.here,27),function()
                api.visit(s.visit)
                again("Put phone away to visit")
            end})
        end
        if s.meeting and not s.busy then
            local state=if s.bothHere then "Met up" elseif s.partnerHere then "Partner here" else "Meeting"
            add({state.." · "..short(s.meeting,21)})
        end
        if not s.busy then
            add({"Dealers & garages",function() locations("dealer",s,1) end})
            add({"Fitting rooms",function() locations("style",s,1) end})
        end
        add({"My garage",function() waitFor("garage") end})
        if s.lift and s.lift.ask and not s.busy then rideRow(rows,s.lift) end
        if s.paired and not s.busy and s.selected and not activeRide then
            add(row("Invite to "..short(s.destination,26),{action="meet",key=s.selected}))
        end
        if s.here and not s.visit and not s.busy then add({"Here · "..s.here}) end
        if s.canEnd then
            local label=if activeRide then "Clear stop & cancel pickup"
                elseif s.meeting and not s.bothHere then "Leave meetup & clear stop" else "Clear my stop"
            add(row(label,{action="end"}))
        end
        if s.services and not s.busy then
            add({"Home & food",function() waitFor("house") end})
            add({"Barbers & salons",function() locations("salon",s,1) end})
        end
        if s.survey and not s.busy then add({"Admin · Shop entrance",function() setup(s) end}) end
        if not s.paired then add({"Pair up in Vice Life to share"}) end
        if SunsetEvening and not s.busy then add({"Sunset · Bowling & nights out",evening}) end

        -- The native list fits eleven lines. Keep the action and its
        -- consequence together. Carry stop context onto overflow pages.
        local function page(first,number)
            local lines={}
            if first>1 then
                table.insert(lines,{if s.selected and s.destination then "Your stop · "..short(s.destination,24) else "Places & crew · Page "..number})
                table.insert(lines,{pinNote("New GPS")})
                if activeRide then table.insert(lines,{"A new stop cancels pickup"}) end
            end
            local available=11-#lines-(if first>1 then 1 else 0)
            local more=#rows-first+1>available
            local last=math.min(#rows,first+available-(if more then 2 else 1))
            for i=first,last do table.insert(lines,rows[i]) end
            if more then table.insert(lines,{"More places · Page "..(number+1),function() page(last+1,number+1) end}) end
            if first>1 then table.insert(lines,{"Back to places",home})
            elseif #lines<11 then table.insert(lines,{"Refresh",home}) end
            show(lines)
        end
        page(1,1)
    end
    local function garage(s,first)
        local rows={}
        if s.finish then
            table.insert(rows,{"Save current car style",function()
                show({{"Replace saved appearance?"},{"Keep existing style",function() waitFor("garage") end},
                    {"Save this style",function() api.save(s.finish);again("Check Online’s reply in chat") end}})
            end})
        end
        if not s.known then table.insert(rows,{"Garage unavailable"});table.insert(rows,{"Retry garage",function() waitFor("garage") end})
        elseif #s.cars==0 then table.insert(rows,{"No cars yet · Visit a dealership"}) end
        for i=first,math.min(#s.cars,first+6) do
            local c=s.cars[i]
            if s.ticket then
                table.insert(rows,{"Call "..short(c.name,24),function()
                    show({{"Clear bay · Everyone on foot"},{"Previous garage car goes away"},
                        {"Keep current car",function() waitFor("garage") end},
                        {"Bring "..short(c.name,24),function()
                            api.retrieve(s.ticket,i,c.name)
                            show({{"Close phone to request "..short(c.name,14)},
                                {"Switching apps cancels the request"},{"Back to places",home}})
                        end}})
                end})
            else table.insert(rows,{short(c.name,19).." · paid $"..c.paid}) end
        end
        if first>1 then table.insert(rows,{"Previous cars",function() garage(s,first-7) end}) end
        if first+6<#s.cars then table.insert(rows,{"More cars",function() garage(s,first+7) end}) end
        if s.known and #s.cars>0 and not s.ticket and #rows<10 then table.insert(rows,{"To call a car, clear your home bay"}) end
        table.insert(rows,{"Back to places",home})
        show(rows)
    end
    local function house(s)
        local function refresh() waitFor("house") end
        local function act(verb)
            if verb=="closet" then api.closet();return again("Put phone away to open closet") end
            api.ask({action="living",verb=verb,token=s.token})
            show({{"Check the notification"},{"Back to Home & food",refresh},{"Places & crew",home}})
        end
        local function choice(title,verb,warning)
            return {title,function()
                if not warning then return act(verb) end
                local buttons={{warning},{"Go back",refresh},{title,function() act(verb) end}}
                show(buttons)
            end}
        end
        if not s.ready or s.busy then return show({{if s.busy then "Finish other work first" else "Home unavailable · Try Refresh"},{"Refresh",refresh},{"Back to places",home}}) end
        local rows={}
        local function add(item) table.insert(rows,item) end
        local function sendSale(verb)
            api.ask({action="living",verb=verb,token=s.token,intent=if verb=="checkout" then s.purchase else nil})
            show({{"Checking your receipt…"},{"Check order",refresh},{"Back to places",home}})
        end
        local function reviewMeal()
            show({{short(s.place,37)},{s.meal.." for two"},{"Total from bank · $"..s.price},
                {"Go back",refresh},{"Pay $"..s.price.." once",function() sendSale("checkout") end}})
        end
        if s.checking then
            add({s.checking.meal.." · $"..s.checking.amount})
            add({"Checking payment · Don’t pay again"})
            add({"Check receipt",function() sendSale("proof") end})
        elseif s.order then
            add({(if s.pending then "On hold" else "Packed").." #"..s.number.." · "..s.order})
            if s.here and not s.pending and not s.kept then add(choice("Serve at home","serve")) end
        elseif s.place then
            add({short(s.place,37)})
            add(choice("Pack two coffees · Free","coffee"))
            if s.purchase then add({s.meal.." · $"..s.price.." for 2",reviewMeal})
            elseif s.previewOnly then add({s.meal.." $"..s.price.." for 2 · Price only"}) end
        end
        local function keys()
            local list={{"Room 8 · "..(if s.guest then "Second key" else "Your key")}}
            if s.here then
                table.insert(list,choice(if s.lamp then "Turn porch light off" else "Turn porch light on","lamp"))
                if s.invite then table.insert(list,choice("Offer second key","invite","Share this address with "..short(s.invite,12).."?")) end
                if s.canCollect then table.insert(list,choice("Clear saved portion","clearSlice","Discard the uneaten portion?"))
                elseif s.kept then table.insert(list,{"Finish supper before key changes"})
                elseif s.guest then table.insert(list,choice("Return my key","leave","Remove my access and parking pin?"))
                elseif s.shared then table.insert(list,choice("Take back second key","revoke","End partner access and their bay?"))
                else table.insert(list,choice("Release this room","release","Remove this home and parking pin?")) end
            else table.insert(list,{"Stand at the door to change keys"}) end
            table.insert(list,{"Back to Home & food",refresh});show(list)
        end
        if s.home then
            if s.atTable and s.here then add(choice("Enjoy "..s.atTable,"eat")) end
            if s.here then add(choice("Open my closet","closet")) else add(choice("Go home · Room 8","directions")) end
            add({"Room key & porch light",keys})
            if s.canPark then add(choice("Mark my parking bay","park","Replace my personal parking pin?"))
            elseif s.bay then add(choice("Find my parking bay","bay")) end
        elseif s.from then add(choice("Accept second key","join","Share a home with "..short(s.from,15).."?"))
        elseif s.foot then add(choice("Set my front door · Free","room","Use this exact spot for Room 8?"))
        else add({"Step out to set your door"}) end
        add({"Cafes & takeout",function() locations("cafe",{services=outings},1) end})
        add({"Convenience stores",function() locations("market",{services=outings},1) end})
        add({"My garage",function() waitFor("garage") end})
        if #rows<10 and s.lastSale then add({"Last receipt · $"..s.lastSale.amount,function() show({{"Receipt #"..s.lastSale.number},{s.lastSale.meal.." · $"..s.lastSale.amount.." for 2"},{"Back to Home & food",refresh}}) end}) end
        if #rows<10 then add({"Refresh",refresh}) end
        add({"Back to places",home})
        show(rows)
    end
    local function dismiss()
        paused=false
        if SunsetEvening then SunsetEvening.dismiss() end
        if opened then pcall(show,{{"Open Places & crew"}}) end
        opened=false;waiting=nil;actions={};paired=false;routing=nil;expiring=nil
    end
    local function close()
        if api.cancelPending then api.cancelPending() end
        closed=true;dismiss()
        if id then
            pcall(phone.capture,id,false)
            pcall(phone.app_remove,NAME)
            id=nil
        end
    end
    local function listen(channel,render)
        net.on("places:"..channel,function(data)
            if paused or not opened or waiting~=channel or type(data)~="table" or data.seq~=seq then return end
            waiting=nil
            if not pcall(render,data,1) then close() end
        end)
    end
    listen("house",house)
    listen("directory",directory)
    listen("garage",garage)

    local function install()
        if not phone.available() then return end
        id=phone.app_add(NAME,"City Guide",nil,"a4feb6f7")
        assert(type(id)=="string" and id~="")
        assert(phone.capture(id)~=false)
        phone.screen_texts(NAME,{
            ["0C7108C0"]="City Guide",["8C61189D"]="Vice Life",
            ["BF03BCA5"]="Visit this stop",["26806143"]="Places & crew",
            ["4E692A09"]="Parking",["22D8A919"]="Last parking spot",
        })
        phone.screen_rows(NAME,1)
        show({{"Open Places & crew"}})
        pcall(function()
            local icon=phone.picture("vlguide",CityPinIcon)
            if icon then phone.app_icon(NAME,icon) end
        end)
    end
    local function poll()
        local batch=phone.events()
        -- The phone can report "away" before this tick drains another
        -- app's launch. Retire any queued car before the client can send.
        if api.garagePending and api.garagePending() then
            if covered() then api.cancelPending() end
            for _,e in batch do
                if e.kind=="launch" or e.kind=="taken" then
                    api.cancelPending()
                    break
                end
            end
        end
        if not opened and #batch==0 then return end
        if unavailable() then dismiss();return end
        local coveredNow=covered()
        local ignore=coveredNow or paused
        if not ignore and expiring and now()>=expiring.at then
            -- Replace the expired row in place. Never slide a different
            -- player's action under a pending press.
            show(expiring.rows)
            ignore=true
        end
        if opened and coveredNow and not paused then
            paused=true
            if SunsetEvening and SunsetEvening.suspend then SunsetEvening.suspend() end
            show({{"Input paused · Close the other menu"}})
        end
        for _,e in batch do
            -- "lost" only means a home tile lost highlight. A new "focus"
            -- means the phone has actually returned to its home grid.
            if e.kind=="focus" then dismiss();continue end
            if ignore and e.kind=="select" then continue end
            if coveredNow and e.kind=="launch" and e.app==id then
                dismiss();opened=true;paused=true
                lastPage="directory"
                if SunsetEvening and SunsetEvening.suspend then SunsetEvening.suspend() end
            show({{"Input paused · Close the other menu"}})
                continue
            end
            if e.app~=id and (e.kind=="launch" or e.kind=="taken") and api.cancelPending then api.cancelPending() end
            if e.kind=="exit" or (e.app~=id and (e.kind=="launch" or e.kind=="taken")) then dismiss() end
            if e.app~=id then continue end
            if e.kind=="launch" then
                if SunsetEvening then SunsetEvening.dismiss() end
                paused=false;opened=true;home()
            elseif e.kind=="back" then
                if e.list then
                    if SunsetEvening then SunsetEvening.dismiss() end
                    waiting=nil
                    if opened then home() end
                else dismiss() end
            elseif e.kind=="select" and not e.list and opened then
                if e.index==0 then api.visit()
                elseif e.index==1 and not waiting then home()
                elseif e.index==3 then api.ask({action="parking"}) end
            elseif e.kind=="select" and e.list and opened and not waiting and now()>=allow and type(e.index)=="number" then
                local chosen=actions[e.index+1]
                if chosen then chosen() end
            end
        end
        if coveredNow then return end
        if paused and opened then
            paused=false
            if SunsetEvening and SunsetEvening.onPhone and SunsetEvening.onPhone() then evening()
            else waitFor(lastPage) end
            return
        end
        if waiting and now()>deadline then
            local missed=waiting
            waiting=nil
            show({{"No reply · Check Free Roam"},{"Try again",function() waitFor(missed) end},{"Back to places",home}})
        end
    end
    local nextPoll=0
    if phone and phone.available and phone.events and phone.app_add then
        on("tick",function()
            if closed or (now()<nextPoll and not (id and api.garagePending and api.garagePending())) then return end
            if not pcall(if id then poll else install) then close() end
            nextPoll=now()+(if id then 0.075 else 4)
        end)
        on("phone_state",function(n) if leaving(n) then dismiss() end end)
    end
    return {close=close,routed=routed}
end
