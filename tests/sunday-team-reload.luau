team(true)
assert(offeredTo(1,"sunCrew") and not offeredTo(2,"sunCrew"))
doFavor(1,"sunA","sunB")
doFavor(2,"sunB","sunA")
local d=boards[2].sunday
assert(d.till==1800 and d.wages==0 and d.each==1800 and d.entries[1].desk=="Riley" and d.entries[2].desk=="Morgan")
assert(#sundayRows==3 and inserts==0)
print("PASS: Sunday host on foot, expired invite, swapped roles across reload, both radio puzzles and idle partner refresh")
