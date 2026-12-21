assert(shift.ready)
local saved=press(1,"view").receipt
assert(saved.vehicle.station==stop.name and saved.vehicle.plate==plate and saved.vehicle.doors==1)
assert(press(2,"view").receipt.vehicle.doors==1)
assert(press(2,"locker").history[1].vehicle.windows==2 and filled==1)
print("PASS: both lockers retain inspection slip and reload never repeats fuel service")
