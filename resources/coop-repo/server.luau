local M=Suncoast
local orders,membership,pending,creating,invites,joining={}, {}, {}, {}, {}, {}
local ready=false
local function key(id) local p=player(id);return p and p.key end
local function say(id,text) net.emit(id,"chat:add",{kind="system",text="Suncoast rehearsal: "..text}) end
local function connected(member)
    for _,p in players() do if p.key==member.key and p.zone==0 then return true end end
    return false
end
local function public(s,who)
    local members={}
    for _,m in s.members do table.insert(members,{name=m.name,role=m.role,connected=connected(m),ready=s.ready[m.key]==s.revision}) end
    return {id=s.id,stage=s.stage,revision=s.revision,members=members,route=s.route,simulated=true,role=M.member(s,who) and M.member(s,who).role}
end
local function announce(s,text)
    for _,p in players() do if M.member(s,p.key) then
        net.emit(p.id,"suncoast:state",public(s,p.key));if text then say(p.id,text) end
    end end
end
local function install(s)
    orders[s.id]=s
    for _,m in s.members do membership[m.key]=s.id end
end
local function persist(s,text,done)
    if pending[s.id] then return false end
    pending[s.id]=true
    db.transaction({{query="UPDATE orders SET payload=? WHERE id=?",values={json.encode(s),s.id}}},function(ok,err)
        pending[s.id]=nil
        if ok and not err then install(s);announce(s,text)
        else print("Suncoast rehearsal: state commit failed; preserve database: "..tostring(err));announce(orders[s.id],"The last change was not confirmed. Stop and ask the host to review it.");pending[s.id]=true end
        if done then done(ok==true and not err) end
    end)
    return true
end
local function review(id,s)
    say(id,"Order 001 · Two of a Kind · PAPER REHEARSAL. No spawned cars or real payments. Stage: "..s.stage..". Terms version "..s.revision..".")
    say(id,"Base $1,250 CREW; clean +$250; fast +$150; severe -$400. Equal shares, fixed at dispatch. Cancellation is free.")
    for _,m in s.members do say(id,m.name..": "..m.role..(if connected(m) then "" else " (offline)")..(if s.ready[m.key]==s.revision then " · ready" else "")) end
    if s.stage=="offer" then say(id,"Approve: /suncoast ready "..s.id.." "..s.revision..". Then leader: /suncoast dispatch.")
    elseif s.stage=="search" then say(id,"Driver lead: airport overflow, painted plane, blue Dominator ending 72. Case file: order ends 27; another sighting behind the block. /suncoast inspect a or b.")
    elseif s.stage=="identified" then say(id,"Matching paper target ends 27. Existing left-door dent, 80% body. /suncoast pickup signs the inspection.")
    elseif s.stage=="recovering" then say(id,"/suncoast route direct or boulevard. Sample return: /suncoast intake clean slow (or normal fast / severe slow). Values are simulated.")
    elseif s.receipt then
        local r=s.receipt;say(id,"SIMULATED receipt "..r.id..": base "..r.base..", condition "..r.condition..", rush "..r.rush..", total $"..r.total..".")
        for _,share in r.shares do say(id,share.name..": simulated $"..share.amount.." · "..share.status) end
    elseif s.reason then say(id,s.reason) end
end
local function create(id,members)
    local who=player(id);if not who or creating[who.key] then return end
    creating[who.key]=true
    local s=M.new(who.key,who.name)
    if members then s.members=M.copy(members);for _,m in s.members do s.ready[m.key]=nil;m.connected=connected(m) end;s.leader=who.key end
    db.insert("INSERT INTO orders(payload) VALUES(?)",{json.encode(s)},function(orderId,err)
        if not orderId or err then if key(id)==who.key then say(id,"Case creation could not be confirmed. Host review is required before another attempt.") end;return end
        creating[who.key]=nil
        s.id=orderId;install(s);announce(s,"New rehearsal ready. Review the terms. Invite up to three partners before dispatch.")
    end)
