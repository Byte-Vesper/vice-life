local latest,notice={},{}
local earlier=net.emit
net.emit=function(id,event,data)
    if event=="coop:mobileSheet" then latest[id]=data end
    if event=="coop:cue" then notice[id]=data end
    earlier(id,event,data)
end
local seq=0
local function read(id,act,stamp,session)
    clock+=1;seq+=1
    deskEvents["coop:mobile"](id,{seq=seq,session=session or 4,action=act,stamp=stamp or (latest[id] and latest[id].stamp)})
    local s=latest[id]
    assert(s.seq==seq and not s.key)
    for _,p in s.people do assert(not p.key) end
    return s
end
openSite()
local start=read(1)
assert(start.wallet==100 and not start.receipt and latest[2]==nil)
read(1,"invite_2",start.stamp,9);assert(not read(2).invite)
local stale=read(1)
people[2].key="another"
read(1,"invite_2",stale.stamp);assert(not read(2).invite)
people[2].key="riley"
read(1);read(1,"invite_2")
assert(notice[2].title=="Morgan invited you" and read(2).invite.name=="Morgan")
local stored=latest[2].stamp
people[1].zone=2;assert(not read(2,"accept",stored).partner)
people[1].zone=0
local fresh=read(2)
assert(fresh.invite)
read(2,"accept")
assert(read(1).partner=="Riley" and read(2).partner=="Morgan")
assert(not read(1,"start").job and not read(1,"leave").job and latest[1].partner=="Riley")
greet(1)
assert(read(1).job.role=="Driver" and read(2).job.role=="Runner")
assert(read(1,"cancel").job and read(2,"claim").job)
take()
people[2].car={driver=false,object=504};wait(1)
assert(read(2).job.recover and read(1).job.recover)
walk(2,spot(vehicle.pos,-2));wait(1);assert(not read(2).job.recover)
loadBag();arrive()
local n,pt=unloadBag()
walk(2,spot(pt,0,0,22));handlers.npc_interact(2,n)
local mine,theirs=read(1),read(2)
assert(mine.receipt.parts==1 and mine.receipt.state=="submitted" and mine.wallet==356 and theirs.wallet==506)
assert(not read(3).receipt and latest[3].wallet==50)
read(2,"claim");assert(#payments==2)
print("PASS: phone invites bind both identities, reject stale sessions and wrong zones, expose only own receipt and balance")