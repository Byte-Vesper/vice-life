-- The city's directory uses its own Settings-style game-phone screen.
-- Selecting a place changes navigation only. Shopping is a separate action.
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
    local paired,routing=false,nil
    local outings={}
    local function show(rows)
        local words={}
        actions={}
        for i,row in rows do
            if i>11 then break end
            words[i]=short(row[1],37)
            actions[i]=row[2]
        end
        allow=now()+0.32
        phone.screen_list(NAME,words)
    end
    local function waitFor(action)
        seq+=1;waiting=action;deadline=now()+4
        show({{"Checking locations..."}})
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
            again(if data.action=="meet" then "Check the meetup notification" elseif data.action=="end" then "Check the stop notification" else "Check your map for the route")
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
            add("Decline ride","pass")
        else
            add("Cancel pickup · "..short(lift.name,20),"cancel")
        end
    end
    local function routed(place,ok)
        if not opened or routing~=place.key or not routing then return end
        routing=nil
        if not ok then return again("GPS unavailable · Check the map") end
        local rows={{"GPS · "..short(place.name,26)},{"Back to places",home}}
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
        for i=first,math.min(first+7,#picked) do
            local pt=picked[i]
            table.insert(rows,row(short(pt.name,24).." · "..range(pt.distance),{action="route",key=pt.key}))
        end
        if #picked==0 then table.insert(rows,{"No stops available"}) end
        if first>1 then table.insert(rows,{"Previous",function() locations(kind,s,first-8) end}) end
        if first+7<#picked then table.insert(rows,{"More",function() locations(kind,s,first+8) end}) end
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
            local function sheet(first)
                local lines={}
                for j=first,math.min(first+6,#all) do
                    local row=all[j]
                    if row[2] then
                        table.insert(lines,{row[1],function()
                            if row[1]=="Leave this outing" or row[1]=="Skip to the pier" or row[1]=="Continue solo · Release seat" then
                                show({{"Keep playing",function() sheet(first) end},{row[1],function() SunsetEvening.play(row[2],ticket) end}})
                            else SunsetEvening.play(row[2],ticket) end
                        end})
                    else table.insert(lines,{row[1]}) end
                end
                if first+7<=#all then table.insert(lines,{"More · Choices",function() sheet(first+7) end}) end
                if first>1 then table.insert(lines,{"Previous",function() sheet(first-7) end}) end
                table.insert(lines,{"Refresh my turn",SunsetEvening.read})
                table.insert(lines,{"Close outing card",back})
                show(lines)
            end
            sheet(1)
        end
        show({{"Reading your saved card…"},{"Try again",SunsetEvening.read},{"Close outing card",back}})
        SunsetEvening.phone(render)
    end
    local function directory(s)
        paired=s.paired;routing=nil;outings=s.services or {}
        local rows={}
        if s.busy then table.insert(rows,{"On delivery · GPS protected"})
        elseif s.lift and not s.lift.ask then rideRow(rows,s.lift)
        elseif s.invite then
            table.insert(rows,row("Meet at "..short(s.invite,26),{action="accept",token=s.token}))
        end
        if s.visit and not s.busy then
            table.insert(rows,{(if s.service=="style" then "Try on · " else "Browse · ")..short(s.here,27),function()
                api.visit(s.visit)
                again("Put phone away to visit")
            end})
        end
        if s.meeting and not s.busy then
            local state=if s.bothHere then "Met up" elseif s.partnerHere then "Partner here" else "Meeting"
            table.insert(rows,{state.." · "..short(s.meeting,21)})
        end
        if not s.busy then
            table.insert(rows,{"Dealers & garages",function() locations("dealer",s,1) end})
            table.insert(rows,{"Fitting rooms",function() locations("style",s,1) end})
        end
        table.insert(rows,{"My garage",function() waitFor("garage") end})
        if s.lift and s.lift.ask and not s.busy then rideRow(rows,s.lift) end
        if s.paired and not s.busy and s.selected and (not s.lift or s.lift.ask) then
            table.insert(rows,row("Share "..short(s.destination,23),{action="meet",key=s.selected}))
        end
        if s.here and not s.visit and not s.busy then table.insert(rows,{"Here · "..s.here}) end
        if s.canEnd then
            table.insert(rows,row(if s.meeting and not s.bothHere then "Leave meetup & clear stop" else "Clear my stop",{action="end"}))
        end
        if s.services and not s.busy then
            table.insert(rows,{"Home & food",function() waitFor("house") end})
            table.insert(rows,{"Barbers & salons",function() locations("salon",s,1) end})
        end
        if s.survey and not s.busy then table.insert(rows,{"Admin · Shop entrance",function() setup(s) end}) end
        if not s.paired then table.insert(rows,{"Pair up in Vice Life to share"}) end
        if SunsetEvening and not s.busy then
            table.insert(rows,{"Sunset · Free night out",evening})
        end
        -- Retain every action on the eleven-row game phone, including
        -- admin controls on a block with an invitation and a current route.
        for i=#rows,1,-1 do
            if #rows<=11 then break end
            if not rows[i][2] then table.remove(rows,i) end
        end
        if #rows>11 then
            local tail={}
            while #rows>10 do table.insert(tail,1,table.remove(rows)) end
            table.insert(tail,{"Back to places",home})
            table.insert(rows,{"More places",function() show(tail) end})
        end
        if #rows<11 then table.insert(rows,{"Refresh",home}) end
        show(rows)
    end
    local function garage(s,first)
        local rows={}
        if s.finish then
            table.insert(rows,{"Save current car style",function()
                show({{"Replace saved appearance?"},{"Keep existing style",function() waitFor("garage") end},
                    {"Save this style",function() api.save(s.finish);again("Check Online’s reply in chat") end}})
            end})
        end
        if not s.known then table.insert(rows,{"Garage unavailable"})
        elseif #s.cars==0 then table.insert(rows,{"No cars yet"}) end
        for i=first,math.min(#s.cars,first+6) do
            local c=s.cars[i]
            if s.ticket then
                table.insert(rows,{"Call "..short(c.name,24),function()
                    show({{"Clear bay · Everyone on foot"},{"Previous garage car goes away"},
                        {"Keep current car",function() waitFor("garage") end},
                        {"Bring "..short(c.name,24),function()
                            api.retrieve(s.ticket,i,c.name)
                            again("Face clear space and close phone")
                        end}})
                end})
            else table.insert(rows,{short(c.name,19).." · paid $"..c.paid}) end
        end
        if first>1 then table.insert(rows,{"Previous cars",function() garage(s,first-7) end}) end
        if first+6<#s.cars then table.insert(rows,{"More cars",function() garage(s,first+7) end}) end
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
                if verb=="buy" then
                    table.insert(buttons,1,{short(s.place,37)})
                    table.insert(buttons,2,{"Online $"..s.balance.." → $"..(s.balance-s.price)})
                end
                show(buttons)
            end}
        end
        if not s.ready or s.busy then return show({{"Finish other work first"},{"Refresh",refresh},{"Back to places",home}}) end
        local rows={}
        local function add(item) table.insert(rows,item) end
        if s.order then
            add({(if s.pending then "On hold" else "Packed").." #"..s.number.." · "..s.order})
            if s.here and not s.pending and not s.kept then add(choice("Serve at home","serve")) end
        elseif s.place then
            add({short(s.place,37)})
            add(choice("Coffee for two · Free","coffee"))
            local label=s.meal.." · $"..s.price
            if s.balance and s.balance>=s.price then add(choice("Buy "..label,"buy","One box for two · Take it home"))
            else add({label.." · Check wallet"}) end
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
        if #rows<10 then add({"Refresh",refresh}) end
        add({"Back to places",home})
        show(rows)
    end
    local function dismiss()
        if SunsetEvening then SunsetEvening.dismiss() end
        if opened then pcall(show,{{"Open Places & crew"}}) end
        opened=false;waiting=nil;actions={};paired=false;routing=nil
    end
    local function close()
        closed=true;dismiss()
        if id then
            pcall(phone.capture,id,false)
            pcall(phone.app_remove,NAME)
            id=nil
        end
    end
    local function listen(channel,render)
        net.on("places:"..channel,function(data)
            if not opened or waiting~=channel or type(data)~="table" or data.seq~=seq then return end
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
        for _,e in phone.events() do
            if e.app~=id and (e.kind=="launch" or e.kind=="taken") and api.cancelPending then api.cancelPending() end
            if e.kind=="exit" or (e.app~=id and (e.kind=="launch" or e.kind=="taken")) then dismiss() end
            if e.app~=id then continue end
            if e.kind=="launch" then
                if SunsetEvening then SunsetEvening.dismiss() end
                opened=true;home()
            elseif e.kind=="back" then
                if e.list then
                    if SunsetEvening then SunsetEvening.dismiss() end
                    waiting=nil
                    if opened then home() end
                else dismiss() end
            elseif e.kind=="select" and not e.list then
                opened=true
                if e.index==0 then api.visit()
                elseif e.index==1 and not waiting then home()
                elseif e.index==3 then api.ask({action="parking"}) end
            elseif e.kind=="select" and e.list and opened and not waiting and now()>=allow and type(e.index)=="number" then
                local chosen=actions[e.index+1]
                if chosen then chosen() end
            end
        end
        if waiting and now()>deadline then
            waiting=nil;show({{"Free Roam required"},{"Try again",home}})
        end
    end
    local nextPoll=0
    if phone and phone.available and phone.events and phone.app_add then
        on("tick",function()
            if closed or now()<nextPoll then return end
            if not pcall(if id then poll else install) then close() end
            nextPoll=now()+(if id then 0.075 else 4)
        end)
        on("phone_state",function(n) if n==-1 then dismiss() end end)
    end
    return {close=close,routed=routed}
end
