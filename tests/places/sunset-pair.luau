local decline
take(1,"inviteLane","2");decline=plan(2,"decline")
assert(view(3).phase=="lobby" and not option(view(3),"accept"))
fire(2,decline);assert(not option(view(2),"accept"))
take(1,"inviteLane","2");local old=plan(2,"accept");clock+=61;fire(2,old)
assert(not next(dbState.games))
local pickFriend=plan(1,"inviteLane","2");b.key="new";fire(1,pickFriend);assert(not option(view(2),"accept"));b.key="fixture-2"
local v=pair();local id=v.session
assert(v.spare and not v.open and not v.mine and v.role=="spare" and view(1).open and not view(1).spare)
local safe={phase=true,actions=true,title=true,lines=true,session=true,revision=true,venue=true,round=true,score=true,friend=true,frames=true,frame=true,ball=true,pins=true,mine=true,role=true,spare=true,message=true,request_id=true,notice=true}
for k in v do assert(safe[k],"Unexpected private field "..k) end
local wrong=plan(1,"roll","left")
fire(2,wrong);fire(3,wrong);assert(view(1).score==0 and view(3).phase=="lobby")
local hacked=cp(wrong);hacked.score=999;fire(1,hacked);assert(view(1).revision==1)
take(2,"point","right");assert(view(1).pointer=="right covers 3 6 9 10" and not view(1).spare)
local first=plan(1,"roll","left")
holdWrite=true;fire(1,first);fire(1,first);assert(view(1).score==0)
holdWrite=false;commit();assert(view(2).mine and view(2).score==7)
local reply=fire(1,first);assert(reply.score==7 and reply.notice:find("7 down"))
first.choice="middle";assert(fire(1,first).notice:find("already used"))
take(2,"roll","right");assert(view(2).frame==2 and view(2).open and view(2).mine)
take(2,"roll","middle");take(1,"roll","middle")
take(1,"roll","right")
local final=plan(2,"roll","left");fire(2,final);fire(2,final)
assert(view(2).score==30 and view(1).phase=="pier" and entries(dbState.records)==1 and dbState.records[id.."1"]==30)
take(1,"again");assert(view(2).phase=="pier");take(2,"again")
assert(view(2).mine and view(2).score==0 and view(1).round==2)
local prev=plan(2,"roll","left");local pass=cp(prev);pass.action="pass";pass.choice=""
fire(2,pass);fire(2,prev)
assert(view(1).mine and view(1).open and not option(view(1),"pass") and view(1).score==0)
take(1,"roll","middle");take(2,"roll","right");assert(view(1).score==9)
take(2,"leave");assert(view(1).grace==nil and view(1).role=="both" and view(2).phase=="lobby")
fire(2,final);assert(not view(2).score)
print("PASS: Sunset invitation scope, separate clues, one writer, intentional pointer, handoff, unique 30, rematch and leave")
