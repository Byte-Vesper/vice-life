local M=Suncoast
local function crew(n)
    local s=M.new("a","Morgan");s.id=1
    for i=2,n do s=assert(M.add(s,string.char(96+i),"Partner "..i)) end
    return s
end
local function act(s,key,action,args,at) local result,why=M.act(s,key,action,args or {},at or 100);assert(result,why);return result end
local function launch(n)
    local s=crew(n)
    for _,m in s.members do s=act(s,m.key,"ready",{tostring(s.id),tostring(s.revision)}) end
    return act(s,"a","dispatch")
end
local s=crew(2);local oldRevision=s.revision
s=act(s,"a","ready",{tostring(s.id),tostring(oldRevision)})
s=act(s,"b","swap")
assert(next(s.ready)==nil and not M.act(s,"a","ready",{tostring(s.id),tostring(oldRevision)}),"Terms changes invalidate approvals and stale readiness")
assert(not M.act(s,"a","ready",{"999",tostring(s.revision)}),"Readiness cannot cross order IDs")
assert(not M.act(s,"a","dispatch"),"Everyone approves the current terms")
local expanded=assert(M.add(s,"c","Friend"));assert(expanded.revision>s.revision and next(expanded.ready)==nil)
s=launch(2);s=act(s,"b","inspect",{"a"});assert(s.stage=="search" and s.cleared.a)
assert(not M.act(s,"a","pickup"),"A wrong plate cannot authorize recovery")
s=act(s,"b","inspect",{"b"});s=act(s,"a","pickup");s=act(s,"a","route",{"boulevard"})
s=act(s,"b","intake",{"clean","slow"});assert(s.receipt.total==1500 and s.receipt.shares[1].amount==750 and s.receipt.shares[2].amount==750)
assert(s.receipt.credits.b["cleared wrong plate"] and s.receipt.credits.a["chose return route"])
assert(not M.act(s,"a","intake",{"clean","slow"}),"Repeated finish cannot create another receipt")
assert(s.receipt.simulated and s.receipt.id=="1:rehearsal")
for n=1,4 do for _,condition in {"clean","normal","severe"} do for _,speed in {"fast","slow"} do
    local run=launch(n);run=act(run,"a","inspect",{"b"});run=act(run,"a","pickup");run=act(run,"a","route",{"direct"});run=act(run,"a","intake",{condition,speed})
    local total=0;for _,share in run.receipt.shares do total+=share.amount;assert(share.amount%1==0) end
    assert(total==run.receipt.total and #run.receipt.shares==n)
end end end
assert(M.price(80,75,300)==1650 and M.price(80,55,301)==1250 and M.price(80,54,301)==850,"Damage and rush boundaries")
s=launch(2);s=assert(M.connection(s,"a",false,110));assert(s.leader=="b" and s.revision==2)
s=act(s,"b","inspect",{"b"});s=assert(M.connection(s,"a",true,180));assert(s.stage=="identified" and s.members[1].connected)
s=assert(M.connection(s,"a",false,200));s=assert(M.connection(s,"b",false,200));assert(not M.tick(s,289));assert(M.tick(s,290).stage=="cancelled")
s=crew(2);s=act(s,"a","ready",{tostring(s.id),tostring(s.revision)});s=assert(M.connection(s,"a",false,1));assert(s.ready.a==nil)
assert(act(launch(1),"a","cancel").stage=="cancelled")
assert(not M.act(launch(1),"outsider","cancel"),"Uninvolved players cannot act")
print("PASS: revision consent, stale inputs, wrong lead, two-player contributions, GDD receipts, duplicate finish, 24 crew/condition/time outcomes, 1–4 splits, damage boundaries, leadership, reconnect, 90-second grace, cancellation and outsider rejection")
