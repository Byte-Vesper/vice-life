local fillCalls,filled,spawnProps=0,0,nil
local fillResult="fail"
local function car_set_fuel(id,amount)
    assert(id==42 and amount==1)
    fillCalls+=1
    if fillResult=="throw" then error("fuel service offline") end
    if fillResult~="ok" then return false,"tank unavailable" end
    filled+=1;return true
end
local mockSpawn=spawn_car
spawn_car=function(src,model,opts)
    spawnProps=opts.props
    return mockSpawn(src,model,opts)
end
