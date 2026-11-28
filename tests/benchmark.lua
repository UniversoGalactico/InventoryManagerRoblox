-- Synthetic portable benchmark; NOT a Roblox server performance measurement.
-- Optional: lua5.4 tests/benchmark.lua path/to/0.1.0/InventoryManagerRoblox.lua
local function gc() collectgarbage('collect'); collectgarbage('collect'); return collectgarbage('count') end
local function median(values) table.sort(values); return values[math.floor(#values/2)+1] end
local function workload(I,shared)
    local catalog={wood=10,stone=5,sword=1}
    if shared then catalog=assert(I.compileCatalog(catalog)) end
    local a=assert(I.new(catalog,50,{wood=100,stone=50}))
    local b=assert(I.new(catalog,50,{wood=100,stone=50}))
    local start=os.clock()
    for _=1,50000 do
        assert(a:add('wood',1)); assert(a:remove('wood',1))
        assert(a:apply({remove={wood=1,stone=1},add={wood=1,stone=1}}))
        assert(I.transfer(a,b,'wood',1)); assert(I.transfer(b,a,'wood',1))
    end
    assert(a:count('wood')==100 and b:count('wood')==100)
    return os.clock()-start
end
local function memory(I,shared)
    local catalog={}; for i=1,2048 do catalog['item'..i]=10 end
    local baseline=gc()
    if shared then catalog=assert(I.compileCatalog(catalog)) end
    local bags={}; local start=os.clock()
    for i=1,500 do bags[i]=assert(I.new(catalog,10,{item1=10,item2=10})) end
    local elapsed=os.clock()-start; local retained=gc()-baseline
    assert(bags[500]:count('item1')==10)
    return elapsed,retained
end
local function report(I,shared)
    local times={}
    for i=1,5 do gc(); times[i]=workload(I,shared) end
    local setup,heap=memory(I,shared)
    print(string.format('%s %s | median %.4f s / 250000 operations | 500 inventory setup %.4f s | retained %.1f KiB',
        I.VERSION,shared and 'compiled' or 'raw',median(times),setup,heap))
end
if arg and arg[1] then report(assert(loadfile(arg[1]))(),false) end
local I=require('InventoryManagerRoblox'); report(I,false); report(I,true)
