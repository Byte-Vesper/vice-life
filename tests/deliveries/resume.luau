cmd(1,"claim");assert(#payments==1 and string.find(messages[#messages].text,"host review"))
cmd(2,"claim");cmd(2,"claim");assert(#payments==2 and payments[2].id==2)
print("PASS: interrupted request quarantined, guaranteed unpaid partner claimable")
