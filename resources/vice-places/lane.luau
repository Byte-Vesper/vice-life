-- Split Palm • practice layout 1. The nine leaves are replaceable test data.
-- Deterministic two-chair rules. No player identities, storage or transport.
local lines={"left","middle","right"}
local leaves={
    {left={3,6,10},middle={2,3,10},right={4,5,7}},
    {left={1,2,4},middle={1,5,9},right={3,5,6}},
    {left={5,6,10},middle={1,2,7},right={2,4,7}},
}
local paths={left={2,4,7,8},middle={1,5,8,9},right={3,6,9,10}}
local function rack() return {1,2,3,4,5,6,7,8,9,10} end
local function other(a) return if a=="a" then "b" else "a" end
local function start(first)
    assert(first=="a" or first=="b")
    return {frame=1,ball=1,first=first,turn=first,pins=rack(),score=0,frames={},passed=false}
end
local function card(r,kind)
    local choices=if kind=="open" then leaves[r.frame] else paths
    local result={}
    for _,line in lines do result[line]=table.clone(choices[line]) end
    return result
end
local function move(r,seat,action,line)
    if r.done or r.turn~=seat then return nil end
    local s=table.clone(r)
    if action=="pass" and not r.passed then
        s.turn=other(seat);s.passed=true
        return s
    end
    if action~="roll" or not paths[line] then return nil end
    s.passed=false
    if r.ball==1 then
        s.pins=table.clone(leaves[r.frame][line])
        s.score+=10-#s.pins
        s.ball=2;s.turn=other(seat);s.line=line
    else
        local left={}
        for _,n in r.pins do if not table.find(paths[line],n) then table.insert(left,n) end end
        s.score+=#r.pins-#left
        s.frames=table.clone(r.frames)
        table.insert(s.frames,{open=r.line,spare=line,returnedBy=seat,left=left,points=10-#left})
        s.line=nil
        if r.frame==3 then
            s.done=true;s.turn=nil;s.pins=left
        else
            s.frame+=1;s.pins=rack();s.ball=1;s.first=other(r.first);s.turn=s.first
        end
    end
    return s
end
local function identical(a,b)
    if type(a)~="table" or #a~=#b then return false end
    for i,pin in b do if a[i]~=pin then return false end end
    return true
end
local function valid(saved,first)
    if type(saved)~="table" or type(saved.frames)~="table" or #saved.frames>3 then return false end
    local r=start(first)
    for i=1,#saved.frames do
        local frame=saved.frames[i]
        if frame.returnedBy~=nil and frame.returnedBy~="a" and frame.returnedBy~="b" then return false end
        r=move(r,r.turn,"roll",frame.open)
        if not r then return false end
        r=move(r,r.turn,"roll",frame.spare)
        if not r or r.frames[i].points~=frame.points or not identical(frame.left,r.frames[i].left) then return false end
    end
    if not r.done and saved.ball==2 then r=move(r,r.turn,"roll",saved.line) end
    if not r or not identical(saved.pins,r.pins) then return false end
    return r.first==saved.first and r.score==saved.score and r.frame==saved.frame and r.ball==saved.ball
        and r.done==saved.done and (if r.done then saved.turn==nil else saved.turn=="a" or saved.turn=="b")
end
SunsetLane={start=start,move=move,card=card,other=other,lines=lines,valid=valid}
