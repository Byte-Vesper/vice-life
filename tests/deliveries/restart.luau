cmd(1,"claim");cmd(2,"claim")
assert(#payments==2)
assert(json.decode(dbrow).receipts.morgan.state=="submitted")
print("PASS: committed submissions never replay after restart")
