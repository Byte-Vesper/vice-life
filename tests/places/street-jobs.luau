-- The actual Sunset lobby admits new work only between outings.
local fallback=call
local selected
function call(resource,method,src,other,verb,stamp)
    if method=="street_delivery" then
        if verb then selected={src,other,verb,stamp};return true end
        return {label="Invite to deliver together",verb="invite",stamp="free"}
    end
    return fallback(resource,method,src)
end
local function find()
    timers[750]()
    local state=out[1]["sunset:street"]
    for i,r in state.rows or {} do
        if r.friend==2 and r.label=="Invite to deliver together" then return {ticket=state.ticket,index=i} end
    end
end
local d=assert(find());rpc["sunset:pick"](1,d)
assert(selected[1]==1 and selected[2]==2 and selected[3]=="invite" and selected[4]=="free")
busy=true;assert(not find());busy=false
pair();assert(not find())
print("PASS: actual outing lobby admits optional courier choices only between activities")
