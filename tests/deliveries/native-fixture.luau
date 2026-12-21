local clock,available,gameUp,notices=1,false,false,{}
local inbox,captured,icon,appTile,removed,rows,rendered={},nil,nil,nil,nil,{},0
local openedDoors,doorCalls,timers,tags={}, {}, {}, {}
local gps,pinCount,releases=nil,0,{}
function now() return clock end
function on(k,f)
    local previous=events[k]
    events[k]=function(...) if previous then previous(...) end;f(...) end
end
function set_timeout(ms,f) assert(ms==3100);table.insert(timers,f);return #timers end
function IsTitleOverlayOpen() return gameUp end
function waypoint() if gps then return gps.x,gps.y,gps.z end end
map.waypoint=function(x,y,z)
    pinCount+=1;gps={x=x,y=y,z=z,id=pinCount}
    return true,pinCount
end
map.waypoint_release=function(id)
    table.insert(releases,id)
    if gps and gps.id==id then gps=nil;return true end
    return false
end
map.location=function(x,y,z) if x==200 then return {street="Bayside Ave"} end end
ui.game_notice=function(kind,title,line,seconds)
    assert(kind=="card" and seconds==4)
    table.insert(notices,{title=title,line=line});return true
end
car={
    doors=function(id) assert(id==42);return openedDoors end,
    door=function(id,name,value)
        assert(id==42 and name=="boot")
        table.insert(doorCalls,value);return true
    end,
}
label={set=function(key,tag) tags[key]=tag end,clear=function(key) tags[key]=nil end}
phone={
    available=function() return available end,
    app_add=function(name,title,picture,template)
        assert(name=="vicelife" and title=="Vice Life" and not picture and template=="a4feb6f7")
        appTile="000000ab";return appTile
    end,
    capture=function(id,value) assert(id==appTile);captured=value~=false;return true end,
    screen_texts=function(name,t) assert(name=="vicelife" and t["26806143"]=="Shift & crew") end,
    screen_rows=function(name,n) assert(name=="vicelife" and n==1) end,
    screen_list=function(name,t) assert(name=="vicelife" and #t<=11);rows=t;rendered+=1 end,
    picture=function(name,data) assert(name=="vlsun" and string.sub(data,1,8)=="iVBORw0K");return "key" end,
    app_icon=function(name,key) assert(name=="vicelife");icon=key end,
    app_remove=function(name) removed=name end,
    events=function() local result=inbox;inbox={};return result end,
}
local function poll(kind,index,list,app,delay)
    if kind then table.insert(inbox,{kind=kind,index=index,list=list,app=app or appTile}) end
    clock+=delay or 0.5;events.tick()
end
local function last() return opened[#opened] end
