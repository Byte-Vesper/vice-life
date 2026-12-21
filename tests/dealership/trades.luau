local function clone(x)
    if type(x)~="table" then return x end
    local out={};for k,v in x do out[k]=clone(v) end;return out
end
local function fixture()
    local e={clock=1,handlers={},commands={},sent={},queue={},disk={},tickets={},receipts={},pending={},submitted=0,requested=0,token=0,failWrite=false,refuse=false,throwConfirm=false}
    e.people={[1]={key="first",pos={x=0,y=0}},[2]={key="second",pos={x=0,y=0}}}
    e.wallet={first=5000,second=2000};e.garages={first={{name="oldcar",model="old",paid=1001}},second={}}
    e.catalog={{name="newcar",model="new",cat="Sports",price=1000},{name="expensive",model="exp",cat="Super",price=50000}}
    e.rules={locations={{name="Live dealer",x=0,y=0}},radius=60,buy_anywhere=false}
    e.now=function()return e.clock end;e.player=function(id)return e.people[id]end
    e.on=function(name,fn)e.handlers[name]=fn end;e.print=function()end
    e.register_command=function(name,fn)e.commands[name]=fn end
    e.random={token=function()e.token+=1;return "opaque-"..e.token end}
    e.net={on=e.on,emit=function(id,name,data)table.insert(e.sent,{id=id,name=name,data=clone(data)})end}
    e.db={transaction=function(batch,cb)
        table.insert(e.queue,function()
            if e.failWrite then cb(false,"fixture failure");return end
            for _,s in batch do
                if type(s)=="table" and string.find(s.query,"INSERT INTO",1,true) then
                    local v=s.values;e.disk[v[1]]={owner=v[1],ticket=v[2],action=v[3],name=v[4],amount=v[5],phase="pending"}
                elseif type(s)=="table" and string.find(s.query,"UPDATE showroom_trades",1,true) then
                    local v=s.values;assert(e.disk[v[1]].ticket==v[2]);e.disk[v[1]].phase="committed"
                elseif type(s)=="table" and string.find(s.query,"DELETE FROM",1,true) then e.disk[s.values[1]]=nil end
            end
            cb(true)
        end)
    end,all=function(_,_,cb)local rows={};for _,r in e.disk do table.insert(rows,clone(r))end;cb(rows)end}
    e.flush=function()while #e.queue>0 do table.remove(e.queue,1)()end end
    e.call=function(resource,verb,id,a,b)
        assert(resource=="online");assert(verb~="charge" and verb~="pay","Never manipulate the wallet separately")
        if e.unavailable then return nil,"unavailable" end
        if verb=="dealer_catalog" then return clone(e.catalog) end
        if verb=="dealer_rules" then return clone(e.rules) end
        local p=e.people[id];if not p then return nil,"unavailable" end;local key=p.key
        if verb=="balance" then return e.wallet[key] end
        if verb=="garage_cars" then return clone(e.garages[key]) end
        if verb=="garage_request" then
            e.requested+=1;local ticket="private-ticket-"..e.requested
            e.tickets[ticket]={key=key,action=a,name=b};return ticket
        end
        if verb=="garage_result" then
            if e.receipts[key]==a then return "committed" end
            if e.pending[key] and e.pending[key].ticket==a then return "pending" end
            return nil,"unknown"
        end
        if verb=="garage_confirm" then
            if e.throwConfirm then error("fixture transport failure") end
            if e.refuse then return nil,"fixture refusal" end
            if e.receipts[key]==a then return "committed" end
            if e.pending[key] then return "pending" end
            local t=e.tickets[a];assert(t and t.key==key)
            assert(e.disk[key] and e.disk[key].ticket==a,"The private ticket must be durably recorded BEFORE confirmation")
            e.submitted+=1;e.pending[key]={ticket=a,action=t.action,name=t.name};return "pending"
        end
        error("Unexpected Online call "..verb)
    end
    e.settle=function(key)
        local t=assert(e.pending[key]);local garage=e.garages[key]
        if t.action=="buy" then
            local c;for _,v in e.catalog do if v.name==t.name then c=v end end
            e.wallet[key]-=c.price;table.insert(garage,{name=c.name,model=c.model,paid=c.price})
        else
            for i,c in garage do if c.name==t.name then e.wallet[key]+=math.floor(c.paid/2);table.remove(garage,i);break end end
        end
        e.receipts[key]=t.ticket;e.pending[key]=nil
    end
    e.fire=function(name,id,data)e.clock+=1;e.handlers["dealership:"..name](id,data)end
    e.last=function(name,id)for i=#e.sent,1,-1 do local v=e.sent[i];if v.name=="dealership:"..name and v.id==id then return v.data end end end
    e.quote=function(id,action,name)
        e.fire("quote",id,{action=action,name=name,request=17,session=1,id=999,price=1})
        return e.last("quote",id)
    end
    e.confirm=function(id,q)e.fire("confirm",id,{quote=q.quote.id,price=0,id=999})end
    e.tick=function()e.clock+=3;e.handlers.tick()end
    return setmetatable(e,{__index=getfenv()})
