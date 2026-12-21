pair();cmd(1,"start")
delay=true;finish();pump();pump()
assert(#payments==1 and json.decode(dbrow).receipts.morgan.state=="sending")
-- Resource shutdown loses callbacks, not the previously committed sending state.
transactions={};delay=false
