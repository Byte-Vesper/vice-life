local amount,charges,clock,site,accepted=320,0,0,"southside",true
local poll,review
function now() return clock end
function set_interval(ms,f) assert(ms==500);poll=f end
function register_command(name,fn) if name=="boutiquereview" then review=fn end end
function call(r,op,id,n)
    if op=="fashion_shop" then return if site then {key=site,name="Slinger"} else nil end
    if op=="balance" then return amount end
    if op=="charge" then charges+=1;assert(n==45);return accepted end
    error("Unknown operation")
end
