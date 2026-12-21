events.resource_started()
local function ride(id,verb,token)
    return ask(id,"lift",{verb=verb,token=token,x=4000,y=4000,z=4000,key="private-door",partner=3})
end
local function request()
    clock+=14
    local route=assert(ask(1,"route",{key="southside"})["places:route"])
    assert(route.lift and route.lift.ask)
    out[2]={}
    ride(1,"ask",route.lift.token)
    assert(out[2]["places:notice"] and not out[2]["places:route"])
    local card=get(2).lift
    assert(card and card.driver and not card.accepted and card.name==route.name and not card.x and not card.key)
    return card.token
end
local function collect()
    local token=request()
    local pin=ride(2,"drive",token)["places:route"]
    assert(pin and pin.kind=="curb" and pin.x==a.pos.x and pin.y==a.pos.y and pin.z==a.pos.z)
    return pin,token
end
