BODY_HINTS["0123456789abcdef"]=2
local person={name="Morgan",model="0123456789abcdef",preset="1234abcd",auto=true}
handlers["wardrobe:arrive"](person);clock+=1;tick();assert(#outgoing==0)
clock+=2;tick();local auth=outgoing[#outgoing][2];assert(auth.arrival and changes==0)
handlers["wardrobe:authorized"]({id=auth.id,ok=true});assert(changes==1)
clock+=4;tick();handlers["wardrobe:arrive"](person);clock+=5;tick();assert(changes==1)
commands.wardrobe()
assert(request("person",{mode="keep",name="My look",model="injected",auto=false}).ok)
assert(outgoing[#outgoing][3].model==person.model and outgoing[#outgoing][3].auto==false)
assert(request("preview",{model=person.model}).ok and not request("person",{mode="keep",name="Unconfirmed"}).ok)
print("PASS: personal arrival waits for authorization and profile capture uses only the equipped look")
