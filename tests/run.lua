local I = require(_VERSION == 'Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')
local assertions = 0
local function eq(a,b) assertions=assertions+1; assert(a==b,tostring(a)..' ~= '..tostring(b)) end
local catalog={wood=10,stone=5,sword=1}
local a=assert(I.new(catalog,3,{wood=10,stone=5})); catalog.wood=1
local b=assert(I.new({wood=10,stone=5,sword=1},1))
eq(a:getSpace(),1); eq(a:add('wood',10),true); eq(a:getSpace(),0)
eq(a:add('stone',1),false); eq(a:count('stone'),5)
eq(a:apply({remove={wood=10},add={sword=1}}),true); eq(a:getSpace(),0)
eq(a:apply({remove={wood=11},add={wood=11}}),false); eq(a:count('wood'),10)
eq(I.transfer(a,b,'wood',10),true); eq(a:count('wood'),0); eq(b:count('wood'),10)
eq(I.transfer(a,b,'sword',1),false); eq(a:count('sword'),1)
eq(I.transfer(b,b,'wood',1),false)
local detached=b:getItems(); detached.wood=0; eq(b:count('wood'),10)
for _,v in ipairs({0,-1,0/0,math.huge,1.5,'1',{},false}) do eq(a:add('wood',v),false); eq(a:remove('wood',v),false) end
eq(a:add('wood',nil),false); eq(a:add(nil,1),false); eq(a:apply({add=false}),false); eq(a:apply({unknown={}}),false)
eq(a:apply(setmetatable({}, {__index=function() error('must not run') end})),false)
eq(I.new({x=0},1),nil); eq(I.new({},1),nil); eq(I.new({x=1},0),nil); eq(I.new({x=1},1,{x=2}),nil)
local big={}; for n=1,300 do big['item'..n]=1 end
local full=assert(I.new(big,300,big)); eq(full:getSpace(),0); eq(full:apply({remove=big}),false); eq(full:count('item1'),1)
local restored=assert(I.new(big,300,full:getItems())); eq(restored:getSpace(),0)
local other=assert(I.new({wood=1},100)); eq(I.transfer(b,other,'wood',1),false)
-- Independent model: full copy plus recalculated capacity, two inventories.
local seed=295377
local function rand(n) seed=(seed*48271)%2147483647; return seed%n+1 end
local ids={'wood','stone','sword'}; local cat={wood=10,stone=5,sword=1}
local function copy(t) local c={}; for k,v in pairs(t) do c[k]=v end; return c end
local function used(t) local u=0; for k,v in pairs(t) do u=u+math.ceil(v/cat[k]) end; return u end
local function model(t,cap,remove,add)
    local result=copy(t)
    for k,v in pairs(remove) do if (result[k] or 0)<v then return nil end; result[k]=result[k]-v end
    for k,v in pairs(add) do result[k]=(result[k] or 0)+v end
    if used(result)>cap then return nil end
    return result
end
local operations=0
for trial=1,200 do
    local caps={rand(20),rand(20)}; local inv={assert(I.new(cat,caps[1])),assert(I.new(cat,caps[2]))}; local m={{},{}}
    for j=1,500 do
        local i=rand(2); local k=3-i; local id=ids[rand(3)]; local amount=rand(20)
        if rand(3)==1 then
            local from=model(m[i],caps[i],{[id]=amount},{})
            local into=model(m[k],caps[k],{},{[id]=amount})
            local ok=I.transfer(inv[i],inv[k],id,amount); eq(ok,from~=nil and into~=nil)
            if ok then m[i],m[k]=from,into end
        else
            local remove,add={},{}
            for _,name in ipairs(ids) do if rand(3)==1 then remove[name]=rand(8) end; if rand(3)==1 then add[name]=rand(12) end end
            local expected=model(m[i],caps[i],remove,add)
            local ok=inv[i]:apply({remove=remove,add=add}); eq(ok,expected~=nil)
            if ok then m[i]=expected end
        end
        for n=1,2 do
            eq(inv[n]:getSpace(),caps[n]-used(m[n]))
            local snapshot=inv[n]:getItems()
            for _,name in ipairs(ids) do eq(inv[n]:count(name),m[n][name] or 0); eq(snapshot[name],(m[n][name] or 0)>0 and m[n][name] or nil) end
        end
        operations=operations+1
    end
end
print('PASS: '..assertions..' assertions; '..operations..' model operations')
