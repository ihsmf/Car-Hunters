"""Front-view renders of the reveal cars, to read where each car's real headlights are (-> HeadlightData.lua).

  lune run tools/headlight_audit.luau --dump <dir>                 (car-local part dump per car)
  ROBLOX_API_KEY=x python3 tools/headlight_views.py <dir> <out> id1 id2 ...   (bpy module, or blender -b -P ... -- args)
  python3 tools/headlight_views.py <dir> <out> --locate id u r       (front-most surface at that point -> f, u, r)

Every visible part is rebuilt in Blender from the car-local CFrames in the dump: MeshParts / FileMeshes with the real
mesh + texture downloaded by asset id (Open Cloud asset delivery, cached in <out>/cache), blocks / wedges / cylinders
from their sizes, unions as faint boxes (no geometry offline). The camera is orthographic, straight at the nose.
The overlay grid is in body-box fractions (HeadlightData units): r = car's right (+, on the image LEFT), u = up;
the finder's current lamp targets are marked R (red) / L (blue) with their source.
<out>/<id>.npz keeps the triangle soup so --locate can raycast the depth (f) of a lamp read off the image."""
import json, math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxmesh  # noqa: E402

PX = 900  # image width


def mat3(cf):
    # Roblox CFrame components: x y z R00 R01 R02 R10 R11 R12 R20 R21 R22
    return np.array(cf[3:12], np.float64).reshape(3, 3), np.array(cf[0:3], np.float64)


def box(size):
    h = np.array(size) / 2
    v = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], np.float64) * h
    f = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    return v, np.array(f), None


def wedge(size):
    h = np.array(size) / 2
    # Roblox wedge: full height at the back (+Z), slope down to the front edge (-Z) at the bottom
    v = np.array([[-1, -1, -1], [1, -1, -1], [-1, -1, 1], [1, -1, 1], [-1, 1, 1], [1, 1, 1]], np.float64) * h
    f = [(0, 2, 3), (0, 3, 1), (2, 4, 5), (2, 5, 3), (0, 1, 5), (0, 5, 4), (0, 4, 2), (1, 3, 5)]
    return v, np.array(f), None


def cylinder(size, n=20):
    # along X (Roblox cylinder part)
    h = np.array(size) / 2
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    ring = np.stack([np.cos(a) * h[1], np.sin(a) * h[2]], 1)
    v = np.concatenate([np.c_[np.full(n, -h[0]), ring], np.c_[np.full(n, h[0]), ring], [[-h[0], 0, 0], [h[0], 0, 0]]])
    f = []
    for i in range(n):
        j = (i + 1) % n
        f += [(i, j, n + j), (i, n + j, n + i), (2 * n, j, i), (2 * n + 1, n + i, n + j)]
    return v, np.array(f), None


def sphere(size, n=12):
    h = np.array(size) / 2
    v, f = [], []
    for i in range(n + 1):
        t = math.pi * i / n
        for j in range(2 * n):
            p = 2 * math.pi * j / (2 * n)
            v.append([math.sin(t) * math.cos(p) * h[0], math.cos(t) * h[1], math.sin(t) * math.sin(p) * h[2]])
    for i in range(n):
        for j in range(2 * n):
            a, b = i * 2 * n + j, i * 2 * n + (j + 1) % (2 * n)
            f += [(a, b, b + 2 * n), (a, b + 2 * n, a + 2 * n)]
    return np.array(v), np.array(f), None


