-- Full City Guide and Sunset handlers with real lobby rows and phone requests.
events.resource_started()
local function optionFor(id,label,partner)
    clock+=3.2;timers[750]()
    local view=out[id] and out[id]["sunset:street"]
    for i,row in view and view.rows or {} do
        if row.label:find(label,1,true) and row.friend==(partner or 3-id) then
            assert(not row.key and not row.stamp and #row.label<=60)
            return {ticket=view.ticket,index=i}
        end
    end
end
local list=get(1)
local key=list.locations[1].key
assert(not optionFor(1,"Share stop"))
ask(1,"route",{key=key})
local old=assert(optionFor(1,"Share stop · Local Autos"))
assert(not optionFor(1,"Share stop",3))
ask(1,"route",{key=list.locations[2].key})
rpc["sunset:pick"](1,old)
assert(not get(2).invite)
ask(1,"route",{key=key})
local first=assert(optionFor(1,"Share stop"))
rpc["sunset:pick"](1,first)
assert(out[2]["places:notice"] and not out[2]["places:route"])
assert(not optionFor(3,"Set GPS",1))
local reply=assert(optionFor(2,"Set GPS · Local Autos"))
b.pos.x+=12;rpc["sunset:pick"](2,reply);b.pos.x-=12
assert(not out[2]["places:route"])
busy=true;assert(not optionFor(2,"Set GPS"));busy=false
assert(get(2).invite=="Local Autos")
local accept=assert(optionFor(2,"Set GPS"))
rpc["sunset:pick"](2,accept);assert(out[2]["places:route"].key==key)
assert(get(1).meeting=="Local Autos" and get(2).meeting=="Local Autos")
rpc["sunset:pick"](2,accept);assert(not out[2]["places:route"])
assert(not optionFor(1,"Share stop") and not optionFor(2,"Share stop"))
ask(1,"end");ask(2,"end")
assert(not optionFor(1,"Share stop") and not optionFor(2,"Set GPS"))
print("PASS: public stop shared and accepted face-to-face through City Guide, stale route, distance, replay and crew checks")
