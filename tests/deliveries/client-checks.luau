events.resource_started()
assert(#menu.rows==5)
for _,row in menu.rows do
    events.menu_select(row.id)
    assert(exec=="coop "..row.id)
end
exec=nil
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
