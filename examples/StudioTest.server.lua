-- Import the model into ServerScriptService in a test place, then press Play.
-- No expected exceptions, assets or persistent data access.
local I = require(script.Parent.InventoryManagerRoblox)
print("[InventoryManager][START] " .. I.VERSION)
-- Portable directed suite.
do
local checks, cases = 0, 0
local function eq(a,b)
    checks = checks + 1
    assert(a == b, tostring(a) .. ' ~= ' .. tostring(b))
end
local function rejects(reason, ok, actual)
    eq(ok, false); eq(actual, reason)
end
local function unchanged(bag, snapshot)
    local now = bag:getSnapshot()
    eq(now.revision,snapshot.revision); eq(now.capacity,snapshot.capacity)
    eq(now.usedSlots,snapshot.usedSlots); eq(now.freeSlots,snapshot.freeSlots)
    for id,q in pairs(snapshot.items) do eq(now.items[id],q) end
    for id,q in pairs(now.items) do eq(snapshot.items[id],q) end
end
local function case(name, fn)
    fn(); cases = cases + 1; print('[InventoryManager][PASS] '..name)
end
local cat = {wood=10, stone=5, sword=1, potion=2}
case('compiled catalog is isolated and reusable',function()
    local definitions={wood=10,stone=5}; local shared=assert(I.compileCatalog(definitions))
    definitions.wood=1; definitions.newItem=1
    local a=assert(I.new(shared,1)); local b=assert(I.new(shared,1))
    eq(a:add('wood',10),true); eq(a:getSpace(),0); eq(b:getSpace(),1)
    eq(b:count('wood'),0); eq(b:count('newItem'),nil)
    eq(I.new({},1),nil); eq(I.compileCatalog({}),nil)
    eq(I.new(shared,1,{wood=11}),nil)
    local raw={wood=10}; local c=assert(I.new(raw,1)); raw.wood=1
    eq(c:add('wood',10),true)
    shared=nil; eq(a:remove('wood',1),true); eq(b:add('wood',10),true)
end)
case('both full inventories can exchange different items',function()
    local a=assert(I.new(cat,1,{wood=10})); local b=assert(I.new(cat,1,{stone=5}))
    eq(I.transfer(a,b,'wood',10),false)
    eq(I.exchange(a,b,{give={wood=10},take={stone=5},sourceRevision=0,destinationRevision=0}),true)
    eq(a:count('wood'),0); eq(a:count('stone'),5); eq(b:count('wood'),10); eq(b:count('stone'),0)
    eq(a:getSpace(),0); eq(b:getSpace(),0); eq(a:getSnapshot().revision,1); eq(b:getSnapshot().revision,1)
end)
case('failed multi-item exchange changes neither inventory',function()
    local a=assert(I.new(cat,3,{wood=20,sword=1})); local b=assert(I.new(cat,1,{stone=5}))
    local beforeA,beforeB=a:getSnapshot(),b:getSnapshot()
    rejects('inventory-full',I.exchange(a,b,{give={wood=10,sword=1},take={stone=5}}))
    unchanged(a,beforeA); unchanged(b,beforeB)
    rejects('insufficient-items',I.exchange(a,b,{give={wood=20},take={stone=6}}))
    unchanged(a,beforeA); unchanged(b,beforeB)
    rejects('insufficient-items',I.exchange(a,b,{give={wood=21},take={wood=21}}))
    unchanged(a,beforeA); unchanged(b,beforeB)
    rejects('same-inventory',I.exchange(a,a,{give={wood=1}}))
end)
case('multi-item one-way transfer and final-state capacity',function()
    local a=assert(I.new(cat,3,{wood=20,potion=2})); local b=assert(I.new(cat,3,{stone=5}))
    eq(I.exchange(a,b,{give={wood=10,potion=2}}),true)
    eq(a:count('wood'),10); eq(a:count('potion'),0); eq(a:getSpace(),2)
    eq(b:count('wood'),10); eq(b:count('potion'),2); eq(b:getSpace(),0)
    eq(b:apply({remove={wood=10,potion=2},add={sword=2}}),true)
    eq(b:getSpace(),0); eq(b:count('sword'),2); eq(b:count('wood'),0)
end)
case('stale revisions are rejected on either side',function()
    local a=assert(I.new(cat,3,{wood=10})); local b=assert(I.new(cat,3,{stone=5}))
    eq(a:add('wood',1),true)
    local aa,bb=a:getSnapshot(),b:getSnapshot()
    local ok,reason,side=I.exchange(a,b,{give={wood=1},sourceRevision=0,destinationRevision=0})
    rejects('stale-revision',ok,reason); eq(side,'source')
    unchanged(a,aa); unchanged(b,bb)
    eq(b:add('stone',1),true); bb=b:getSnapshot()
    ok,reason,side=I.exchange(a,b,{give={wood=1},sourceRevision=1,destinationRevision=0})
    rejects('stale-revision',ok,reason); eq(side,'destination')
    unchanged(a,aa); unchanged(b,bb)
    eq(I.exchange(a,b,{give={wood=1},sourceRevision=1,destinationRevision=1}),true)
    eq(a:getSnapshot().revision,2); eq(b:getSnapshot().revision,2)
    rejects('stale-revision',a:apply({add={wood=1},expectedRevision=1}))
    rejects('stale-revision',a:resize(4,1))
end)
case('previews and no-op mutations leave revision unchanged',function()
    local a=assert(I.new(cat,2,{wood=10})); local b=assert(I.new(cat,2,{wood=10}))
    local before=a:getSnapshot()
    eq(a:canApply({add={stone=5},expectedRevision=0}),true); unchanged(a,before)
    rejects('inventory-full',a:canApply({add={stone=6}})); unchanged(a,before)
    rejects('stale-revision',a:canApply({expectedRevision=1})); unchanged(a,before)
    eq(a:apply({}),true); eq(a:apply({remove={wood=5},add={wood=5}}),true)
    eq(a:resize(2,0),true); unchanged(a,before)
    local other=b:getSnapshot()
    eq(I.exchange(a,b,{give={wood=2},take={wood=2}}),true)
    unchanged(a,before); unchanged(b,other)
    rejects('insufficient-items',a:apply({remove={wood=11},add={wood=11}}))
end)
case('resize preserves contents and participates in revision',function()
    local a=assert(I.new(cat,3,{wood=11,stone=5})); local before=a:getSnapshot()
    rejects('inventory-full',a:resize(2)); unchanged(a,before)
    eq(a:resize(10,0),true); eq(a:getSpace(),7); eq(a:getSnapshot().revision,1)
    eq(a:resize(3,1),true); eq(a:getSpace(),0); eq(a:getSnapshot().revision,2)
    eq(a:count('wood'),11); eq(a:count('stone'),5)
    for _,v in ipairs({0,-1,1.5,10001,0/0,math.huge,'3',false,{}}) do
        rejects('invalid-capacity',a:resize(v))
    end
end)
case('snapshots are detached and restored state starts at revision zero',function()
    local a=assert(I.new(cat,3)); eq(a:add('wood',11),true)
    local snapshot=a:getSnapshot(); local items=a:getItems()
    items.wood=0; snapshot.items.wood=1000; snapshot.capacity=0; snapshot.revision=99
    eq(a:count('wood'),11); eq(a:getSnapshot().revision,1); eq(a:getSnapshot().capacity,3)
    local restored=assert(I.new(cat,3,a:getItems()))
    eq(restored:count('wood'),11); eq(restored:getSnapshot().revision,0)
    eq(restored:remove('wood',11),true); eq(next(restored:getItems()),nil)
    eq(a:count('wood'),11)
end)
case('catalog compatibility checks only moved item IDs',function()
    local a=assert(I.new({wood=10,stone=5},3,{wood=10}))
    local b=assert(I.new({wood=1,stone=5},20))
    local beforeA,beforeB=a:getSnapshot(),b:getSnapshot()
    rejects('catalog-mismatch',I.transfer(a,b,'wood',1)); unchanged(a,beforeA); unchanged(b,beforeB)
    eq(b:add('wood',1),true)
    rejects('catalog-mismatch',I.exchange(a,b,{give={wood=1},take={wood=1}}))
    local c=assert(I.new({wood=10,potion=2},3))
    eq(I.transfer(a,c,'wood',10),true); eq(c:add('potion',1),true)
    rejects('unknown-item',I.transfer(c,a,'potion',1))
end)
case('numeric and malformed input rejection',function()
    local a=assert(I.new(cat,3,{wood=10})); local b=assert(I.new(cat,3,{stone=5}))
    local sa,sb=a:getSnapshot(),b:getSnapshot()
    for _,v in ipairs({0,-1,1.5,1000000001,0/0,math.huge,-math.huge,'1',true,{}}) do
        rejects('invalid-quantity',a:add('wood',v)); rejects('invalid-quantity',a:remove('wood',v))
        rejects('invalid-quantity',I.exchange(a,b,{give={wood=v}}))
    end
    for _,v in ipairs({-1,1.5,9007199254740992,0/0,math.huge,'0',false,{}}) do
        rejects('invalid-revision',a:apply({expectedRevision=v}))
        rejects('invalid-revision',a:resize(3,v))
        rejects('invalid-revision',I.exchange(a,b,{destinationRevision=v}))
    end
    for _,id in ipairs({'',string.rep('x',65),'with space','é','a\0b','bad/slash',{},false,1}) do
        rejects('invalid-item',a:add(id,1)); rejects('invalid-item',a:remove(id,1))
        eq(I.compileCatalog({[id]=1}),nil)
    end
    local valid=string.rep('x',64); local ids=assert(I.compileCatalog({[valid]=1,['quest:item-1.0']=1}))
    eq(assert(I.new(ids,2)):add(valid,1),true)
    rejects('invalid-transaction',a:apply(false)); rejects('invalid-offer',I.exchange(a,b,false))
    rejects('invalid-changes',a:apply({add=true})); rejects('unknown-field',a:apply({ammount=1}))
    rejects('unknown-field',I.exchange(a,b,{giev={wood=1}}))
    rejects('invalid-inventory',I.exchange({},b,{})); rejects('invalid-inventory',I.transfer(a,0/0,'wood',1))
    rejects('invalid-item',I.transfer(a,b,nil,1)); rejects('invalid-quantity',I.transfer(a,b,'wood',nil))
    rejects('invalid-quantity',I.transfer(a,b,'wood',0)); rejects('invalid-item',a:add(nil,1))
    rejects('unknown-item',a:remove('missing',1)); rejects('unknown-item',a:add('missing',1))
    rejects('invalid-inventory',a.apply({},{})); eq(a.count({},'wood'),nil)
    local bad=setmetatable({}, {__metatable=false,__index=function() error('metamethod executed') end})
    rejects('invalid-transaction',a:apply(bad)); rejects('invalid-changes',a:apply({add=bad}))
    rejects('invalid-offer',I.exchange(a,b,bad)); eq(I.compileCatalog(bad),nil)
    unchanged(a,sa); unchanged(b,sb)
end)
case('large exact quantities, stack edges and total limit',function()
    local a=assert(I.new({gold=1000000},10000,{gold=999999999}))
    eq(a:getSnapshot().usedSlots,1000); eq(a:add('gold',1),true); eq(a:count('gold'),1000000000)
    local before=a:getSnapshot(); rejects('quantity-limit',a:add('gold',1)); unchanged(a,before)
    eq(a:remove('gold',1000000),true); eq(a:getSnapshot().usedSlots,999)
    local b=assert(I.new({gold=1000000},10000,{gold=1000000000}))
    local sa,sb=a:getSnapshot(),b:getSnapshot()
    rejects('quantity-limit',I.transfer(a,b,'gold',1)); unchanged(a,sa); unchanged(b,sb)
    local single=assert(I.new({a=3},2)); eq(single:add('a',3),true); eq(single:getSpace(),1)
    eq(single:add('a',1),true); eq(single:getSpace(),0); eq(single:remove('a',1),true); eq(single:getSpace(),1)
end)
case('bounded catalog and transaction union',function()
    local definitions,initial={},{}
    for i=1,2048 do definitions['item'..i]=1; initial['item'..i]=1 end
    local shared=assert(I.compileCatalog(definitions)); local a=assert(I.new(shared,2048,initial))
    eq(a:getSpace(),0); eq(a:getSnapshot().revision,0)
    local remove,add={},{}
    for i=1,256 do remove['item'..i]=1 end
    add.item257=1
    local before=a:getSnapshot(); rejects('too-many-changes',a:apply({remove=remove,add=add})); unchanged(a,before)
    local b=assert(I.new(shared,2048,{item257=1}))
    rejects('too-many-changes',I.exchange(a,b,{give=remove,take=add})); unchanged(a,before)
    eq(b:count('item257'),1); eq(a:apply({remove=remove,add=remove}),true); unchanged(a,before)
    eq(a:apply({remove=remove}),true); eq(a:getSpace(),256)
    definitions.extra=1; eq(I.compileCatalog(definitions),nil)
    eq(I.new(shared,10001),nil); eq(I.new(shared,1,initial),nil)
    eq(I.compileCatalog({x=1000001}),nil); eq(I.compileCatalog({x=0}),nil)
end)
print('[InventoryManager][DIRECTED] PASS | '..cases..' cases | '..checks..' assertions')

