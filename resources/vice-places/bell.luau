-- Gus's catch-and-release book. Fish and skiffs are practice records only.
BellTrip={}
do
    local B=BellTrip
    local fish={
        domino={name="Domino",sign="Three rings, then a pause",pier={-2,2,1},skiff={2,-2,-1}},
        bream={name="Lantern bream",sign="Little silver flashes",pier={1,-1,1},skiff={-1,1,1}},
        runner={name="Ribbon runner",sign="One wake turns twice",pier={-1,2,-1},skiff={1,-2,1}}
    }
    local spots={
        pier={{"bream","Pier lamps","lamps"},{"domino","Bell shadow","shadow"},{"runner","Outer steps","steps"}},
        skiff={{"domino","Red bell","red"},{"runner","Outer steps","steps"},{"bream","Lunch counter","counter"}}
    }
    local changes={give=-1,hold=0,reel=1}
    function B.board(h,key)
        if h.state~="boarding" or #h.seats>=2 or table.find(h.seats,key) then return false end
        table.insert(h.seats,key)
        return true
    end
    local function land(w)
        if not w.hull then return end
        table.clear(w.hull.seats)
        w.hull.state="moored"
    end
    local function launch(w)
        if w.route=="skiff" and not w.hull then
            local h={number="B-"..w.id,state="boarding",seats={}}
            for _,key in w.keys do assert(B.board(h,key)) end
            h.state="aboard";w.hull=h
        end
        w.stage="water"
    end
    function B.new(id,owner,friend,route)
        local w={id=id,keys={owner,friend},solo=not friend,route=route,rev=1,stage="offer",copies={},log={}}
        if w.solo then launch(w) end
        return w
    end
    function B.skipper(w,here)
        local h=w.hull
        if not h or h.state=="moored" then return end
        local status=if here then "aboard" else "checking"
        if h.state~=status then h.state=status;w.rev+=1 end
    end
    local function file(w,copy)
        land(w)
        w.stage="filed"
        w.page={id=w.id,name=fish[w.species].name,spot=w.spot,copy=copy,
            released=true,route=w.route,relaxed=w.relaxed==true,tension=w.tension}
    end
    local function add(v,id,label) table.insert(v.actions,{id=id,label=label}) end
    function B.view(w,i)
        if not w.keys[i] then return end
        local look=i==1
        local angle=i==2 or w.solo
        local v={id=w.id,practice=true,stage=w.stage,route=w.route,revision=w.rev,
            role=if w.solo then "Solo" elseif look then "Lookout" else "Angler",
            actions={},trail=table.clone(w.log),tension=w.tension,spot=w.spot}
        local boat=w.route=="skiff"
        if w.hull then
            v.hull=w.hull.number;v.status=w.hull.state;v.seats=#w.hull.seats
        end
        if w.page then
            v.page=table.clone(w.page)
            v.line=if w.page.copy then "Fish released. You both agreed to a practice copy for Gus." else "Fish released. The sketch stays in your private book."
            if w.solo and w.page.copy then v.line="Fish released. A practice copy goes to Gus." end
            return v
        elseif w.stage=="closed" then return v
        elseif w.stage=="offer" then
            if look then v.line="Waiting for your angler. No seats taken."
            else
                v.line=if boat then "Join a two-seat practice skiff? Stay on foot. No travel." else "Fish together? You handle the line. Your partner reads the tide."
                add(v,"join",if boat then "Take the second seat · On paper" else "Take the rod · Free")
                if boat then add(v,"pier","Meet at the pier instead") end
            end
            add(v,"leave",if look then "Withdraw invitation" else "No thanks")
            return v
        elseif w.stage=="water" then
            v.line=if look then "Gus drew three rings in a crooked row. Look for the pause." else "Watch the water. Your lookout picks the cast."
            v.spots={}
            for _,s in spots[w.route] do
                table.insert(v.spots,{place=s[2],sign=fish[s[1]].sign,verb=s[3]})
                if look then add(v,s[3],"Cast · "..s[2]) end
            end
        elseif w.stage=="line" then
            local pull=fish[w.species][w.route][#w.log+1]
            v.step=#w.log+1
            if look or w.pinned then v.pull=pull end
            if look and not w.pinned and not w.solo then
                add(v,"pin","Share movement cards")
                v.line="Call the signed change or pin all three moves as they come."
            elseif angle then
                v.line=if v.pull then "Keep tension between 1 and 3 after both changes." else "Listen for the lookout’s call, or ask them to pin it."
            else v.line="Cards shared. Your angler works the line." end
            if angle then
                add(v,"reel","Reel +1");add(v,"give","Give line −1");add(v,"hold","Hold 0")
                add(v,"relax","Relaxed reel · Finish gently")
            end
        elseif w.stage=="miss" then
            v.line=if w.tension<1 then "The line went slack. Reel on the drop." else "The fish slipped free. Give line on the pull."
            if look then add(v,"retry","Cast again · Free") end
        elseif w.stage=="sketch" then
            v.line=if w.copies[i] then "Waiting for the other signature. You can still keep it private." elseif w.copies[3-i] then "Your partner offered a copy. Gus needs your permission too."
                elseif w.solo then "Domino released. Keep your sketch or offer Gus a copy."
                else "Domino released. Keep the sketch private or offer Gus a copy together."
            if not w.copies[i] then add(v,"copy","Offer a copy to Gus") end
            add(v,"keep","Keep sketch private")
            return v
        end
        if boat then add(v,"shore","Return to the pier · Free") end
        add(v,"leave","End fishing")
        return v
    end
    local function move(w,choice)
        local pull=fish[w.species][w.route][#w.log+1]
        local after=w.tension+pull
        -- A relaxed cast uses the rehearsal's automatic tension correction.
        local result=if choice=="relax" then math.clamp(after,1,3) else after+changes[choice]
        table.insert(w.log,{pull=pull,choice=choice,result=result})
        w.tension=result
        if result<1 or result>3 then w.stage="miss"
        elseif #w.log==3 then
            land(w)
            if w.species=="domino" then w.stage="sketch" else file(w,false) end
        end
    end
    function B.act(w,i,verb,rev)
        if w.rev~=rev or w.page or w.stage=="closed" then return false end
        local v=B.view(w,i)
        if not v then return false end
        local permitted=false
        for _,a in v.actions do if a.id==verb then permitted=true;break end end
        if not permitted then return false end
        if verb=="leave" then land(w);w.stage="closed"
        elseif verb=="join" or verb=="pier" then
            if verb=="pier" then w.route="pier" end
            launch(w)
        elseif verb=="shore" or verb=="retry" then
            if verb=="shore" then land(w);w.route="pier" end
            w.stage="water";w.species=nil;w.spot=nil;w.tension=nil;w.log={};w.pinned=nil
        elseif w.stage=="water" then
            for _,s in spots[w.route] do if s[3]==verb then w.species=s[1];w.spot=s[2] end end
            w.tension=2;w.stage="line"
        elseif verb=="pin" then w.pinned=true
        elseif verb=="relax" then
            w.relaxed=true
            repeat move(w,verb) until w.stage~="line"
        elseif changes[verb]~=nil then move(w,verb)
        elseif verb=="keep" then file(w,false)
        elseif verb=="copy" then
            w.copies[i]=true
            if w.copies[1] and (w.solo or w.copies[2]) then file(w,true) end
        else return false end
        w.rev+=1
        return true
    end
end
