local read=exposes.city_crew
openSite()
assert(not read(1).partner and not read(1).busy)
launch()
assert(read(1).busy and read(1).partner==2 and read(2).partner==1 and not read(3).partner)
local key=people[2].key;people[2].key="another";assert(not read(1).partner);people[2].key=key
handlers.player_left(people[2]);assert(not read(1).partner)
print("PASS: City Guide reads the actual courier crew with no cross-session identity reuse")
