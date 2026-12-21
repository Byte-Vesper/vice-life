-- Test the real server adapter with independent clients and a third bystander.
spawnFail=false;clock=900
people[1]=foot(1,"a","Morgan",0);people[2]=foot(2,"b","Riley",30)
local sendRequest=requests["suncoast:request"]
local function step(t) clock+=t;interval() end
local function sendTest(id,verb,stamp)
    clock+=0.25
    sendRequest(id,verb,stamp or (boards[id] and boards[id].stamp))
    return boards[id]
end
local function has(id,verb)
    for _,v in boards[id].actions do if v.id==verb then return true end end
    return false
end
local function press(id,verb)
    assert(has(id,verb),boards[id].phase.." has no "..verb)
    return sendTest(id,verb)
end
local function invite()
    for _,v in boards[1].actions do
        if v.label=="Invite Riley" then press(1,v.id);assert(boards[2].inviter==1);press(2,"accept");return end
    end
    error("no invitation")
end
local function checkPublic(s)
    for k,v in s do
        assert(k~="key" and k~="host" and k~="lot" and k~="wallet" and k~="playerKey")
        if type(v)=="table" then checkPublic(v) end
    end
end
local function park(driver)
    local car=world[42];car.riders=1;car.pos.x=30
    people[driver].pos.x=30;people[driver].car={object=42,driver=true}
    for _=1,5 do step(1) end
    assert(boards[1].phase=="returned")
    people[driver].car=false;car.riders=0
    for _=1,4 do step(1) end
    local token=boards[1].stamp
    press(1,"release")
    assert(boards[1].phase=="complete" and not world[42])
    sendTest(1,"release",token)
end
for id=1,3 do sendTest(id,"view") end
local first=boards[1].stamp
press(1,"other")
assert(boards[1].order==2 and boards[2].order==1 and not field.run)
sendTest(1,"solo",first);assert(not field.run,"Stale offer should not reserve a car")
press(1,"other");invite();press(1,"target");people[1].pos.x=30;press(1,"bay")
press(1,"ready");press(2,"ready")
local old=boards[1].stamp
press(2,"switch")
assert(boards[1].order==2 and boards[2].order==2 and next(field.run.ready)==nil)
sendTest(1,"dispatch",old);assert(not field.run.object)
press(1,"swap");press(1,"ready");press(2,"ready");press(1,"dispatch")
assert(boards[2].role=="driver" and not has(1,"photo") and not has(2,"hint"))
step(105);assert(field.run.job.hints==0)
people[1].pos.x=4;press(1,"inspect")
local sticker=boards[2].sticker
assert(boards[1].phase=="favor" and boards[1].sticker==sticker)
sendTest(2,"pickup");assert(not field.run.holding and not field.run.job.picked)
sendTest(3,sticker,boards[1].stamp);assert(not field.run.job.box and not boards[3].sticker)
press(2,"door");assert(not field.run.job.dent,"Must be beside the assigned car")
people[2].pos.x=5;world[42].riders=1;press(1,sticker);assert(not field.run.job.box)
world[42].riders=0
press(1,if sticker=="rocket" then "turtle" else "rocket");press(2,"bumper")
assert(not field.run.job.box and not field.run.job.dent)
local same=boards[2].stamp
press(1,sticker);assert(boards[2].box=="Morgan" and not has(1,sticker))
sendTest(2,sticker,same);assert(field.run.job.box=="Morgan" and not field.run.job.picked)
step(370);assert(not boards[2].elapsed and field.run.job.hints==0)
sendTest(2,"door",same);assert(boards[1].phase=="identified" and has(2,"pickup"))
press(2,"pickup");assert(boards[1].elapsed==0)
press(1,"intakedesk");assert(not field.run.job.desk)
people[1].pos.x=30;press(1,"intakedesk");assert(field.run.job.desk and not has(2,"intakedesk"))
press(1,"direct");park(2)
local slip=boards[2].receipt
assert(slip.id==1 and slip.order==2 and slip.favor and slip.rush==150 and slip.total==1400)
assert(table.find(slip.shares[1].credits,"Returned the lunch box") and table.find(slip.shares[1].credits,"Opened the intake sheet"))
assert(table.find(slip.shares[2].credits,"Recorded the old door dent") and table.find(slip.shares[2].credits,"Delivered the Dominator"))
assert(boards[1].drawing==1 and boards[2].drawing==1 and inserts==1)
press(2,"locker");checkPublic(boards[2]);assert(#boards[2].history==1)
sendTest(3,"view");press(3,"locker");assert(#boards[3].history==0 and not boards[3].drawing and not boards[3].receipt)
press(1,"desk")
-- Replay solo in reverse order. The keepsake points to the first signed favor.
press(1,"solo");press(1,"reuse");press(1,"ready");press(1,"dispatch")
people[1].pos.x=4;press(1,"inspect");press(1,"door")
assert(boards[1].sticker~=sticker and boards[1].dent=="Morgan")
press(1,boards[1].sticker);press(1,"pickup");park(1)
assert(inserts==2 and boards[1].drawing==1 and boards[1].returns==2 and boards[1].receipt.shares[1].amount==1400)
assert(boards[2].returns==1 and #boards[2].history==1)
-- More than two pages of legacy slips, from a different crew. Old order has no order field.
for id=3,69 do
    local rec=Suncoast.copy(persisted[1].payload)
    rec.order=nil;rec.favor=nil;rec.host="c";rec.shares[1].key="c";rec.shares[1].name="Other"
    table.insert(persisted,1,{id=id,payload=rec})
end
print("PASS: Lunch Box pair and solo, separate browsing, revised consent, stale and simultaneous actions, wrong answers, proximity, delayed clock, intake, duplicate release and one keepsake")
