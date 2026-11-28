"""Detect deliberate behavioral regressions; every mutant must compile.

Run from anywhere with python3 tests/mutation.py --runner lua5.4.
Uses portable Lua for forced-GC and synthetic private-state boundary checks.
A timeout or a syntax error is inconclusive, not a detected mutation.
"""
import argparse
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MUTANTS = [
    ('accept fractional quantities or capacity', ' and value % 1 == 0', ''),
    ('allow metatable-bearing data', ' and getmetatable(value) == nil', ''),
    ('allow empty IDs', '#id > 0 and #id <= 64', '#id >= 0 and #id <= 64'),
    ('allow oversized IDs', '#id <= 64', '#id <= 65'),
    ('allow unsafe ID bytes', 'and not string.find(id, "[^A-Za-z0-9_.:-]")', 'and true'),
    ('catalog alias instead of copy', 'copy[id] = stackSize', 'copy = catalog'),
    ('accept empty catalog', 'if count == 0 then return nil, "empty-catalog" end', ''),
    ('catalog limit off by one', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10000, 1000000', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2049, 10000, 1000000'),
    ('capacity limit off by one', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10000, 1000000', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10001, 1000000'),
    ('stack limit off by one', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10000, 1000000', 'MAX_ITEMS, MAX_SLOTS, MAX_STACK = 2048, 10000, 1000001'),
    ('quantity limit off by one', 'MAX_QUANTITY, MAX_CHANGES = 1000000000, 256', 'MAX_QUANTITY, MAX_CHANGES = 1000000001, 256'),
    ('transaction union limit off by one', 'MAX_QUANTITY, MAX_CHANGES = 1000000000, 256', 'MAX_QUANTITY, MAX_CHANGES = 1000000000, 257'),
    ('miscount partial stacks', 'math.ceil(quantity / stackSize)', 'math.floor(quantity / stackSize)'),
    ('exactly full inventories rejected', 'if used > state.capacity then', 'if used >= state.capacity then'),
    ('ignore insufficient original holdings', 'if quantity > before then return nil, "insufficient-items", id end', ''),
    ('ignore final quantity cap', 'if after > MAX_QUANTITY then return nil, "quantity-limit", id end', ''),
    ('overwrite removal when adding same item', 'local after = result[id]', 'local after = nil'),
    ('forget zero after removal', 'result[id] = before - quantity', 'if before == quantity then result[id] = nil else result[id] = before - quantity end'),
    ('double count slots', 'used = used + slots(after, stack) - slots(before, stack)', 'used = used + slots(after, stack)'),
    ('commit retains zero counts', 'if quantity == 0 then state.counts[id] = nil else state.counts[id] = quantity end', 'state.counts[id] = quantity'),
    ('revision never increments on apply', 'if plan.changed then state.revision = state.revision + 1 end', ''),
    ('no-op increments revision', 'if plan.changed then state.revision = state.revision + 1 end', 'state.revision = state.revision + 1'),
    ('ignore stale revision', 'if expected ~= state.revision then return false, "stale-revision" end', ''),
    ('ignore revision type validation', 'if not integer(expected, 0, MAX_REVISION) then return false, "invalid-revision" end', ''),
    ('loaded counts increment initial revision', 'state.counts, state.used = plan.counts, plan.used', 'state.counts, state.used = plan.counts, plan.used; state.revision = 1'),
    ('restore incorrectly uses transaction cap', 'prepare(state, nil, initial, MAX_ITEMS)', 'prepare(state, nil, initial, MAX_CHANGES)'),
    ('ignore unknown transaction keys', 'return nil, "unknown-field"', '-- ignore unexpected field'),
    ('preview commits inventory', 'local plan, reason, detail = planTransaction(stateOf(self), transaction)\n    if not plan then return false, reason, detail end\n    return true', 'local plan, reason, detail = planTransaction(stateOf(self), transaction)\n    if not plan then return false, reason, detail end\n    commit(stateOf(self), plan)\n    return true'),
    ('shrink below used slots', 'if maxSlots < state.used then return false, "inventory-full" end', ''),
    ('reject resize to exact used slots', 'if maxSlots < state.used then', 'if maxSlots <= state.used then'),
    ('ignore resize revision', 'local ok, reason = checkRevision(state, expectedRevision)', 'local ok, reason = true, nil'),
    ('resize fails to increment revision', 'state.capacity = maxSlots\n        state.revision = state.revision + 1', 'state.capacity = maxSlots'),
    ('wrong free slot count', 'return state.capacity - state.used, state.capacity', 'return state.used, state.capacity'),
    ('getItems returns live counts', 'return copyMap(state.counts)', 'return state.counts'),
    ('snapshot aliases live counts', 'items = copyMap(state.counts)', 'items = state.counts'),
    ('accept self exchange', 'if a == b then return false, "same-inventory" end', ''),
    ('ignore source revision', 'local ok, reason = checkRevision(a, offer.sourceRevision)', 'local ok, reason = true, nil'),
    ('ignore destination revision', 'ok, reason = checkRevision(b, offer.destinationRevision)', 'ok, reason = true, nil'),
    ('ignore unknown offer keys', 'return false, "unknown-field"', '-- ignore unexpected field'),
    ('ignore incompatible catalogs', 'if a.catalog[id] ~= b.catalog[id] then return false, "catalog-mismatch", id end', ''),
    ('commit source before destination validation', 'local into\n    into, why, detail = prepare(b, offer.take, offer.give, MAX_CHANGES)', 'commit(a, out)\n    local into\n    into, why, detail = prepare(b, offer.take, offer.give, MAX_CHANGES)'),
    ('omit destination commit', 'commit(b, into)', ''),
    ('omit source commit', 'commit(a, out)', ''),
    ('reverse one-way transfer', '{give = {[id] = quantity}}', '{take = {[id] = quantity}}'),
    ('strong inventory registry', 'local states = setmetatable({}, {__mode = "k"})', 'local states = {}'),
    ('strong catalog registry', 'local catalogs = setmetatable({}, {__mode = "k"})', 'local catalogs = {}'),
    ('copy shared catalog for each inventory', 'local state = {catalog = definitions, capacity = maxSlots', 'local state = {catalog = copyMap(definitions), capacity = maxSlots'),
    ('silent public field assignment', 'error("Inventory objects are read-only; use the inventory methods", 2)', 'return'),
    ('ignore revision overflow on apply/exchange', 'if changed and state.revision >= MAX_REVISION then return nil, "revision-limit" end', ''),
    ('no-op rejected at revision saturation', 'if changed and state.revision >= MAX_REVISION then', 'if state.revision >= MAX_REVISION then'),
    ('ignore revision overflow on resize', 'if state.revision >= MAX_REVISION then return false, "revision-limit" end', ''),
]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--runner', default='lua5.4')
    args = parser.parse_args()
    runner = shlex.split(args.runner)
    source = (ROOT / 'InventoryManagerRoblox.lua').read_text()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        shutil.copytree(ROOT / 'tests', root / 'tests')
        module = root / 'InventoryManagerRoblox.lua'
        (root / 'tests' / 'compile.lua').write_text('assert(loadfile("InventoryManagerRoblox.lua"))\n')
        suites = ['tests/directed.lua', 'tests/resource.lua']
        def run(path):
            try:
                return subprocess.run([*runner, path], cwd=root, capture_output=True, text=True, timeout=20)
            except subprocess.TimeoutExpired:
                raise SystemExit('Inconclusive timeout: ' + path)
        module.write_text(source)
        for suite in ['tests/compile.lua', *suites]:
            result = run(suite)
            if result.returncode:
                raise SystemExit('Baseline failed: ' + suite + '\n' + result.stdout + result.stderr)
        detected, survived = 0, []
        for name, old, new in MUTANTS:
            if source.count(old) != 1:
                raise SystemExit('Ambiguous mutation: ' + name)
            module.write_text(source.replace(old, new, 1))
            result = run('tests/compile.lua')
            if result.returncode:
                raise SystemExit('Syntax-invalid mutant: ' + name + '\n' + result.stderr)
            for suite in suites:
                result = run(suite)
                if result.returncode:
                    print('DETECTED:', name, 'by', suite, flush=True)
                    detected += 1
                    break
            else:
                print('SURVIVED:', name, flush=True)
                survived.append(name)
        print(f'MUTATION AUDIT: {detected}/{len(MUTANTS)} syntactically valid mutants detected')
        if survived:
            raise SystemExit('Survivors: ' + ', '.join(survived))

if __name__ == '__main__':
    main()
