local online=call
call=function(resource,verb,id,...)
    if id==1 and verb=="pay" then error("wallet unavailable") end
    return online(resource,verb,id,...)
end
pair();cmd(1,"start");finish()
assert(#payments==1 and payments[1].id==2)
cmd(1,"claim");cmd(2,"claim");assert(#payments==1)
assert(json.decode(dbrow).receipts.morgan.state=="review")
print("PASS: unknown wallet result held without blocking the partner")
