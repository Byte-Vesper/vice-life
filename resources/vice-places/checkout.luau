-- Receipt validation from shop-receipt-198, then the Sundial adapter.
local function whole(n,limit)
    return type(n)=="number" and n>=1 and n<=limit and n%1==0
end
local function code(s)
    return type(s)=="string" and #s>=1 and #s<=64 and s:match("^[a-zA-Z0-9_%-]+$")~=nil
end
local function fields(t,allowed)
    if type(t)~="table" then return false end
    for key in t do if not allowed[key] then return false end end
    return true
end

-- Sort a copy. A changed colour/SKU, unit price or count is a different
-- basket, including when the total has not changed. No floating point money.
local function quote(v)
    if not fields(v,{order=true,shop=true,items=true,amount=true}) or not code(v.order)
        or not code(v.shop) or not whole(v.amount,1000000000) or type(v.items)~="table" then return end
    local items,seen,total={}, {},0
    for index,line in v.items do
        if not whole(index,32) or not fields(line,{sku=true,qty=true,unit=true})
            or not code(line.sku) or seen[line.sku] or not whole(line.qty,99)
            or not whole(line.unit,10000000) then return end
        seen[line.sku]=true
        table.insert(items,{sku=line.sku,qty=line.qty,unit=line.unit})
        total+=line.qty*line.unit
    end
    if total~=v.amount then return end
    for i=1,#items do if not v.items[i] then return end end
    table.sort(items,function(a,b) return a.sku<b.sku end)
    local parts={}
    for _,line in items do
        table.insert(parts,line.sku.."="..line.qty.."@"..line.unit)
    end
    return {order=v.order,shop=v.shop,items=items,amount=total,basket=table.concat(parts,",")}
end
local function matches(row,key,q)
    return type(row)=="table" and row.owner==key and row.order==q.order and row.shop==q.shop
        and row.amount==q.amount and row.basket==q.basket
end
local function review() return {state="review",message="Receipt unverified. Don’t pay again."} end
local function rejected() return {state="rejected",message="Order unavailable. Check your order before paying."} end
local function result(row,key,order,expected)
    if type(row)~="table" or row.owner~=key or row.order~=order then return rejected() end
    if expected and not matches(row,key,expected) then return rejected() end
    if row.phase=="pending" and row.sale==nil and row.items==nil then
        return {state="pending",message="Order pending. Check again shortly."}
    end
    local verified=quote({order=order,shop=row.shop,amount=row.amount,items=row.items})
    if row.phase~="confirmed" or not verified or not matches(row,key,verified)
        or not matches(row.sale,key,verified) or not whole(row.sale.number,9007199254740991) then
        return review()
    end
    return {state="confirmed",message="Receipt #"..row.sale.number.." · $"..verified.amount,
        receipt={number=row.sale.number,shop=verified.shop,amount=verified.amount,items=verified.items}}
end

-- An order is not a receipt. The stock build supplies no authority here.
-- No bank/pocket data, exported payment command or portable test balance.
CityCheckout={}
local CALLER="vice-places"
local PURPOSE="meal_for_two"
local function integer(v)
    return whole(v,9007199254740991)
end
local function intent(h)
    if type(h)~="table" or not code(h.sku) or type(h.meal)~="string" or #h.meal<1 or #h.meal>64
        or not utf8.len(h.meal) or h.meal:find("%c") then return nil end
    return quote({order=h.order,shop=h.shop,amount=h.amount,items={{sku=h.sku,qty=1,unit=h.amount}}})
end
function CityCheckout.valid(s)
    if s.retail==nil then
        for _,o in s.orders do if type(o)=="table" and o.purchase~=nil then return false end end
        return true
    end
    if type(s.retail)~="table" then return false end
    local seen,receipts={},{}
    for key,entry in s.retail do
        if type(key)~="string" or not fields(entry,{hold=true,last=true}) then return false end
        for _,h in entry do
            if not intent(h) or seen[h.order] then return false end
            seen[h.order]=true
        end
        local last=entry.last
        if last then
            if not integer(last.number) or not integer(last.pack) or last.pack>s.serial or receipts[last.number] then return false end
            receipts[last.number]=true
        end
        if entry.hold and (entry.hold.number or entry.hold.pack or s.orders[key]) then return false end
    end
    for key,o in s.orders do
        if type(o)~="table" then return false end
        if o.purchase~=nil then
            local last=s.retail[key] and s.retail[key].last
            if not last or last.order~=o.purchase or o.pending or last.pack~=o.number or last.amount~=o.price or last.meal~=o.meal then return false end
        end
    end
    return true
end

