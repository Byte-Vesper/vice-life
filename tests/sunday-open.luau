-- Integrated adapter tests. Boot from four Rookie returns + D-1.
local initialCars=spawns
local function enter(id)
    try(id,"view")
    if boards[id].phase=="complete" or boards[id].page=="locker" then use(id,"desk") end
    if not boards[id].sunday then use(id,"sunday") end
    return boards[id].sunday
end
local function partner()
    enter(1)
    for _,a in boards[1].actions do
        if a.label=="Invite Riley" then use(1,a.id);assert(boards[2].sunday.step=="invite");use(2,"sunAccept");return end
    end
    error("No Sunday invitation")
end
local function sound(id,step)
    local s=boards[id].sunday
    assert(s and s.step==step,"Wanted "..step..", saw "..tostring(s and s.step))
    for _,m in s.crew or {} do assert(m.key==nil) end
    return s
end
local function findBook(id,sub)
    enter(id)
    for _,a in boards[id].actions do
        if string.find(a.id,"sunBook",1,true)==1 and string.find(a.label,sub,1,true) then use(id,a.id);return end
    end
    error("Missing book "..sub)
end
assert(enter(1).trial and not offeredTo(1,"sunMode"))
assert(enter(2).trial and not offeredTo(2,"sunSolo"))
partner()
assert(sound(1,"offer").client=="Sunrise Bakery" and boards[1].badge.points==750)
assert(not offeredTo(2,"sunHire") and not boards[2].sunday.note)
try(3,"view");try(3,"sunHire",boards[1].stamp);assert(sound(3,"busy").entries==nil)
command(1,{"open","Riley"});assert(field.run==nil)
local old=boards[1].stamp
use(1,"sunHire");try(1,"sunStandard",old);assert(sound(2,"task").wage==125)
use(2,"sunProof");use(1,"sunFile");local signed=boards[2].stamp
use(2,"sunBack");try(2,"sunFile",signed)
assert(#sundayRows==0 and not sound(2,"offer").crew[1].signed)
use(1,"sunCrew");use(2,"sunA");assert(sound(2,"task").question=="Match the key tag")
use(1,"sunRadio");assert(string.find(boards[2].sunday.note,"Vega"))
use(2,"sunB");use(2,"sunA");assert(sound(1,"review").net==600)
use(1,"sunFile");local file=boards[2].stamp;sundayWait=true
use(2,"sunFile");try(2,"sunFile",file)
sound(2,"saving");assert(sundayWrites==1 and #sundayRows==0)
sundayWait=false;sundayCallback()
local c=sound(2,"offer")
assert(c.till==600 and c.each==750 and c.client=="Southside Credit Union" and offeredTo(2,"sunHire"))
use(2,"sunHire")
local missing=people[2];people[2]=nil;events.player_left(missing)
assert(#sundayRows==1 and sundayWrites==1 and not boards[1].sunday)
people[2]=missing;events.player_joined(missing)
assert(spawns==initialCars and inserts==0)
print("PASS: Sunday roles, redacted spectator, radio clues, voided signatures, single delayed entry, departure during hire and no vehicle")
