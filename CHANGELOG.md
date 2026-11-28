# Changelog

## 1.0.0

- First public version, gated on native Luau and portable CI.
- Maintainer-reported Studio validation of rc.1.
- Core implementation unchanged except version metadata.

## 0.2.0-rc.1

- Atomic bidirectional and multi-item exchanges, including full inventories.
- Optional expected revisions for transactions, trades and resize; detached snapshots.
- Reusable validated catalogs, reducing repeated definition allocation.
- Read-only opaque handles and strict ASCII item IDs; existing nonconforming IDs require migration.
- Capacity resizing without eviction and read-only transaction previews.
- Lower-allocation transaction planning; no nested per-item change tables.
- Expanded model, exhaustive, numeric, configuration, capacity, GC and mutation tests; importable Studio test.

## 0.1.0

Initial stackable inventories, crafting transactions, one-way moves and detached counts.
