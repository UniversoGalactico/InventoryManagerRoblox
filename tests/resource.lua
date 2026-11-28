-- Portable Lua-only forced GC and white-box registry checks. Not a Roblox GC benchmark.
local I=require('InventoryManagerRoblox')
local function gc() collectgarbage('collect'); collectgarbage('collect') end
local function upvalue(fn,name)
    local n=1
    while true do
        local k,v=debug.getupvalue(fn,n)
        if not k then error('missing upvalue '..name) end
        if k==name then return v end
        n=n+1
    end
end
local states,catalogs=upvalue(I.new,'states'),upvalue(I.new,'catalogs')
local function size(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end
local passed=0
local function case(name,fn) fn(); passed=passed+1; print('PASS: '..name) end
case('original caller maps not retained',function()
    local weak=setmetatable({}, {__mode='v'})
    local bag
    do
        local definitions,initial={wood=10},{wood=10}
        weak[1],weak[2]=definitions,initial
        bag=assert(I.new(definitions,1,initial))
    end
    gc(); assert(next(weak)==nil and bag:count('wood')==10)
end)
case('compiled handle can collect while its definitions remain available',function()
    gc(); assert(size(states)==0 and size(catalogs)==0)
    local bag
    do
        local shared=assert(I.compileCatalog({wood=10}))
        bag=assert(I.new(shared,2,{wood=10}))
        assert(size(catalogs)==1)
    end
    gc(); assert(size(catalogs)==0 and size(states)==1)
    assert(bag:add('wood',10) and bag:getSpace()==0)
end)
case('one thousand isolated inventories can be abandoned',function()
    gc(); assert(size(states)==0 and size(catalogs)==0)
    local weak=setmetatable({}, {__mode='v'})
    local shared=assert(I.compileCatalog({wood=10,stone=5}))
    for i=1,1000 do
        local bag=assert(I.new(shared,2,{wood=10})); weak[i]=bag
        assert(bag:add('stone',5))
    end
    gc(); assert(next(weak)==nil and size(states)==0 and size(catalogs)==1)
end)
case('detached snapshots do not retain inventory or definitions',function()
    gc(); local snapshot
    do
        local shared=assert(I.compileCatalog({wood=10}))
        local bag=assert(I.new(shared,1,{wood=10})); snapshot=bag:getSnapshot()
    end
    gc(); assert(size(states)==0 and size(catalogs)==0 and snapshot.items.wood==10)
end)
case('compiled definitions are shared, not copied per inventory',function()
    local definitions={}; for i=1,2048 do definitions['item'..i]=i end
    local shared=assert(I.compileCatalog(definitions))
    local a,b=assert(I.new(shared,1)),assert(I.new(shared,1))
    assert(rawequal(states[a].catalog,states[b].catalog))
    assert(not rawequal(states[a].catalog,definitions))
    assert(not rawequal(states[a].counts,states[b].counts))
end)
case('opaque object assignments reject rather than silently shadow methods',function()
    local c=assert(I.compileCatalog({wood=10})); local a=assert(I.new(c,1))
    assert(not pcall(function() a.capacity=99 end))
    assert(not pcall(function() a.add=false end))
    assert(not pcall(function() c.wood=1 end))
    assert(a:add('wood',10) and a:getSpace()==0)
end)
case('synthetic revision saturation cannot partially commit',function()
    -- White-box setup reaches a boundary not practical to hit through public calls.
    local max=9007199254740991
    local a,b=assert(I.new({wood=10},3,{wood=10})),assert(I.new({wood=10},3,{wood=10}))
    states[a].revision=max-1
    assert(a:add('wood',1) and a:getSnapshot().revision==max)
    local ok,reason=a:add('wood',1); assert(not ok and reason=='revision-limit')
    ok,reason=a:resize(4); assert(not ok and reason=='revision-limit')
    assert(a:apply({expectedRevision=max}) and a:resize(3,max))
    assert(a:apply({remove={wood=1},add={wood=1},expectedRevision=max}))
    ok,reason=I.exchange(b,a,{give={wood=1},sourceRevision=0,destinationRevision=max})
    assert(not ok and reason=='revision-limit' and a:count('wood')==11 and b:count('wood')==10)
    assert(a:getSnapshot().revision==max and b:getSnapshot().revision==0)
    assert(I.exchange(b,a,{give={wood=1},take={wood=1},destinationRevision=max}))
    assert(b:getSnapshot().revision==0 and a:getSnapshot().revision==max)
end)
print('RESOURCE PASS: '..passed..' cases')
