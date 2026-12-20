-- The human walkthrough from 20 December, using fake identities and a virtual clock.
local M=Suncoast
local function action(s,key,verb,args,time)
    local nextState,why=M.act(s,key,verb,args or {},time or 100)
    assert(nextState,why);return nextState
end
local function approved(id)
    local s=M.new("morgan","Morgan");s.id=id;s=assert(M.add(s,"riley","Riley"))
    for _,m in s.members do s=action(s,m.key,"ready",{tostring(id),tostring(s.revision)}) end
    return s
end
local s=approved(10)
s=action(s,"morgan","swap");assert(next(s.ready)==nil)
assert(not M.act(s,"morgan","dispatch",{},100),"Role swap clears approvals")
for _,m in s.members do s=action(s,m.key,"ready",{"10",tostring(s.revision)}) end
s=assert(M.connection(s,"morgan",false,101));assert(s.leader=="riley")
assert(not M.act(s,"riley","dispatch",{},102),"Offline crew cannot dispatch an offer")
s=assert(M.connection(s,"morgan",true,103));s=action(s,"morgan","ready",{"10",tostring(s.revision)})
s=action(s,"riley","dispatch");s=assert(M.connection(s,"morgan",false,104))
for _,a in {{"inspect","a"},{"inspect","b"},{"pickup"},{"route","boulevard"}} do
    local args={};for i=2,#a do table.insert(args,a[i]) end
    s=action(s,"riley",a[1],args,105)
end
s=assert(M.connection(s,"morgan",true,106));assert(s.stage=="recovering" and #s.members==2)
s=action(s,"morgan","intake",{"clean","slow"},107)
assert(s.receipt.total==1500 and s.receipt.shares[1].amount==750 and s.receipt.shares[2].amount==750)
for _,share in s.receipt.shares do assert(share.status=="simulated") end
assert(not M.act(s,"riley","intake",{"clean","slow"},108))
s=approved(11);s=action(s,"riley","cancel");assert(s.stage=="cancelled" and not s.receipt)
s=approved(12);s=assert(M.connection(s,"morgan",false,200));s=assert(M.connection(s,"riley",false,205))
assert(not M.tick(s,294),"Grace starts when the LAST participant leaves")
assert(M.tick(s,295).stage=="cancelled" and not M.tick(s,295).receipt)
print("PASS: human walkthrough regression: prior approvals cleared, present-crew dispatch, leader transfer, mid-case rejoin, both contributions, duplicate, cancellation and last-player 90-second grace")
