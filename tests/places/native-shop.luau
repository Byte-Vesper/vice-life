events.resource_started()
local spot={x=12,y=19,z=3,door=true,kind="style",key="s",name="Stop"}
receivers["places:near"]({shop=spot})
local function match(labelText)
    for i,t in targets do if t.label==labelText then return i end end
end
local function pulse(x,z)
    receivers["sixm:robbery"]("site",2,x,19,z,{{"hash",12,19,z,1}},22,{})
end
local function menu()
    receivers["sunset:street"]({ticket="a",rows={{friend=2,label="Invite to bowl"}}})
end
receivers["places:counter"]({key="m",x=12,y=19,z=3})
local carAction=assert(match("Find this model in the showroom"))
local shared={kind="car",car=77}
assert(events.target_check(carAction,shared) and not events.target_check(carAction,{kind="car"}))
local coffee=match("Take two coffees · Free");assert(coffee)
events.target_selected(coffee,{kind="zone"});assert(last().action=="coffee")
menu()
local friend=match("Invite to bowl");assert(friend)
assert(not events.target_check(friend,{kind="player",player=3}))
assert(events.target_check(friend,{kind="player",player=2}))
events.target_selected(friend,{kind="player",player=2});assert(last().index==1 and last().ticket=="a")
menu()
pulse(240,3);pulse(12,14);assert(tags.counter and match("Invite to bowl"))
receivers["sixm:robbery"]("start",2,12,19,3,{},22,{})
assert(not StreetView.muted())
receivers["places:open"]({kind="style",key="s"})
local before=#requests
pulse(12,3);advance()
assert(not events.target_check(carAction,shared))
assert(StreetView.muted() and not tags.counter and not match("Invite to bowl") and not match("Take two coffees · Free"))
events.target_selected(coffee,{kind="zone"})
receivers["places:open"]({kind="dealer"});menu();advance(2)
assert(not match("Invite to bowl") and #requests==before and #ran==0)
cmds.shopcheck();assert(notices[#notices].line:find("Shared changes 1"))
pulse(12,3);advance(4.75);assert(StreetView.muted())
advance(0.5)
assert(not StreetView.muted() and tags.counter and match("Take two coffees · Free") and #ran==0)
menu();advance(6);assert(not match("Invite to bowl"))
receivers["places:counter"](false);assert(not match("Take two coffees · Free"))
events.target_selected(carAction,shared);local seq=last().seq
assert(last().action=="model" and last().object==77)
receivers["places:model"]({object=79,seq=seq,name="other"});advance();assert(#ran==0)
receivers["places:model"]({object=77,seq=seq,name="test;unsafe"});advance();assert(#ran==0)
events.target_selected(carAction,shared);seq=last().seq
advance(3.5);receivers["places:model"]({object=77,seq=seq,name="old"});advance();assert(#ran==0)
events.target_selected(carAction,shared);seq=last().seq
receivers["places:model"]({object=77,seq=seq,name="dominator"})
advance();assert(ran[1]=="showroom dominator")
receivers["places:model"]({object=77,seq=seq,name="dominator"});advance();assert(#ran==1)
events.resource_stopping();assert(next(targets)==nil)
print("PASS: read-only shop signals, unrelated room height, quiet prompts, automatic restoration, stale world actions and no game event writes")
