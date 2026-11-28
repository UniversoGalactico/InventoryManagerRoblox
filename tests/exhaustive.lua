-- All valid starting states for two item types, capacities 1..3, bounded offers.
local I=require(_VERSION=='Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
local catalog=assert(I.compileCatalog({a=2,b=1}))
local function used(a,b) return math.floor((a+1)/2)+b end
local function map(a,b)
    local result={}; if a>0 then result.a=a end; if b>0 then result.b=b end; return result
end
local states={}
for cap=1,3 do for a=0,6 do for b=0,3 do
    if used(a,b)<=cap then states[#states+1]={cap=cap,a=a,b=b} end
end end end
local function compare(inv,s,a,b,revision)
    local v=inv:getSnapshot()
    assert(v.capacity==s.cap and v.usedSlots==used(a,b) and v.freeSlots==s.cap-used(a,b))
    assert(inv:count('a')==a and inv:count('b')==b and v.revision==revision)
    assert(v.items.a==(a>0 and a or nil) and v.items.b==(b>0 and b or nil))
    for k in pairs(v.items) do assert(k=='a' or k=='b') end
end
local checked,accepted=0,0
for _,s in ipairs(states) do for _,t in ipairs(states) do
    for ga=0,2 do for gb=0,2 do for ta=0,2 do for tb=0,2 do
        local a=assert(I.new(catalog,s.cap,map(s.a,s.b)))
        local b=assert(I.new(catalog,t.cap,map(t.a,t.b)))
        local sa,sb=s.a-ga+ta,s.b-gb+tb
        local da,db=t.a-ta+ga,t.b-tb+gb
        local expected=ga<=s.a and gb<=s.b and ta<=t.a and tb<=t.b
            and used(sa,sb)<=s.cap and used(da,db)<=t.cap
        local ok=I.exchange(a,b,{give=map(ga,gb),take=map(ta,tb),sourceRevision=0,destinationRevision=0})
        assert(ok==expected,'exchange domain mismatch')
        if ok then
            local changed=(ga~=ta or gb~=tb) and 1 or 0
            compare(a,s,sa,sb,changed); compare(b,t,da,db,changed)
            assert(sa+da==s.a+t.a and sb+db==s.b+t.b)
            -- The inverse of an accepted exchange restores both original bags.
            assert(I.exchange(a,b,{give=map(ta,tb),take=map(ga,gb),sourceRevision=changed,destinationRevision=changed}))
            compare(a,s,s.a,s.b,2*changed); compare(b,t,t.a,t.b,2*changed)
            accepted=accepted+1
        else compare(a,s,s.a,s.b,0); compare(b,t,t.a,t.b,0) end
        checked=checked+1
    end end end end
end end
local localChecked,localAccepted=0,0
for _,s in ipairs(states) do
    for ra=0,2 do for rb=0,2 do for aa=0,2 do for ab=0,2 do
        local bag=assert(I.new(catalog,s.cap,map(s.a,s.b)))
        local a,b=s.a-ra+aa,s.b-rb+ab
        local expected=ra<=s.a and rb<=s.b and used(a,b)<=s.cap
        local txn={remove=map(ra,rb),add=map(aa,ab),expectedRevision=0}
        assert(bag:canApply(txn)==expected); compare(bag,s,s.a,s.b,0)
        assert(bag:apply(txn)==expected)
        if expected then compare(bag,s,a,b,(a~=s.a or b~=s.b) and 1 or 0); localAccepted=localAccepted+1
        else compare(bag,s,s.a,s.b,0) end
        localChecked=localChecked+1
    end end end end
end
print('EXHAUSTIVE PASS: '..#states..' starting states; '..checked..' exchange cases ('..accepted..' accepted and reversed); '..localChecked..' local cases ('..localAccepted..' accepted)')
