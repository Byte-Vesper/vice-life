-- Second signer returns on another evening, without the host.
local away=people[1];people[1]=nil
findBook(2,"Morgan")
local s=sound(2,"project")
assert(s.till==1475 and s.project=="phone" and s.crew[1].signed and not s.crew[2].signed)
clock+=86400;interval();try(2,"view");assert(boards[2].sunday.till==1475)
local lastVote=boards[2].stamp
use(2,"sunSign");try(2,"sunSign",lastVote)
assert(sound(2,"complete").till==275 and #sundayRows==8 and not offeredTo(2,"sunPlan_bay"))
use(2,"sunA");assert(string.find(boards[2].sunday.preview,"Bakery held"))
use(2,"sunExit");people[1]=away;findBook(1,"Riley")
assert(sound(1,"complete").each==1800 and boards[1].sunday.till==275)
use(1,"sunExit");enter(1);use(1,"sunSolo")
for i=1,3 do
    use(1,"sunStandard");use(1,"sunProof");use(1,"sunFile")
end
assert(sound(1,"project").till==1200 and boards[1].sunday.each==3600)
use(1,"sunPlan_bay");use(1,"sunSign");use(1,"sunB")
assert(sound(1,"complete").till==0 and string.find(boards[1].sunday.preview,"Correct"))
use(1,"sunExit");findBook(1,"Riley");assert(boards[1].sunday.till==275)
use(1,"sunExit")
local n=#sundayRows
-- A different crew hits a storage failure. No receipt or automatic retry.
people[3].pos.x=32;enter(1)
for _,a in boards[1].actions do if a.label=="Invite Other" then use(1,a.id);break end end
use(3,"sunAccept");use(1,"sunHire");use(3,"sunProof");use(1,"sunFile")
sundayWait=true;local oldToken=boards[3].stamp;use(3,"sunFile")
sundayCallback("disk unavailable");sundayWait=false
try(3,"sunFile",oldToken);assert(sound(3,"reviewStorage") and #sundayRows==n and sundayWrites==n+1)
use(3,"sunExit");use(1,"sunExit");assert(spawns==initialCars and inserts==0)
assert(boards[1].receipt.id=="D-1" and boards[1].badge.points==750)
print("PASS: offline vote, fixed $275 after one phone charge, no overnight income, isolated solo bay, failed save and no phantom wages")