end

-- Reduced independent model suite (5,000 operations).
do
-- Independent full-copy model: no incremental slot accounting or shared plans.
local seed, checks = 883217, 0
local function rand(n) seed = (seed * 48271) % 2147483647; return seed % n + 1 end
local function eq(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then error((label or 'mismatch') .. ': '..tostring(actual)..' ~= '..tostring(expected),2) end
end
local ids = {'wood','stone','sword','potion','gold','iron','key','gem','food'}
local definitions = {wood=10,stone=5,sword=1,potion=2,gold=100,iron=7,key=1,gem=3,food=4}
local function copy(map)
    local result = {}; for k,v in pairs(map) do result[k]=v end; return result
end
local function used(counts, catalog)
    local total=0
    for k,q in pairs(counts) do total=total+math.floor((q+catalog[k]-1)/catalog[k]) end
    return total
end
local function expectedRevision(m, rev) return rev==nil or rev==m.rev end
local function model(m, remove, add, rev)
    if not expectedRevision(m,rev) then return nil end
    local nextCounts=copy(m.counts)
    for id,q in pairs(remove or {}) do
        if not m.catalog[id] or type(q)~='number' or not(q>=1 and q<=1000000000 and q==math.floor(q)) or q>(m.counts[id] or 0) then return nil end
        nextCounts[id]=(nextCounts[id] or 0)-q
    end
    for id,q in pairs(add or {}) do
        if not m.catalog[id] or type(q)~='number' or not(q>=1 and q<=1000000000 and q==math.floor(q)) then return nil end
        nextCounts[id]=(nextCounts[id] or 0)+q
        if nextCounts[id]>1000000000 then return nil end
    end
    if used(nextCounts,m.catalog)>m.capacity then return nil end
    local changed=false
    for _,id in ipairs(ids) do
        if nextCounts[id]==0 then nextCounts[id]=nil end
        if nextCounts[id]~=m.counts[id] then changed=true end
    end
    return {counts=nextCounts,catalog=m.catalog,capacity=m.capacity,rev=m.rev+(changed and 1 or 0)}
end
local function revision(m)
    local choice=rand(5)
    if choice==1 then return m.rev+1 end
    if choice<=3 then return m.rev end
    return nil
end
local function changes(m, removal)
    local map={}
    for _=1,rand(4)-1 do
        local id=ids[rand(#ids)]
        if rand(12)==1 then id='unknown' end
        local q=rand(8)
        if removal and (m.counts[id] or 0)>0 and rand(4)~=1 then q=rand(m.counts[id]) end
        if rand(25)==1 then q=0/0 end
        if rand(25)==1 then q=-1 end
        map[id]=q
    end
    return map
end
local function compare(bag,m)
    local snap=bag:getSnapshot()
    local u=used(m.counts,m.catalog)
    eq(snap.usedSlots,u,'used'); eq(snap.freeSlots,m.capacity-u,'free'); eq(snap.capacity,m.capacity,'capacity'); eq(snap.revision,m.rev,'revision')
    local free,cap=bag:getSpace(); eq(free,m.capacity-u); eq(cap,m.capacity)
    for _,id in ipairs(ids) do
        eq(snap.items[id],m.counts[id],id..' snapshot'); eq(bag:count(id),m.catalog[id] and (m.counts[id] or 0) or nil,id..' count')
    end
    for id,q in pairs(snap.items) do eq(q,m.counts[id],'unexpected item '..id) end
    snap.items.wood=999999999; snap.revision=999999999
end
local function sameCatalogForMoves(m,n,give,take)
    for id in pairs(give) do if not m.catalog[id] or m.catalog[id]~=n.catalog[id] then return false end end
    for id in pairs(take) do if not n.catalog[id] or m.catalog[id]~=n.catalog[id] then return false end end
    return true
end
local totals={apply={0,0},preview={0,0},exchange={0,0},transfer={0,0},resize={0,0},restore={0,0}}
local function record(name,ok) local t=totals[name]; local n=ok and 1 or 2; t[n]=t[n]+1 end
local operations=0
for trial=1,10 do
    local bags,models={},{}
    local shared=assert(I.compileCatalog(definitions))
    for n=1,4 do
        local cat=copy(definitions)
        if n==3 then cat.iron=nil; cat.potion=3 elseif n==4 then cat.gem=nil; cat.wood=5 end
        local cap=rand(20)
        bags[n]=assert(I.new(n<=2 and shared or cat,cap)); models[n]={counts={},catalog=cat,capacity=cap,rev=0}
    end
    for _=1,500 do
        local a=rand(4); local b=rand(3); if b>=a then b=b+1 end
        local m,n=models[a],models[b]; local bag,other=bags[a],bags[b]
        local op=rand(12)
        if op<=4 then
            local remove,add,rev=changes(m,true),changes(m,false),revision(m)
            local wanted=model(m,remove,add,rev)
            local trans={remove=remove,add=add,expectedRevision=rev}
            if op==1 then
                local ok=bag:canApply(trans); eq(ok,wanted~=nil); record('preview',ok)
            else
                local ok=bag:apply(trans); eq(ok,wanted~=nil); record('apply',ok)
                if ok then models[a]=wanted end
            end
        elseif op<=8 then
            local give,take,ra,rb=changes(m,true),changes(n,true),revision(m),revision(n)
            local x,y=model(m,give,take,ra),model(n,take,give,rb)
            local ok=I.exchange(bag,other,{give=give,take=take,sourceRevision=ra,destinationRevision=rb})
            local want=x~=nil and y~=nil and sameCatalogForMoves(m,n,give,take)
            eq(ok,want,'exchange'); record('exchange',ok)
            if ok then
                for _,id in ipairs(ids) do eq((x.counts[id] or 0)+(y.counts[id] or 0),(m.counts[id] or 0)+(n.counts[id] or 0),'conservation') end
                models[a],models[b]=x,y
            end
        elseif op<=10 then
            local id=ids[rand(#ids)]; local qty=rand(8)
            if (m.counts[id] or 0)>0 and rand(2)==1 then qty=rand(m.counts[id]) end
            local give={[id]=qty}
            local x,y=model(m,give,{},nil),model(n,{},give,nil)
            local ok=I.transfer(bag,other,id,qty)
            eq(ok,x~=nil and y~=nil and sameCatalogForMoves(m,n,give,{}),'transfer'); record('transfer',ok)
            if ok then models[a],models[b]=x,y end
        elseif op==11 then
            local cap,rev=rand(30)-1,revision(m)
            local want=cap>=1 and cap>=used(m.counts,m.catalog) and expectedRevision(m,rev)
            local ok=bag:resize(cap,rev); eq(ok,want,'resize'); record('resize',ok)
            if ok and cap~=m.capacity then m.capacity=cap; m.rev=m.rev+1 end
        else
            local data=bag:getItems()
            if rand(4)==1 then data.unknown=1; eq(I.new(m.catalog,m.capacity,data),nil); record('restore',false)
            else bags[a]=assert(I.new(m.catalog,m.capacity,data)); m.rev=0; record('restore',true) end
        end
        for k=1,4 do compare(bags[k],models[k]) end
        operations=operations+1
        if operations % 500 == 0 then task.wait() end
    end
end
for _,name in ipairs({'apply','preview','exchange','transfer','resize','restore'}) do
    local t=totals[name]; assert(t[1]>0 and t[2]>0); print(name..': '..t[1]..' accepted / '..t[2]..' rejected')
end
print('FUZZ PASS: '..checks..' assertions; '..operations..' operations')

end

-- Roblox-specific checks, no HTTP requests or DataStore writes.
local http = game:GetService("HttpService")
local catalog = assert(I.compileCatalog({["quest:item-1.0"] = 10, stone = 5}))
local original = assert(I.new(catalog, 3, {["quest:item-1.0"] = 11, stone = 5}))
local encoded = http:JSONEncode(original:getItems())
local decoded = http:JSONDecode(encoded)
local restored = assert(I.new(catalog, 3, decoded))
assert(restored:count("quest:item-1.0") == 11 and restored:count("stone") == 5 and restored:getSpace() == 0)
print("[InventoryManager][PASS] Roblox JSON round trip")

local frozenCatalog = table.freeze({wood = 10, stone = 5})
local frozenInitial = table.freeze({wood = 10})
local bag = assert(I.new(frozenCatalog, 2, frozenInitial))
local transaction = table.freeze({remove = table.freeze({wood = 10}), add = table.freeze({stone = 5})})
assert(bag:apply(transaction) and bag:count("wood") == 0 and bag:count("stone") == 5 and frozenInitial.wood == 10)
print("[InventoryManager][PASS] Roblox frozen input tables")

local folder = Instance.new("Folder")
local accepted = bag:add("wood", folder)
local invalid = I.new(folder, 2)
folder:Destroy()
assert(not accepted and invalid == nil and bag:count("stone") == 5 and bag:getSnapshot().revision == 1)
print("[InventoryManager][PASS] Roblox Instance input rejection")
print("[InventoryManager][FINAL] PASS | 12 directed + 5000 model operations + 3 Roblox checks")