def geometry(p, cache):
    """(verts car-local Nx3, faces, uvs or None, texture path or None, rgba)"""
    rot, pos = mat3(p["cf"])
    size = np.array(p["size"], np.float64)
    col = list(p["color"]) + [1 - p["transparency"]]
    tex = None
    sp = p.get("special")
    if p["class"] == "MeshPart":
        aid = rbxmesh.asset_id(p.get("mesh"))
        m = aid and rbxmesh.load_mesh(aid, cache)
        if not m:
            return None
        v, uv, f = m
        v = v.astype(np.float64)
        lo, hi = v.min(0), v.max(0)
        ext = np.where(hi - lo > 1e-6, hi - lo, 1)
        v = (v - (lo + hi) / 2) * (size / ext)
        ta = rbxmesh.asset_id(p.get("texture"))
        tex = ta and rbxmesh.load_image(ta, cache)
    elif sp and sp["type"] == "FileMesh":
        aid = rbxmesh.asset_id(sp.get("mesh"))
        m = aid and rbxmesh.load_mesh(aid, cache)
        if not m:
            return None
        v, uv, f = m
        v = v.astype(np.float64) * np.array(sp["scale"]) + np.array(sp["offset"])
        ta = rbxmesh.asset_id(sp.get("texture"))
        tex = ta and rbxmesh.load_image(ta, cache)
    elif p["class"] == "UnionOperation":
        v, f, uv = box(size)
        col[3] = min(col[3], 0.18)
    else:
        kind = sp["type"] if sp else (p.get("shape") or ("Wedge" if p["class"] == "WedgePart" else "Block"))
        s = size * np.array(sp["scale"]) if sp else size
        if kind == "Wedge":
            v, f, uv = wedge(s)
        elif kind == "Cylinder":
            v, f, uv = cylinder(s)
        elif kind in ("Ball", "Sphere", "Head"):
            v, f, uv = sphere(s)
        else:
            v, f, uv = box(s)
        if sp:
            v = v + np.array(sp["offset"])
    world = v @ rot.T + pos
    return world, np.asarray(f, np.int64), uv, tex, col


def build(d, cache):
    items = []
    for p in d["parts"]:
        try:
            g = geometry(p, cache)
        except Exception as e:  # noqa: BLE001
            print("  ! part", p["name"], e)
            g = None
        if g:
            items.append((p, g))
    return items


def render(d, items, out_png):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    mats = {}

    def material(p, tex, col):
        key = (tex, tuple(round(c, 3) for c in col), p["material"])
        if key in mats:
            return mats[key]
        m = bpy.data.materials.new("m%d" % len(mats))
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*col[:3], 1)
        bsdf.inputs["Alpha"].default_value = col[3]
        bsdf.inputs["Roughness"].default_value = 0.5
        if tex:
            img = bpy.data.images.load(tex, check_existing=True)
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = img
            nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        if p["material"] == "Neon":
            bsdf.inputs["Emission Color"].default_value = (*col[:3], 1)
            bsdf.inputs["Emission Strength"].default_value = 2.0
        mats[key] = m
        return m

    for i, (p, (v, f, uv, tex, col)) in enumerate(items):
        if col[3] <= 0.02:
            continue
        me = bpy.data.meshes.new("p%d" % i)
        # Roblox Y-up -> Blender Z-up: (x, y, z) -> (x, -z, y)
        bv = np.c_[v[:, 0], -v[:, 2], v[:, 1]]
        me.from_pydata(bv.tolist(), [], f.tolist())
        if uv is not None and tex and len(uv) == len(v):
            layer = me.uv_layers.new()
            loops = f.reshape(-1)
            uvl = np.c_[uv[loops, 0], 1 - uv[loops, 1]]
            layer.data.foreach_set("uv", uvl.reshape(-1).astype(np.float32))
        me.update()
        ob = bpy.data.objects.new("p%d" % i, me)
        ob.data.materials.append(material(p, tex if (uv is not None and tex) else None, col))
        sc.collection.objects.link(ob)

    fs = d["frontSign"]
    c, s = np.array(d["center"]), np.array(d["size"])
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    W, H = s[2] * 1.12, s[1] * 1.25
    cam.ortho_scale = max(W, H)
    co = bpy.data.objects.new("cam", cam)
    # look along -fs*X (Roblox) = -fs*X (Blender); Blender camera looks down its local -Z
    eye = (c[0] + fs * (s[0] * 2 + 20), -c[2], c[1])
    co.location = eye
    co.rotation_euler = (math.pi / 2, 0, math.pi / 2 if fs > 0 else -math.pi / 2)
    sc.collection.objects.link(co)
    sc.camera = co
    cam.clip_end = s[0] * 6 + 100
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 2.5
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(90 if fs > 0 else -90))
    sc.collection.objects.link(so)
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.32, 0.34, 0.4, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.2
    sc.world = world
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = PX
    sc.render.resolution_y = max(64, int(PX * H / W)) if W >= H else PX
    if W < H:
        sc.render.resolution_x = int(PX * W / H)
    sc.render.filepath = out_png
    sc.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)
    return cam.ortho_scale, sc.render.resolution_x, sc.render.resolution_y


