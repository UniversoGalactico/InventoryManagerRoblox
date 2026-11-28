-- InventoryManagerRoblox 1.0.0 | server-side, fungible item counts.
local InventoryManager = { VERSION = "1.0.0" }
local Methods = {}
local MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10000, 1000000
local MAX_QUANTITY, MAX_CHANGES = 1000000000, 256
local MAX_REVISION = 9007199254740991

-- Registry values contain only plain, copied data and never reference their keys.
local states = setmetatable({}, {__mode = "k"})
local catalogs = setmetatable({}, {__mode = "k"})
local function readOnly()
    error("Inventory objects are read-only; use the inventory methods", 2)
end
local inventoryMetatable = {__index = Methods, __newindex = readOnly, __metatable = "InventoryManager"}
local catalogMetatable = {__newindex = readOnly, __metatable = "InventoryCatalog"}

local function integer(value, min, max)
    return type(value) == "number" and value >= min and value <= max and value % 1 == 0
end

local function plain(value)
    return type(value) == "table" and getmetatable(value) == nil
end

-- Stable machine IDs, not localized display names. Safe ASCII for saved keys.
local function validId(id)
    return type(id) == "string" and #id > 0 and #id <= 64
        and not string.find(id, "[^A-Za-z0-9_.:-]")
end

local function stateOf(inventory)
    if type(inventory) == "table" then return states[inventory] end
    return nil
end

local function copyMap(map)
    local result = {}
    for id, value in pairs(map) do result[id] = value end
    return result
end

local function copyCatalog(catalog)
    if not plain(catalog) then return nil, "invalid-catalog" end
    local copy, count = {}, 0
    for id, stackSize in pairs(catalog) do
        count = count + 1
        if count > MAX_ITEMS then return nil, "catalog-too-large" end
        if not validId(id) or not integer(stackSize, 1, MAX_STACK) then
            return nil, "invalid-catalog-item"
        end
        copy[id] = stackSize
    end
    if count == 0 then return nil, "empty-catalog" end
    return copy
end

-- Optional reusable validated catalog. All inventories share its private copy.
function InventoryManager.compileCatalog(definitions)
    local copy, reason = copyCatalog(definitions)
    if not copy then return nil, reason end
    local catalog = setmetatable({}, catalogMetatable)
    catalogs[catalog] = copy
    return catalog
end

local function slots(quantity, stackSize)
    return math.ceil(quantity / stackSize)
end

local function validateChange(state, id, quantity)
    -- Known IDs already passed catalog validation. Avoid scanning them again.
    if type(id) ~= "string" or state.catalog[id] == nil then
        if not validId(id) then return false, "invalid-item" end
        return false, "unknown-item", id
    end
    if not integer(quantity, 1, MAX_QUANTITY) then return false, "invalid-quantity", id end
    return true
end

-- Plan holds final quantities only; zero is retained until commit so that
-- the union of removals and additions is counted exactly once per item.
local function prepare(state, remove, add, limit)
    local result, count = {}, 0
    if remove ~= nil then
        if not plain(remove) then return nil, "invalid-changes" end
        for id, quantity in pairs(remove) do
            local ok, reason, detail = validateChange(state, id, quantity)
            if not ok then return nil, reason, detail end
            count = count + 1
            if count > limit then return nil, "too-many-changes" end
            local before = state.counts[id] or 0
            if quantity > before then return nil, "insufficient-items", id end
            result[id] = before - quantity
        end
    end
    if add ~= nil then
        if not plain(add) then return nil, "invalid-changes" end
        for id, quantity in pairs(add) do
            local ok, reason, detail = validateChange(state, id, quantity)
            if not ok then return nil, reason, detail end
            local after = result[id]
            if after == nil then
                count = count + 1
                if count > limit then return nil, "too-many-changes" end
                after = state.counts[id] or 0
            end
            after = after + quantity
            if after > MAX_QUANTITY then return nil, "quantity-limit", id end
            result[id] = after
        end
    end

    local used, changed = state.used, false
    for id, after in pairs(result) do
        local before = state.counts[id] or 0
        if after ~= before then changed = true end
        local stack = state.catalog[id]
        used = used + slots(after, stack) - slots(before, stack)
    end
    -- Only the final capacity matters, not intermediate item processing order.
    if used > state.capacity then return nil, "inventory-full" end
    if changed and state.revision >= MAX_REVISION then return nil, "revision-limit" end
    return {counts = result, used = used, changed = changed}
end

-- Called only for a fully validated plan. No callbacks or yields.
local function commit(state, plan)
    for id, quantity in pairs(plan.counts) do
        if quantity == 0 then state.counts[id] = nil else state.counts[id] = quantity end
    end
    state.used = plan.used
    if plan.changed then state.revision = state.revision + 1 end
end

local function checkRevision(state, expected)
    if expected == nil then return true end
    if not integer(expected, 0, MAX_REVISION) then return false, "invalid-revision" end
    if expected ~= state.revision then return false, "stale-revision" end
    return true
end

