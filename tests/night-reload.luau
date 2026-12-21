assert(shift.ready)
for id=1,2 do
    local s=try(id,"view")
    assert(s.firstKey=="K-1" and s.firstValet=="P-1" and s.drawing==3 and s.bend==4)
    use(id,"locker");assert(boards[id].history[1].id=="K-1" and boards[id].history[2].id=="P-8")
    for i=1,5 do assert(offeredTo(id,"again"..i)) end
    use(id,"again3");assert(boards[id].order==3 and not boards[id].locked)
end
try(1,"release",oldRelease);assert(inserts==1)
joinPair();assert(boards[1].order==3);use(1,"cancel")
nightSurvey(true,false);people[1].pos.x=4;use(1,"sign");people[1].pos.x=30;use(1,"address1")
assert(string.find(boards[1].night.line,"Q-17",1,true))
people[1].pos.x=3;use(1,"seal2");people[1].pos.x=30;use(1,"via2");use(1,"place")
people[1].pos.x=3;waitSteps(4);use(1,"inspect");use(1,"pickup");clock+=301
world[42].riders=1;moveUnit(1,55,1);use(1,"lane1");moveUnit(1,30,5)
people[1].car=false;world[42].riders=0;waitSteps(4);use(1,"release")
assert(boards[1].receipt.id=="K-2" and boards[1].receipt.total==1250 and boards[1].firstKey=="K-1" and boards[1].nights==2)
assert(boards[1].receipt.route=="Ridge / East" and try(2,"view").receipt.id=="K-1" and boards[2].nights==1)
assert(SuncoastNight.proof(3).address=="16 West Quay" and SuncoastNight.proof(4).seal=="T-95")
print("PASS: K-1 survives reload, keepsake and replay shelf, solo second file, alternate lane, late K-2, no duplicate jacket or absent partner reward")
