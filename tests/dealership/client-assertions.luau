local function reply(_) end
handlers.resource_started()
commands.showroom()
assert(focus and outgoing[1][1]=="dealership:open")
handlers["dealership:catalog"]({cash=100})
assert(messages[#messages].type=="dealer-state")
assert(callbacks.buy==nil,"No purchase callback without supported API")
callbacks.close({},reply)
assert(not focus)
local count=#outgoing
callbacks.refresh({},reply)
assert(#outgoing==count,"Closed UI cannot buy")
commands.showroom();handlers.resource_stopped();assert(not focus,"Stopping releases input")
print("PASS: open, catalog, no purchase callback, close, closed refresh, stop focus")
