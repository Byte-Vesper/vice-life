-- One borrowed strand per visit. The original lamp and room keys are
-- never copied into this record. End a visit to discard its preview.
do
    local hooks={lights="Window",bed="Headboard",high="Higher hook"}
    local function options(s,host,add)
        if not s.sample then
            if host and not s.preview then add("lights","Borrow café lights · Private") end
            return false
        end
        if host then
            for _,k in {"lights","bed","high"} do
                if k~=s.sample.spot then add(k,"Try · "..hooks[k]) end
            end
            if s.guest and not s.sample.shared then add("share","Show "..s.guestName.." · Café lights") end
            add("return","Return the café lights")
        end
        return true
    end
    local function project(s,host,v)
        if s.sample and (host or s.sample.shared) then
            v.sample=s.sample.spot
            v.shared=s.sample.shared==true
        end
    end
    local function act(s,verb)
        if hooks[verb] then
            if not s.sample then s.sample={} end
            s.sample.spot=verb
        elseif verb=="share" then s.sample.shared=true
        elseif verb=="return" then s.sample=nil
        else return false end
        return true
    end
    BorrowedLights={options=options,project=project,act=act}
end
