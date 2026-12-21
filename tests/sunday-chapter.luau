try(1,"view")
if boards[1].phase=="complete" then use(1,"desk") end
use(1,"sunday")
assert(boards[1].sunday.qualified and not boards[1].sunday.trial)
use(1,"sunMode");assert(boards[1].sunday.trial)
use(1,"sunMode");use(1,"sunSolo")
for i=1,3 do use(1,"sunHire");use(1,"sunProof");use(1,"sunFile") end
use(1,"sunPlan_save");use(1,"sunSign")
assert(boards[1].sunday.closed and boards[1].sunday.till==1425 and boards[1].sunday.wages==375 and not boards[1].sunday.trial)
use(1,"sunB");assert(string.find(boards[1].sunday.preview,"Citrus"))
use(1,"sunLobby");use(1,"sunMode");use(1,"sunSolo")
assert(boards[1].sunday.trial and boards[1].sunday.till==0 and boards[1].sunday.count==0)
use(1,"sunPause")
print("PASS: Sunday chapter after White Glove, full relief crew, reserved till, practice remains separate")
