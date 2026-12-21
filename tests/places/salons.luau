events.resource_started()
local salons={}
for _,s in get(1).services do if s.kind=="salon" then table.insert(salons,s) end end
assert(#salons==18)
for _,s in salons do
    assert(s.kind=="salon" and not s.door and not s.staff)
    local route=ask(1,"route",{key=s.key})["places:route"];assert(route.kind=="salon")
    a.pos=pointAt(s.x,s.y,2);tick();tick()
    assert(out[1]["places:endRoute"].kind=="salon")
    assert(not ask(1,"visit",{key=s.key})["places:open"])
end
assert(not next(actors))
validate()
print("PASS: 18 salon stops use native prompts, no wardrobe override or guessed clerk")
