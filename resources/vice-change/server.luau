-- A price query does not even fetch the caller's balance. The account
-- query always uses the sender. No recipient, price or item from a client.
do
    local function read(verb,arg)
        local ok,value=pcall(call,"online",verb,arg)
        if ok then return value end
    end
    if net.limit then net.limit("change:read",8,3000) end
    net.on("change:read",function(id,req)
        if type(req)~="table" or not ChangeAmount(req.seq) or (req.kind~="self" and req.kind~="price") then return end
        local p=player(id)
        if not p or type(p.key)~="string" or p.key=="" or id<=0 then return end
        local key,zone=p.key,p.zone
        local v={seq=req.seq,kind=req.kind}
        if p.zone~=0 then v.unavailable=true
        elseif req.kind=="price" then
            if ChangeTrial() and type(ChangeProfile.counters)=="table" then
                local ok,desk=pcall(call,"vice-places","fashion_counter",id)
                local t=ok and type(desk)=="table" and ChangeTill(desk.key)
                if t and t.x==desk.x and t.y==desk.y and t.z==desk.z and t.name==desk.name then
                    local prices=read("prices")
                    local item=t.item:lower()
                    local n=type(prices)=="table" and prices[item]
                    if ChangeAmount(n) then
                        v.price=n;v.item=item;v.counter=desk.key
                    else v.reason="unlisted" end
                else v.reason="counter" end
            else v.reason="off" end
        else
            local n=read("balance",id)
            if ChangeAmount(n) then v.bank=n end
            v.trial=ChangeTrial()
        end
        local current=player(id)
        if current and current.key==key and current.zone==zone then net.emit(id,"change:view",v) end
    end)
end
