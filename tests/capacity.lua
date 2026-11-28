-- Full shared catalogs and repeated atomic exchanges between independent players.
local I=require(_VERSION=='Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
local catalog,initial,ids={},{},{}
for i=1,2048 do
    local id='item'..i; ids[i]=id; catalog[id]=1+i%10; initial[id]=catalog[id]
end
local shared=assert(I.compileCatalog(catalog))
local bags={}
local N=128
for i=1,N do bags[i]=assert(I.new(shared,2048,initial)) end
local exchanges=0
for round=1,512 do
    for i=1,N,2 do
        local j=((i+2*(round-1)-1)%N)+1
        local a,b=bags[j],bags[j+1]
        local x=ids[(round+i-1)%#ids+1]; local y=ids[(round+i+1023)%#ids+1]
        assert(x~=y)
        local offer={give={[x]=catalog[x]},take={[y]=catalog[y]}}
        assert(I.exchange(a,b,offer))
        assert(a:count(x)==0 and a:count(y)==2*catalog[y] and b:count(x)==2*catalog[x] and b:count(y)==0)
        assert(a:getSpace()==0 and b:getSpace()==0)
        assert(I.exchange(a,b,{give=offer.take,take=offer.give}))
        assert(a:count(x)==catalog[x] and b:count(y)==catalog[y] and a:getSpace()==0 and b:getSpace()==0)
        exchanges=exchanges+2
    end
end
for _,bag in ipairs(bags) do
    local s=bag:getSnapshot(); assert(s.usedSlots==2048 and s.freeSlots==0 and s.revision==1024)
    local n=0; for id,q in pairs(s.items) do assert(q==initial[id]); n=n+1 end; assert(n==2048)
end
print('CAPACITY PASS: '..N..' inventories; '..(N*#ids)..' occupied item records; '..exchanges..' exchanges')
