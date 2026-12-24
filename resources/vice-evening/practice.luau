-- Composed from the reviewed draft, inventory and private receipt reader.
Practice={}
local function identified(p)
    return p and type(p.key)=="string" and #p.key>0 and p.id>0
end
local function finite(n) return type(n)=="number" and math.abs(n)<100000 end
local function point(p) return p and finite(p.x) and finite(p.y) and finite(p.z) end
local function foot(p)
    local v=p and p.velocity
    return identified(p) and p.zone==0 and p.car==false and point(p.pos) and point(v)
        and (not p.health or p.health>0) and v.x^2+v.y^2+v.z^2<0.16
end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
local function near(p,pt)
    return foot(p) and math.abs(p.pos.z-pt.z)<=1 and distance(p.pos,pt)<=2.5
end
local function together(p,q) return foot(q) and near(p,q.pos) end
local function key(k) return type(k)=="string" and #k==64 and k:match("^%x+$") end
Practice.foot=foot Practice.near=near Practice.together=together Practice.key=key
local function code(s)
    return type(s)=="string" and #s>=1 and #s<=64 and s:match("^[a-zA-Z0-9_%-]+$")~=nil
end
local function review() return {state="review",message="Practice record needs review. Keep the original tin."} end
local function validRun(r,n)
    if type(r)~="table" or r.id~=n or r.stop~=1 or not key(r.a) or not key(r.b) or r.a==r.b
        or (r.collector~=r.a and r.collector~=r.b) or type(r.checked)~="boolean"
        or type(r.rev)~="number" or r.rev<1 or r.rev%1~=0 then return false end
    local receiver=if r.collector==r.a then r.b else r.a
    local t=r.tin
    if r.phase=="pickup" then return t==nil and not r.completion and not r.slips end
    if type(t)~="table" or t.id~="SUN-"..n or t.owner~=(if r.phase=="carry" then r.collector else receiver)
        or not (t.place=="hand" or t.place=="shelf") then return false end
    if r.phase=="carry" or r.phase=="received" then
        return t.lunches==6 and t.rolls==2 and t.place=="hand" and not r.completion and not r.slips
            and (r.phase=="carry" or r.checked)
    end
    if not r.checked or t.lunches~=0 or r.completion~="SIX-"..n or type(r.slips)~="table"
        or (r.phase~="off" and r.phase~="done") then return false end
    local count=0
    for k,v in r.slips do
        if k~=r.a and k~=r.b then return false end
        if v~=r.completion..(if k==r.a then "-A" else "-B") then return false end
        count+=1
    end
    if count~=2 or (t.place=="shelf" and (r.phase~="off" or r.home~=r.a)) then return false end
    if r.phase=="off" then return t.rolls==2 and not r.supper end
    return (r.supper=="pool" or r.supper=="room") and (t.rolls==0 or t.rolls==1)
        and (r.sun=="bag" or (r.sun=="lamp" and r.supper=="room") or r.sun=="skip")
end
function Practice.valid(s)
    if type(s)~="table" or s.schema~=1 or type(s.runs)~="table" or type(s.count)~="number"
        or s.count<0 or s.count%1~=0 or s.count>10000 then return false end
    local live,seen={},0
    for number,r in s.runs do
        local n=tonumber(number)
        if not n or n<1 or n>s.count or n%1~=0 or tostring(n)~=number or not validRun(r,n) then return false end
        seen+=1
        if r.phase~="done" then
            if live[r.a] or live[r.b] then return false end
            live[r.a]=true live[r.b]=true
        end
    end
    return seen==s.count
end
-- Private projection. Do not serialize the other person's slip, key or address.
local function result(row,owner,order)
    local n=tonumber(order)
    if not n or not validRun(row,n) or not row.completion or (row.a~=owner and row.b~=owner)
        or not row.slips[owner] then return review() end
    return {state="confirmed",order=n,slip=row.slips[owner],tin=row.tin.id,lunches=6,
        duty=if row.collector==owner then "Collected" else "Received",practice=true}
end

function Practice.reader(io)
    -- session(slot) returns the same private object until disconnect. A new
    -- connection gets a fresh object even if both slot and owner are reused.
    local latest=setmetatable({},{__mode="k"})
    local function request(slot,verb,input)
        local session=io.session(slot)
        if not session or type(session.key)~="string" or session.key=="" then return end
        local key=session.key
        local q=nil
        local order=if verb=="status" then input else q and q.order
        if not code(order) then return io.tell(slot,review()) end
        local current=latest[session] or {}
        latest[session]=current
        if current[order] then return end
        local mark={}
        current[order]=mark
        local function live()
            return current[order]==mark and io.session(slot)==session and session.key==key
        end
        local function finish(packet)
            if not live() then return end
            current[order]=nil
            io.tell(slot,packet)
        end
        io.after(8,function() finish(review()) end)
        local reading=false
        local function read()
            if reading or not live() then return end
            reading=true
            io.read(key,order,function(row,err)
                if not live() then return end
                if err then return finish(review()) end
                finish(result(row,key,order,q))
            end)
        end
        if not pcall(read) then finish(review()) end
    end
    return function(slot,id) request(slot,"status",id) end
end
