-- City Guide samples for two people. Prices are for browsing only.
-- The Sundial service still packs only complimentary coffee.
local foodBoard={
    ["food/a17cc37a"]={"cafe","Milk King","Sundaes",8},
    ["food/28cdebbb"]={"cafe","Torreri","Soup & bread",12},
    ["food/1bf5cfae"]={"cafe","Mamma Cita’s","Corner pie",18},
    ["food/d77292a1"]={"cafe","Blend","Pastries",6},
    ["food/17e9bb6a"]={"cafe","Reggie’s","Lunch plates",22},
    ["food/c41edc27"]={"market","247 Beach","Beach picnic",12},
    ["food/9a2760ad"]={"market","247 Downtown","Deli rolls",8},
    ["food/123658c6"]={"market","Xero","Hot dogs",6},
    ["food/40826b4d"]={"market","Wells Rosa","Picnic basket",10},
    ["food/1512ca48"]={"market","RON","Trail mix",4},
}
function CityFoodSample(shop)
    local offer=foodBoard[shop.key]
    if offer and offer[1]==shop.kind then
        return {place=offer[2],meal=offer[3],price=offer[4]}
    end
end
