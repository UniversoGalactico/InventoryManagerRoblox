"""Verify that the importable model, published sources and local links agree."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
folder = ET.parse(ROOT / 'examples/InventoryManager_Studio_Test.rbxmx').getroot().find('Item')
assert folder is not None and folder.attrib['class'] == 'Folder'
for cls, filename in [('ModuleScript', 'InventoryManagerRoblox.lua'), ('Script', 'examples/StudioTest.server.lua')]:
    source = folder.find(f'./Item[@class="{cls}"]/Properties/ProtectedString[@name="Source"]')
    assert source is not None and source.text == (ROOT / filename).read_text(), filename
studio = (ROOT / 'examples/StudioTest.server.lua').read_text()
directed = (ROOT / 'tests/directed.lua').read_text().split('\n', 1)[1]
assert directed in studio, 'Studio directed cases drifted from the standalone tests'
fuzz = (ROOT / 'tests/fuzz.lua').read_text()
fuzz = fuzz.replace("local I = require(_VERSION == 'Luau' and '../InventoryManagerRoblox' or 'InventoryManagerRoblox')\n", '')
fuzz = fuzz.replace('for trial=1,240 do', 'for trial=1,10 do').replace('for _=1,1000 do', 'for _=1,500 do')
fuzz = fuzz.replace('operations=operations+1\n', 'operations=operations+1\n        if operations % 500 == 0 then task.wait() end\n')
assert fuzz in studio, 'Studio reduced model drifted from the standalone model'
for path in ROOT.rglob('*.md'):
    if '.luau-toolchain' in path.parts:
        continue
    for target in re.findall(r'\]\(([^)]+)\)', path.read_text()):
        if not target.startswith(('https:', 'http:', '#')):
            assert (path.parent / target.split('#')[0]).exists(), (path, target)
print('PACKAGE PASS: model sources, reduced suites and relative documentation links')
