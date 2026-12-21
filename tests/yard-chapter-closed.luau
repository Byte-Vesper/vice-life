office(1);choice(1,"Vega offer")
assert(not boards[1].yard.trial and not boards[1].yard.deed)
people[4]=foot(4,"partner4","Casey",32);people[5]=foot(5,"visitor","Visitor",36)
use(1,"yRoster");choice(1,"Propose owner · Other")
use(1,"yRoster");choice(1,"Propose owner · Casey")
use(1,"yRoster");assert(#boards[1].yard.members==4)
for _,a in boards[1].actions do assert(not string.find(a.label,"Visitor")) end
use(1,"yHome");use(1,"yRest");use(1,"yFund");use(1,"ySign")
for id=2,4 do
    assert(enterOffice(id).charge==0 and not boards[id].yard.deed)
    use(id,"ySign")
end
assert(boards[1].yard.balance==0 and boards[4].yard.balance==6000 and boards[4].yard.deed==boards[1].yard.deed)
soloJob(4,"yCrew");soloJob(4,"yCrew")
project(4,"phone")
for id=1,3 do
    use(id,"yProjects");assert(boards[id].yard.till==1200);use(id,"yVote")
end
assert(boards[4].yard.till==0 and boards[4].yard.built[1]=="Second phone line")
dispatch(1);assert(boards[1].firstKey=="K-1" and boards[1].firstValet=="P-1" and boards[1].drawing==3)
print("PASS: Owner chapter after Elite key, four-person ceiling, three $0 signatures, equal votes and keepsakes")
