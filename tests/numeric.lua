-- Exact slot arithmetic near stack and quantity boundaries. No wall-clock dependency.
local I=require(_VERSION=='Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
local seed=912761
local function rand(n) seed=(seed*48271)%2147483647; return seed%n+1 end
local cases, checks=0,0
local function eq(a,b) checks=checks+1; assert(a==b,tostring(a)..' ~= '..tostring(b)) end
local function reference(q,stack)
    local r=q%stack
    return (q-r)/stack+(r>0 and 1 or 0)
end
for i=1,40000 do
    local size=rand(1000000)
    if i%10==0 then size=1 elseif i%10==1 then size=1000000 end
    local limit=math.min(10000,math.floor(1000000000/size))
    local k=rand(limit)
    if i%5==0 then k=limit end
    local qty=math.max(0,math.min(1000000000,size*k+(rand(3)-2)))
    local used=reference(qty,size)
    local cap=math.max(1,used)
    if cap<=10000 then
        local b=assert(I.new({x=size},cap,qty>0 and {x=qty} or {}))
        eq(b:getSnapshot().usedSlots,used); eq(b:getSpace(),cap-used)
        local amount=rand(math.min(size+1,1000000000))
        local candidate=qty+amount
        local fits=candidate<=1000000000 and reference(candidate,size)<=cap
        eq(b:canApply({add={x=amount}}),fits); eq(b:getSnapshot().revision,0)
        eq(b:add('x',amount),fits)
        if fits then qty=candidate end
        eq(b:count('x'),qty); eq(b:getSnapshot().usedSlots,reference(qty,size))
        local rem=math.max(1,math.min(qty,rand(size+1)))
        eq(b:remove('x',rem),qty>=rem)
        qty=math.max(0,qty-(qty>=rem and rem or 0))
        eq(b:count('x'),qty); eq(b:getSnapshot().usedSlots,reference(qty,size))
        cases=cases+1
    end
end
print('NUMERIC PASS: '..cases..' cases; '..checks..' assertions')
