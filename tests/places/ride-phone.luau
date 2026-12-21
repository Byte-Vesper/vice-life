events.resource_started();advance()
local function choose(s)
    for i,text in menu do if text:find(s,1,true)==1 then pick(i-1,true);return end end
    error("Missing action "..s)
end
local store={name="Slinger",key="southside",kind="style",distance=1000,x=7,y=8,z=5}
launch();reply("directory",{paired=true,locations={store}})
choose("Fitting rooms");choose("Slinger")
reply("route",{key="southside",name="Slinger",x=7,y=8,z=5,kind="style",lift={ask=true,token="mine"}})
choose("Ask for pickup");assert(last().action=="lift" and last().verb=="ask" and last().token=="mine")
assert(not last().x and not last().key)
launch();reply("directory",{paired=true,locations={},lift={driver=true,name="Slinger",token="guest"}})
choose("Pick up for");assert(last().verb=="drive" and last().token=="guest")
reply("route",{key="curb/1",kind="curb",name="Partner pickup",x=2,y=5,z=1})
assert(gps.x==2 and notices[#notices].line:find("passenger"))
reply("route",store);reply("endRoute",{key="curb/1"})
assert(gps.x==7 and display[1].label=="Slinger")
launch();reply("directory",{paired=true,locations={},lift={driver=true,name="Slinger",accepted=true,token="accepted"}})
choose("Cancel pickup");assert(last().verb=="cancel" and last().token=="accepted")
table.insert(inputQueue,{app=tile,kind="back",list=true});advance()
assert(last().action=="directory")
SunsetEvening={dismiss=function() end}
reply("directory",{paired=true,services={},locations={},visit="b",here="Store",service="style",selected="s",
    destination="Slinger",canEnd=true,invite="Coffee",token=7,survey={token=5},lift={ask=true,token="abc"}})
assert(#menu<=11);choose("More places");choose("Back to places")
assert(last().action=="directory")
events.resource_stopping();assert(not gps)
print("PASS: game phone curb consent, scoped pin release, back navigation and long action lists")
