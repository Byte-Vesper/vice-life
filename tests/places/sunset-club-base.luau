local function memory()
    local id,row=next(dbState.club or {})
    return row and row.payload,id
end
local function count() return entries(dbState.club or {}) end
local function play(lines,pass)
    for i,l in lines do
        local who=if view(1).mine then 1 else 2
        if pass==i then take(who,"pass");who=3-who end
        take(who,"roll",l)
    end
end
local example={"left","right","middle","middle","left","right"}
local function pier(pass)
    local id=pair().session
    play(example,pass)
    assert(view(1).score==29 and view(2).score==29 and dbState.records[id.."1"]==29)
    return id
end
local function openClub(kind)
    take(1,"clubOpen",kind);take(2,"clubOpen",kind)
end
local function both(kind)
    openClub(kind)
    take(1,"clubYes",kind);take(2,"clubYes",kind)
end
local function finish()
    take(1,"finish");take(2,"finish")
end
local function leave()
    take(1,"leave");take(2,"leave")
end
local function vote()
    local id=pier();both("remember");finish()
    return id
end
local function ordinary()
    assert(view(1).frame==1 and view(1).ball==1 and view(1).score==0)
end
