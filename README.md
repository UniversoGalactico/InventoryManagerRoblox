# InventoryManagerRoblox

**Add items, craft recipes, trade and upgrade bag capacity without partial inventory changes.**

One server-side ModuleScript. No dependencies.

[![Tests](https://github.com/UniversoGalactico/InventoryManagerRoblox/actions/workflows/tests.yml/badge.svg)](https://github.com/UniversoGalactico/InventoryManagerRoblox/actions/workflows/tests.yml) · [Releases](https://github.com/UniversoGalactico/InventoryManagerRoblox/releases) · [MIT](LICENSE)

Imagine a player crafts a sword without enough room in their bag. Rather than taking their materials and then failing to award the sword, the inventory rejects the entire operation. The same rule applies to trading.

**Stable release:** [v1.0.0](https://github.com/UniversoGalactico/InventoryManagerRoblox/releases/tag/v1.0.0) is published. The [release CI](https://github.com/UniversoGalactico/InventoryManagerRoblox/actions/runs/46090817114) passed native Luau and portable Lua checks. The maintainer reported all Studio checks passed on the implementation before the version-only change. This is regression evidence, not a production certification.

[Guía en español](docs/GUIA_ES.md) · [API reference](docs/API.md) · [Game examples](docs/EXAMPLES.md) · [Testing](docs/TESTING.md) · [Audit](AUDIT.md)

## Install in Roblox Studio

1. Create a ModuleScript named `InventoryManagerRoblox` in ServerScriptService.
2. Paste [InventoryManagerRoblox.lua](InventoryManagerRoblox.lua).
3. Create a separate server Script and try this:

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local catalog = {wood = 10, sword = 1} -- items per stack
local bag = assert(Inventory.new(catalog, 3)) -- 3 stack slots

assert(bag:add("wood", 20))
assert(bag:apply({remove = {wood = 10}, add = {sword = 1}}))
print(bag:count("sword")) -- 1
print(bag:getSpace()) -- 1 free slot, 3 total
```

Capacity counts stacks automatically: 11 wood with a stack size of 10 occupies two slots. There are no physical slot positions. Two swords with stack size 1 are still identical copies, not separately identified objects.

## Trade without partial updates

```lua
local Inventory = require(game.ServerScriptService.InventoryManagerRoblox)
local catalog = assert(Inventory.compileCatalog({wood = 10, stone = 5}))
local alice = assert(Inventory.new(catalog, 1, {wood = 10}))
local bob = assert(Inventory.new(catalog, 1, {stone = 5}))

local ok, reason = Inventory.exchange(alice, bob, {
    give = {wood = 10}, -- Alice gives Bob wood
    take = {stone = 5}, -- Bob gives Alice stone
})
if not ok then warn(reason) end
```

Both bags are full before and after this trade. If either side cannot afford or receive the complete offer, neither bag changes. For real trade UI, capture and check both inventory revisions, and validate ownership and consent on the server. See [examples](docs/EXAMPLES.md).

## Everyday operations

| Goal | Method |
| --- | --- |
| Create a bag | `Inventory.new(catalog, slots, initial?)` |
| Reuse one catalog for many players | `Inventory.compileCatalog(definitions)` |
| Add/remove a quantity | `bag:add(id, amount)` / `bag:remove(id, amount)` |
| Craft or buy with item inputs | `bag:apply({remove = ..., add = ...})` |
| Preview a transaction | `bag:canApply(transaction)` |
| Move one item type | `Inventory.transfer(a, b, id, amount)` |
| Exchange multiple item types | `Inventory.exchange(a, b, offer)` |
| Change bag capacity | `bag:resize(slots)` |
| Read quantity / space | `bag:count(id)` / `bag:getSpace()` |
| Save a detached item map | `bag:getItems()` |
| Read counts, space and revision | `bag:getSnapshot()` |

Always check the returned success value. A preview is not a reservation. A snapshot revision is local to that inventory instance, not a transaction ID or authentication token.

## What this library does not do

This is an in-memory stackable inventory, not DataStore persistence, economy, equipment, UI, trading consent, unique weapon attributes, physical slots, or cross-server transactions. The server must own inventories, item definitions, pricing, recipes and permission checks. Do not forward arbitrary client offers into `apply` or `exchange`.

Run the [importable Studio test](examples/InventoryManager_Studio_Test.rbxmx) in a test place; no external assets are required. The [audit](AUDIT.md) documents the test scope and measured trade-offs. MIT license.
