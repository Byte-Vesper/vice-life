sendRequest=requests["suncoast:request"]
assert(shift.ready and not field.run and spawns==4)
for i=1,3 do sendTest(i,"view");press(i,"locker");checkPublic(boards[i]) end
assert(boards[1].returns==2 and #boards[1].history==2 and boards[1].history[1].id==2 and boards[1].drawing==1)
assert(boards[2].returns==1 and #boards[2].history==1 and boards[2].history[1].id==1 and boards[2].drawing==1)
assert(boards[3].returns==67 and #boards[3].history==3 and not boards[3].drawing)
for i=1,3 do assert(boards[3].history[i].order==1 and boards[3].history[i].id==70-i) end
-- A player taking over the same network slot cannot inherit the previous owner's locker.
events.player_left(people[2]);people[2]=foot(2,"other","Riley",30)
events.player_joined(people[2]);sendTest(2,"view");press(2,"locker")
assert(#boards[2].history==0 and not boards[2].drawing)
persisted[1].payload.shares[1].key=nil
print("PASS: private locker across 69 slips, legacy compatibility, newest three, reconnect, no new spawn and no cross-identity history")