function InventoryManager.new(catalog, maxSlots, initial)
    if not integer(maxSlots, 1, MAX_SLOTS) then return nil, "invalid-capacity" end
    local definitions = type(catalog) == "table" and catalogs[catalog] or nil
    if not definitions then
        local reason
        definitions, reason = copyCatalog(catalog)
        if not definitions then return nil, reason end
    end
    local state = {catalog = definitions, capacity = maxSlots, used = 0, counts = {}, revision = 0}
    if initial ~= nil then
        local plan, reason, detail = prepare(state, nil, initial, MAX_ITEMS)
        if not plan then return nil, reason, detail end
        -- Initial plans contain only positive counts; take ownership of the
        -- fresh map directly. A load begins a new revision history at zero.
        state.counts, state.used = plan.counts, plan.used
    end
    local inventory = setmetatable({}, inventoryMetatable)
    states[inventory] = state
    return inventory
end

local function planTransaction(state, transaction)
    if not state then return nil, "invalid-inventory" end
    if not plain(transaction) then return nil, "invalid-transaction" end
    for key in pairs(transaction) do
        if key ~= "remove" and key ~= "add" and key ~= "expectedRevision" then
            return nil, "unknown-field"
        end
    end
    local ok, reason = checkRevision(state, transaction.expectedRevision)
    if not ok then return nil, reason end
    return prepare(state, transaction.remove, transaction.add, MAX_CHANGES)
end

function Methods:apply(transaction)
    local state = stateOf(self)
    local plan, reason, detail = planTransaction(state, transaction)
    if not plan then return false, reason, detail end
    commit(state, plan)
    return true
end

-- Preview is a snapshot check, not a reservation. Recheck on actual apply.
function Methods:canApply(transaction)
    local plan, reason, detail = planTransaction(stateOf(self), transaction)
    if not plan then return false, reason, detail end
    return true
end

function Methods:add(id, quantity)
    if not validId(id) then return false, "invalid-item" end
    if not integer(quantity, 1, MAX_QUANTITY) then return false, "invalid-quantity" end
    return Methods.apply(self, {add = {[id] = quantity}})
end

function Methods:remove(id, quantity)
    if not validId(id) then return false, "invalid-item" end
    if not integer(quantity, 1, MAX_QUANTITY) then return false, "invalid-quantity" end
    return Methods.apply(self, {remove = {[id] = quantity}})
end

-- Upgrade or shrink capacity without silently discarding any item.
function Methods:resize(maxSlots, expectedRevision)
    local state = stateOf(self)
    if not state then return false, "invalid-inventory" end
    if not integer(maxSlots, 1, MAX_SLOTS) then return false, "invalid-capacity" end
    local ok, reason = checkRevision(state, expectedRevision)
    if not ok then return false, reason end
    if maxSlots < state.used then return false, "inventory-full" end
    if maxSlots ~= state.capacity then
        if state.revision >= MAX_REVISION then return false, "revision-limit" end
        state.capacity = maxSlots
        state.revision = state.revision + 1
    end
    return true
end

function Methods:count(id)
    local state = stateOf(self)
    if not state then return nil, "invalid-inventory" end
    if type(id) ~= "string" or state.catalog[id] == nil then return nil, "unknown-item" end
    return state.counts[id] or 0
end

function Methods:getSpace()
    local state = stateOf(self)
    if not state then return nil, "invalid-inventory" end
    return state.capacity - state.used, state.capacity
end

function Methods:getItems()
    local state = stateOf(self)
    if not state then return nil, "invalid-inventory" end
    return copyMap(state.counts)
end

function Methods:getSnapshot()
    local state = stateOf(self)
    if not state then return nil, "invalid-inventory" end
    return {
        items = copyMap(state.counts), capacity = state.capacity,
        usedSlots = state.used, freeSlots = state.capacity - state.used,
        revision = state.revision,
    }
end

-- Atomic exchange in one serial server context. Both sides are prepared
-- against their original counts, then both committed. No partial transfers.
-- give = items from source to destination; take = the opposite direction.
function InventoryManager.exchange(source, destination, offer)
    local a, b = stateOf(source), stateOf(destination)
    if not a or not b then return false, "invalid-inventory" end
    if a == b then return false, "same-inventory" end
    if not plain(offer) then return false, "invalid-offer" end
    for key in pairs(offer) do
        if key ~= "give" and key ~= "take" and key ~= "sourceRevision" and key ~= "destinationRevision" then
            return false, "unknown-field"
        end
    end
    local ok, reason = checkRevision(a, offer.sourceRevision)
    if not ok then return false, reason, "source" end
    ok, reason = checkRevision(b, offer.destinationRevision)
    if not ok then return false, reason, "destination" end

    local out, why, detail = prepare(a, offer.give, offer.take, MAX_CHANGES)
    if not out then return false, why, detail end
    local into
    into, why, detail = prepare(b, offer.take, offer.give, MAX_CHANGES)
    if not into then return false, why, detail end
    -- Equal ID and stack limit are necessary; the game still owns item meaning.
    for id in pairs(out.counts) do
        if a.catalog[id] ~= b.catalog[id] then return false, "catalog-mismatch", id end
    end
    commit(a, out)
    commit(b, into)
    return true
end

function InventoryManager.transfer(source, destination, id, quantity)
    if not stateOf(source) or not stateOf(destination) then return false, "invalid-inventory" end
    if rawequal(source, destination) then return false, "same-inventory" end
    if not validId(id) then return false, "invalid-item" end
    if not integer(quantity, 1, MAX_QUANTITY) then return false, "invalid-quantity" end
    return InventoryManager.exchange(source, destination, {give = {[id] = quantity}})
end

return InventoryManager
