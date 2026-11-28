# Practical game examples

Each example assumes a server Script, with the module installed in ServerScriptService.

## 1. Crafting

Store recipes on the server. The client may request a recipe ID, not arbitrary input/output maps.

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local catalog = assert(Inventory.compileCatalog({wood = 10, stone = 10, axe = 1}))
local bag = assert(Inventory.new(catalog, 3, {wood = 10, stone = 10}))
local recipes = {
    axe = {remove = {wood = 5, stone = 3}, add = {axe = 1}},
}
local function craft(recipeId)
    if type(recipeId) ~= "string" then return false, "invalid-recipe" end
    local recipe = recipes[recipeId]
    if not recipe then return false, "unknown-recipe" end
    return bag:apply(recipe)
end
local ok, reason = craft("axe")
if not ok then warn(reason) end
```

Check game-specific permissions, crafting station and cooldown in the server handler before calling `craft`.

## 2. Trading with stale offer protection

The server records an agreed offer and the two exact inventory instances. Revisions are captured when the offer is agreed to; never simply replace them with the latest values at commit time.

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local catalog = assert(Inventory.compileCatalog({wood = 10, stone = 5}))
local a = assert(Inventory.new(catalog, 1, {wood = 10}))
local b = assert(Inventory.new(catalog, 1, {stone = 5}))

-- Server-created offer, after both players consent to this exact proposal.
local agreed = {
    give = {wood = 10}, take = {stone = 5},
    sourceRevision = a:getSnapshot().revision,
    destinationRevision = b:getSnapshot().revision,
}
local ok, reason = Inventory.exchange(a, b, agreed)
if not ok then
    warn("Trade rejected:", reason)
end
```

A real trade service must validate both players, consent, session identity, distance/rules, rate limits and single-use offer consumption. If a bag was replaced or the offer expired, reject it even if a revision number matches. Revisions are not persistent transaction IDs.

## 3. Saving and loading

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local catalog = assert(Inventory.compileCatalog({wood = 10, sword = 1}))
local bag = assert(Inventory.new(catalog, 10, {wood = 15}))
local saved = {schema = 1, items = bag:getItems()}
-- Pass this plain data to your existing persistence layer.

-- On load: migrate older schemas first, then use trusted capacity.
local function restore(data, trustedCapacity)
    if type(data) ~= "table" or getmetatable(data) ~= nil or data.schema ~= 1 or type(data.items) ~= "table" then
        return nil, "unsupported-data"
    end
    return Inventory.new(catalog, trustedCapacity, data.items)
end
local restored, reason = restore(saved, 10)
if not restored then warn(reason) end
```

This does not write to DataStore. If restore fails, quarantine or migrate the original data; do not silently create an empty bag and overwrite the save. On a real server use session locking and an authoritative saved schema.

## 4. Capacity upgrades and UI

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local bag = assert(Inventory.new({wood = 10}, 5, {wood = 30}))
local ok, reason = bag:resize(10) -- after validating the upgrade
if ok then
    local snapshot = bag:getSnapshot()
    print(snapshot.freeSlots, snapshot.capacity, snapshot.revision)
else
    warn(reason)
end
```

Publish a sanitized snapshot to the owning client as needed. Keep the bag itself on the server. A resize is not atomic with a separately stored purchase/currency debit; coordinate that in your economy layer.
