"""Inject src/**/*.lua into base/CarHunters_original.rbxlx -> CarHunters.rbxlx.
Path = Explorer path. New files: *.server.lua -> Script, *.client.lua -> LocalScript, else ModuleScript."""
import os, sys, uuid, xml.etree.ElementTree as ET
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
base = os.path.join(ROOT, 'base', 'CarHunters_original.rbxlx')
out = os.path.join(ROOT, 'CarHunters.rbxlx')
tree = ET.parse(base); doc = tree.getroot()

def props(it): return it.find('Properties')
def name(it):
    for p in props(it):
        if p.get('name') == 'Name': return p.text
def child(parent, n):
    for c in parent.findall('Item'):
        if name(c) == n: return c
def new_item(parent, cls, n):
    it = ET.SubElement(parent, 'Item', {'class': cls, 'referent': 'RBX' + uuid.uuid4().hex.upper()})
    pr = ET.SubElement(it, 'Properties')
    s = ET.SubElement(pr, 'string', {'name': 'Name'}); s.text = n
    return it

count = {'replaced': 0, 'added': 0}
src = os.path.join(ROOT, 'src')
for dp, _, fs in os.walk(src):
    for f in sorted(fs):
        if not f.endswith('.lua'): continue
        rel = os.path.relpath(os.path.join(dp, f), src).replace(os.sep, '/')
        parts = rel[:-4].split('/')
        leaf = parts[-1]; cls = 'ModuleScript'
        if leaf.endswith('.server'): leaf, cls = leaf[:-7], 'Script'
        elif leaf.endswith('.client'): leaf, cls = leaf[:-7], 'LocalScript'
        node = doc
        for p in parts[:-1]:
            nxt = child(node, p)
            if nxt is None:
                # a missing top-level service (ReplicatedFirst: the loading screen) is created as that service
                nxt = new_item(node, p if node is doc and p in ('ReplicatedFirst',) else 'Folder', p)
            node = nxt
        it = child(node, leaf)
        if it is None:
            it = new_item(node, cls, leaf); count['added'] += 1
        else:
            count['replaced'] += 1
        srcp = None
        for p in props(it):
            if p.get('name') == 'Source': srcp = p
        if srcp is None: srcp = ET.SubElement(props(it), 'ProtectedString', {'name': 'Source'})
        srcp.text = open(os.path.join(dp, f), encoding='utf-8').read()
# drop stale empty car placeholders (models are installed by CarModelTool.ApplyImported)
rs = [c for c in doc.findall('Item') if c.get('class') == 'ReplicatedStorage'][0]
cm = child(rs, 'CarModels')
if cm is not None:
    for c in list(cm.findall('Item')):
        if c.get('class') == 'Model' and not c.findall('Item'):
            cm.remove(c)
tree.write(out, encoding='utf-8', xml_declaration=False)
print('built', out, count)
# smoke test: every Shared module must load (catches wrong enums/datatypes that only fail inside Roblox)
import shutil as _sh, subprocess as _sp
_lune = _sh.which('lune') or os.path.expanduser('~/.cargo/bin/lune')
if os.path.exists(_lune):
    _r = _sp.run([_lune, 'run', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'smoke_test.luau'),
                  os.path.join(src, 'ReplicatedStorage', 'Shared')], capture_output=True, text=True)
    print((_r.stdout.strip().splitlines() or ['smoke test: no output'])[-1])
    if 'failing at load: 0' not in _r.stdout:
        print(_r.stdout)
        raise SystemExit('!!! smoke test failed - fix the modules above before shipping')
# embed downloaded 3D models (tools/fetch_assets.py) with lune, so nothing is downloaded at runtime
import shutil, subprocess
rbxm = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'rbxm')
lune = shutil.which('lune') or os.path.expanduser('~/.cargo/bin/lune')
if os.path.isdir(rbxm) and any(f.endswith('.rbxm') for f in os.listdir(rbxm)):
    if os.path.exists(lune):
        # CarHunters.rbxlx stays code-only (small, diffable); CarHunters.rbxl = the full place with every model (open this one)
        full = os.path.join(os.path.dirname(out), 'CarHunters.rbxl')
        # legacy property names lune would drop (MeshPart "MeshID" -> textured cubes): fix the raw files first
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import fetch_assets as _fa
        _fa.patch_all(rbxm)
        subprocess.run([lune, 'run', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bake_models.luau'), out, rbxm, full], check=True)
        print('full place with embedded models:', full, '%.1f MB' % (os.path.getsize(full) / 1e6))
        # every car must install from the embedded assets with real meshes and sane proportions
        _a = subprocess.run([lune, 'run', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'model_audit.luau'), full],
                            capture_output=True, text=True)
        _lines = (_a.stdout + _a.stderr).strip().splitlines()
        for _l in _lines:
            if 'FAIL' in _l or 'warn' in _l:
                print(_l)
        print((_lines or ['model audit: no output'])[-1])
        if _a.returncode != 0:
            raise SystemExit('!!! model_audit failed - fix the cars above (tools/model_audit.luau)')
        # every store car's nose must not strongly contradict its own lamps / wheel names / steering (v29)
        _o = subprocess.run([lune, 'run', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'orient_audit.luau'), full],
                            capture_output=True, text=True)
        _lines = (_o.stdout + _o.stderr).strip().splitlines()
        for _l in _lines:
            if 'FAIL' in _l:
                print(_l)
        print((_lines or ['orient audit: no output'])[-1])
        if _o.returncode != 0:
            raise SystemExit('!!! orient_audit failed - a car drives backwards: check it with tools/orient_audit.luau '
                             '--json + tools/orient_view.py, then fix FRONT_YAW / FRONT_YAW_BY_CAR in CarStoreTool.lua')
    else:
        print('! lune not found (cargo install lune --locked): 3D models were NOT embedded')
else:
    print('!!! assets/rbxm is empty: run tools/fetch_assets.py first - the place has NO embedded 3D models')