end
local function start(e) loadServer(e);e.flush();return e end
-- Exercise the real per-player throttle with consecutive menu selections.
do
    local e=start(fixture())
    local q=e.quote(1,"buy","newcar")
    assert(q.quote.seconds==30)
    local nextOffer={action="sell",name="oldcar",request=18,session=1}
    local seen=#e.sent
    e.handlers["dealership:quote"](1,nextOffer)
    assert(#e.sent==seen,"Rapid quote gets no server reply")
    e.clock+=0.65
    e.handlers["dealership:quote"](1,nextOffer)
    local sale=e.last("quote",1)
    assert(sale.request==18 and sale.quote.name=="oldcar" and sale.quote.id~=q.quote.id)
    e.clock+=sale.quote.seconds
    e.handlers["dealership:confirm"](1,{quote=sale.quote.id})
    assert(e.requested==0 and e.submitted==0 and e.wallet.first==5000)
    print("PASS: showroom throttle reproduced, delayed replacement accepted, exact deadline blocks trade")
end
local function noTicket(x)
    if type(x)=="table" then for k,v in x do assert(k~="ticket" and k~="owner");noTicket(v) end
    elseif type(x)=="string" then assert(not string.find(x,"private-ticket",1,true),"Tickets leaked to the client") end
end
do
    local e=start(fixture());e.fire("open",1);e.fire("open",2)
    assert(e.last("catalog",1).cash==5000 and e.last("catalog",2).cash==2000)
    assert(e.last("catalog",1).cars[1].price==1000 and e.last("catalog",1).dealer=="Live dealer")
    assert(e.last("catalog",1).owned[1].price==500)
    local q=e.quote(1,"buy","newcar");assert(q.quote.amount==1000 and e.requested==0)
    e.confirm(1,q);assert(e.submitted==0 and e.wallet.first==5000,"A browser confirmation must wait for the local durable write")
    e.confirm(1,q);assert(e.requested==1);e.flush();assert(e.submitted==1)
    assert(e.last("catalog",1).trade.status=="pending" and #e.garages.first==1)
    e.confirm(1,q);assert(e.submitted==1 and e.requested==1)
    e.settle("first");e.tick();assert(e.last("catalog",1).trade.status=="pending");e.flush()
    assert(e.last("catalog",1).trade.status=="committed" and e.wallet.first==4000 and #e.garages.first==2)
    assert(e.wallet.second==2000 and #e.garages.second==0)
    for _,message in e.sent do noTicket(message.data) end
    e.people[1].pos.x=10000
    local sale=e.quote(1,"sell","oldcar");assert(sale.quote.amount==500,"Odd-price resale rounds down; selling works away from a dealer")
    e.confirm(1,sale);e.flush();e.settle("first");e.tick();e.flush()
    assert(e.wallet.first==4500 and #e.garages.first==1)
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar")
    e.catalog[1].price=1500;e.confirm(1,q);assert(e.requested==0 and e.submitted==0)
    q=e.quote(1,"buy","newcar");e.clock+=31;e.confirm(1,q);assert(e.requested==0)
    e.people[1].pos.x=61;assert(e.quote(1,"buy","newcar").error)
    e.people[1].pos.x=60;assert(e.quote(1,"buy","newcar").quote)
    assert(e.quote(1,"sell","newcar").error,"Cannot sell someone else's or an unowned car")
    assert(e.quote(1,"buy","expensive").error)
    for i=2,10 do table.insert(e.garages.first,{name="extra"..i,paid=10})end
    assert(e.quote(1,"buy","newcar").error)
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q)
    e.catalog[1].price=2000;e.flush();assert(e.submitted==0 and not e.disk.first,"Recheck price after waiting for local storage")
    q=e.quote(1,"buy","newcar");e.confirm(1,q)
    e.handlers.player_left({id=1});e.people[1]=nil;e.people[3]={key="first",pos={x=0,y=0}}
    e.flush();assert(e.submitted==0 and not e.disk.first,"Never submit a departed session's consent")
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q);e.flush()
    loadServer(e);e.flush();e.fire("open",1);assert(e.last("catalog",1).trade.status=="pending")
    assert(e.quote(1,"buy","newcar").error and e.requested==1)
    e.settle("first");loadServer(e);e.flush();e.fire("open",1);e.flush()
    assert(e.last("catalog",1).trade.status=="committed" and e.submitted==1)
    e.flush();e.receipts.first="a-later-external-trade";loadServer(e);e.flush();e.fire("open",1)
    assert(e.last("catalog",1).trade.status=="committed","A later external receipt cannot erase our durable confirmed outcome")
    e.disk.first.phase="pending";e.receipts.first=nil;loadServer(e);e.flush();e.fire("open",1)
    assert(e.last("catalog",1).trade.status=="review")
    assert(e.quote(1,"sell","newcar").error and e.requested==1,"Unknown receipts need review, never a fresh ticket")
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q);e.failWrite=true;e.flush()
    assert(e.submitted==0 and e.wallet.first==5000)
    assert(e.quote(2,"buy","newcar").error,"Storage failure pauses trading")
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q);e.refuse=true;e.flush()
    assert(e.submitted==0 and not e.disk.first)
    e.refuse=false;assert(e.quote(1,"buy","newcar").quote)
    e.unavailable=true;e.fire("open",1);assert(e.last("catalog",1).error)
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q);e.throwConfirm=true;e.flush()
    assert(e.last("catalog",1).trade.status=="review" and e.disk.first)
    assert(e.quote(1,"buy","newcar").error and e.requested==1)
    e.commands.showroomreview(1,{"1","clear"});e.flush();assert(e.disk.first,"Players cannot clear a trade")
    e.commands.showroomreview(0,{"1","clear"});e.flush();assert(not e.disk.first and e.wallet.first==5000)
end
do
    local e=start(fixture());local a=e.quote(1,"buy","newcar");local b=e.quote(2,"buy","newcar")
    e.confirm(1,a);e.confirm(2,b);e.flush();assert(e.submitted==2)
    e.commands.showroomreview(0,{"1","clear"});e.flush();assert(e.disk.first,"Cannot clear a pending trade")
    e.settle("first");e.settle("second");e.tick();e.flush()
    assert(e.wallet.first==4000 and e.wallet.second==1000 and #e.garages.first==2 and #e.garages.second==1)
    assert(e.disk.first.phase=="committed" and e.disk.second.phase=="committed")
end
do
    local e=start(fixture());local q=e.quote(1,"buy","newcar");e.confirm(1,q)
    e.handlers.player_left({id=1});e.people[1]={key="first",pos={x=0,y=0}}
    e.flush();assert(e.submitted==0,"Reusing the same player ID and owner cannot revive departed consent")
end
print("PASS: live catalog, authoritative prices, durable submission, pending/committed receipts, duplicate clicks, owner isolation, resale, eligibility, expiry, storage failure, disconnect, restart and unknown outcomes")
