-- Paper portions, separate from paid takeout. The oven letters never rotate.
CornerPie={}
do
    local P=CornerPie
    local function row(letter) return if letter<="C" then 1 else 2 end
    local function toppings(w)
        local top,bottom="Peppers","Basil"
        if w.market then top,bottom="Mushrooms","Corn" end
        return if w.turned then {bottom,top} else {top,bottom}
    end
    local function order(w)
        return if w.market then {"Mushrooms","Corn"} else {"Basil","Peppers"}
    end
    function P.new(number,cook,guest,recipe)
        return {number=number,cook=cook,guest=guest or cook,solo=guest==nil,revision=1,
            market=recipe=="market" or recipe=="roof-market",hot=if recipe=="roof" or recipe=="roof-market" then "F" else "A",
            stage=if guest then "invite" else "corner",turned=false,cuts={},cash=20,paid=0}
    end
    local function add(v,id,label) table.insert(v.actions,{id=id,label=label}) end
    function P.view(w,key,assist)
        if w.stage=="closed" or (w.cook~=key and w.guest~=key) then return end
        local cook=key==w.cook
        local reader=key==w.guest
        local v={number=w.number,revision=w.revision,stage=w.stage,practice=true,actions={},
            recipe=if w.market then "Market" else "Pantry",role=if w.solo then "Solo" elseif cook then "Oven" else "Tickets"}
        if cook then v.left=w.cash end
        if w.receipt then
            v.receipt=table.clone(w.receipt)
            v.line=if w.receipt.returned then "Box returned to the cook. Della keeps her plate." else "One plate served. Dani’s box collected."
        elseif w.stage=="invite" then
            v.line=if cook then "Waiting for your partner. No ingredients used." else "Read the tickets and take Dani’s box? Practice only."
            if not cook then add(v,"join","Read tickets · Save me a corner") end
            add(v,"pass",if cook then "Withdraw supper invite" else "No thanks")
        elseif w.stage=="box" then
            v.line=if reader then "Dani’s box is yours. Take it or return it to the cook." else "Della served. Waiting for Dani’s box to be collected."
            v.box=w.cuts[2];v.topping=toppings(w)[row(v.box)]
            if reader then add(v,"take","Collect Dani’s box");add(v,"decline","Return box to cook") end
        else
            v.hot=w.hot;v.toppings=toppings(w);v.turned=w.turned;v.della=w.cuts[1];v.dani=w.cuts[2]
            if reader or w.pinned or assist then v.orders=order(w) end
            v.pinned=w.pinned
            if reader and not w.solo and not w.pinned and w.stage=="corner" and not assist then add(v,"pin","Pin both tickets for the cook") end
            if w.stage=="corner" then
                v.line=if cook or assist then "Della wants the hottest corner. Turn the tray if needed." elseif w.pinned then "Tickets shared. Your cook cuts first." else "Pin the tickets for your cook. You cut the middle next."
                if cook or assist then
                    add(v,"turn","Half turn · Swap toppings")
                    add(v,"a","Cut A for Della");add(v,"f","Cut F for Della")
                    add(v,"rosa","Rosa · Finish the corner")
                end
            elseif w.stage=="middle" then
                v.line=if reader or assist then "Dani wants the soft middle from the other row." else "Tray locked. Your partner cuts the soft middle."
                if reader or assist then
                    add(v,"b","Cut B for Dani");add(v,"e","Cut E for Dani")
                    add(v,"rosa","Rosa · Finish the middle")
                end
            else
                v.line=if cook or assist then "Shift change! Della stays. Put Dani’s name on the box." else "Dani has to leave. Your cook can label the box now."
                if cook or assist then add(v,"dani","Box for Dani");add(v,"della","Box for Della") end
            end
            add(v,"cancel","End practice supper")
        end
        return v
    end
    function P.act(w,key,verb,expected,assist)
        if w.stage=="closed" or w.receipt or expected~=w.revision then return false,"Review the current tray." end
        local v=P.view(w,key,assist)
        if not v then return false end
        local allowed=false
        for _,a in v.actions do if verb==a.id then allowed=true;break end end
        if not allowed then return false,"That choice belongs to a different ticket." end
        if verb=="join" then w.stage="corner"
        elseif verb=="cancel" or verb=="pass" then w.stage="closed"
        elseif verb=="pin" then w.pinned=true
        elseif verb=="turn" then w.turned=not w.turned
        elseif w.stage=="corner" then
            local cut=if verb=="rosa" then w.hot else string.upper(verb)
            if cut~=w.hot then return false,"Try the hottest corner. The piece went back on the tray." end
            if toppings(w)[row(cut)]~=order(w)[1] then
                if verb~="rosa" then return false,"Wrong topping. Turn the pan once. Nothing spent." end
                w.turned=not w.turned
            end
            w.paid=if w.market then 12 else 0
            w.cash-=w.paid
            w.cuts[1]=cut;w.stage="middle"
        elseif w.stage=="middle" then
            local cut=if verb=="rosa" then (if row(w.cuts[1])==1 then "E" else "B") else string.upper(verb)
            if row(cut)==row(w.cuts[1]) or toppings(w)[row(cut)]~=order(w)[2] then
                return false,"That row is Della’s. Try the other middle."
            end
            w.cuts[2]=cut;w.stage="label"
        elseif w.stage=="label" then
            if verb~="dani" then return false,"Della is staying. Dani is leaving. Only change the label." end
            w.plate=w.cuts[1];w.box={top=w.cuts[2],to=w.guest};w.stage="box"
        elseif w.stage=="box" then
            if w.box.to~=key or w.box.claimed then return false end
            w.box.claimed=true;w.stage="done"
            w.receipt={number=w.number,plate=w.plate,box=w.box.top,returned=verb=="decline",
                served=1,delivered=if verb=="take" then 1 else 0,practice=true}
        else return false end
        w.revision+=1
        return true
    end
end
