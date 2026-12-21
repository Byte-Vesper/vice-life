events.resource_started()
assert(#menu.rows==7 and sent[1].name=="coop:directory")
sent={}
for _,row in menu.rows do
    events.menu_select(row.id)
    if row.id=="delivery_board" then assert(focus and sent[1].name=="coop:desk")
    elseif row.id=="parts_yard" then assert(exec=="yard") else assert(exec=="coop "..row.id) end
end
exec=nil
events.menu_select("board");assert(#sent==1,"Ignore Suncoast board row")
events.menu_select("invite 2")
assert(exec==nil)
remote["coop:route"]({x=12,y=31,z=4,label="Meet at pickup"})
assert(marks[1].x==12 and marks[1].y==31 and notice)
remote["coop:route"](nil)
assert(marks==nil)
remote["coop:route"]({x=1,y=2,z=3,label="Return"})
events.resource_stopped()
assert(marks==nil)
print("PASS: delivery menu allowlist, shared route and marker cleanup")

assert(not focus)
callbacks.deliveries()
local open=sent[#sent].data
assert(focus and open.session==2)
local reply
local function answer(t) reply=t.ok end
callbacks.desk({session=1,action="start",stamp=10},answer);assert(not reply)
callbacks.desk({session=2,action="review",stamp=10},answer);assert(not reply)
callbacks.desk({session=2,action="invite_3",stamp=10},answer);assert(reply and sent[#sent].data.action=="invite_3")
remote["coop:sheet"]({seq=1,session=2});assert(opened[#opened].type=="courier-open")
remote["coop:sheet"]({seq=2,session=2});assert(opened[#opened].type=="courier-state")
callbacks.close({session=2},answer);assert(not focus)
events.menu_select("delivery_board");events.nui_unloaded();assert(not focus)
print("PASS: delivery overlay focus, command allowlist, session and response order")

local placed,released=0,{}
map.waypoint=function() placed+=1;return true,placed end
map.waypoint_release=function(id) table.insert(released,id) end
callbacks.deliveries()
remote["coop:route"]({x=0,y=0,z=1,label="Collect"})
assert(not focus and placed==1)
remote["coop:progress"]({stage="pickup"})
assert(opened[#opened].type=="courier-hud")
remote["coop:pin"]()
remote["coop:route"]({x=1000,y=0,z=1,label="Deliver"})
remote["coop:route"](nil)
remote["coop:progress"]({stage="delivery"})
assert(placed==3 and table.concat(released,",")=="1,2,3" and opened[#opened].type=="courier-clear")
remote["coop:result"]({state="submitted"})
assert(opened[#opened].type=="courier-result")
local blip,played,ended=nil,0,0
marker={set=function(id,pt) assert(id=="parts");blip=pt end,clear=function(id) assert(id=="parts");blip=nil end}
anim={play=function(dict,clip,settings) assert(settings.mode=="once" and settings.cancel_on_move and settings.duration<=1000);played+=1 end,
    stop=function(_,dict,clip) assert(dict=="mp_common" and clip=="givetake1_a");ended+=1 end}
remote["coop:yard"]({x=-1660,y=-2191,z=8,label="Suncoast",open=true,pin=true})
assert(placed==4 and not focus and marks[1].listed and not blip)
remote["coop:route"]({x=-1657,y=-2191,z=8,label="Bag",ground=true})
assert(#marks==1 and marks[1].label=="Bag" and blip and blip.z==8)
remote["coop:gesture"]();assert(played==1)
remote["coop:route"]({x=-1110,y=-1295,z=5,label="Tequesta"})
assert(#marks==2 and not blip,"No ground marker at an unverified height")
remote["coop:yard"]({x=-1660,y=-2191,z=8,label="Suncoast",open=true,pin=true})
assert(placed==6,"Directory update cannot steal an active route pin")
remote["coop:route"](nil);assert(#marks==1 and marks[1].listed)
remote["coop:recovery"]();assert(exec=="recovery")
events.resource_stopping()
assert(not marks and not focus and not blip and ended==1 and released[#released]==6)
print("PASS: site GPS, bag marker, site refresh, role gesture and owned route clean-up")