local L=SunsetLane
local distribution,count={},0
for _,row in practice.frame_examples do
    local r=L.start("a");r.frame=row[1]
    local a=assert(L.move(r,"a","roll",row[2]))
    assert(not L.move(a,"a","roll",row[3]) and not L.move(a,"b","roll","x"))
    local b=assert(L.move(a,"b","roll",row[3]))
    assert(#r.pins==10 and r.score==0 and a.score==7 and b.score==row[5])
    assert(table.concat(b.frames[1].left,",")==table.concat(row[4],","))
    assert(table.concat(a.pins,",")==table.concat(practice.after_opener_by_frame[row[1]][row[2]],","))
end
local function walk(r)
    if r.done then
        count+=1
        local total=0
        for i,f in r.frames do
            total+=10-#f.left
            if r.score==30 then
                assert(f.open==practice.perfect_route[i][1] and f.spare==practice.perfect_route[i][2])
            end
        end
        assert(r.score==total and r.score<=30 and not L.move(r,"a","roll","left"))
        local k=tostring(total);distribution[k]=(distribution[k] or 0)+1
        return
    end
    for _,line in practice.line_order do
        local nextState=assert(L.move(r,r.turn,"roll",line))
        assert(nextState.turn==nil or nextState.turn==(if nextState.ball==1 then nextState.first else L.other(nextState.first)))
        walk(nextState)
    end
end
walk(L.start("a"));assert(count==practice.all_paths)
for k,n in practice.expected_games_by_score do assert(distribution[k]==n) end
local a=L.start("b");local b=L.move(a,"b","pass")
assert(b.turn=="a" and not L.move(b,"a","pass") and not L.move(b,"b","roll","left"))
assert(L.move(b,"a","roll","left").turn=="b")
print("PASS: 27 frame cards and 729 paths, exact histogram, one 30, voluntary pass and turn order")
