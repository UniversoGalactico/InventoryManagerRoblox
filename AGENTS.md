# Integration guidance

Install only InventoryManagerRoblox.lua in the server game. Read README.md and docs/API.md for the exact contracts.

- Compile one trusted catalog and reuse its opaque handle per player or container.
- Use stable ASCII IDs and server-owned positive counts. Migrate saved IDs/catalog changes explicitly.
- Check success returns; failed operations must not grant rewards or deduct outside currency.
- Craft with `apply`; use `exchange` rather than sequential removals/additions for two-bag trades. Capture both expected revisions at agreement time. Verify exact bag instance, permission and consent independently.
- `canApply` is a preview, not a reservation. Revisions reset on construction and do not provide durable receipt deduplication.
- No yielding or callbacks inside core mutations. Do not add network, persistent data, economy, UI or cross-Actor synchronization to this library.
- Save detached counts; use trusted capacity and explicit migration. Do not overwrite a failed load with an empty bag.
- Preserve the all-or-nothing contract and test both successful and rejected operations. Avoid weakening limits to accommodate malformed requests.
