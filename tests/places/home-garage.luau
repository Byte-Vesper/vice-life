local tracked={}
function objects() return tracked end
events.resource_started();room()
local function list() return ask(1,"garage")["places:garage"] end
local function issue(t) return ask(1,"retrieve",{ticket=t,slot=1,name="injected"})["places:retrieve"] end
assert(not list().ticket)
a.car={driver=true,object=400};use(1,"park");a.car=false
assert(not ask(2,"garage")["places:garage"].ticket)
local t=list().ticket;assert(t and not issue(t))
b.pos.x+=40;c.pos.x+=40
b.car={driver=true};assert(not issue(list().ticket));b.car=false
tracked={carOne};carOne.riders=1;carOne.occupants={{player=2}};carOne.pos.x+=25;assert(not issue(list().ticket))
carOne.riders=0;carOne.occupants={};carOne.pos.x=50;assert(not issue(list().ticket));tracked={}
t=list().ticket;clock+=32;assert(not issue(t))
t=list().ticket;a.pos.x+=7;assert(not issue(t));a.pos.x-=7
t=list().ticket;offline=true;assert(not issue(t));offline=false
t=list().ticket;local issued=issue(t);assert(issued and issued.name=="coupe1" and not issue(t))
assert(not issue(list().ticket))
validate()
print("PASS: Garage confirms only a current owned car at a clear private home bay, once")
