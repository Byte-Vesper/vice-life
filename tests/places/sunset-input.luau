local v={request_id=string.rep("1",32),session="x",revision=5,phase="lane",score=7,title="Sunset Doubles",frame=1,ball=2,
    pins={3,6,10},lines={},message="Your throw",role="spare",spare={left={2,4,7,8},middle={1,5,8,9},right={3,6,9,10}},
    actions={{label="Roll right",action="roll",choice="right"},{label="Pass",action="pass",choice=""}}}
local function selectRow(prefix)
    for i,label in menu do if label:find(prefix,1,true)==1 then pick(i-1,true);return true end end
    error("Missing phone row "..prefix)
end
local function push() receivers["sunset:view"](v) end
events.resource_started();advance();launch()
reply("directory",{locations={},services={},paired=true})
selectRow("Sunset");assert(last().event=="sunset:read")
push();assert(menu[1]:find("Frame 1") and menu[6]:find("3 6 9 10"))
selectRow("Roll right");assert(last().event=="sunset:move" and last().expected_revision==5)
local count=#requests;selectRow("Roll right");assert(#requests==count)
local ordinaryView=v
v={request_id=string.rep("3",32),session="x",revision=5,phase="club",panel="bonus",title="The One Pin Club",number=5,lines={},message="Call the pin",actions={{label="Point to pin 5",action="clubPoint",choice=""}}}
push();assert(menu[2]:find("Pin 5"));selectRow("Point to pin 5");assert(last().action=="clubPoint")
v.number=nil;v.request_id=string.rep("4",32);v.spare={left={2,4,7,8},middle={1,5,8,9},right={3,6,9,10}}
v.actions={{label="Roll middle",action="clubRoll",choice="middle"}};push();selectRow("Roll middle");assert(last().action=="clubRoll")
v=ordinaryView
print("PASS: Club caller pin and separate return on phone controls")
closePhone();assert(last().event=="sunset:away" and not focus)
cmds.sunset(0,{});push();assert(focus and screen.type=="view")
local function press(index,stamp)
    local ok
    callbacks.sunsetAct({index=index,ticket=stamp},function(t) ok=t.ok end)
    return ok
end
assert(not press(1,"stale") and press(1,v.request_id) and not press(1,v.request_id))
receivers["sunset:route"]({x=4,y=8,z=2});assert(gps.id==3)
gps={id=7,x=9};callbacks.sunsetClose({},function() end);assert(not focus and screen.type=="hide" and gps.id==7)
push();assert(not focus)
hasNui=false;cmds.sunset(0,{});push();assert(not focus)
local actionID
for _,row in pages do
    assert(#row.label<=80 and #row.id<=48)
    if row.label=="Roll right" then actionID=row.id end
end
assert(actionID);events.menu_select(actionID);assert(last().choice=="right")
v.request_id=string.rep("2",32);push();count=#requests;events.menu_select(actionID);assert(#requests==count)
cmds.sunset(0,{"1"});assert(last().request_id==v.request_id)
receivers["sunset:close"]({});assert(not focus and #pages==2)
hasNui=true;cmds.sunset(0,{});push();focus=false;advance();assert(screen.type=="hide")
events.resource_stopping();assert(not focus and gps.id==7)
print("PASS: Sunset City Guide, F3, keyboard, no NUI, delayed/repeated input, focus loss and manual GPS ownership")