def overlay(d, png, ortho, rx, ry):
    from PIL import Image, ImageDraw
    im = Image.open(png).convert("RGB")
    dr = ImageDraw.Draw(im)
    s = np.array(d["size"])
    ppu = max(rx, ry) / ortho  # pixels per stud

    def to_px(r, u):
        # r = car right fraction (+ on the image LEFT), u = up fraction from the body centre
        return rx / 2 - r * s[2] * ppu, ry / 2 - u * s[1] * ppu

    for k in range(-5, 6):
        x, _ = to_px(k / 10, 0)
        dr.line([(x, 0), (x, ry)], fill=(255, 255, 0) if k == 0 else (120, 120, 60), width=1)
        dr.text((x + 2, 2), "%+.1f" % (k / 10), fill=(255, 255, 120))
        _, y = to_px(0, k / 10)
        dr.line([(0, y), (rx, y)], fill=(255, 255, 0) if k == 0 else (120, 120, 60), width=1)
        dr.text((2, y + 1), "u%+.1f" % (k / 10), fill=(255, 255, 120))
    c = np.array(d["center"])
    fs = d["frontSign"]
    for i, lamp in enumerate(d["lamps"]):
        p = np.array(lamp["focus"]) - c
        r, u = fs * p[2] / s[2], p[1] / s[1]
        x, y = to_px(r, u)
        colr = (255, 60, 60) if i == 0 else (80, 140, 255)
        dr.ellipse([x - 7, y - 7, x + 7, y + 7], outline=colr, width=2)
        dr.text((x + 9, y - 6), ("R " if i == 0 else "L ") + lamp["source"], fill=colr)
    dr.text((rx - 260, ry - 14), "%s  front view (r+ = car right = image left)" % d["id"], fill=(255, 255, 255))
    im.save(png)


def soup(items):
    tris = []
    for p, (v, f, uv, tex, col) in items:
        if col[3] > 0.15:
            tris.append(v[f])
    return np.concatenate(tris) if tris else np.zeros((0, 3, 3))


def locate(d, tris, r, u):
    """front-most hit along the nose axis at body fractions (u, r) -> f (forward fraction)"""
    c, s, fs = np.array(d["center"]), np.array(d["size"]), d["frontSign"]
    z, y = c[2] + fs * r * s[2], c[1] + u * s[1]
    o = np.array([c[0] + fs * s[0] * 3, y, z])
    dvec = np.array([-fs, 0.0, 0.0])
    v0, v1, v2 = tris[:, 0], tris[:, 1], tris[:, 2]
    e1, e2 = v1 - v0, v2 - v0
    h = np.cross(dvec, e2)
    a = (e1 * h).sum(1)
    ok = np.abs(a) > 1e-9
    fa = np.where(ok, 1 / np.where(ok, a, 1), 0)
    sv = o - v0
    uu = fa * (sv * h).sum(1)
    q = np.cross(sv, e1)
    vv = fa * (q * dvec).sum(1)
    t = fa * (e2 * q).sum(1)
    hit = ok & (uu >= 0) & (vv >= 0) & (uu + vv <= 1) & (t > 0)
    if not hit.any():
        return None
    tmin = t[hit].min()
    x = o[0] + dvec[0] * tmin
    return fs * (x - c[0]) / s[0]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    src, out = args[0], args[1]
    cache = os.path.join(out, "cache")
    os.makedirs(out, exist_ok=True)
    if args[2] == "--locate":
        cid, r, u = args[3], float(args[4]), float(args[5])
        d = json.load(open(os.path.join(src, cid + ".json")))
        npz = os.path.join(out, cid + ".npz")
        tris = np.load(npz)["tris"] if os.path.exists(npz) else soup(build(d, cache))
        f = locate(d, tris, r, u)
        print("%s f=%s u=%.3f r=%.3f" % (cid, "none" if f is None else "%.3f" % f, u, r))
        return
    from concurrent.futures import ThreadPoolExecutor
    for cid in args[2:]:
        d = json.load(open(os.path.join(src, cid + ".json")))
        ids = set()
        for p in d["parts"]:
            for k in (p.get("mesh"), p.get("texture"), (p.get("special") or {}).get("mesh"), (p.get("special") or {}).get("texture")):
                a = rbxmesh.asset_id(k)
                if a:
                    ids.add(a)
        with ThreadPoolExecutor(16) as ex:
            list(ex.map(lambda a: rbxmesh.fetch(a, cache), ids))
        items = build(d, cache)
        np.savez_compressed(os.path.join(out, cid + ".npz"), tris=soup(items))
        png = os.path.join(out, cid + ".png")
        ortho, rx, ry = render(d, items, png)
        overlay(d, png, ortho, rx, ry)
        print("rendered", png, len(items), "parts")


if __name__ == "__main__":
    main()
