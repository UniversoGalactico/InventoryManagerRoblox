# InventoryManagerRoblox 0.2.0-rc.1 — audit

## Scope and verdict

Recommended for controlled Studio integration testing, not yet stable. The 0.1.0 core already supported atomic single-inventory transactions and single-item transfers. Sequentially composing those moves does not guarantee atomic multi-item trades (especially when both bags are full). The new candidate deliberately addresses that limitation without adding persistence, currency, equipment, UI or unique-item state.

## Iterations and design choices

| Finding | Correction |
| --- | --- |
| Full bags cannot always exchange items via sequential one-way moves. | Prepare both original holdings and final capacities, check compatibility, then commit both plans without yielding. |
| Old trade offers cannot detect changed inventories. | Local monotonic revisions; optional expected revisions on apply, resize and both exchange sides. |
| Copying a large catalog per player duplicates definitions. | Opaque compiled catalog handle shares one private validated map across inventories. |
| Capacity upgrades require reconstructing a bag. | Resize with no eviction and optional revision check. |
| Preview risks using mutation or duplicated business logic. | `canApply` reuses the transaction planner without commit. |
| Nested per-item change tables allocate unnecessarily. | Plan directly into final-count map; preserve zero until commit to count the union exactly once. |
| Constructor copied a freshly planned initial map again. | Adopt the fresh validated map; initial revision is zero. |
| Arbitrary byte IDs may complicate stored keys; field assignments silently shadow methods. | Stable ASCII IDs, protected opaque handles, explicit migration requirement. This is a deliberate compatibility change. |

## Invariants

- Every stored quantity is positive, integral, within limits and refers to a catalog entry. Absence represents zero.
- Used slots equal the sum of per-type ceiling divisions and never exceed capacity. Every allowed intermediate arithmetic magnitude is below the double exact-integer limit: a 256-item plan has total slot delta bounded by 256 × 1e9; initial plans have at most 2,048 items. The smallest possible nonzero fractional part of a stack quotient is at least 1/1e6, comfortably above relevant floating-point rounding error.
- Rejected operations, previews and no-op revisions preserve state. Resizes never discard items. Outgoing items must exist before incoming items are counted.
- Exchange preserves the total quantity of each moved ID across the pair. A successful trade can be reversed immediately if no intervening changes occur. A rejected trade leaves both unchanged.
- Revisions increment once per state-changing success; saturation rejects further changes rather than losing precision. They are not persistent transaction IDs and do not establish authorization.
- User definitions, input maps and snapshots cannot alias private count state. Registry values contain only plain maps/numbers and no references to their opaque keys. Catalog definitions remain live while any inventory needs them.

The finite tests below support these contracts; they do not constitute a proof of arbitrary engine integration.

## Executed local evidence

All eight suites passed in Lua 5.3 (LuaTeX) and stock Lua 5.4 library via a local C/Python runner. The mutation suite separately passed both runtimes.

| Check | Result per runtime |
| --- | --- |
| Original regression | 1,500,046 counted assertions; 100,000 randomized operations |
| Directed edge cases | 12 cases; 12,782 counted assertions |
| Independent four-inventory model | 26,790,618 counted assertions; 240,000 operations with compatible and incompatible catalogs, stale revisions, preview, restore, resize and trades |
| Exhaustive two-item domain | 29 starting states; 68,121 exchange cases (5,646 accepted and immediately reversed); 2,349 local transaction cases (496 accepted) |
| Numeric boundaries | 38,509 cases; 385,090 counted assertions near stack and quantity limits |
| Constructor configuration | 20,000 generated inputs: 3,373 valid, 16,627 rejected |
| Synthetic capacity | 128 full inventories; 262,144 occupied item records; 65,536 exchanges |
| Resource and revision boundary | 7 portable white-box cases, including 1,000 abandoned bags, shared catalog ownership, snapshot release and synthetic revision saturation |
| Mutation audit | 51/51 syntactically valid deliberate regressions detected; no surviving mutations in this defined set |
| Studio portable preflight | 12 directed cases and 5,000 reduced model operations; 3 Roblox-specific checks not executed |

The four suites with explicit assertion counters total 28,688,536 counted assertions per runtime. This excludes assertions in the exhaustive, capacity, configuration and resource suites; repeated cross-runtime execution is not counted as new scenarios. The capacity test measures logical records, not physical Roblox objects or players.

## Performance trade-offs (Lua 5.4)

The optional `tests/benchmark.lua` measures median CPU time over five runs of 250,000 operations (add/remove, net-no-op batch, and transfers). The separate creation workload holds 500 bags using a 2,048-entry catalog and two item types each. Heap increment is measured after forced GC; the caller's original definition map is excluded from the baseline, while the compiled private copy is included. Setup time excludes the one-time compilation.

| Candidate / catalog mode | Median CPU seconds | Create 500 bags | Retained heap increment |
| --- | ---: | ---: | ---: |
| 0.1.0 raw | 0.6867 | 0.2124 s | 24,250.5 KiB |
| 0.2.0-rc.1 raw | 0.6048 | 0.3747 s | 24,246.6 KiB |
| 0.2.0-rc.1 compiled | 0.6169 | 0.0009 s | 207.4 KiB |

The shared catalog cuts retained heap by about 99.1% in this specific large-catalog/mostly-empty-bag workload. It does not reduce the storage for actual player item counts. The final compiled candidate took about 10% less CPU time than 0.1.0 in this mixed synthetic workload. Raw catalog setup is slower, in part due to stricter ID validation; compile definitions once. None of these measurements represents Roblox server FPS, network performance, or a general speed guarantee.

## Complexity and limits

Construction O(catalog + initial) with a raw catalog; O(initial) with a compiled catalog. Planning and commit O(number of distinct changed item IDs), subject to 256-entry union bound. Snapshot copying O(present item types), getSpace/count/resize expected O(1). The private registries use weak keys, and the portable GC audit confirms their expected collection in Lua 5.3 and 5.4; Luau GC remains to be validated in its actual environment.

The module has no yields or callbacks inside core mutations. Normal validation failures are atomic within one serial VM. It cannot provide crash recovery, allocation-failure rollback, cross-Actor or cross-server transactions, durable receipt deduplication, or atomicity with another game subsystem. The server is responsible for consent, authority, economy rules, migration and persistence. No unique item metadata or physical slot positions are supported.

## Remaining gates

- Native Luau 0.748 CI is configured but not yet run; direct executable download was blocked.
- Import the included exact-source model in Roblox Studio and verify all scenarios, including actual JSON encode/decode, frozen tables and Instance rejection. The local preflight did not execute those APIs.
- Validate integration with a real persistence and trade service before production, and profile representative live-game workloads.

## Session duration

Measured monotonic elapsed time at final packaging: 596.04 seconds from the initial environment inspection. No deliberate sleeps or idle time-padding loops were used. This is elapsed session time, not CPU time.

## Studio validation and promotion

The maintainer reported all 12 directed cases, 5,000 reduced model operations and 3 Roblox-specific checks passed in Studio. The full Output log was not supplied. The original model is retained; 1.0.0 changes only version metadata in the module. Native Luau and portable Lua CI are release gates. No live production guarantee is claimed.
