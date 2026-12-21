noCrew=true
commands.sunsetspot(2,{"lanes","public"});assert(not next(actors))
commands.sunsetspot(1,{"lanes","public"});assert(entries(actors)==1 and hooks[500])
events.target_selected(1,500,{kind="npc",npc=next(actors)});assert(out[1]["sunset:open"])
local v=pair("inviteWalk");assert(v.phase=="diner" and not option(v,"table"))
take(1,"table","rail");assert(option(view(2),"question") and not option(view(1),"question"))
take(2,"question","car");assert(view(1).lines[1]:find("buy back") and not dbState.games[v.session].payload.question)
take(1,"next","pass")
b.pos.x=62
assert(not option(view(1),"roll") and not option(view(2),"route"))
noCrew=false;take(2,"route");assert(out[2]["sunset:route"].x==50)
b.pos.x=50
for _,l in {"left","left","left","right","right","right"} do
    take(if view(1).mine then 1 else 2,"roll",l)
end
assert(view(1).score==21 and view(2).phase=="pier" and entries(dbState.records)==1)
world.get=function() return {hour=13} end;assert(not option(view(1),"light"))
world.get=function() return {hour=20} end
take(1,"light");assert(view(2).sign)
take(2,"save");assert(view(2).album.art=="orange" and not view(1).album and not view(3).album)
take(2,"display");assert(not view(1).shared)
take(1,"display");assert(view(1).shared and view(2).shared)
local oldA=drop(1)
take(2,"withdraw");assert(not view(2).shared)
people[1]=oldA;take(1,"resume")
assert(not view(1).shared and not view(2).shared)
take(1,"finish");take(2,"finish")
assert(not view(1).album and view(2).album.score==21)
events.resource_stopping();assert(not next(actors));boot();assert(view(2).album.art=="orange" and entries(actors)==1)
take(2,"forget");assert(not view(2).album)
commands.sunsetspot(1,{"lanes","clear"});assert(not next(actors) and not hooks[500])
noCrew=true
take(1,"solo","diner");take(1,"next");assert(view(1).role=="both" and view(1).spare and view(1).open)
take(1,"skip");assert(view(1).phase=="pier" and not view(1).finished)
take(1,"finish")
assert(entries(dbState.records)==1)
print("PASS: Sunset rail, question, pass, missing Online and crew, surveyed Nell, 21-point pier, consent, private album and solo exit")
