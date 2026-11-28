# API reference — 1.0.0

[Quick start](../README.md) · [Game examples](EXAMPLES.md)

## Catalog and inventory

A catalog is a plain map of stable item ID strings to positive integer stack sizes. IDs use 1–64 ASCII bytes from `A-Z`, `a-z`, `0-9`, `_`, `.`, `:`, `-`. Localized display names belong to game data, not the ID. This is stricter than 0.1.0; migrate any existing IDs that violate the new format before loading.

| Method | Contract |
| --- | --- |
| `Inventory.compileCatalog(definitions)` | Validate and copy a catalog once. Returns an opaque handle or `nil, reason`. The handle may be reused across inventories. |
| `Inventory.new(catalog, slots, initial?)` | Accepts a raw catalog or compiled handle. Returns a new bag or `nil, reason, detail?`. Initial is a map of positive quantities; nil/empty means empty. Rejects invalid, unknown or oversized saved contents rather than deleting items. |
| `bag:add(id, quantity)` / `bag:remove(id, quantity)` | All-or-nothing adjustment of one item type. |
| `bag:apply(transaction)` | All-or-nothing removal/addition maps. Optional `expectedRevision`. Removals must be owned before additions. |
| `bag:canApply(transaction)` | Same validation without mutation. Not a reservation. |
| `Inventory.transfer(source, destination, id, quantity)` | One-way atomic move of one type; same rules as `exchange`. |
| `Inventory.exchange(source, destination, offer)` | `give` moves source to destination; `take` moves destination to source. Both sides validate original holdings and final capacity. Optional `sourceRevision`, `destinationRevision`. |
| `bag:resize(slots, expectedRevision?)` | Change capacity if contents fit. Never discards items. |
| `bag:count(id)` | Quantity (0 for known but absent item), or nil and reason for unknown item/invalid inventory. |
| `bag:getSpace()` | Free stack slots, total slots. |
| `bag:getItems()` | Detached map of positive quantities. |
| `bag:getSnapshot()` | Detached `{items, capacity, usedSlots, freeSlots, revision}`. |

All mutations return `true` or `false, reason, detail?`. Use colon for bag methods, dot for module functions. Ordinary assignments to opaque bag/catalog objects throw; use the methods. Do not use raw/debug operations to mutate library internals.

## Rules

- `apply` accepts exactly `remove`, `add`, `expectedRevision`. `exchange` accepts exactly `give`, `take`, `sourceRevision`, `destinationRevision`. Nil maps are empty; empty transactions succeed without changing anything.
- Every supplied quantity must be a positive integer. Zero entries, fractions, infinity, NaN, unknown IDs, and metatable-bearing maps are rejected. The same ID may occur in both maps; outgoing quantities must already exist on that side. Incoming items cannot pay outgoing requirements.
- Capacity is `sum(ceil(quantity / stackSize))` over present items. Evaluate final capacity, not intermediate order. The union of changed IDs counts once per ID, even if both maps contain that ID.
- For exchange, both bags must be different and know each moved ID with identical stack sizes. Game code must ensure the item meaning is identical; a matching string and stack size alone do not prove that.
- Revision starts at 0, even when loading saved contents. It increments once per successful state-changing operation (including resizing), never for preview, rejected commands, or net no-op. In an exchange, each bag with changed contents increments once. The optional expected revision must match the current bag revision. In exchange a revision error's detail identifies `source` or `destination`. Revisions do not persist and are not globally unique or a replay/authorization mechanism. Associate an offer with exact server-owned bag instances and consent.
- Error order is not guaranteed when several conditions fail; map iteration order is unspecified. `detail` may be an item ID or revision side. Inspect the error code, not a particular ordering. `true` means a valid operation; it may be a no-op.

## Limits

| Field | Bound |
| --- | --- |
| Catalog entries | 1–2,048 |
| Capacity | 1–10,000 stack slots |
| Stack size | 1–1,000,000 |
| Quantity per item | 1–1,000,000,000 if capacity also permits |
| Distinct item IDs in one transaction / offer | 0–256 |
| Initial load | up to 2,048 item IDs |
| Revision | 0–9,007,199,254,740,991 (safe integer) |

At revision saturation, mutations that would change state reject with `revision-limit`; valid no-ops still succeed. These are input bounds, not server performance recommendations. All integer sums used for capacity are well below the exact-integer limit for Luau doubles.

## Error codes

| Category | Reasons |
| --- | --- |
| Construction | `invalid-catalog`, `invalid-catalog-item`, `catalog-too-large`, `empty-catalog`, `invalid-capacity` |
| Input/ownership of library objects | `invalid-inventory`, `same-inventory`, `invalid-transaction`, `invalid-offer`, `unknown-field`, `invalid-changes`, `invalid-item`, `unknown-item`, `invalid-quantity`, `too-many-changes` |
| Inventory conditions | `insufficient-items`, `inventory-full`, `quantity-limit`, `catalog-mismatch` |
| Revisions | `invalid-revision`, `stale-revision`, `revision-limit` |

## Concurrency and persistence

The core never yields, starts tasks, or calls user callbacks. In one serial Luau VM, both inventory plans are fully validated before commit; normal rejected operations cannot partially mutate state. This does not guarantee atomic recovery from an engine/process crash, out-of-memory failure, external raw/debug mutation or mixed-Actor execution. Other game state (e.g. currency stored elsewhere) is not part of an inventory transaction. Do not use these methods for distributed exchanges or DataStore atomicity.

Save detached positive-count maps using your persistence system. Capacity and catalog version should come from trusted game data; load only after migration and validation. The module has no network, authentication, persistent receipt deduplication, or retry layer.
