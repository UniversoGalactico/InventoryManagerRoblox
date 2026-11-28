-- Generated constructor inputs: each invalid class has a known independent cause.
local I=require(_VERSION=='Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
local seed=77123
local function rand(n) seed=(seed*48271)%2147483647; return seed%n+1 end
local valid,invalid=0,0
local invalidValues={0,-1,1.5,math.huge,-math.huge,0/0,'1',false,{},function() end}
for i=1,20000 do
    local n=rand(8); local catalog,initial={},{}
    local used=0
    for j=1,n do
        local id='item:'..j; local stack=rand(1000000); catalog[id]=stack
        local stacks=rand(3)-1
        if stacks>0 then initial[id]=stack*stacks; used=used+stacks end
    end
    local capacity=math.max(1,used+rand(5)-1)
    local variant=rand(12)
    if variant==3 then capacity=invalidValues[rand(#invalidValues)]
    elseif variant==4 then catalog.item_bad=invalidValues[rand(#invalidValues)]
    elseif variant==5 then catalog['bad id']=1
    elseif variant==6 then catalog={}
    elseif variant==7 then initial.nonexistent=1
    elseif variant==8 then initial['item:1']=invalidValues[rand(#invalidValues)]
    elseif variant==9 then initial['item:1']=1000000001
    elseif variant==10 then initial={['item:1']=1}; capacity=1; catalog['item:1']=1; initial['item:1']=2
    elseif variant==11 then initial=setmetatable(initial,{__metatable=false})
    elseif variant==12 then catalog=setmetatable(catalog,{__metatable=false}) end
    local bag,reason=I.new(catalog,capacity,initial)
    if variant<=2 then
        assert(bag,reason); valid=valid+1
        local snapshot=bag:getSnapshot()
        assert(snapshot.usedSlots==used and snapshot.freeSlots==capacity-used and snapshot.revision==0)
        for id,q in pairs(initial) do assert(snapshot.items[id]==q) end
        local shared=assert(I.compileCatalog(catalog))
        local restored=assert(I.new(shared,capacity,snapshot.items))
        assert(restored:getSpace()==capacity-used)
        initial['item:1']=999999999; catalog['item:1']=1
        assert(bag:getSpace()==capacity-used and restored:getSpace()==capacity-used)
    else
        assert(not bag and type(reason)=='string','invalid constructor class '..variant); invalid=invalid+1
    end
end
print('CONFIGURATION PASS: '..valid..' valid / '..invalid..' invalid generated inputs')
