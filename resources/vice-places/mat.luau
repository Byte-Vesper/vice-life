-- Pockets is a portrait. These rules have no game, account or clock API.
Pockets={}
do
    local M=Pockets
    function M.new(number,first,second)
        return {number=number,first=first,second=second,stage=if second then "offer" else "mat",
            weather="morning",away={},arrivals={},visits=0,round=1}
    end
    function M.guardian(w,k)
        return k~=nil and (w.first==k or w.second==k)
    end
    function M.settle(w,place)
        local spot=if w.weather=="morning" then "bench" else "lamp"
        if place~="jules" and place~=spot then
            w.hint=if spot=="bench" then "The laundry cart rattles by the lamp. Try the bench."
                else "Wet paws on the bench. The lamp is warm and dry."
            return false
        end
        w.stage="home";w.spot=spot;w.hint=nil
        return true
    end
    function M.practice(w)
        w.weather=if w.weather=="morning" then "rain" else "morning"
        w.round+=1;w.stage="mat";w.hint=nil
    end
    function M.clue(w,key,alone)
        local watch="Pockets looks from the bench to the lamp."
        local room=if w.weather=="morning" then "The laundry cart is parked by the lamp." else "Rain has soaked the bench and the window."
        if w.hint then return w.hint end
        if alone then return watch.." "..room end
        return if (w.first==key)==(w.round%2==1) then watch else room
    end
    -- The two distances form a dead band. A reconnect, a refresh or a
    -- jittery step across the threshold cannot manufacture an arrival.
    function M.cross(w,key,distance,level,ready)
        if not M.guardian(w,key) or not w.spot or w.stage~="home" or w.handler or w.hold then return end
        if distance>=12 then w.away[key]=true;return end
        if not ready or not level or distance>5 or not w.away[key] then return end
        w.away[key]=nil
        w.arrivals[key]=(w.arrivals[key] or 0)+1
        if w.second and w.waiting and w.waiting~=key then
            w.waiting=nil
            return "second"
        end
        if w.second then w.waiting=key end
        return "first"
    end
    function M.rest(w)
        w.handler=nil;w.ask=nil;w.hold=nil
    end
    function M.take(w,k)
        if not M.guardian(w,k) or w.handler or w.stage~="home" then return false end
        M.rest(w);w.handler=k
        return true
    end
    function M.pass(w,k,to)
        if not M.guardian(w,to) or w.handler~=k or w.ask~=to or k==to then return false end
        M.rest(w);w.handler=to
        return true
    end
    function M.file(w,object)
        if w.stage~="clinic" or not w.room then return false end
        w.visits+=1
        w.note=if object=="slipper" then "Dr. Ward · He likes his slippers in pairs." else "Dr. Ward · He looks back for the last walker."
        w.stage="home";w.room=nil
        return true
    end
end
