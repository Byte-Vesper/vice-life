local clock,blocked,focus=0,false,false
local events,receivers,menu,notices,inputQueue,requests,ran,targets,tags={},{},{},{},{},{},{},{},{}
local tile,removed,captured,gps,display,n=nil,nil,nil,nil,nil,1
local function advance(dt) clock+=dt or 0.5;events.tick() end
local function pick(i,list,dt)
    table.insert(inputQueue,{app=tile,kind="select",list=list,index=i})
    advance(dt)
end
local function launch()
    events.phone_state(9)
    table.insert(inputQueue,{app=tile,kind="launch"})
    advance()
end
local function closePhone()
    events.phone_state(-1);advance()
end
local function last() return requests[#requests] end
local function reply(name,t)
    t.seq=t.seq or last().seq
    receivers["places:"..name](t)
end
function now() return clock end
function on(k,f)
    local old=events[k]
    if not old then events[k]=f else events[k]=function(...) old(...);return f(...) end end
end
function me() return {id=1} end
function player() return {pos={x=12,y=19,z=3}} end
function execute(s) table.insert(ran,s) end
function IsNuiFocused() return focus end
input={overlay_busy=function() return blocked end}
net={on=function(k,f) receivers[k]=f end,emit=function(name,data)
    assert(name=="places:ask" or name=="places:hello");table.insert(requests,data)
end}
ui={game_notice=function(_,title,line) table.insert(notices,{title=title,line=line});return true end}
local ground={}
marker={clear=function(id) ground[id]=nil end,set=function(id,d) ground[id]=d end}
label={clear=function(k) tags[k]=nil end,set=function(k,s) tags[k]=s end}
target={add=function(t) n+=1;targets[n]=t;return n end,remove=function(id) targets[id]=nil end}
car={health=function(id) assert(id==77);return {body=0.77} end,
    fuel=function(id) return 0.52 end,plate=function() return "CITY 001" end}
map={
    location=function() return {street="Market Street"} end,
    marks=function(t) display=t end,
    waypoint=function(x,y,z) gps={id=3,x=x,y=y,z=z};return true,3 end,
    waypoint_release=function(id) if gps and gps.id==id then gps=nil end end
}
phone={available=function() return true end,
    app_add=function(k,t,_,s) assert(k=="viceguide" and t=="City Guide" and s=="a4feb6f7");tile="002200aa";return tile end,
    app_remove=function(name) removed=name end,
    capture=function(id,b) assert(id==tile);captured=b~=false;return true end,
    picture=function(_,icon) assert(string.sub(icon,1,8)=="iVBORw0K");return "sun" end,
    app_icon=function(_,key) assert(key=="sun") end,
    screen_rows=function(_,count) assert(count==1) end,
    screen_list=function(_,t) assert(#t<=11);menu=t end,
    screen_texts=function(_,t) assert(t["BF03BCA5"]=="Visit this stop") end,
    events=function() local q=inputQueue;inputQueue={};return q end,
}