function CityCheckout.new(api,store)
    local io=api.checkout
    local sessions={}
    local function supported()
        return type(io)=="table" and io.version=="itemized-bank-v1"
            and type(io.listing)=="function" and type(io.submit)=="function" and type(io.lookup)=="function"
    end
    local function record(key)
        local records=store.current().retail
        return records and records[key]
    end
    local function held(key)
        local entry=record(key)
        return entry and entry.hold
    end
    local function listing(p,s)
        if not supported() or not store.available() or not store.idle(p) or not api.foot(p)
            or api.crew(p.id).busy~=false or (wanted and wanted.get and (wanted.get(p.id) or 0)>0)
            or (api.busy and api.busy(p)) or not s or not s.desk or not api.point(s.desk)
            or math.abs(p.pos.z-s.desk.z)>1 or api.dist(p.pos,s.desk)>3 then return end
        local sample=CityFoodSample(s)
        local ok,item=pcall(io.listing,s.key)
        if not ok or not sample or type(item)~="table" or not code(item.sku) or not code(item.shop)
            or item.key~=s.key or item.meal~=sample.meal or item.amount~=sample.price or not whole(item.amount,10000000)
            or item.x~=s.desk.x or item.y~=s.desk.y or item.z~=s.desk.z then return end
        return {sku=item.sku,shop=item.shop,amount=item.amount,meal=item.meal,x=item.x,y=item.y,z=item.z}
    end
    local function describe(p,s,card,sheet)
        local key=p.key
        local entry=record(key)
        if not sessions[p.id] or sessions[p.id].key~=key then sessions[p.id]={key=key} end
        card.retailSession=sessions[p.id]
        if entry and entry.last then
            local last=entry.last
            sheet.lastSale={number=last.number,amount=last.amount,meal=last.meal}
        end
        if entry and entry.hold then
            local h=entry.hold
            sheet.checking={meal=h.meal,amount=h.amount}
            card.check=h.order
            return
        end
        if not sheet.ready or sheet.busy or sheet.order or not sheet.previewOnly then return end
        local price=listing(p,s)
        if not price then return end
        price.order=random.token(16)
        if not intent(price) then return end
        sheet.purchase=price.order
        sheet.previewOnly=nil
        card.purchase=price
    end
    local function action(p,card,data)
        local id,key=p.id,p.key
        local session=card.retailSession
        local function note(body)
            if session and sessions[id]==session then store.send(id,key,"Takeout",body) end
        end
        local function unsure() note("Payment unverified. Check the receipt. Don’t pay again.") end
        if not session or sessions[id]~=session or session.key~=key or not supported() or not store.available() then return unsure() end
        local function resolve(order)
            local h=held(key)
            if not h or h.order~=order then return end
            local q=intent(h)
            local answered=false
            local function saved(row,err)
                if answered then return end
                answered=true
                local current=held(key)
                if not current or current.order~=order then return end
                if err or not store.available() or type(row)~="table" or not matches(row,key,q)
                    or row.caller~=CALLER or row.purpose~=PURPOSE or row.account~="bank" then return unsure() end
                local nextState=store.copy()
                local entry=nextState.retail[key]
                if row.phase=="declined" and row.final==true and row.reason=="insufficient" and row.sale==nil and row.items==nil then
                    entry.hold=nil
                    if not store.commit(nextState,function() note("Not enough in the bank. Nothing charged.") end,unsure) then unsure() end
                    return
                end
                local proof=result(row,key,order,q)
                if proof.state~="confirmed" or row.final~=true or nextState.orders[key] then return unsure() end
                local ticket=proof.receipt.number
                nextState.serial+=1
                local packed=nextState.serial
                local last=entry.hold
                last.pack=packed;last.number=ticket
                entry.last=last;entry.hold=nil
                nextState.orders[key]={number=packed,meal=h.meal,price=h.amount,pending=false,purchase=order}
                -- Receipt and immediately usable meal become visible in one Sundial write.
                if not store.commit(nextState,function()
                    note("Receipt #"..ticket.." · "..h.meal.." for two · $"..h.amount.." paid. Packed #"..packed..".")
                end,unsure) then unsure() end
            end
            if not pcall(io.lookup,key,order,saved) and not answered then unsure() end
        end
        if data.verb=="proof" then
            if card.check then resolve(card.check) end
            return
        end
        local shown=card.purchase
        local s=store.stop(p)
        local actual=listing(p,s)
        if not fields(data,{action=true,verb=true,token=true,intent=true}) or not shown or data.intent~=shown.order
            or not actual or card.shop~=s.key or held(key) or store.current().orders[key] then
            return note("Recheck the counter. Nothing ordered.")
        end
        for field,v in actual do if shown[field]~=v then return note("Menu changed. Review the new price.") end end
        local n=store.copy()
        n.retail=n.retail or {}
        n.retail[key]=n.retail[key] or {}
        local h={order=shown.order,shop=shown.shop,sku=shown.sku,amount=shown.amount,meal=shown.meal}
        n.retail[key].hold=h
        local sent=false
        local function submit()
            if sent then return end
            sent=true
            local q=intent(h)
            q.caller=CALLER;q.purpose=PURPOSE;q.account="bank"
            local done=false
            local function ack()
                if done then return end
                done=true
                -- Even a successful callback alone is never evidence.
                resolve(h.order)
            end
            note("Checking $"..h.amount.." for "..h.meal..". Check receipt if interrupted.")
            if not pcall(io.submit,key,q,ack) and not done then unsure() end
        end
        if not store.commit(n,submit,unsure) then unsure() end
    end
    return {describe=describe,held=held,act=action,leave=function(p) sessions[p.id]=nil end}
end
