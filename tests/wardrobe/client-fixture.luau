local clock=100
local handlers,callbacks,commands,messages,outgoing={}, {}, {}, {}, {}
local tick,focus=false,false
local model,preset=nil,nil
local placed={},{}
local readyPreset=false
local changes=0
local outfitChanges=0
local outfitCount=0
json={decode=function(_) return {{name="Test Character",category="Test",model="0123456789abcdef"}} end}
files={read=function(_) return "fixture" end}
function now() return clock end
function me() return {id=1} end
function player(_) return {pos={x=0,y=0,z=5},heading=0} end
function SetNuiFocus(a,_) focus=a end
function SendNUIMessage(data)
 assert(data.models==nil,"Catalog must load as a page asset, never through a NUI message")
 table.insert(messages,data)
end
function RegisterNUICallback(name,fn) callbacks[name]=fn end
function register_command(name,fn,_) commands[name]=fn end
function on(name,fn) handlers[name]=fn end
function set_interval(_,fn) tick=fn end
net={on=function(name,fn) handlers[name]=fn end,emit=function(...) table.insert(outgoing,{...}) end}
ui={page=function(_) return true end,notify=function() end}
skin={current=function() return model end,preset=function() return preset end,set=function(m,p) changes+=1;model=m;preset=p end,reset=function() changes+=1;model=nil;preset=nil end,outfit=function(look) outfitChanges+=1;outfitCount=#look.items;preset="faceb00c";return true end,outfit_done=function() return outfitCount,outfitCount end}
peds={place=function(list) placed=list;return true end,states=function() return {if readyPreset then "here" else "waiting"} end,presets=function() return {if readyPreset then "1234abcd" else false} end}
local reply
local function request(name,data) reply=nil;callbacks[name](data or {},function(value) reply=value end);return reply end
