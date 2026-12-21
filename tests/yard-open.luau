local function choice(id,phrase)
    for _,a in boards[id].actions do
        if string.find(a.label,phrase,1,true) then use(id,a.id);return end
    end
    error("Missing "..phrase.." in "..boards[id].objective)
end
local function dispatch(id)
    try(id,"view")
    local s=boards[id]
    if s.yard then use(id,"yExit") end
    if s.sunday then use(id,"sunExit") end
    if boards[id].phase=="complete" or boards[id].page=="locker" then use(id,"desk") end
    assert(offeredTo(id,"yard"))
end
local function office(id)
    dispatch(id);use(id,"yard")
end
local function enterOffice(id)
    office(id);use(id,"yVisit1")
    return boards[id].yard
end
local function private(d)
    assert(d.balance and not d.key)
    for _,m in d.members do assert(not m.balance and not m.key and not m.after) end
end
local function finishSunday(pair)
    dispatch(1);use(1,"sunday")
    if pair then choice(1,"Invite Riley");use(2,"sunAccept") else use(1,"sunSolo") end
    for n=1,3 do
        local desk=if pair and n==2 then 2 else 1
        use(desk,"sunStandard");use(if pair then 3-desk else 1,"sunProof")
        use(1,"sunFile");if pair then use(2,"sunFile") end
    end
    use(1,"sunPlan_save");use(1,"sunSign");if pair then use(2,"sunSign") end
    assert(boards[1].sunday.closed and boards[1].sunday.till==1200)
    use(1,"yard")
end
local function soloJob(id,method,answer)
    local call=boards[id].yard.count%3+1
    use(id,"yTake"..call);use(id,method)
    if method=="yCrew" then use(id,answer or (if call==2 then "yMatch2" else "yMatch1"))
    else use(id,"yProof") end
    use(id,"yPost")
end
local function project(id,key)
    use(id,"yProjects");use(id,"yPlan_"..key);use(id,"yVote")
end
local function firstOffer()
    office(1);assert(not offeredTo(1,"yOpen1"))
    try(1,"yOpen1");assert(#yardRows==0)
    finishSunday(true);use(1,"yOpen1");enterOffice(2)
    assert(boards[2].yard.trial and boards[1].yard.price==12000)
end
