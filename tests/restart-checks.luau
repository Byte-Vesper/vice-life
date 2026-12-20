local before=nextId;cmd(1,"review");assert(nextId==before and read(1).receipt.total==1500,"Reload reads the same committed receipt")
cmd(2,"review");assert(nextId==before,"Rejoining creates no new order")
print("PASS: resource reload retains case IDs, agreed roster, active draft and completed simulated receipt")
