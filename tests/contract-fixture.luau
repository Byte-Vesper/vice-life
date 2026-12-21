-- Three signed Rookie returns carried forward from the older build. Only
-- Morgan participated. Riley should be able to ride along without inheriting rank.
spawnFail=false;clock=1500
people[1]=foot(1,"a","Morgan",30);people[2]=foot(2,"b","Riley",30)
local seed={schema=1,host="a",base=1250,total=1250,rush=0,simulated=true,seconds=310,search=20,
    route="Direct",hints=0,swaps=0,lot={target={x=0,y=0,z=0,heading=90},bay={x=30,y=0,z=0}},
    shares={{key="a",name="Morgan",amount=1250,role="driver",credits={"Signed for pickup"}}}}
for i=1,3 do table.insert(persisted,1,{id=i,payload=Suncoast.copy(seed)}) end
local function try(id,action,token)
    clock+=0.25
    requests["suncoast:request"](id,action,token or (boards[id] and boards[id].stamp))
    return boards[id]
end
local function offeredTo(id,action)
    for _,a in boards[id].actions do if a.id==action then return true end end
    return false
end
local function use(id,action)
    assert(offeredTo(id,action),"Missing "..action.." in "..boards[id].phase.." • "..boards[id].objective)
    return try(id,action)
end
local function joinPair()
    for _,a in boards[1].actions do
        if a.label=="Invite Riley" then use(1,a.id);use(2,"accept");return end
    end
    error("No invitation action")
end
local function waitSteps(n) for _=1,n do clock+=1;interval() end end
local function openDeskCase(solo)
    people[1].pos.x=30;people[2].pos.x=30
    if boards[1].phase=="complete" or boards[1].page=="locker" then use(1,"desk") end
    if boards[1].order~=3 then use(1,"third") end
    if solo then use(1,"solo") else joinPair() end
    use(1,"reuse");use(1,"ready")
    if not solo then use(2,"ready") end
    use(1,"dispatch")
    assert(boards[1].phase=="evidence" and not boards[1].object)
end
