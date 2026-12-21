-- Finish a call with a manual seat swap and quit after the watch window.
local function team(accept)
    try(1,"view");use(1,"sunday")
    for _,a in boards[1].actions do
        if a.label=="Invite Riley" then
            use(1,a.id)
            if accept then use(2,"sunAccept") end
            return
        end
    end
    error("Missing Riley")
end
local function doFavor(id,first,second)
    local driver=3-id
    use(id,"sunCrew");use(id,"sunRadio");use(driver,first);use(driver,second)
    use(id,"sunFile");use(driver,"sunFile")
end
team(false)
local expired=boards[2].stamp
people[1].car=543;try(2,"sunAccept",expired);assert(boards[2].sunday.step=="invite")
people[1].car=false
clock+=92;interval();try(2,"sunAccept",expired)
assert(not boards[2].sunday and #sundayRows==0)
team(true);use(1,"sunSwap");doFavor(2,"sunB","sunA")
assert(offeredTo(1,"sunCrew"))
clock+=125;use(2,"sunPause")
assert(not boards[1].sunday and #sundayRows==1)
