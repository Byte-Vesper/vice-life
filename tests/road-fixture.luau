local fills,canFill,requested=0,true,nil
local function car_set_fuel(id,amount)
    assert(id==42 and amount==0.35,"only rescue tank")
    if not canFill then return false end
    fills+=1;return true
end
local original=spawn_car
spawn_car=function(id,model,options)
    requested=options.props
    return original(id,model,options)
end
