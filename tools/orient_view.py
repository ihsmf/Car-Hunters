"""Eye check of the car fronts (v29): draws every car dumped by tools/orient_audit.luau --json in the GAME frame
(+X = the nose the game shows, Y up): a top-down and a side view with each visible part at its CFrame in its real
Color, and a big FRONT arrow at +X.
  lune run tools/orient_audit.luau CarHunters.rbxl --json build/orient/cars.json   (doubtful cars; --all: every car)
  python3 tools/orient_view.py [build/orient/cars.json] [build/orient]
Writes build/orient/<carId>.png and the contact sheet build/orient/sheet.png.
Meshes (MeshPart / FileMesh) are downloaded once through the Open Cloud asset delivery API (same key as
tools/fetch_assets.py) into build/orient/meshes and drawn as shaded triangles, so the windshield slope, wheel arches,
spoiler, red tail lamps and exhaust tips can be read. A mesh that cannot be fetched or parsed (unions, Draco-packed
v6+ meshes) is drawn as its box.
"""
import json, math, os, struct, sys, time
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
from matplotlib.patches import FancyArrow
from PIL import Image, ImageDraw

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'build', 'orient', 'cars.json')
out = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(src)
os.makedirs(out, exist_ok=True)
cache = os.path.join(out, 'meshes')
os.makedirs(cache, exist_ok=True)
cars = json.load(open(src))

# ---------------------------------------------------------------- mesh download + parse (Roblox mesh v1-v5, v6/v7 COREMESH v1)
def fetch(mid):
    path = os.path.join(cache, '%d.mesh' % mid)
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return path
    sys.path.insert(0, TOOLS)
    import fetch_assets as fa
    data = b''
    for attempt in range(3):  # the delivery API drops some requests under load
        try:
            meta = json.loads(fa.get('https://apis.roblox.com/asset-delivery-api/v1/assetId/%d' % mid,
                                     {'x-api-key': fa.KEY}))
            data = fa.get(meta['location'])
            break
        except Exception:  # offline / no key: drawn as a box
            time.sleep(1 + attempt * 2)
    open(path, 'wb').write(data)
    return path


def parse(data):
    """-> (verts Nx3, faces Mx3) of the highest LOD, or None"""
    if not data.startswith(b'version '):
        return None
    nl = data.index(b'\n')
    ver = data[8:nl].decode(errors='ignore').strip()
    body = data[nl + 1:]
    try:
        if ver.startswith('1.'):
            nums = body.split(b'\n', 1)
            n = int(nums[0])
            import re
            vals = re.findall(rb'\[([^\]]*)\]', nums[1])
            trip = [list(map(float, v.split(b','))) for v in vals]
            verts = np.array([trip[i * 3] for i in range(n * 3)], dtype=np.float32)
            if ver == '1.00':
                verts *= 0.5
            faces = np.arange(n * 3, dtype=np.int64).reshape(-1, 3)
            return verts, faces
        if ver.startswith('2.'):
            hs, vs, fs, nv, nf = struct.unpack_from('<HBBII', body, 0)
            o = hs
            v = np.frombuffer(body, dtype=np.uint8, count=nv * vs, offset=o).reshape(nv, vs)
            verts = v[:, :12].copy().view('<f4').reshape(nv, 3)
            o += nv * vs
            faces = np.frombuffer(body, dtype='<u4', count=nf * 3, offset=o).reshape(nf, 3)
            return verts, faces
        if ver.startswith('3.'):
            hs, vs, fs, ls, nl_, nv, nf = struct.unpack_from('<HBBHHII', body, 0)
            o = hs
            v = np.frombuffer(body, dtype=np.uint8, count=nv * vs, offset=o).reshape(nv, vs)
            verts = v[:, :12].copy().view('<f4').reshape(nv, 3)
            o += nv * vs
            faces = np.frombuffer(body, dtype='<u4', count=nf * 3, offset=o).reshape(nf, 3)
            o += nf * 12
            if nl_ >= 2:
                lods = struct.unpack_from('<%dI' % nl_, body, o)
                faces = faces[lods[0]:lods[1]]
            return verts, faces
        if ver.startswith('4.') or ver.startswith('5.'):
            hs, lt, nv, nf, nl_, nb = struct.unpack_from('<HHIIHH', body, 0)
            o = hs
            v = np.frombuffer(body, dtype=np.uint8, count=nv * 40, offset=o).reshape(nv, 40)
            verts = v[:, :12].copy().view('<f4').reshape(nv, 3)
            o += nv * 40
            if nb > 0:
                o += nv * 8
            faces = np.frombuffer(body, dtype='<u4', count=nf * 3, offset=o).reshape(nf, 3)
            o += nf * 12
            if nl_ >= 2:
                lods = struct.unpack_from('<%dI' % nl_, body, o)
                faces = faces[lods[0]:lods[1]]
            return verts, faces
        if ver.startswith('6.') or ver.startswith('7.'):
            o = 0
            while o + 16 <= len(body):
                ctype = body[o:o + 8]
                cver, csize = struct.unpack_from('<II', body, o + 8)
                cdata = body[o + 16:o + 16 + csize]
                o += 16 + csize
                if ctype.startswith(b'COREMESH') and cver == 2:  # Draco bitstream after a u32 size
                    try:
                        import DracoPy  # pip install DracoPy (optional: without it these meshes are boxes)
                    except ImportError:
                        return None
                    m = DracoPy.decode(cdata[4:])
                    return np.asarray(m.points, dtype=np.float32), np.asarray(m.faces, dtype=np.int64)
                if ctype.startswith(b'COREMESH') and cver == 1:
                    nv = struct.unpack_from('<I', cdata, 0)[0]
                    v = np.frombuffer(cdata, dtype=np.uint8, count=nv * 40, offset=4).reshape(nv, 40)
                    verts = v[:, :12].copy().view('<f4').reshape(nv, 3)
                    p = 4 + nv * 40
                    nf = struct.unpack_from('<I', cdata, p)[0]
                    faces = np.frombuffer(cdata, dtype='<u4', count=nf * 3, offset=p + 4).reshape(nf, 3)
                    return verts, faces
            return None
    except Exception:
        return None
    return None


