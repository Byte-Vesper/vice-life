local handlers,events,executed,marks,cleared={},{},{},{},{}
local posted,callbacks,browser,commands={},{},{},{}
local page,focused,gpsReleased,blips=nil,false,nil,nil
net={on=function(name,fn) handlers[name]=fn end,emit=function(...) table.insert(posted,{...}) end}
function register_command(name,fn) commands[name]=fn end
function RegisterNUICallback(name,fn) callbacks[name]=fn end
function SetNuiFocus(on) focused=on;return true end
function SendNUIMessage(data) table.insert(browser,data);return true end
map={marks=function(m) blips=m end,waypoint=function() return true,17 end,waypoint_release=function(id) gpsReleased=id end}
function on(name,fn) events[name]=fn end
function execute(line) table.insert(executed,line) end
ui={page=function(nextPage)
    assert(#nextPage.title<=48 and #nextPage.rows>0 and #nextPage.rows<=100)
    local seen={}
    for _,row in nextPage.rows do
        assert(#row.label<=80 and utf8.len(row.label) and #row.id<=48 and not seen[row.id] and string.match(row.id,"^[%w_-]+$"))
        seen[row.id]=true
    end
    page=nextPage;return true
end}
marker={set=function(id,spot) marks[id]=spot end,clear=function(id) marks[id]=nil;cleared[id]=true end}
