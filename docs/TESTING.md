# Testing InventoryManagerRoblox

## Studio — one import

1. In a test place, right-click ServerScriptService in Explorer.
2. Select Insert from File, then [InventoryManager_Studio_Test.rbxmx](../examples/InventoryManager_Studio_Test.rbxmx).
3. Press Play and inspect Output.

Expected final line:

```text
[InventoryManager][FINAL] PASS | 12 directed + 5000 model operations + 3 Roblox checks
```

The model contains the exact v1.0.0 ModuleScript and its test Script. It does not require external assets, DataStore access, HTTP requests or debugger changes. It runs 12 directed cases, a reduced independent model, and three Roblox-specific checks: local JSON round-trip, frozen input tables and Instance rejection. The maintainer reported all checks passed in actual Studio on rc.1; the full log was not supplied. The [original tested model](../examples/InventoryManager_Studio_Test_rc1.rbxmx) remains available. Remove the test folder after use.

## Automated suites

From the repository root, run the following in a shell with Luau CLI installed:

```sh
for file in run directed fuzz exhaustive numeric configuration capacity; do
    luau tests/$file.lua || exit 1
done
```

For portable Lua 5.4 (or texlua providing Lua 5.3):

```sh
for file in run directed fuzz exhaustive numeric configuration capacity resource; do
    lua5.4 tests/$file.lua || exit 1
done
python3 tests/mutation.py --runner lua5.4
python3 tools/check_package.py
```

`resource.lua` uses forced GC and debug upvalue inspection for white-box registry and synthetic revision-boundary checks. It is not intended for Roblox/Luau. The mutation runner verifies each mutant compiles before checking behavioral failure; timeouts are inconclusive, not detections. The optional `benchmark.lua` measures Lua CPU and heap only, not Roblox latency or server throughput.

[GitHub Actions](https://github.com/UniversoGalactico/InventoryManagerRoblox/actions) runs pinned Luau 0.748 and portable Lua 5.4. See [AUDIT.md](../AUDIT.md) for actual observed evidence and limitations.