ids = sorted({p['mesh'] for c in cars.values() for p in c['parts'] if p.get('mesh')})
with ThreadPoolExecutor(6) as ex:
    list(ex.map(fetch, ids))
meshes = {}
for mid in ids:
    data = open(os.path.join(cache, '%d.mesh' % mid), 'rb').read()
    r = parse(data)
    if r is not None and len(r[0]) and len(r[1]):
        v, f = r[0].astype(np.float64), r[1].astype(np.int64)
        f = f[(f < len(v)).all(axis=1)]
        ok = np.isfinite(v).all(axis=1) & (np.abs(v) < 1e5).all(axis=1)  # some files carry junk vertices
        f = f[ok[f].all(axis=1)]
        if len(f):
            used = v[np.unique(f)]
            meshes[mid] = (np.where(ok[:, None], v, 0), f, used.min(0), used.max(0))

# ---------------------------------------------------------------- geometry per part in the game frame
BOX_F = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1],
                  [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
BOX_V = np.array([[a, b, c] for a in (-0.5, 0.5) for b in (-0.5, 0.5) for c in (-0.5, 0.5)], dtype=np.float64)


def part_tris(pt):
    """-> (tris Kx3x3 in the game frame, drawn_as_mesh)"""
    s = np.array(pt['s'])
    mesh = meshes.get(pt.get('mesh'))
    local = None
    if mesh is not None:
        v, f, mn, mx = mesh
        if pt.get('fit'):
            ext = np.where(mx - mn > 1e-6, mx - mn, 1)
            local = (v - (mn + mx) / 2) / ext * s
        else:
            local = v * np.array(pt.get('ms') or [1, 1, 1]) + np.array(pt.get('mo') or [0, 0, 0])
        faces = f
    if local is None:
        local, faces = BOX_V * s, BOX_F
    R = np.array([pt['x'], pt['y'], pt['z']])  # rows: the part's X / Y / Z axes in the game frame
    world = local @ R + np.array(pt['p'])
    return world[faces], mesh is not None


LIGHT = np.array([0.35, 0.8, 0.5])
LIGHT /= np.linalg.norm(LIGHT)


def collect(parts):
    tris, cols, nmesh = [], [], 0
    for pt in parts:
        t, isMesh = part_tris(pt)
        nmesh += isMesh
        if len(t) > 60000:  # keep the plot fast: every n-th triangle of very dense meshes
            t = t[::math.ceil(len(t) / 60000)]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        ln = np.linalg.norm(n, axis=1)
        keep = ln > 1e-9
        t, n = t[keep], n[keep] / ln[keep][:, None]
        shade = 0.45 + 0.55 * np.abs(n @ LIGHT)
        c = np.array(pt['c'])
        a = max(0.15, 1 - pt['t'])
        if pt['m'] == 'Glass':
            a = min(a, 0.5)
        rgba = np.empty((len(t), 4))
        rgba[:, :3] = np.clip(c[None, :] * shade[:, None], 0, 1)
        if pt['m'] == 'Neon':
            rgba[:, :3] = c[None, :]
        rgba[:, 3] = a
        tris.append(t)
        cols.append(rgba)
    if not tris:
        return np.zeros((0, 3, 3)), np.zeros((0, 4)), 0
    return np.concatenate(tris), np.concatenate(cols), nmesh


def draw(ax, tris, cols, view):
    if view == 'top':  # from above: X right, -Z up, far = low Y first
        proj = np.stack([tris[:, :, 0], -tris[:, :, 2]], axis=2)
        depth = tris[:, :, 1].mean(1)
    else:  # from the +Z side: X right, Y up, far = low Z first
        proj = np.stack([tris[:, :, 0], tris[:, :, 1]], axis=2)
        depth = tris[:, :, 2].mean(1)
    order = np.argsort(depth, kind='stable')
    ax.add_collection(PolyCollection(proj[order], facecolors=cols[order], edgecolors='none', antialiased=False))
    return proj[:, :, 0].min(), proj[:, :, 0].max(), proj[:, :, 1].min(), proj[:, :, 1].max()


def render(cid, car):
    tris, cols, nmesh = collect(car['parts'])
    fig, (a1, a2) = plt.subplots(2, 1, figsize=(10, 8.4), gridspec_kw={'height_ratios': [1.15, 1]})
    for ax, view in ((a1, 'top'), (a2, 'side')):
        x0, x1, y0, y1 = draw(ax, tris, cols, view)
        L = x1 - x0
        ax.set_facecolor((0.86, 0.9, 0.95))
        ym = (y0 + y1) / 2
        ax.add_patch(FancyArrow(x1 + L * 0.04, ym, L * 0.16, 0, width=L * 0.035, head_width=L * 0.09,
                                head_length=L * 0.06, color=(0.1, 0.6, 0.15), length_includes_head=True))
        ax.text(x1 + L * 0.12, ym + L * 0.07, 'FRONT', ha='center', va='bottom', fontsize=15, weight='bold',
                color=(0.1, 0.5, 0.12))
        ax.text(x0 - L * 0.02, ym, 'rear', ha='right', va='center', fontsize=10, color=(0.4, 0.4, 0.4))
        ax.set_xlim(x0 - L * 0.1, x1 + L * 0.25)
        pad = max((y1 - y0) * 0.15, L * 0.05)
        ax.set_ylim(y0 - pad, y1 + pad + (L * 0.06 if view == 'side' else 0))
        ax.set_aspect('equal')
        ax.set_title('top view (from above)' if view == 'top' else 'side view', fontsize=10, loc='left')
        ax.tick_params(labelsize=7)
    fig.suptitle('%s  asset %s  %s  front=%s yaw=%s  vote %+.1f  (%d/%d parts as mesh)\n%s' % (
        cid, car['asset'], 'seat' if car['seat'] else 'no seat', car['source'], car['yaw'], car['score'],
        nmesh, len(car['parts']), car['cues']), fontsize=10)
    fig.tight_layout()
    path = os.path.join(out, cid + '.png')
    fig.savefig(path, dpi=90)
    plt.close(fig)
    return path


paths = []
for cid in sorted(cars):
    paths.append((cid, render(cid, cars[cid])))
    print('drew', paths[-1][1])

# contact sheet: 4 per row, labelled
if paths:
    tw, th = 450, 378
    cols_ = 4
    rows = math.ceil(len(paths) / cols_)
    sheet = Image.new('RGB', (cols_ * tw, rows * (th + 18)), 'white')
    d = ImageDraw.Draw(sheet)
    for i, (cid, p) in enumerate(paths):
        im = Image.open(p).convert('RGB')
        im.thumbnail((tw, th))
        x, y = (i % cols_) * tw, (i // cols_) * (th + 18)
        sheet.paste(im, (x, y + 18))
        d.text((x + 6, y + 3), cid, fill=(0, 0, 0))
    sheet.save(os.path.join(out, 'sheet.png'))
    print('sheet', os.path.join(out, 'sheet.png'), len(paths), 'cars')
