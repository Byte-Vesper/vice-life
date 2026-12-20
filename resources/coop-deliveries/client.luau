net.on("coop:route",function(point)
    if type(map)=="table" and type(map.marks)=="function" then
        map.marks(if point then {{x=point.x,y=point.y,z=point.z,kind="place",label=string.sub(point.label,1,32)}} else nil)
    end
    if point then ui.notify(point.label..". Bring both crew members.",6000) end
end)
on("resource_started",function()
    if type(ui.page)=="function" then ui.page({title="Co-op deliveries",rows={
        {id="start",label="Start a delivery with your crew"},
        {id="status",label="Show crew and delivery status"},
        {id="players",label="List players to invite"},
        {id="claim",label="Check pending delivery payment"},
        {id="cancel",label="Cancel the current delivery"},
    }}) end
end)
on("menu_select",function(id)
    if id=="start" or id=="status" or id=="players" or id=="claim" or id=="cancel" then execute("coop "..id) end
end)
on("resource_stopped",function() if map and map.marks then map.marks(nil) end end)
