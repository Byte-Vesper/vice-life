-- Mirror the co-op baseline at the end of Alpha 3, including both keepsakes.
local function shares(amount)
    return {{key="a",role="driver",name="Morgan",amount=amount,credits={}},
            {key="b",role="spotter",name="Riley",amount=amount,credits={}}}
end
table.insert(persisted,1,{id=4,payload=Suncoast.copy(seed)})
for _,v in persisted do
    v.payload.shares=shares(625)
    if v.id==3 then v.payload.order=2;v.payload.favor=true end
    if v.id==4 then v.payload.bend=true end
end
deskRows[1]={desk=1,id=1,anchor=4,payload={schema=2,host="a",order=3,resolution="standdown",simulated=true,
    base=600,total=600,rush=0,seconds=5,search=5,file=1,proof=SuncoastDispatch.proof(1),shares=shares(300)}}
