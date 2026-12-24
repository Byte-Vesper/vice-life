-- One scripted outside call for this resource lifetime. No animal handles,
-- guardian records, or settlement API. Staff own the reference tag.
do
    local file="PL-01"
    local sightings={courier="crooked blue sail",baker="round brass disc"}
    local function new()
        return {stage="offer"}
    end
    local function card(w,role)
        local driver=role=="driver"
        local v={practice=true,number=file,stage=w.stage,role=role,actions={}}
        local function add(id,label) table.insert(v.actions,{id=id,label=label}) end
        if w.stage=="offer" then
            v.line=if driver then "Two callers found orange cats. Waiting for your spotter."
                else "Help find Blue? You get the family photo. Your friend compares two sightings."
            v.note="$600 on paper · $300 each after shelter confirmation."
            if not driver then add("yes","Take the photo · Spotter") end
            add("leave",if driver then "Withdraw Blue invitation" else "Pass this call")
        elseif w.stage=="search" then
            v.photo=not driver or w.shared==true
            v.sightings=driver
            v.hint=w.hint
            if w.hint then v.note="The baker’s cat stays on the sill. Listen for a crooked blue sail tag." end
            if driver then
                local clue=if w.shared then "Photo received. One long white sock." else "Two orange cats. Both have a white paw."
                if w.match then
                    v.line="Palmetto marked. Waiting for the family photo."
                else
                    v.line=clue.." Compare the courier’s porch with the bakery sill."
                    add("courier","Mark the courier’s cat · Palmetto")
                    if not w.hint then add("baker","Mark the baker’s cat · Windowsill") end
                end
            elseif not w.shared then
                v.line="Family photo. One white sock reaches halfway up the front leg. Share it with your driver."
                add("share","Show the white sock to your driver")
            else
                v.line="Your driver has the photo. The white sock reaches halfway up the leg."
            end
        elseif w.stage=="ready" then
            v.line="The long white sock matches the courier’s photo. Call Porchlight to check the tag."
            add("report","Call Porchlight · Palmetto")
        elseif w.stage=="checking" then
            v.line="Porchlight has your report. Staff are checking the tag at Palmetto."
            v.note="You can head out. Use /blue to hear back."
        elseif w.stage=="filed" then
            v.line="Staff confirmed the crooked blue sail. Blue is home. The baker’s cat is still on the sill."
            v.note="$600 crew · $300 each on paper. No wallet change."
            v.slip=w.slip
        end
        if w.stage=="search" or w.stage=="ready" then add("leave","Step back from the search") end
        return v
    end
    -- Only an action actually shown to this role can change the case.
    local function act(w,role,verb)
        local offered=false
        for _,a in card(w,role).actions do if a.id==verb then offered=true end end
        if not offered then return false end
        if verb=="leave" then w.stage="closed"
        elseif verb=="yes" then w.stage="search"
        elseif verb=="share" then w.shared=true
        elseif verb=="baker" then w.hint=true
        elseif verb=="courier" then w.match=verb
        elseif verb=="report" then w.stage="checking"
        end
        if w.stage=="search" and w.shared and w.match then w.stage="ready" end
        return true
    end
    local function confirm(w)
        if w.stage~="checking" or not w.shared or sightings[w.match]~="crooked blue sail" then return false end
        w.slip={number=file,crew=600,share=300}
        w.stage="filed"
        return true
    end
    BlueCase={new=new,card=card,act=act,confirm=confirm}
end
