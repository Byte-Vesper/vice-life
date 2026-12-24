-- Stock Free Roam supplies no trusted receipt service.
local buyer={id=2,key="guest-a"}
local shop={kind="cafe",key="food/a17cc37a"}
local sample=CityFoodSample(shop)
assert(sample.meal=="Sundaes" and sample.price==8)
assert(CityFoodSample({kind="market",key=shop.key})==nil)
assert(CityFoodSample({kind="market",key="food/c41edc27"}).price==12)
assert(CityFoodSample({kind="cafe",key="missing"})==nil)
local alerts=0
local store={
    current=function() return {} end,
    available=function() return true end,
    send=function(id,key,title)
        assert(id==buyer.id and key==buyer.key and title=="Takeout")
        alerts+=1
    end,
    commit=function() error("No sale without a receipt provider") end,
}
for _,api in {{},{checkout={version="itemized-bank-v1"}}} do
    local retail=CityCheckout.new(api,store)
    local card,sheet={},{ready=true,previewOnly=true}
    retail.describe(buyer,shop,card,sheet)
    assert(sheet.previewOnly and not sheet.purchase and not sheet.checking)
    local before=alerts
    retail.act(buyer,card,{verb="checkout",order="bogus"})
    assert(alerts==before+1)
    retail.leave(buyer)
    retail.act(buyer,card,{verb="checkout",order="bogus"})
    assert(alerts==before+1)
end
print("PASS price previews, missing and incomplete receipt services, stale checkout")
