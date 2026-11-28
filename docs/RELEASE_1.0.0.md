# InventoryManagerRoblox 1.0.0

Standalone server-side inventory management with stack capacity, all-or-nothing crafting, one-way transfers and multi-item exchanges, shared catalogs, revision checks and detached save maps.

Install InventoryManagerRoblox.lua as a ModuleScript in ServerScriptService. Use the separate Studio test model in a test place.

The maintainer reported all Studio checks passed on 0.2.0-rc.1. The v1.0.0 module changes only version metadata. This release is created only after both native Luau 0.748 and portable Lua 5.4 CI pass. See AUDIT.md for the original test scope.

The module handles fungible item counts within one serial VM. It is not a persistence, equipment, economy, authentication or distributed transaction system. Validate permissions, item definitions, prices, recipes and trade consent on the server.

MIT license.
