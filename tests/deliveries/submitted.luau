pair();cmd(1,"start")
finish();assert(#payments==2)
cmd(1,"receipt");assert(string.find(messages[#messages].text,"submitted"))
assert(balances[1]==350 and balances[2]==500)
