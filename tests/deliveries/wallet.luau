available=true;events.resource_started();events.tick()
local function answer(free,value)
    local m=sent[#sent]
    assert(m.name=="coop:mobile" and not m.data.action,"wallet navigation must stay local")
    remote["coop:mobileSheet"]({seq=m.data.seq,session=m.data.session,stamp=10,free=free,wallet=value,ready=true})
    return table.concat(rows," | ")
end
local function refreshCheck(free,value)
    clock+=3.1;events.tick()
    return answer(free,value)
end
poll("launch")
assert(answer(true,510):find("Wallet check",1,true))
poll("select",1,true)
assert(answer(true,510):find("API unavailable",1,true))
local game={bank=510,cash=8,stash=12}
local reads=0
wallet={get=function(k) reads+=1;return game[k] end,add=function() error("No game writes") end}
local msg=refreshCheck(true,510)
assert(msg:find("Bank amounts match") and msg:find("Waiting for a recent") and reads==3)
local accounts=remote["wallet:accounts"]
accounts({bank=510,cash=20});msg=refreshCheck(true,510)
assert(msg:find("match pocket") and msg:find("BuckMe  $510",1,true))
game.cash=4;game.bank=500;msg=refreshCheck(true,510)
assert(msg:find("differ from pocket") and msg:find("Bank amounts differ"))
assert(refreshCheck(true,500):find("Waiting for a recent"),"mixed bank snapshots")
accounts({bank=500,cash=-20});assert(refreshCheck(true,500):find("Waiting for a recent"))
accounts({bank=500,cash=16});clock+=31;assert(refreshCheck(true,500):find("Waiting for a recent"))
game.stash=0/0;assert(refreshCheck(true,500):find("balances unavailable"))
wallet.get=function() error("no native") end
assert(refreshCheck(true,500):find("balances unavailable"))
poll("select",#rows-1,true);assert(answer(true,500):find("Southside"))
wallet.get=function() reads+=1;return 0 end
local before=reads
poll("select",1,true);assert(answer(false,500):find("Return to Free Roam"))
assert(reads==before and not table.concat(rows):find("500"))
for _,m in sent do assert(m.name=="coop:directory" or m.name=="coop:mobile") end
print("PASS: private wallet check, hand + stash, stale signals, API absence, divergent balances, Free Roam only, no writes")
