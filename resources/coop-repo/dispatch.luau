-- Trial company standing and the two-witness call. No car, database or money APIs here.
SuncoastDispatch={}
local D=SuncoastDispatch
local ranks={{0,"Rookie"},{500,"Contractor"},{1500,"Specialist"},{3500,"Professional"},{7500,"Elite"}}
function D.badge(points)
    for i=#ranks,1,-1 do
        local rank=ranks[i]
        if points>=rank[1] then
            local nextRank=ranks[i+1]
            return {points=points,rank=rank[2],floor=rank[1],nextRank=nextRank and nextRank[2],goal=nextRank and nextRank[1]}
        end
    end
end
function D.award(order,points)
    if order==6 then
        if points>=7500 then return 0 end -- Elite earns a commendation.
        order=5 -- Guests earn the award for their own tier.
    end
    if order==5 and points>=3500 then return 500 end
    if (order==4 or order==5) and points>=1500 then return 400 end
    return if (order==3 or order==4 or order==5) and points>=500 then 250 else 125
end

-- Fictional case material. Never query a personal, traffic or mission car.
local files={
    {order="14 May",paid="16 May",other="11 May",plate="KJ 418",lookalike="KJ 481",newer=2,match=1},
    {order="29 June",paid="01 July",other="28 June",plate="TS 703",lookalike="TS 730",newer=1,match=2},
    {order="31 August",paid="02 September",other="30 August",plate="NM 216",lookalike="MN 216",newer=2,match=2},
    {order="03 October",paid="05 October",other="02 October",plate="AV 595",lookalike="AV 559",newer=1,match=1},
}
function D.begin(r,now,previous)
    local j=r.job
    j.started=now
    j.file=(previous % #files)+1
    j.opened={};j.ack={}
    r.stage="on foot"
end
local function available(r,key,part)
    local j=r.job
    local other=if part=="plate" then j.payment else j.plate
    return not j[part] and (#r.members==1 or not other or other.key~=key)
end
local function option(a,b,correct,i)
    return if correct==i then a else b
end
function D.view(s,p,r,row)
    local j=r.job
    local f=files[j.file]
    s.issued=f.order;s.registration=f.plate
    s.paymentBy=j.payment and j.payment.name
    s.plateBy=j.plate and j.plate.name
    s.paid=j.payment and f.paid
    s.turn=nil
    if j.phase=="evidence" then
        local canPlate=available(r,p.key,"plate")
        local canPayment=available(r,p.key,"payment")
        if not canPlate then s.target=nil end
        if not canPayment then s.bay=nil end
        if not canPlate and not canPayment then
            s.objective="Your check is in. Wait for your partner’s report."
            return
        end
        local open=j.opened[p.key]
        s.preferBlue=canPayment and (not canPlate or open=="payment" or (not open and s.role=="spotter"))
        s.objective=if s.preferBlue then "Blue • Compare the two receipts with the order date on foot." else "Red • Match the registration to the sighting card on foot."
        if canPlate then
            if open=="plate" then
                s.reading="plate"
                for i=1,2 do row("plate"..i,"Report "..option(f.plate,f.lookalike,f.match,i)) end
            else row("readplate","Red · Read plate report",if not s.preferBlue then "primary" else nil) end
        end
        if canPayment then
            if open=="payment" then
                s.reading="payment"
                for i=1,2 do row("date"..i,"Send "..option(f.paid,f.other,f.newer,i)) end
            else row("readpayment","Blue · Read receipts",if s.preferBlue then "primary" else nil) end
        end
    elseif j.phase=="verify" then
        s.target=nil;s.bay=nil
        s.objective="Both reports are in. Ask Mari to check whether the order still stands."
        row("verify","Call Mari to verify","primary")
    else
        s.target=nil;s.bay=nil
        s.objective=if j.ack[p.key] then "Stand-down acknowledged. Waiting for your partner." else "Mari confirmed the balance is clear. Leave the car and acknowledge the stand-down."
        for i,m in r.members do s.members[i].ack=j.ack[m.key]==true end
        if not j.ack[p.key] then row("ack","Acknowledge stand-down","primary") end
    end
end
function D.act(p,r,action,field,credit,radio,change,finish,now)
    local j=r.job
    local f=files[j.file]
    if r.object or r.stage~="on foot" then return false,"Review the file before continuing." end
    for _,m in r.members do
        local q=field.live(m.key)
        if not q then return false,"The crew has left Free Roam." end
    end
    if not field.safeFoot(p) then return false,"Stop on foot before checking this file." end
    if j.phase=="evidence" then
        local isPlate=action=="readplate" or action=="plate1" or action=="plate2"
        local part=if isPlate then "plate" else "payment"
        if not available(r,p.key,part) then return false,"That report is already covered." end
        if field.distance(p.pos,if isPlate then r.target else r.bay)>6 then
            return false,if isPlate then "Stand within 6 m of red for the plate report." else "Stand within 6 m of blue for the receipts."
        end
        if action=="readplate" or action=="readpayment" then
            j.opened[p.key]=part
            return true,if isPlate then "Report the exact registration "..f.plate.."." else "Choose the receipt after "..f.order.."."
        end
        if j.opened[p.key]~=part then return false,"Read the evidence first." end
        if isPlate and action~="plate"..f.match then return false,"That plate belongs to a different car. Compare every character." end
        if not isPlate and action~="date"..f.newer then return false,"That payment came before the order. Check the dates again." end
        j[part]={key=p.key,name=p.name}
        j.opened[p.key]=nil
        credit(j,p.key,if isPlate then "Matched "..f.plate else "Found payment on "..f.paid)
        radio(r,if isPlate then p.name.." confirmed "..f.plate.." at red." else p.name.." found the newer receipt dated "..f.paid..".")
        if j.plate and j.payment then
            change(r,"verify","Dani • The dates don’t add up. Get dispatch on the line before touching anything.")
        end
    elseif action=="verify" and j.phase=="verify" and j.plate and j.payment then
        credit(j,p.key,"Called dispatch")
        change(r,"standdown","Mari • Payment cleared on "..f.paid..", after our "..f.order.." order. Stand down. The car stays with its owner.")
    elseif action=="ack" and j.phase=="standdown" and not j.ack[p.key] then
        j.ack[p.key]=true
        credit(j,p.key,"Confirmed stand-down")
        for _,m in r.members do
            if not j.ack[m.key] then radio(r,p.name.." copied the stand-down. Waiting for the other confirmation.");return true end
        end
        finish(r,now)
    else return false,"Refresh the current case." end
    return true
end
function D.proof(index)
    local f=files[index]
    if f then return {issued=f.order,paid=f.paid,plate=f.plate} end
end
