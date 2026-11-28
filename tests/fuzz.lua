do
local I = require(_VERSION == 'Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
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
for trial=1,240 do
    local bags,models={},{}
    local shared=assert(I.compileCatalog(definitions))
    for n=1,4 do
        local cat=copy(definitions)
        if n==3 then cat.iron=nil; cat.potion=3 elseif n==4 then cat.gem=nil; cat.wood=5 end
        local cap=rand(20)
        bags[n]=assert(I.new(n<=2 and shared or cat,cap)); models[n]={counts={},catalog=cat,capacity=cap,rev=0}
    end
    for _=1,1000 do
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
    end
end
for _,name in ipairs({'apply','preview','exchange','transfer','resize','restore'}) do
    local t=totals[name]; assert(t[1]>0 and t[2]>0); print(name..': '..t[1]..' accepted / '..t[2]..' rejected')
end
print('FUZZ PASS: '..checks..' assertions; '..operations..' operations')