end
register_command("suncoast",function(src,args)
    if src<=0 then return print("Standalone Suncoast rehearsal: /suncoast new, invite <player>, accept, review, ready <version>, dispatch") end
    local who=player(src);if not who or not who.key then return end
    if not ready then return say(src,"The case database is loading.") end
    local verb=string.lower(args[1] or "review")
    if who.zone~=0 and verb~="review" and verb~="status" then return say(src,"Use Free Roam for rehearsal actions. Your case remains available for review.") end
    local s=membership[who.key] and orders[membership[who.key]]
    if verb=="new" or verb=="next" then
        if joining[who.key] then return say(src,"Your crew membership change is still pending.") end
        if s and s.stage~="closed" and s.stage~="cancelled" then return say(src,"An order is already active. Review or cancel it first.") end
        return create(src,if verb=="next" and s then s.members else nil)
    end
    if verb=="accept" then
        if creating[who.key] or joining[who.key] then return say(src,"Your previous crew change is pending.") end
        local invite=invites[who.key];invites[who.key]=nil
        if not invite or os.time()>invite.expires then return say(src,"No current invitation. Ask your partner to invite again.") end
        if s and s.stage~="closed" and s.stage~="cancelled" then return say(src,"Finish or cancel your existing rehearsal first.") end
        local order=orders[invite.id]
        if not order or pending[order.id] then return say(src,"That offer is busy or unavailable. Ask for another invitation.") end
        local nextState,message=M.add(order,who.key,who.name)
        if not nextState then return say(src,message) end
        joining[who.key]=order.id
        persist(nextState,message,function(ok) if ok then joining[who.key]=nil end end);return
    end
    if not s then return say(src,"Start /suncoast new, then /suncoast invite <partner name or ID>. This is a simulated case, with no money or vehicle effects.") end
    if pending[s.id] then return say(src,"Waiting for the previous case change to commit.") end
    if verb=="review" or verb=="status" then review(src,s);net.emit(src,"suncoast:state",public(s,who.key));return end
    if verb=="invite" then
        if s.stage~="offer" then return say(src,"Invite partners before dispatch.") end
        local targetName=args[2] and string.lower(table.concat(args," ",2));local target=nil
        for _,p in players() do if tostring(p.id)==targetName or string.lower(p.name)==targetName then if target then return say(src,"Use a unique player ID.") end;target=p end end
        if not target or target.key==who.key then return say(src,"Use /suncoast invite <partner name or ID>.") end
        invites[target.key]={id=s.id,expires=os.time()+60}
        say(src,"Invitation sent for this draft. Roster changes clear approvals.");say(target.id,who.name.." invited you to Order 001. Use /suncoast accept within 60 seconds.");return
    end
    local actionArgs={};for i=2,#args do table.insert(actionArgs,args[i]) end
    local nextState,message=M.act(s,who.key,verb,actionArgs,os.time())
    if not nextState then return say(src,message) end
    persist(nextState,message)
end,{help="Suncoast paper rehearsal: /suncoast new, invite, accept, review, ready <order> <version>, dispatch, inspect, pickup, route, intake, cancel, next",usage="/suncoast <action>"})
on("player_joined",function(p)
    local s=membership[p.key] and orders[membership[p.key]]
    if s and s.stage~="closed" and s.stage~="cancelled" and not pending[s.id] then
        local expired=M.tick(s,os.time());local nextState=M.connection(expired or s,p.key,true,os.time())
        if nextState then persist(nextState,"Partner rejoined. The existing case and receipt are retained.") end
    end
end)
on("player_left",function(p)
    local s=membership[p.key] and orders[membership[p.key]]
    if s and s.stage~="closed" and s.stage~="cancelled" and not pending[s.id] then local nextState=M.connection(s,p.key,false,os.time());if nextState then persist(nextState,"Partner disconnected. Agreed terms stay fixed; remaining crew may continue.") end end
end)
set_interval(1000,function()
    local online={};for _,p in players() do if p.zone==0 then online[p.key]=true end end
    for _,s in orders do if s.stage~="closed" and s.stage~="cancelled" and not pending[s.id] then
        local nextState=s
        for _,m in s.members do if m.connected~=(online[m.key]==true) then nextState=M.connection(nextState,m.key,online[m.key]==true,os.time()) end end
        local expired=M.tick(nextState,os.time())
        if expired then persist(expired,expired.reason)
        elseif nextState~=s then persist(nextState,"Crew connection state updated; agreed shares are retained.") end
    end end
end)
db.transaction({"CREATE TABLE IF NOT EXISTS orders(id INTEGER PRIMARY KEY AUTOINCREMENT,payload TEXT NOT NULL)"},function(ok,err)
    if not ok or err then return print("Suncoast rehearsal: database unavailable") end
    db.all("SELECT id,payload FROM orders ORDER BY id",function(rows,problem)
        if problem or not rows then return print("Suncoast rehearsal: stored cases could not be read; preserve database") end
        local online={};for _,p in players() do if p.zone==0 then online[p.key]=true end end
        for _,row in rows do
            local parsed,s=pcall(json.decode,row.payload)
            if not parsed or type(s)~="table" or s.schema~=1 then return print("Suncoast rehearsal: case schema needs host review") end
            s.id=row.id
            for _,m in s.members do s=M.connection(s,m.key,online[m.key]==true,os.time()) end
            install(s)
        end
        ready=true;print("Suncoast rehearsal: ready; "..#rows.." saved cases; all fees simulated")
    end)
end)
