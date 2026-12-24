-- Off until release source, both clients, Online, Wallet and the item
-- have been verified in an isolated Free Roam test. No automatic upgrades.
ChangeProfile={build=197,verified=false}
function ChangeTrial()
    local c=ChangeProfile
    return c.verified==true and c.build==198 and c.online=="1.6" and c.wallet=="1.1"
end
function ChangeAmount(n)
    return type(n)=="number" and n>=0 and n<=1000000000 and n%1==0
end

-- The optional list is empty unless a specific item and measured counter
-- have been independently confirmed. A general shop block is insufficient.
function ChangeTill(key)
    if not ChangeTrial() or type(ChangeProfile.counters)~="table" or type(key)~="string" then return end
    local t=ChangeProfile.counters[key]
    if type(t)~="table" or type(t.item)~="string" or #t.item~=8 or not t.item:match("^%x+$")
        or type(t.label)~="string" or #t.label<1 or #t.label>64 or t.label:find("%c") or not utf8.len(t.label)
        or type(t.name)~="string" or #t.name<1 or #t.name>64 or t.name:find("%c") or not utf8.len(t.name) then return end
    for _,axis in {"x","y","z"} do
        if type(t[axis])~="number" or not (math.abs(t[axis])<100000) then return end
    end
    return t
end
