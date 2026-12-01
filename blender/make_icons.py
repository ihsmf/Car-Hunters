"""HUD icons rendered from real 3D models (transparent PNG, 256x256) -> assets/icons/<name>.png.
Parts come from make_parts.py; coin, shop bag, clipboard and backpack are modelled here.
Every icon is fitted to its real silhouette (object fills ~88% of the canvas, 6% margin, never cropped) and lit bright
with lighter "icon" versions of the dark looks so the small HUD buttons stay readable.
Render only some icons:  python3 blender/make_icons.py --only teleport,garage   (or ICONS_ONLY=teleport,garage).
Donate stall icons (one per DonateConfig item) are donate_<id>.png at 512x512 (also used as the Roblox product/pass
images); toy UI icons are toy_<name>.png at 512x512; rendering only donate_* / toy_* icons skips the parts.fbx export."""
import math, os, runpy, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh  # after bpy (bmesh only exists once bpy is loaded)
from mathutils import Quaternion, Vector

saved = sys.argv
ONLY = os.environ.get("ICONS_ONLY", "")
if "--only" in saved:
    ONLY = saved[saved.index("--only") + 1]
ONLY = {n.strip() for n in ONLY.split(",") if n.strip()}
sys.argv = [saved[0]]
if ONLY and all(n.startswith(("donate_", "toy_")) for n in ONLY):
    import make_cars  # donate icons only: make_parts must not re-export assets/parts/parts.fbx
    make_cars.export = lambda *a, **k: None
P = runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_parts.py"))
sys.argv = saved
mc, finish, box, cyl, torus, cone = P["mc"], P["finish"], P["box"], P["cyl"], P["torus"], P["cone"]
X90, Y90 = P["X90"], P["Y90"]
# extra looks for the menu icons (P["LOOK"] is the same dict make_parts.M reads)
P["LOOK"].update({
    "White": ((0.92, 0.92, 0.9, 1), 0.0, 0.35), "Orange": ((1.0, 0.42, 0.05, 1), 0.0, 0.3),
    "Teal": ((0.05, 0.7, 0.65, 1), 0.3, 0.25), "Wood": ((0.45, 0.24, 0.1, 1), 0.0, 0.55),
    "Flame": ((1.0, 0.55, 0.1, 1), 0.0, 0.3), "Cream": ((0.95, 0.85, 0.65, 1), 0.0, 0.45),
})
VIEW = Vector((1.0, -1.25, 0.8)).normalized()
HVIEW = Vector((VIEW.x, VIEW.y, 0)).normalized()  # horizontal direction towards the camera
OUT = os.path.join(mc.ROOT, "assets", "icons")
os.makedirs(OUT, exist_ok=True)

roots = {r.name: r for r in P["roots"] if r.name.startswith("Part_")}
for r in P["roots"]:
    if not r.name.startswith("Part_"):
        r.hide_render = True
        for c in r.children:
            c.hide_render = True

# coin: thick gold coin - bevelled body, reeded edge, raised rim, recessed darker field, embossed bold "$" (real font)
P["LOOK"]["GoldDeep"] = ((0.8, 0.45, 0.05, 1), 1.0, 0.38)
g = {"Gold": [], "GoldDeep": [], "GoldShine": []}
P["LOOK"]["GoldShine"] = ((1.0, 0.86, 0.35, 1), 1.0, 0.12)
body = cyl((0, 0, 0), 1.6, 0.44, rot=X90, verts=96)
mc.bevel(body, 0.07, 3)
g["Gold"].append(body)
for k in range(84):  # reeded edge: thin ridges all around the rim
    a = k / 84 * 2 * math.pi
    g["GoldDeep"].append(box((0, math.cos(a) * 1.6, math.sin(a) * 1.6), (0.3, 0.05, 0.05), rot=(a, 0, 0)))
for sx in (-1, 1):
    g["GoldShine"].append(torus((sx * 0.22, 0, 0), 1.42, 0.1, rot=X90, seg=96, minor=16))
    g["GoldDeep"].append(cyl((sx * 0.232, 0, 0), 1.34, 0.02, rot=X90, verts=96))
FONT_FILE = "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf"
cu = bpy.data.curves.new("dollar", "FONT")
cu.body = "$"
if os.path.exists(FONT_FILE):
    cu.font = bpy.data.fonts.load(FONT_FILE)
cu.size = 2.55
cu.extrude = 0.08
cu.bevel_depth = 0.02
cu.align_x, cu.align_y = "CENTER", "CENTER"
txt = bpy.data.objects.new("dollar", cu)
bpy.context.collection.objects.link(txt)
txt.rotation_euler = (math.pi / 2, 0, -math.pi / 2)  # face -X, up = +Z, reads left to right from the camera
txt.location = (-0.3, 0, -0.05)
for x in bpy.context.selected_objects:
    x.select_set(False)
bpy.context.view_layer.objects.active = txt
txt.select_set(True)
bpy.ops.object.convert(target="MESH")
txt = bpy.context.active_object
g["GoldShine"].append(txt)
roots["coin"] = finish("coin", g)

# shop: gold shopping bag with handles
g = {"Gold": [], "Dark": [], "Accent": []}
g["Gold"].append(box((0, 0, 1.2), (2.4, 1.2, 2.4), bev=0.12))
g["Accent"].append(box((0, -0.62, 1.6), (2.0, 0.06, 0.5)))
for s in (-1, 1):
    g["Dark"].append(torus((s * 0.55, 0, 2.5), 0.38, 0.07, rot=X90, seg=24, minor=8))
roots["shop"] = finish("shop", g)

# jobs: clipboard + paper lines + a wrench
g = {"Copper": [], "Chrome": [], "Dark": [], "Metal": []}
g["Copper"].append(box((0, 0, 1.4), (2.2, 0.15, 2.8), bev=0.1))
paper = box((0, -0.1, 1.3), (1.8, 0.05, 2.3))
g["Chrome"].append(paper)
for k in range(4):
    g["Dark"].append(box((0, -0.14, 2.0 - k * 0.42), (1.3, 0.03, 0.1)))
g["Metal"].append(box((0, -0.12, 2.8), (0.9, 0.2, 0.35), bev=0.05))
roots["jobs"] = finish("jobs", g)

# backpack
g = {"Accent": [], "Dark": [], "Metal": []}
g["Accent"].append(box((0, 0, 1.3), (2.0, 1.2, 2.6), bev=0.45))
g["Accent"].append(box((0, -0.72, 0.9), (1.5, 0.4, 1.1), bev=0.2))
g["Dark"].append(torus((0, 0, 2.7), 0.4, 0.08, rot=X90, seg=24, minor=8))
g["Metal"].append(box((0, -0.95, 1.25), (0.5, 0.05, 0.12)))
roots["backpack"] = finish("backpack", g)

# gift: box with a ribbon and bow
g = {"Accent": [], "Gold": []}
g["Accent"].append(box((0, 0, 1.0), (2.2, 2.2, 1.8), bev=0.12))
g["Accent"].append(box((0, 0, 2.05), (2.45, 2.45, 0.45), bev=0.1))
g["Gold"].append(box((0, 0, 1.15), (0.42, 2.3, 2.3)))
g["Gold"].append(box((0, 0, 1.15), (2.3, 0.42, 2.3)))
for s_ in (-1, 1):
    g["Gold"].append(torus((s_ * 0.45, 0, 2.55), 0.42, 0.14, rot=(math.pi / 2, 0, s_ * 0.5), seg=24, minor=8))
roots["gift"] = finish("gift", g)

# trade: two arrows in opposite directions
g = {"Blue": [], "Gold": []}
for s_, look in ((1, "Blue"), (-1, "Gold")):
    g[look].append(box((0, 0, 1.4 + s_ * 0.55), (2.2, 0.5, 0.5), bev=0.12))
    g[look].append(cone((s_ * 1.35, 0, 1.4 + s_ * 0.55), 0.55, 0.0, 0.8, rot=(0, s_ * math.pi / 2, 0), verts=4))
roots["trade"] = finish("trade", g)

# ---------------------------------------------------------------- menu icons
def sphere(loc, r, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return o


def slab(pts_xz, y0, depth, name="s"):
    """polygon in the XZ plane extruded along +Y from y0 (front face looks at -Y)"""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts_xz]
    b = [bm.verts.new((x, y0 + depth, z)) for x, z in pts_xz]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def arc_tube(R, r, a0, a1, z0=0.0):
    """part of a torus lying in the XZ plane (centre (0,0,z0)), angles in radians, CCW from +X"""
    t = torus((0, 0, z0), R, r, rot=(math.pi / 2, 0, 0), seg=72, minor=16)
    bm = bmesh.new()
    bm.from_mesh(t.data)
    kill = []
    for v in bm.verts:
        a = math.atan2(v.co.y, v.co.x) % (2 * math.pi)  # mesh is in local XY; the X90 object rotation maps local y -> world z
        if not (a0 <= a <= a1 or a0 <= a + 2 * math.pi <= a1):
            kill.append(v)
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(t.data)
    bm.free()
    return t


def face_camera(root, f):
    """turn the whole icon so its -Y face points (fraction f) towards the camera"""
    q = Vector((0, -1, 0)).rotation_difference(VIEW)
    root.rotation_euler = Quaternion().slerp(q, f).to_euler()


HW = math.atan2(HVIEW.x, -HVIEW.y)  # z rotation that turns the -Y axis towards the camera

# teleport: toy rocket leaning up-right, flame underneath
g = {"White": [], "Accent": [], "Blue": [], "Chrome": [], "Orange": [], "Gold": []}
g["White"].append(cyl((0, 0, 1.6), 0.7, 2.2, verts=48))
g["White"].append(sphere((0, 0, 0.5), 0.7, scale=(1, 1, 0.45)))
g["Accent"].append(cone((0, 0, 3.25), 0.72, 0.0, 1.1, verts=48))
g["Accent"].append(cyl((0, 0, 0.55), 0.74, 0.25, verts=48))
for k in range(3):
    a = HW + math.pi / 2 + k * 2 * math.pi / 3 + math.pi / 6
    g["Accent"].append(slab([(0.55, 0.0), (1.25, -0.35), (1.25, 0.45), (0.55, 1.35)], -0.09, 0.18))
    o = g["Accent"][-1]
    o.rotation_euler = (0, 0, a)
win = (HVIEW.x * 0.66, HVIEW.y * 0.66, 2.05)
g["Blue"].append(cyl(win, 0.34, 0.2, rot=(math.pi / 2, 0, HW), verts=32))
g["Chrome"].append(torus(win, 0.36, 0.08, rot=(math.pi / 2, 0, HW), seg=32, minor=10))
g["Orange"].append(cone((0, 0, -0.35), 0.0, 0.5, 1.2, verts=32))
g["Gold"].append(cone((0, 0, -0.05), 0.0, 0.3, 0.75, verts=24))
for o in g["Accent"][-3:]:
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
roots["teleport"] = finish("teleport", g)
roots["teleport"].rotation_euler = Quaternion(-HVIEW, 0.55).to_euler()  # lean the nose to the upper right of the image

# garage: building with a roller door and a checkered flag on the roof
g = {"Cream": [], "Accent": [], "Metal": [], "Dark": [], "White": [], "Chrome": []}
g["Cream"].append(box((0, 0, 0.9), (2.6, 2.0, 1.8), bev=0.06))
g["Accent"].append(box((0, 0, 1.95), (2.9, 2.3, 0.3), bev=0.06))
g["Dark"].append(box((0, -0.96, 0.75), (1.9, 0.12, 1.5)))
g["Metal"].append(box((0, -1.02, 0.72), (1.76, 0.08, 1.4)))
for k in range(6):
    g["Chrome"].append(box((0, -1.07, 0.18 + k * 0.23), (1.76, 0.05, 0.05)))
g["Accent"].append(box((0, -1.05, 1.58), (2.0, 0.1, 0.2)))
g["Metal"].append(cyl((0.9, 0.3, 2.85), 0.06, 1.6, verts=12))
g["Gold"] = [sphere((0.9, 0.3, 3.68), 0.11)]
for i in range(4):
    for j in range(3):
        look = "White" if (i + j) % 2 == 0 else "Dark"
        g[look].append(box((0.9 - 0.2 - i * 0.3, 0.3, 3.45 - j * 0.3), (0.3, 0.08, 0.3)))
roots["garage"] = finish("garage", g)

# index: car collection album (cover facing the camera, pages on the side, gold car on the cover)
g = {"Blue": [], "White": [], "Gold": [], "Dark": []}
g["Blue"].append(box((0, 0, 1.4), (2.2, 0.16, 2.8), bev=0.06))
g["Blue"].append(box((0, 0.62, 1.4), (2.2, 0.16, 2.8), bev=0.06))
g["Blue"].append(box((-1.05, 0.31, 1.4), (0.2, 0.75, 2.8), bev=0.08))
g["White"].append(box((0.05, 0.31, 1.4), (2.05, 0.5, 2.62)))
g["Gold"].append(box((0, -0.09, 2.6), (1.8, 0.04, 0.12)))
g["Gold"].append(box((0, -0.09, 0.2), (1.8, 0.04, 0.12)))
car = [(-0.85, 1.05), (0.85, 1.05), (0.88, 1.4), (0.35, 1.48), (0.12, 1.85), (-0.45, 1.85), (-0.7, 1.48), (-0.88, 1.4)]
g["Gold"].append(slab(car, -0.2, 0.14))
for x in (-0.48, 0.48):
    g["Dark"].append(cyl((x, -0.16, 1.05), 0.24, 0.14, rot=Y90, verts=24))
    g["Gold"].append(cyl((x, -0.2, 1.05), 0.1, 0.12, rot=Y90, verts=16))
roots["index"] = finish("index", g)
face_camera(roots["index"], 0.35)

# rebirth: two chunky arrows chasing each other around a circle (gold + teal)
g = {"Gold": [], "Teal": []}
R, r = 1.25, 0.3
for look, a0 in (("Gold", math.radians(25)), ("Teal", math.radians(205))):
    a1 = a0 + math.radians(115)
    g[look].append(arc_tube(R, r, a0 - 0.02, a1))
    g[look].append(sphere((R * math.cos(a0), 0, R * math.sin(a0)), r))
    tx, tz = -math.sin(a1), math.cos(a1)
    head = cone((R * math.cos(a1) + tx * 0.32, 0, R * math.sin(a1) + tz * 0.32), 0.62, 0.0, 0.75, rot=(0, -a1, 0), verts=32)
    head.scale = (1, 0.55, 1)
    g[look].append(head)
roots["rebirth"] = finish("rebirth", g)
face_camera(roots["rebirth"], 0.8)

# settings: metal cog with a gold hub
g = {"Metal": [], "Gold": [], "Dark": []}
disc = cyl((0, 0, 0), 1.15, 0.5, rot=(math.pi / 2, 0, 0), verts=64)
mc.bevel(disc, 0.08, 3)  # bevelled edge so the smooth-shaded caps stay flat
g["Metal"].append(disc)
for k in range(8):
    a = k * math.pi / 4
    g["Metal"].append(box((math.cos(a) * 1.2, 0, math.sin(a) * 1.2), (0.6, 0.5, 0.5), bev=0.08, rot=(0, -a, 0)))
hub = cyl((0, -0.12, 0), 0.55, 0.5, rot=(math.pi / 2, 0, 0), verts=48)
mc.bevel(hub, 0.06, 3)
g["Gold"].append(hub)
g["Dark"].append(cyl((0, -0.2, 0), 0.24, 0.5, rot=(math.pi / 2, 0, 0), verts=32))
roots["settings"] = finish("settings", g)
face_camera(roots["settings"], 0.75)

# home: house with a red roof, door and windows
g = {"Cream": [], "Accent": [], "Wood": [], "Gold": [], "Blue": [], "White": []}
top = 1.6
g["Cream"].append(box((0, 0, top / 2), (2.2, 2.0, top), bev=0.04))
g["Cream"].append(mc.prism("gable", [(-1.0, top - 0.01), (1.0, top - 0.01), (0.0, top + 1.1)], -1.1, 2.2))
sl = math.atan2(1.1, 1.0)
L = math.hypot(1.0, 1.1) + 0.35
for s_ in (-1, 1):
    d = Vector((0, s_ * math.cos(sl), -math.sin(sl)))
    n = Vector((0, s_ * math.sin(sl), math.cos(sl)))
    c = Vector((0, s_ * 0.5, top + 0.55)) + n * 0.1 + d * 0.175
    g["Accent"].append(box(tuple(c), (2.6, L, 0.2), bev=0.04, rot=(-s_ * sl, 0, 0)))
g["Accent"].append(cyl((0, 0, top + 1.18), 0.13, 2.6, rot=X90, verts=16))
g["Accent"].append(box((-0.6, 0.45, top + 0.75), (0.35, 0.35, 0.9)))
g["Wood"].append(box((0.35, -1.0, 0.55), (0.6, 0.1, 1.1), bev=0.03))
g["Gold"].append(sphere((0.53, -1.07, 0.55), 0.06))
g["White"].append(box((-0.5, -1.0, 0.95), (0.62, 0.08, 0.62)))
g["Blue"].append(box((-0.5, -1.03, 0.95), (0.48, 0.08, 0.48)))
g["White"].append(box((1.1, 0.0, 0.95), (0.08, 0.62, 0.62)))
g["Blue"].append(box((1.13, 0.0, 0.95), (0.08, 0.48, 0.48)))
roots["home"] = finish("home", g)

# music: two beamed eighth notes
g = {"Blue": [], "Gold": []}
for x, zt in ((-0.75, 2.5), (0.75, 2.9)):
    g["Blue"].append(sphere((x - 0.32, 0, 0.0), 0.42, scale=(1.35, 0.8, 0.95), rot=(0, math.radians(25), 0)))
    g["Blue"].append(cyl((x + 0.17, 0, zt / 2), 0.1, zt, verts=16))
beam = slab([(-0.68, 2.25), (0.92, 2.65), (0.92, 3.05), (-0.68, 2.65)], -0.14, 0.28)
g["Gold"].append(beam)
g["Gold"].append(slab([(-0.68, 1.75), (0.92, 2.15), (0.92, 2.42), (-0.68, 2.02)], -0.14, 0.28))
roots["music"] = finish("music", g)
face_camera(roots["music"], 0.7)

# ---------------------------------------------------------------- gear icons (v24, Big Tony's Gears): gear_<id>
P["LOOK"].update({
    "NitroBlue": ((0.04, 0.4, 1.0, 1), 0.35, 0.22), "Cyan": ((0.02, 0.75, 0.95, 1), 0.1, 0.28),
    "Leaf": ((0.05, 0.62, 0.12, 1), 0.0, 0.4), "LeafDeep": ((0.02, 0.32, 0.06, 1), 0.0, 0.5),
    "Bag": ((0.55, 0.32, 0.1, 1), 0.0, 0.65), "Storm": ((0.3, 0.33, 0.45, 1), 0.0, 0.55),
    "Bolt": ((1.0, 0.86, 0.08, 1), 0.0, 0.25),
})


def dollar(loc, size, rot, extrude=0.08):
    """bold "$" (real font) converted to a mesh; unrotated it lies in XY facing +Z"""
    cu = bpy.data.curves.new("dollar", "FONT")
    cu.body = "$"
    if os.path.exists(FONT_FILE):
        cu.font = bpy.data.fonts.load(FONT_FILE)
    cu.size = size
    cu.extrude = extrude
    cu.bevel_depth = 0.02
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    t = bpy.data.objects.new("dollar", cu)
    bpy.context.collection.objects.link(t)
    t.rotation_euler = rot
    t.location = loc
    for x in bpy.context.selected_objects:
        x.select_set(False)
    bpy.context.view_layer.objects.active = t
    t.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


# nitro: blue spray can with a white band, a yellow lightning bolt, chrome nozzle and red cap
g = {"NitroBlue": [], "White": [], "Chrome": [], "Accent": [], "Bolt": []}
can = cyl((0, 0, 1.3), 0.78, 2.6, verts=64)
mc.bevel(can, 0.1, 3)
g["NitroBlue"].append(can)
g["White"].append(cyl((0, 0, 1.35), 0.8, 1.1, verts=64))
g["NitroBlue"].append(cone((0, 0, 2.85), 0.74, 0.32, 0.5, verts=64))
g["Chrome"].append(cyl((0, 0, 3.22), 0.3, 0.36, verts=32))
g["Accent"].append(cyl((0, 0, 3.47), 0.2, 0.22, verts=32))
g["Chrome"].append(torus((0, 0, 0.1), 0.74, 0.07, seg=64, minor=10))
bolt = [(-0.12, 0.5), (0.3, 0.5), (0.06, 0.06), (0.32, 0.06), (-0.22, -0.5), (-0.02, -0.04), (-0.28, -0.04)]
g["Bolt"].append(slab([(x, z + 1.35) for x, z in bolt], -0.86, 0.2))
roots["gear_nitro"] = finish("gear_nitro", g)
roots["gear_nitro"].rotation_euler = (0, 0, HW)

# clover: four heart-shaped leaves with dark veins and a curved stem
g = {"Leaf": [], "LeafDeep": []}
for k in range(4):
    a = math.radians(45 + 90 * k)
    d = Vector((math.cos(a), 0, math.sin(a)))
    n = Vector((-math.sin(a), 0, math.cos(a)))
    for s_ in (-1, 1):
        g["Leaf"].append(sphere(tuple(d * 1.05 + n * (s_ * 0.3)), 0.47, scale=(1, 0.32, 1)))
    g["Leaf"].append(sphere(tuple(d * 0.62), 0.36, scale=(1, 0.32, 1)))
    g["LeafDeep"].append(box(tuple(d * 0.8 + Vector((0, -0.17, 0))), (1.05, 0.06, 0.08), rot=(0, -a, 0)))
g["LeafDeep"].append(sphere((0, -0.06, 0), 0.24, scale=(1, 0.6, 1)))
g["LeafDeep"].append(cyl((0.17, 0.1, -1.05), 0.11, 1.6, rot=(0, -0.228, 0), verts=16))  # stem behind the leaves
roots["gear_clover"] = finish("gear_clover", g)
face_camera(roots["gear_clover"], 0.85)

# cash turbo: a stack of gold coins ($ on top) with a turbo snail leaning on it
g = {"Gold": [], "GoldDeep": [], "GoldShine": [], "Chrome": [], "Dark": [], "Metal": [], "Copper": []}
for k in range(5):
    j = 0.06 if k % 2 else -0.06
    c = cyl((j, -j, 0.16 + k * 0.32), 0.95, 0.3, verts=64)
    mc.bevel(c, 0.05, 2)
    g["Gold"].append(c)
    g["GoldDeep"].append(cyl((j, -j, 0.16 + k * 0.32), 0.965, 0.1, verts=64))
g["GoldShine"].append(dollar((0.06, -0.06, 1.62), 1.25, (0, 0, HW)))
P["turbo"](g, x=1.55, y=0.35, z=0.95, s=0.85)
roots["gear_cashturbo"] = finish("gear_cashturbo", g)
roots["gear_cashturbo"].rotation_euler = (0, 0, -0.35)

# rocket boots: cyan sneaker with a white sole, red stripe, chrome booster on the heel and a flame
g = {"Cyan": [], "White": [], "Accent": [], "Chrome": [], "Dark": [], "Orange": [], "Gold": []}
sole = slab([(-1.5, 0.0), (1.35, 0.0), (1.68, 0.24), (1.62, 0.52), (-1.56, 0.52)], -0.6, 1.2)
mc.bevel(sole, 0.05, 2)
g["White"].append(sole)
g["Dark"].append(slab([(-1.45, -0.1), (1.3, -0.1), (1.5, 0.06), (-1.5, 0.06)], -0.56, 1.12))  # tread
upper = slab([(-1.45, 0.5), (1.5, 0.5), (1.6, 0.76), (1.4, 1.04), (0.6, 1.18), (0.0, 1.36), (-0.45, 1.62), (-0.38, 2.2), (-0.72, 2.08), (-1.35, 2.14), (-1.55, 1.66), (-1.55, 0.9)], -0.55, 1.1)
mc.bevel(upper, 0.12, 3)
g["Cyan"].append(upper)
g["White"].append(slab([(0.95, 0.5), (1.5, 0.5), (1.6, 0.76), (1.4, 1.04), (1.0, 1.1)], -0.57, 1.14))  # toe cap
g["Accent"].append(slab([(-1.2, 0.9), (0.7, 0.68), (0.9, 0.86), (-1.05, 1.22)], -0.62, 1.24))  # stripe, proud of both sides
g["White"].append(box((-1.0, 0, 2.1), (0.7, 1.15, 0.16), bev=0.05))  # collar
for x, z in ((0.35, 1.27), (0.0, 1.42), (-0.3, 1.56)):
    g["White"].append(box((x, 0, z + 0.04), (0.14, 0.9, 0.1), bev=0.03, rot=(0, 0.5, 0)))  # laces
g["Chrome"].append(cyl((-1.75, 0, 1.25), 0.36, 0.9, rot=X90, verts=32))
g["Dark"].append(cone((-2.3, 0, 1.25), 0.3, 0.4, 0.3, rot=(0, -math.pi / 2, 0), verts=32))
g["Orange"].append(cone((-3.2, 0, 1.25), 0.5, 0.0, 1.6, rot=(0, -math.pi / 2, 0), verts=32))
g["Gold"].append(cone((-2.95, 0, 1.25), 0.3, 0.0, 1.1, rot=(0, -math.pi / 2, 0), verts=24))
roots["gear_rocket"] = finish("gear_rocket", g)
face_camera(roots["gear_rocket"], 0.9)  # side profile towards the camera ...
roots["gear_rocket"].rotation_euler = (Quaternion(VIEW, 0.3) @ roots["gear_rocket"].rotation_euler.to_quaternion()).to_euler()  # ... nose up: taking off

# money storm: money bag with a "$" under a storm cloud, a lightning bolt striking and coins flying
g = {"Bag": [], "Gold": [], "GoldShine": [], "Storm": [], "Bolt": []}
g["Bag"].append(sphere((0, 0, 1.1), 1.15, scale=(1, 0.9, 0.95)))
g["Bag"].append(cone((0, 0, 2.25), 0.5, 0.32, 0.5, verts=48))
g["Bag"].append(cone((0, 0, 2.62), 0.3, 0.62, 0.34, verts=48))
g["Gold"].append(torus((0, 0, 2.42), 0.4, 0.1, seg=48, minor=12))
g["Gold"].append(dollar((0, -1.06, 1.05), 1.35, (math.pi / 2, 0, 0), extrude=0.15))
for x, z, r_ in ((-0.9, 3.45, 0.6), (-0.25, 3.7, 0.72), (0.45, 3.5, 0.58), (-0.45, 3.2, 0.55), (0.15, 3.22, 0.5)):
    g["Storm"].append(sphere((x, 0.55, z), r_, scale=(1, 0.8, 0.85)))
bolt = [(0.3, 3.25), (0.85, 3.25), (0.62, 2.6), (0.98, 2.6), (0.15, 1.35), (0.42, 2.2), (0.06, 2.2)]
g["Bolt"].append(slab([(x + 0.25, z) for x, z in bolt], -0.35, 0.22))
for loc, rot in (((1.35, -0.3, 0.55), (1.2, 0.3, 0)), ((-1.35, -0.2, 1.6), (0.9, -0.5, 0))):
    c = cyl(loc, 0.32, 0.1, rot=rot, verts=32)
    mc.bevel(c, 0.03, 2)
    g["Gold"].append(c)
roots["gear_moneystorm"] = finish("gear_moneystorm", g)
roots["gear_moneystorm"].rotation_euler = (0, 0, HW)

# golden engine: the engine block all in gold, red valve cover, a little crown on top
ge = {"Metal": [], "Dark": [], "Accent": [], "Copper": [], "Chrome": [], "Rubber": []}
P["engine"](ge, cover="Accent")
g = {"Gold": ge["Metal"], "GoldShine": ge["Chrome"], "GoldDeep": ge["Dark"] + ge["Copper"], "Accent": ge["Accent"], "Dark": ge["Rubber"], "Blue": []}
band = cyl((0, 0, 2.8), 0.66, 0.42, verts=48)
mc.bevel(band, 0.04, 2)
g["GoldShine"].append(band)
for k in range(5):
    a = k / 5 * 2 * math.pi + math.pi / 2
    g["GoldShine"].append(cone((math.cos(a) * 0.55, math.sin(a) * 0.55, 3.25), 0.17, 0.0, 0.5, verts=16))
    g["GoldShine"].append(sphere((math.cos(a) * 0.55, math.sin(a) * 0.55, 3.52), 0.09))
g["Blue"].append(sphere((0.35, -0.55, 2.8), 0.13))
roots["gear_goldengine"] = finish("gear_goldengine", g)

# ---------------------------------------------------------------- donate stall icons (v27): donate_<id>, 512x512
import random
random.seed(27)
P["LOOK"].update({
    "Cash": ((0.16, 0.66, 0.24, 1), 0.0, 0.42), "CashDeep": ((0.05, 0.42, 0.15, 1), 0.0, 0.45),
    "Lime": ((0.25, 0.92, 0.12, 1), 0.1, 0.22), "Purple": ((0.5, 0.15, 0.95, 1), 0.1, 0.3),
    "Steel": ((0.3, 0.42, 0.62, 1), 0.8, 0.28), "Ruby": ((0.95, 0.03, 0.12, 1), 0.2, 0.08),
    "Sapphire": ((0.05, 0.3, 1.0, 1), 0.2, 0.08), "Moon": ((1.0, 0.68, 0.05, 1), 0.0, 0.3),
    "Parch": ((0.97, 0.85, 0.58, 1), 0.0, 0.55), "Wax": ((0.85, 0.04, 0.08, 1), 0.1, 0.22),
    "SignBlue": ((0.03, 0.32, 0.95, 1), 0.1, 0.22), "Pad": ((0.22, 0.25, 0.36, 1), 0.6, 0.3),
    "Spark": ((1.0, 0.95, 0.65, 1), 0.0, 0.3), "GlowGold": ((1.0, 0.5, 0.0, 1), 0.0, 0.3),
    "Heart": ((1.0, 0.08, 0.22, 1), 0.1, 0.18), "Shield": ((0.08, 0.45, 1.0, 1), 0.5, 0.22),
    "WoodLight": ((0.78, 0.48, 0.2, 1), 0.0, 0.5), "Glass": ((0.02, 0.05, 0.14, 1), 0.0, 0.3),
    "Burlap": ((0.66, 0.4, 0.16, 1), 0.0, 0.6), "Tail": ((1.0, 0.05, 0.05, 1), 0.0, 0.3),
})
EMIT = {"Spark": 3.0, "GlowGold": 1.0, "Glow": 1.2, "Tail": 1.5}


def place(objs, s=1.0, q=None, off=(0, 0, 0)):
    """scale by s around the origin, then rotate by quaternion q, then move by off (objects keep their meshes)"""
    q = q or Quaternion()
    for o in objs:
        o.location = q @ (o.location * s) + Vector(off)
        o.scale = o.scale * s
        o.rotation_euler = (q @ o.rotation_euler.to_quaternion()).to_euler()


def merge(g, sub, s=1.0, q=None, off=(0, 0, 0)):
    for look, objs in sub.items():
        place(objs, s, q, off)
        g.setdefault(look, []).extend(objs)


def text3d(body, loc, size, rot=(math.pi / 2, 0, 0), extrude=0.08, bev=0.02):
    """bold text (real font) converted to a mesh; the default rot makes it face -Y, reading left to right"""
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = body
    if os.path.exists(FONT_FILE):
        cu.font = bpy.data.fonts.load(FONT_FILE)
    cu.size = size
    cu.extrude = extrude
    cu.bevel_depth = bev
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    t = bpy.data.objects.new("txt", cu)
    bpy.context.collection.objects.link(t)
    t.rotation_euler = rot
    t.location = loc
    for x in bpy.context.selected_objects:
        x.select_set(False)
    bpy.context.view_layer.objects.active = t
    t.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def rod(p0, p1, r, verts=8):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    o = cyl(tuple((p0 + p1) / 2), r, d.length, verts=verts)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o


def star_pts(n, R, r, cx=0.0, cz=0.0, a0=math.pi / 2):
    return [(cx + (R if k % 2 == 0 else r) * math.cos(a0 + k * math.pi / n), cz + (R if k % 2 == 0 else r) * math.sin(a0 + k * math.pi / n)) for k in range(2 * n)]


def sparkle(g, x, y, z, R):
    """4-point glint facing -Y"""
    o = slab(star_pts(4, R, R * 0.26, x, z), y - 0.04, 0.08)
    g.setdefault("Spark", []).append(o)


def bevslab(pts, y0, depth, bev):
    o = slab(pts, y0, depth)
    mc.bevel(o, bev, 3)
    return o


def heart_pts(cx, cz, s, n=56):
    pts = []
    for k in range(n):
        t = k / n * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x / 16 * s, cz + z / 16 * s))
    return pts


def arrow_up(cx, z0, h, w):
    hw, head = w / 2, h * 0.45
    return [(cx - hw * 0.45, z0), (cx + hw * 0.45, z0), (cx + hw * 0.45, z0 + h - head), (cx + hw, z0 + h - head),
            (cx, z0 + h), (cx - hw, z0 + h - head), (cx - hw * 0.45, z0 + h - head)]


def coin_y(g, loc, r, t=0.12, rot=None):
    """small gold coin, face along Y (or along rot), with a shiny rim"""
    c = cyl(loc, r, t, rot=rot or Y90, verts=40)
    mc.bevel(c, t * 0.3, 2)
    g.setdefault("Gold", []).append(c)
    g.setdefault("GoldShine", []).append(torus(loc, r * 0.78, t * 0.32, rot=rot or Y90, seg=40, minor=8))


def crate(g, w=3.2, d=2.4, h=1.5, wood="WoodLight", dark="Wood", trim="Metal", brace=True, lid=False):
    """open-top wooden crate: planked sides, dark corner posts and rim, metal corner brackets, dark inside"""
    g.setdefault(wood, []).append(box((0, 0, h / 2), (w, d, h), bev=0.04))
    g.setdefault(dark, [])
    g.setdefault(trim, [])
    g.setdefault("Dark", [])
    for k in (1, 2):
        z = k * h / 3
        g[dark].append(box((0, -d / 2 - 0.005, z), (w - 0.1, 0.05, 0.05)))
        g[dark].append(box((w / 2 + 0.005, 0, z), (0.05, d - 0.1, 0.05)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            g[dark].append(box((sx * (w / 2 - 0.1), sy * (d / 2 - 0.1), h / 2), (0.28, 0.28, h + 0.06), bev=0.03))
            g[trim].append(box((sx * (w / 2 - 0.1), sy * (d / 2 - 0.1), h - 0.12), (0.32, 0.32, 0.22), bev=0.02))
    g[dark].append(box((0, -d / 2 + 0.06, h + 0.04), (w, 0.2, 0.16), bev=0.02))
    g[dark].append(box((0, d / 2 - 0.06, h + 0.04), (w, 0.2, 0.16), bev=0.02))
    g[dark].append(box((-w / 2 + 0.06, 0, h + 0.04), (0.2, d, 0.16), bev=0.02))
    g[dark].append(box((w / 2 - 0.06, 0, h + 0.04), (0.2, d, 0.16), bev=0.02))
    if lid:
        g[wood].append(box((0, 0, h + 0.06), (w - 0.3, d - 0.3, 0.1)))
        for k in (-1, 1):
            g[dark].append(box((0, k * d / 6, h + 0.115), (w - 0.3, 0.04, 0.02)))
    else:
        g["Dark"].append(box((0, 0, h + 0.01), (w - 0.36, d - 0.36, 0.04)))
    a = math.atan2(h - 0.5, w - 0.7)
    if brace:
        g[dark].append(box((0, -d / 2 - 0.02, h / 2), (math.hypot(w - 0.7, h - 0.5), 0.06, 0.16), rot=(0, -a, 0)))  # diagonal brace


def sports_car(g, body="Gold", rim="GoldShine", trim="GoldDeep"):
    """low sports coupe facing +X (no badges), length ~4.2"""
    for k in (body, rim, trim, "Glass", "Rubber", "Spark", "Tail", "Dark"):
        g.setdefault(k, [])
    prof = [(-2.05, 0.38), (1.9, 0.38), (2.1, 0.5), (2.12, 0.66), (1.4, 0.86), (0.55, 0.98), (-1.3, 1.0), (-2.08, 1.06), (-2.15, 0.7)]
    b = slab(prof, -0.95, 1.9)
    mc.bevel(b, 0.14, 3)
    g[body].append(b)
    cab = slab([(0.6, 0.9), (-0.05, 1.5), (-0.95, 1.52), (-1.7, 1.0)], -0.72, 1.44)
    mc.bevel(cab, 0.12, 3)
    g[body].append(cab)
    win = slab([(0.42, 0.98), (-0.08, 1.4), (-0.88, 1.42), (-1.45, 1.02)], -0.76, 1.52)
    g["Glass"].append(win)
    ws = slab([(0.64, 0.92), (0.02, 1.47), (-0.04, 1.47), (0.56, 0.92)], -0.66, 1.32)
    g["Glass"].append(ws)
    g[trim].append(box((-1.95, 0, 1.38), (0.5, 2.0, 0.08), bev=0.03))  # wing
    for y in (-0.6, 0.6):
        g[trim].append(box((-1.85, y, 1.2), (0.12, 0.1, 0.36)))
    for x in (1.3, -1.35):
        for y in (-0.98, 0.98):
            t = cyl((x, y, 0.46), 0.48, 0.42, rot=Y90, verts=40)
            mc.bevel(t, 0.08, 2)
            g["Rubber"].append(t)
            g[rim].append(cyl((x, y * 1.03, 0.46), 0.3, 0.4, rot=Y90, verts=32))
            for k in range(5):
                a = k / 5 * 2 * math.pi
                g[trim].append(box((x + math.cos(a) * 0.15, y * 1.08, 0.46 + math.sin(a) * 0.15), (0.06, 0.04, 0.3), rot=(0, -a, 0)))
    for y in (-0.6, 0.6):
        g["Spark"].append(box((2.02, y, 0.68), (0.18, 0.42, 0.12), bev=0.03))
        g["Tail"].append(box((-2.1, y, 0.85), (0.1, 0.5, 0.12), bev=0.03))
    g["Dark"].append(box((2.08, 0, 0.5), (0.1, 0.9, 0.14), bev=0.03))  # grille


def crown(g, c, s=1.0):
    x, y, z = c
    for k in ("GoldShine", "Gold", "Ruby", "Sapphire"):
        g.setdefault(k, [])
    band = cyl((x, y, z + 0.3 * s), 0.75 * s, 0.6 * s, verts=64)
    mc.bevel(band, 0.05 * s, 2)
    g["Gold"].append(band)
    g["GoldShine"].append(torus((x, y, z + 0.02 * s), 0.75 * s, 0.08 * s, seg=64, minor=10))
    g["GoldShine"].append(torus((x, y, z + 0.6 * s), 0.75 * s, 0.07 * s, seg=64, minor=10))
    for k in range(5):
        a = k / 5 * 2 * math.pi + HW - math.pi / 2
        px, py = x + math.cos(a) * 0.68 * s, y + math.sin(a) * 0.68 * s
        g["Gold"].append(cone((px, py, z + 0.95 * s), 0.22 * s, 0.0, 0.75 * s, verts=24))
        g["GoldShine"].append(sphere((px, py, z + 1.36 * s), 0.11 * s))
        a2 = a + math.pi / 5
        gem = sphere((x + math.cos(a2) * 0.76 * s, y + math.sin(a2) * 0.76 * s, z + 0.3 * s), 0.13 * s, scale=(1, 1, 1.25))
        g["Ruby" if k % 2 == 0 else "Sapphire"].append(gem)


def clover(g, s=1.0):
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = Vector((math.cos(a), 0, math.sin(a)))
        n = Vector((-math.sin(a), 0, math.cos(a)))
        for s_ in (-1, 1):
            g["Leaf"].append(sphere(tuple((d * 1.05 + n * (s_ * 0.3)) * s), 0.47 * s, scale=(1, 0.32, 1)))
        g["Leaf"].append(sphere(tuple(d * 0.62 * s), 0.36 * s, scale=(1, 0.32, 1)))
        g["LeafDeep"].append(box(tuple((d * 0.8 + Vector((0, -0.17, 0))) * s), (1.05 * s, 0.06 * s, 0.08 * s), rot=(0, -a, 0)))
    g["LeafDeep"].append(sphere((0, -0.06 * s, 0), 0.24 * s, scale=(1, 0.6, 1)))
    g["LeafDeep"].append(cyl((0.17 * s, 0.1 * s, -1.05 * s), 0.11 * s, 1.6 * s, rot=(0, -0.228, 0), verts=16))


DQ = Vector((0, -1, 0)).rotation_difference(VIEW)  # turns a -Y front towards the camera


def front(root, f=0.8):
    face_camera(root, f)


# boost_income: x2 gold coin with two green arrows going up
g = {"Gold": [], "GoldDeep": [], "GoldShine": [], "Lime": []}
c = cyl((0, 0, 0), 1.35, 0.36, rot=Y90, verts=96)
mc.bevel(c, 0.06, 3)
g["Gold"].append(c)
g["GoldDeep"].append(cyl((0, 0, 0), 1.1, 0.38, rot=Y90, verts=96))
for sy in (-1, 1):
    g["GoldShine"].append(torus((0, sy * 0.18, 0), 1.2, 0.08, rot=Y90, seg=96, minor=12))
g["GoldShine"].append(text3d("x2", (0, -0.24, -0.05), 1.35, extrude=0.1))
g["Lime"].append(bevslab(arrow_up(1.55, -0.4, 2.4, 1.1), -0.2, 0.4, 0.07))
g["Lime"].append(bevslab(arrow_up(-1.45, -1.0, 1.8, 0.85), -0.15, 0.3, 0.06))
roots["donate_boost_income"] = finish("donate_boost_income", g)
front(roots["donate_boost_income"], 0.8)

# boost_luck: four-leaf clover with golden glints
g = {"Leaf": [], "LeafDeep": [], "Spark": [], "Gold": []}
clover(g)
g["Gold"].append(torus((0, -0.06, 0), 0.24, 0.05, rot=Y90, seg=32, minor=8))
sparkle(g, 1.55, -0.3, 1.45, 0.42)
sparkle(g, -1.6, -0.3, 0.9, 0.3)
sparkle(g, 1.35, -0.3, -1.1, 0.26)
roots["donate_boost_luck"] = finish("donate_boost_luck", g)
front(roots["donate_boost_luck"], 0.85)

# pity: red/white target with an arrow in the bullseye
g = {"Accent": [], "White": [], "Wood": [], "Cream": [], "Blue": [], "Chrome": []}
for k, (r_, look) in enumerate(((1.6, "Accent"), (1.28, "White"), (0.96, "Accent"), (0.64, "White"), (0.32, "Accent"))):
    t = cyl((0, 0, 0), r_, 0.34 + 0.05 * k, rot=Y90, verts=96)
    if k == 0:
        mc.bevel(t, 0.06, 3)
    g[look].append(t)
for sx in (-1, 1):
    g["Wood"].append(rod((sx * 0.9, 0.5, -2.2), (sx * 0.35, 0.2, 0.3), 0.1))
sub = {"Cream": [], "Blue": [], "Chrome": []}
sub["Cream"].append(cyl((0, 0, 1.4), 0.075, 2.8, verts=16))
sub["Chrome"].append(cyl((0, 0, 0.12), 0.1, 0.25, verts=16))
for a in (0, math.pi / 2):
    sub["Blue"].append(slab([(0.0, 2.15), (0.42, 2.45), (0.42, 2.95), (0.0, 2.75)], -0.02, 0.04))
    sub["Blue"][-1].rotation_euler = (0, 0, a)
    sub["Blue"].append(slab([(0.0, 2.15), (-0.42, 2.45), (-0.42, 2.95), (0.0, 2.75)], -0.02, 0.04))
    sub["Blue"][-1].rotation_euler = (0, 0, a)
d = Vector((1.25, -1.0, 1.0)).normalized()
merge(g, sub, 1.0, Vector((0, 0, 1)).rotation_difference(d), (0, -0.22, 0))
roots["donate_pity"] = finish("donate_pity", g)
front(roots["donate_pity"], 0.75)

# hotdrop: glowing loot crate under a striped parachute
g = {}
crate(g, 2.6, 2.6, 2.0, trim="GlowGold", brace=False, lid=True)
g["Dark"].append(cyl((0, -1.33, 1.0), 0.62, 0.1, rot=Y90, verts=48))
g["GlowGold"].append(torus((0, -1.38, 1.0), 0.62, 0.06, rot=Y90, seg=48, minor=8))
g["GlowGold"].append(text3d("!", (0, -1.4, 1.0), 1.0, extrude=0.06))
g["Dark"].append(cyl((1.33, 0, 1.0), 0.62, 0.1, rot=X90, verts=48))
g["GlowGold"].append(torus((1.38, 0, 1.0), 0.62, 0.06, rot=X90, seg=48, minor=8))
g["GlowGold"].append(text3d("!", (1.4, 0, 1.0), 1.0, rot=(math.pi / 2, 0, math.pi / 2), extrude=0.06))
g.setdefault("White", [])
g.setdefault("Accent", [])
for k in range(8):
    a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1, location=(0, 0, 0))
    o = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = [v for v in bm.verts if v.co.z < -1e-4 or not (a0 - 1e-3 <= math.atan2(v.co.y, v.co.x) % (2 * math.pi) <= a1 + 1e-3 or (k == 7 and abs(math.atan2(v.co.y, v.co.x)) < 1e-3))]
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    o.scale = (2.4, 2.4, 1.4)
    o.location = (0, 0, 4.0)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    g["Accent" if k % 2 == 0 else "White"].append(o)
g["White"].append(sphere((0, 0, 5.38), 0.2))
g["White"].append(torus((0, 0, 4.0), 2.4, 0.06, seg=64, minor=8))
g["Cream"] = []
for k in range(8):  # suspension lines from the canopy rim to the crate's top corners/edges
    a = k * math.pi / 4
    g["Cream"].append(rod((math.cos(a) * 2.35, math.sin(a) * 2.35, 4.0), (math.copysign(1.15, math.cos(a)) if abs(math.cos(a)) > 0.3 else 0.0, math.copysign(1.15, math.sin(a)) if abs(math.sin(a)) > 0.3 else 0.0, 2.1), 0.025))
sparkle(g, 2.3, -1.4, 2.6, 0.35)
sparkle(g, -2.2, -1.4, 1.2, 0.28)
roots["donate_hotdrop"] = finish("donate_hotdrop", g)

# revive: blue shield with a red heart and a white plus
g = {"Gold": [], "Shield": [], "Heart": [], "White": []}
def shield_pts(s):
    top = [(x * s, (1.4 + 0.14 * math.sin(abs(x) / 1.3 * math.pi)) * s) for x in [-1.3 + k * 0.325 for k in range(9)]]
    right = [(1.3 * s * (1 - t ** 2.4) ** 0.75, (1.4 - 3.0 * t) * s) for t in [k / 16 for k in range(1, 17)]]
    left = [(-x, z) for x, z in reversed(right[:-1])]
    return top + right + left
g["Gold"].append(bevslab(shield_pts(1.0), -0.25, 0.5, 0.1))
g["Shield"].append(bevslab([(x, z + 0.06) for x, z in shield_pts(0.86)], -0.3, 0.5, 0.06))
g["Heart"].append(bevslab(heart_pts(0, 0.05, 0.95), -0.5, 0.5, 0.16))
g["White"].append(bevslab([(-0.12, -0.32), (0.12, -0.32), (0.12, -0.12), (0.32, -0.12), (0.32, 0.12), (0.12, 0.12), (0.12, 0.32), (-0.12, 0.32), (-0.12, 0.12), (-0.32, 0.12), (-0.32, -0.12), (-0.12, -0.12)], -0.62, 0.2, 0.04))
place(g["White"], 1.0, None, (0, 0, 0.12))
roots["donate_revive"] = finish("donate_revive", g)
front(roots["donate_revive"], 0.75)

# cash_s: three banded bundles of banknotes
g = {"Cash": [], "CashDeep": [], "Cream": [], "Gold": []}
def bundle(g, x, y, z, a, n=7):
    sub = {"Cash": [], "CashDeep": [], "Cream": [], "Gold": []}
    for k in range(n):
        sub["Cash"].append(box((random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), 0.04 + k * 0.085), (2.6, 1.25, 0.07), bev=0.015))
    top = 0.04 + (n - 1) * 0.085 + 0.036
    sub["CashDeep"].append(box((0, 0, top), (2.3, 1.0, 0.012)))
    sub["Cash"].append(box((0, 0, top + 0.006), (2.15, 0.85, 0.012)))
    sub["CashDeep"].append(cyl((0, 0, top + 0.012), 0.33, 0.012, verts=40))
    sub["Cash"].append(cyl((0, 0, top + 0.02), 0.27, 0.012, verts=40))
    sub["CashDeep"].append(text3d("$", (0, 0, top + 0.03), 0.42, rot=(0, 0, HW), extrude=0.015, bev=0.004))
    sub["Gold"].append(box((0, 0, top / 2), (0.55, 1.3, top + 0.08), bev=0.02))
    merge(g, sub, 1.0, Quaternion((0, 0, 1), a), (x, y, z))
bundle(g, 0, -0.75, 0, 0.05)
bundle(g, 0.15, 0.6, 0, -0.08)
bundle(g, 0.05, -0.05, 0.68, 0.3)
roots["donate_cash_s"] = finish("donate_cash_s", g)

# cash_m: money bag with a gold $, a banknote sticking out and coins spilling
g = {"Burlap": [], "Gold": [], "GoldShine": [], "Accent": [], "Cash": []}
g["Burlap"].append(sphere((0, 0, 1.15), 1.25, scale=(1, 0.9, 0.95)))
g["Burlap"].append(cone((0, 0, 2.35), 0.55, 0.34, 0.55, verts=48))
g["Burlap"].append(cone((0, 0, 2.78), 0.34, 0.72, 0.4, verts=48))
g["Accent"].append(torus((0, 0, 2.5), 0.43, 0.1, seg=48, minor=12))
g["Cash"].append(box((0.25, 0.1, 3.0), (0.9, 0.06, 0.5), rot=(0, 0.6, 0.3)))
g["Cash"].append(box((-0.2, 0.15, 3.05), (0.9, 0.06, 0.5), rot=(0, -0.5, -0.2)))
g["GoldShine"].append(text3d("$", (0, -1.14, 1.12), 1.45, extrude=0.16))
for loc, r_ in (((1.35, -0.75, 0.2), 0.34), ((0.75, -1.25, 0.12), 0.3), ((-1.25, -0.9, 0.16), 0.3)):
    coin_y(g, loc, r_, 0.12, rot=(random.uniform(0.9, 1.4), 0, random.uniform(-0.6, 0.6)))
roots["donate_cash_m"] = finish("donate_cash_m", g)
roots["donate_cash_m"].rotation_euler = (0, 0, HW * 0.6)

# cash_l: steel safe with a big dial wheel and gold bars in front
g = {"Steel": [], "Metal": [], "Chrome": [], "Dark": [], "Gold": [], "GoldShine": []}
g["Steel"].append(box((0, 0, 1.45), (2.6, 2.2, 2.5), bev=0.18))
g["Metal"].append(box((0, -1.1, 1.45), (2.1, 0.12, 2.0), bev=0.06))
for sx in (-1, 1):
    g["Dark"].append(box((sx * 0.85, 0.0, 0.1), (0.35, 1.8, 0.3), bev=0.04))
for z in (0.85, 2.05):
    g["Dark"].append(cyl((-1.12, -1.14, z), 0.1, 0.42, verts=16))
g["Chrome"].append(torus((0.1, -1.25, 1.45), 0.6, 0.09, rot=Y90, seg=48, minor=12))
for k in range(3):
    a = k * math.pi / 3
    g["Chrome"].append(box((0.1, -1.25, 1.45), (1.2, 0.08, 0.1), rot=(0, a, 0)))
    for s_ in (-1, 1):
        g["Chrome"].append(sphere((0.1 + s_ * math.cos(a) * 0.72, -1.25, 1.45 - s_ * math.sin(a) * 0.72), 0.1))
g["GoldShine"].append(cyl((0.1, -1.28, 1.45), 0.2, 0.14, rot=Y90, verts=32))
g["Dark"].append(cyl((0.75, -1.2, 2.15), 0.17, 0.1, rot=Y90, verts=32))
def bar(g, x, y, z, a=0.0):
    o = mc.prism("bar", [(-0.42, 0.0), (0.42, 0.0), (0.3, 0.36), (-0.3, 0.36)], -0.7, 1.4)
    mc.bevel(o, 0.04, 2)
    o.rotation_euler = (0, 0, a)
    o.location = (x, y, z)
    g["Gold"].append(o)
bar(g, -0.55, -1.75, 0.0, 0.05)
bar(g, 0.4, -1.8, 0.0, -0.05)
bar(g, -0.05, -1.75, 0.36, 0.08)
roots["donate_cash_l"] = finish("donate_cash_l", g)

# cash_xl: treasure chest heaped with gold coins and a jewelled crown on top
g = {"Wood": [], "WoodLight": [], "Gold": [], "GoldDeep": [], "GoldShine": []}
h = 1.4
g["WoodLight"].append(box((0, 0, h / 2), (3.0, 1.9, h), bev=0.06))
for x in (-1.0, 1.0):
    g["Gold"].append(box((x, 0, h / 2), (0.25, 1.96, h + 0.04), bev=0.02))
g["Gold"].append(box((0, -0.97, h - 0.1), (3.04, 0.06, 0.18)))
g["GoldShine"].append(box((0, -1.0, h - 0.35), (0.4, 0.08, 0.5), bev=0.04))
g["Dark"] = [box((0, -1.04, h - 0.4), (0.1, 0.06, 0.18))]
lid = box((0, 0, 0.75), (3.0, 0.3, 1.5), bev=0.08)
g["WoodLight"].append(lid)
for x in (-1.0, 1.0):
    g["Gold"].append(box((x, 0, 0.75), (0.25, 0.36, 1.54), bev=0.02))
place([lid] + g["Gold"][-2:], 1.0, Quaternion((1, 0, 0), -0.35), (0, 1.0, h - 0.05))
g["GoldDeep"].append(sphere((0, 0, h - 0.1), 1.0, scale=(1.4, 0.85, 0.62)))
for i in range(70):
    a = random.uniform(0, 2 * math.pi)
    rr = math.sqrt(random.random())
    x, y = math.cos(a) * rr * 1.3, math.sin(a) * rr * 0.78
    zt = h - 0.1 + 0.62 * math.sqrt(max(0.0, 1 - (x / 1.4) ** 2 - (y / 0.85) ** 2)) + 0.03
    c = cyl((x, y, zt), 0.26, 0.07, rot=(random.uniform(-0.5, 0.5), random.uniform(-0.5, 0.5), 0), verts=28)
    g["Gold" if i % 3 else "GoldShine"].append(c)
crown(g, (0.05, -0.05, h + 0.5), 1.2)
roots["donate_cash_xl"] = finish("donate_cash_xl", g)

# crate_engine / crate_turbo / crate_core: open crates with the part inside
g = {}
crate(g, 3.4, 2.6, 1.3)
sub = {"Metal": [], "Dark": [], "Accent": [], "Copper": [], "Chrome": [], "Rubber": []}
P["engine"](sub)
merge(g, sub, 0.78, None, (0, 0, 0.85))
roots["donate_crate_engine"] = finish("donate_crate_engine", g)

g = {}
crate(g, 3.0, 2.4, 1.3)
sub = {"Chrome": [], "Dark": [], "Metal": [], "Copper": []}
P["turbo"](sub, x=0.1, y=0, z=0, s=1.15)
merge(g, sub, 1.0, Quaternion((0, 0, 1), 0.25), (0, 0, 2.1))
roots["donate_crate_turbo"] = finish("donate_crate_turbo", g)

g = {"Glow": [], "Chrome": [], "Blue": []}
crate(g, 3.0, 2.4, 1.3)
g["Glow"].append(sphere((0, 0, 2.35), 0.85))
for a, b in ((0.5, 0.2), (-0.5, -0.3), (0.0, 1.2)):
    g["Chrome"].append(torus((0, 0, 2.35), 1.15, 0.06, rot=(a, b, 0), seg=64, minor=10))
for k in range(4):
    a = k * math.pi / 2 + 0.4
    g["Blue"].append(sphere((math.cos(a) * 1.15, math.sin(a) * 1.15 * 0.3, 2.35 + math.sin(a) * 0.5), 0.12))
sparkle(g, 1.6, -1.3, 3.2, 0.32)
sparkle(g, -1.5, -1.3, 2.7, 0.24)
roots["donate_crate_core"] = finish("donate_crate_core", g)

# offline_x2: moon + alarm clock + coins
g = {"Moon": [], "White": [], "Blue": [], "Dark": [], "Gold": [], "GoldShine": [], "Accent": [], "Spark": []}
m = sphere((-1.15, 0.6, 3.05), 1.05, scale=(1, 0.42, 1))
cut = sphere((-0.6, 0.6, 3.4), 0.92, scale=(1, 1.5, 1))
bo = m.modifiers.new("cut", "BOOLEAN")
bo.operation = "DIFFERENCE"
bo.object = cut
mc.apply_mods(m)
bpy.data.objects.remove(cut)
g["Moon"].append(m)
sparkle(g, 0.6, 0.5, 4.0, 0.28)
sparkle(g, -2.2, 0.5, 1.8, 0.22)
cf = (0.35, -0.2, 1.55)
face = cyl(cf, 1.15, 0.5, rot=Y90, verts=64)
mc.bevel(face, 0.08, 3)
g["Blue"].append(face)
g["White"].append(cyl((cf[0], cf[1] - 0.06, cf[2]), 0.95, 0.5, rot=Y90, verts=64))
g["Blue"].append(torus((cf[0], cf[1] - 0.25, cf[2]), 1.02, 0.08, rot=Y90, seg=64, minor=10))
for k in range(12):
    a = k * math.pi / 6
    big = k % 3 == 0
    g["Dark"].append(box((cf[0] + math.cos(a) * 0.78, cf[1] - 0.32, cf[2] + math.sin(a) * 0.78), (0.2 if big else 0.1, 0.03, 0.07 if big else 0.05), rot=(0, -a, 0)))
g["Dark"].append(box((cf[0] + 0.2, cf[1] - 0.36, cf[2] + 0.2), (0.1, 0.04, 0.62), rot=(0, math.radians(-45), 0)))
g["Dark"].append(box((cf[0] - 0.14, cf[1] - 0.38, cf[2] + 0.06), (0.09, 0.04, 0.42), rot=(0, math.radians(60), 0)))
g["Accent"].append(cyl((cf[0], cf[1] - 0.38, cf[2]), 0.09, 0.06, rot=Y90, verts=20))
for s_ in (-1, 1):
    g["Gold"].append(sphere((cf[0] + s_ * 0.62, cf[1] + 0.1, cf[2] + 1.05), 0.36, scale=(1, 1, 0.75)))
    g["Dark"].append(rod((cf[0] + s_ * 0.6, cf[1], cf[2] - 0.8), (cf[0] + s_ * 0.85, cf[1], cf[2] - 1.35), 0.08))
g["Dark"].append(box((cf[0], cf[1] + 0.1, cf[2] + 1.28), (0.12, 0.12, 0.3)))
for k, (x, z) in enumerate(((1.75, 0.15), (1.75, 0.3), (1.75, 0.45), (-0.95, 0.15), (-0.95, 0.3))):
    c = cyl((x, -0.6, z), 0.42, 0.13, verts=40)
    mc.bevel(c, 0.03, 2)
    g["Gold"].append(c)
    g["GoldShine"].append(torus((x, -0.6, z + 0.066), 0.33, 0.03, seg=40, minor=6))
roots["donate_offline_x2"] = finish("donate_offline_x2", g)
roots["donate_offline_x2"].rotation_euler = (0, 0, HW * 0.7)

# slots: blue parking sign with a white P and a red car parked in front
g = {"SignBlue": [], "White": [], "Metal": []}
g["White"].append(box((0, 0, 3.0), (2.3, 0.18, 2.3), bev=0.18))
g["SignBlue"].append(box((0, -0.03, 3.0), (2.05, 0.18, 2.05), bev=0.15))
g["White"].append(text3d("P", (0.03, -0.14, 3.0), 1.7, extrude=0.06))
g["Metal"].append(cyl((0, 0.18, 1.0), 0.1, 4.0, verts=20))
g["Metal"].append(cyl((0, 0.18, 0.05), 0.4, 0.1, verts=32))
sub = {}
sports_car(sub, body="Accent", rim="Chrome", trim="Dark")
merge(g, sub, 0.62, Quaternion((0, 0, 1), -0.25), (0.6, -1.4, 0))
roots["donate_slots"] = finish("donate_slots", g)
roots["donate_slots"].rotation_euler = (0, 0, HW * 0.75)

# vip: gold star badge with VIP and red ribbon tails
g = {"Gold": [], "GoldShine": [], "Wax": [], "White": []}
for s_ in (-1, 1):
    g["Wax"].append(bevslab([(s_ * 0.25, -0.2), (s_ * 1.05, -2.0), (s_ * 0.72, -1.75), (s_ * 0.45, -2.15), (s_ * -0.3, -0.4)], 0.05, 0.14, 0.03))
g["Gold"].append(bevslab(star_pts(5, 1.75, 0.82), -0.25, 0.5, 0.12))
g["GoldShine"].append(bevslab(star_pts(5, 1.38, 0.66), -0.33, 0.5, 0.08))
g["Wax"].append(text3d("VIP", (0, -0.4, -0.02), 0.88, extrude=0.08))
roots["donate_vip"] = finish("donate_vip", g)
front(roots["donate_vip"], 0.8)

# big_backpack: huge purple backpack overflowing with coins
g = {"Purple": [], "Orange": [], "Dark": [], "Gold": [], "GoldShine": [], "Metal": []}
g["Purple"].append(box((0, 0, 1.6), (2.6, 1.6, 3.2), bev=0.6))
g["Purple"].append(box((0, -0.05, 3.05), (2.3, 1.45, 0.6), bev=0.28))
g["Orange"].append(box((0, -0.85, 1.05), (1.9, 0.5, 1.4), bev=0.25))
g["Orange"].append(box((0, -0.62, 2.35), (2.0, 0.3, 0.35), bev=0.12))
for sx in (-1, 1):
    g["Orange"].append(box((sx * 1.36, 0, 1.2), (0.4, 1.1, 1.2), bev=0.16))
    g["Dark"].append(box((sx * 0.75, 0.86, 1.7), (0.35, 0.15, 2.6), bev=0.06))
g["GoldShine"].append(box((0, -1.11, 1.4), (1.5, 0.04, 0.07)))
g["Metal"].append(box((0.55, -1.13, 1.32), (0.12, 0.05, 0.25), bev=0.02))
g["Dark"].append(torus((0, 0.0, 3.4), 0.42, 0.09, rot=X90, seg=24, minor=8))
for k in range(9):
    x = random.uniform(-0.8, 0.8)
    y = random.uniform(-0.4, 0.4)
    coin_y(g, (x, y, 3.35 + random.uniform(0, 0.5)), 0.3, 0.1, rot=(random.uniform(0.3, 1.4), random.uniform(-0.6, 0.6), random.uniform(0, 3)))
g["White"] = [text3d("XL", (0, -1.12, 0.95), 0.75, extrude=0.06)]
roots["donate_big_backpack"] = finish("donate_big_backpack", g)

# auto_collect: red horseshoe magnet pulling coins, with sparkles
g = {"Accent": [], "Chrome": [], "Spark": [], "Gold": [], "GoldShine": []}
g["Accent"].append(arc_tube(1.0, 0.42, math.pi, 2 * math.pi))
for sx in (-1, 1):
    g["Accent"].append(cyl((sx * 1.0, 0, 0.55), 0.42, 1.1, verts=40))
    t = cyl((sx * 1.0, 0, 1.4), 0.43, 0.6, verts=40)
    mc.bevel(t, 0.05, 2)
    g["Chrome"].append(t)
for loc, r_ in (((0.0, -0.1, 2.45), 0.38), ((0.75, -0.2, 3.25), 0.32), ((-0.55, -0.2, 3.45), 0.28)):
    coin_y(g, loc, r_, 0.12, rot=(math.pi / 2 + random.uniform(-0.5, 0.5), random.uniform(-0.6, 0.6), 0))
sparkle(g, 1.5, -0.3, 2.35, 0.32)
sparkle(g, -1.45, -0.3, 2.65, 0.26)
sparkle(g, 0.15, -0.3, 4.0, 0.22)
roots["donate_auto_collect"] = finish("donate_auto_collect", g)
roots["donate_auto_collect"].rotation_euler = (Quaternion(VIEW, -0.45) @ DQ.slerp(Quaternion(), 0.25)).to_euler()

# golden_car: gold sports car with glints
g = {}
sports_car(g)
sparkle(g, 2.3, -1.2, 1.9, 0.3)
sparkle(g, -2.4, -1.2, 1.9, 0.24)
roots["donate_golden_car"] = finish("donate_golden_car", g)
roots["donate_golden_car"].rotation_euler = (0, 0, -0.25)

# double_contracts: parchment scroll with a red wax x2 seal
g = {"Parch": [], "Wood": [], "Gold": [], "Dark": [], "Wax": [], "GoldShine": []}
g["Parch"].append(box((0, 0, 0), (2.2, 0.06, 2.8)))
for z in (1.45, -1.45):
    g["Parch"].append(cyl((0, 0.08, z), 0.3, 2.5, rot=X90, verts=40))
    for sx in (-1, 1):
        g["Wood"].append(cyl((sx * 1.35, 0.08, z), 0.18, 0.25, rot=X90, verts=24))
        g["Gold"].append(sphere((sx * 1.52, 0.08, z), 0.17))
for k in range(5):
    g["Dark"].append(box((-0.15 if k % 2 else 0.0, -0.05, 0.85 - k * 0.38), (1.5 if k % 2 else 1.75, 0.03, 0.09)))
sc_ = (0.6, -0.2, -0.75)
for s_ in (-1, 1):
    g["Wax"].append(bevslab([(sc_[0] + s_ * 0.1, sc_[2]), (sc_[0] + s_ * 0.55, sc_[2] - 1.0), (sc_[0] + s_ * 0.35, sc_[2] - 0.92), (sc_[0] + s_ * 0.2, sc_[2] - 1.1), (sc_[0] - s_ * 0.15, sc_[2])], -0.1, 0.06, 0.02))
seal = cyl(sc_, 0.68, 0.22, rot=Y90, verts=64)
mc.bevel(seal, 0.06, 3)
g["Wax"].append(seal)
for k in range(14):
    a = k / 14 * 2 * math.pi
    g["Wax"].append(sphere((sc_[0] + math.cos(a) * 0.66, sc_[1], sc_[2] + math.sin(a) * 0.66), 0.12, scale=(1, 0.9, 1)))
g["GoldShine"].append(text3d("x2", (sc_[0], sc_[1] - 0.12, sc_[2] - 0.03), 0.7, extrude=0.05))
roots["donate_double_contracts"] = finish("donate_double_contracts", g)
front(roots["donate_double_contracts"], 0.8)

# fast_trap: yellow lightning bolt over a glowing launch pad, speed streaks
g = {"Pad": [], "Glow": [], "Chrome": [], "Dark": [], "Bolt": [], "White": []}
pad = cyl((0, 0, 0.2), 1.8, 0.4, verts=64)
mc.bevel(pad, 0.08, 3)
g["Pad"].append(pad)
g["Glow"].append(torus((0, 0, 0.41), 1.35, 0.07, seg=64, minor=10))
g["Chrome"].append(cyl((0, 0, 0.42), 1.0, 0.06, verts=64))
g["Dark"].append(cyl((0, 0, 0.44), 0.85, 0.06, verts=64))
for k in range(6):
    a = k * math.pi / 3
    g["Glow"].append(box((math.cos(a) * 1.6, math.sin(a) * 1.6, 0.42), (0.25, 0.08, 0.04), rot=(0, 0, a + math.pi / 2)))
bolt = [(-0.25, 1.3), (0.75, 1.3), (0.3, 0.2), (0.8, 0.2), (-0.55, -1.5), (-0.1, -0.25), (-0.65, -0.25)]
b = bevslab([(x * 1.35, z * 1.35 + 2.75) for x, z in bolt], -0.2, 0.4, 0.06)
b.rotation_euler = (0, 0, HW)
g["Bolt"].append(b)
for z, L in ((3.6, 1.0), (2.9, 1.4), (2.2, 0.8)):
    g["White"].append(box(tuple(Quaternion((0, 0, 1), HW) @ Vector((-1.25 - L / 2, 0, z))), (L, 0.08, 0.1), bev=0.03, rot=(0, 0, HW)))
roots["donate_fast_trap"] = finish("donate_fast_trap", g)

# golden_garage: the garage all in gold with a crown on the roof
g = {"Gold": [], "GoldDeep": [], "GoldShine": [], "Dark": [], "Spark": []}
g["Gold"].append(box((0, 0, 0.9), (2.6, 2.0, 1.8), bev=0.06))
g["GoldDeep"].append(box((0, 0, 1.95), (2.9, 2.3, 0.3), bev=0.06))
g["Dark"].append(box((0, -0.96, 0.75), (1.9, 0.12, 1.5)))
g["GoldShine"].append(box((0, -1.02, 0.72), (1.76, 0.08, 1.4)))
for k in range(6):
    g["GoldDeep"].append(box((0, -1.07, 0.18 + k * 0.23), (1.76, 0.05, 0.05)))
g["GoldDeep"].append(box((0, -1.05, 1.58), (2.0, 0.1, 0.2)))
crown(g, (0, 0, 2.08), 0.85)
sparkle(g, 1.55, -1.3, 2.6, 0.3)
sparkle(g, -1.6, -1.3, 1.9, 0.24)
roots["donate_golden_garage"] = finish("donate_golden_garage", g)

# ---------------------------------------------------------------- toy UI icons (v27 garage/settings redo): toy_<name>, 512x512
# chunky glossy "simulator" toys in the donate-icon style; thick bevelled slabs, a white rim behind the flat symbols
P["LOOK"].update({
    "ToyWhite": ((0.74, 0.77, 0.84, 1), 0.0, 0.22), "UpBlue": ((0.02, 0.38, 1.0, 1), 0.1, 0.18),
    "PlusGreen": ((0.05, 0.7, 0.1, 1), 0.1, 0.2), "Card": ((0.55, 0.22, 0.04, 1), 0.0, 0.45),
    "CardDeep": ((0.4, 0.17, 0.04, 1), 0.0, 0.55), "Tape": ((0.95, 0.62, 0.22, 1), 0.0, 0.3),
    "Silver": ((0.4, 0.46, 0.6, 1), 0.75, 0.3), "SilverShine": ((0.72, 0.77, 0.86, 1), 0.85, 0.16),
    "Twinkle": ((1.0, 0.72, 0.08, 1), 0.0, 0.25), "SparkCore": ((1.0, 0.93, 0.6, 1), 0.0, 0.25),
    "CoinField": ((0.85, 0.4, 0.02, 1), 0.6, 0.38), "LineYellow": ((1.0, 0.75, 0.05, 1), 0.0, 0.35), "RedDeep": ((0.55, 0.02, 0.04, 1), 0.1, 0.3),
    "Asphalt": ((0.14, 0.16, 0.27, 1), 0.0, 0.55),
    "StarGold": ((1.0, 0.66, 0.04, 1), 0.35, 0.22), "SilverDeep": ((0.26, 0.31, 0.44, 1), 0.7, 0.3),
    "CoinSign": ((1.0, 0.8, 0.2, 1), 0.4, 0.22), "BagGreen": ((0.03, 0.45, 0.1, 1), 0.0, 0.38),
    "Terra": ((0.85, 0.33, 0.12, 1), 0.0, 0.45), "Soil": ((0.24, 0.13, 0.06, 1), 0.0, 0.8),
    "EyeWhite": ((0.8, 0.83, 0.9, 1), 0.0, 0.15), "Iris": ((0.05, 0.5, 1.0, 1), 0.1, 0.15),
    "Navy": ((0.05, 0.07, 0.2, 1), 0.2, 0.3), "DoorOrange": ((1.0, 0.45, 0.04, 1), 0.1, 0.3),
    "CyanCog": ((0.0, 0.72, 0.95, 1), 0.3, 0.22),
})
EMIT["Twinkle"] = 0.35
EMIT["SparkCore"] = 0.25


def grow(pts, d):
    """offset a simple polygon (x,z) outwards by d (mitred, clamped)"""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    sg = 1 if area > 0 else -1
    out = []
    for i in range(n):
        a, p, b = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        e1, e2 = (p - a).normalized(), (b - p).normalized()
        n1, n2 = Vector((e1.y, -e1.x)) * sg, Vector((e2.y, -e2.x)) * sg
        m = n1 + n2
        m = n1 if m.length < 1e-6 else m.normalized()
        out.append(tuple(p + m * (d / max(m.dot(n1), 0.4))))
    return out


def clip_x(pts, left=True):
    """Sutherland-Hodgman: keep the part of the polygon with x <= 0 (left) or x >= 0"""
    ins = (lambda q: q[0] <= 0) if left else (lambda q: q[0] >= 0)
    out = []
    for i in range(len(pts)):
        a, b = pts[i - 1], pts[i]
        if ins(b):
            if not ins(a):
                t = a[0] / (a[0] - b[0])
                out.append((0.0, a[1] + t * (b[1] - a[1])))
            out.append(b)
        elif ins(a):
            t = a[0] / (a[0] - b[0])
            out.append((0.0, a[1] + t * (b[1] - a[1])))
    ded = []
    for q in out:  # drop near-duplicate points (the star tip sits on x=0)
        if not ded or math.dist(q, ded[-1]) > 1e-4:
            ded.append(q)
    if len(ded) > 2 and math.dist(ded[0], ded[-1]) <= 1e-4:
        ded.pop()
    return ded


def rimmed(g, pts, look, rim="ToyWhite", depth=0.6, bev=0.14, rim_w=0.2):
    """flat chunky symbol with a white rim behind it (front face at y=-depth/2)"""
    g.setdefault(look, []).append(bevslab(pts, -depth / 2, depth, bev))
    g.setdefault(rim, []).append(bevslab(grow(pts, rim_w), -depth / 2 + 0.14, depth - 0.1, bev * 0.8))


def cog_pts(n, R, r, tooth=0.42):
    pts = []
    for k in range(n):
        a = k * 2 * math.pi / n
        w = math.pi / n
        for da, rr in ((-w, r), (-w * tooth, R), (w * tooth, R), (w, r)):
            pts.append((rr * math.cos(a + da * (0.8 if rr == R else 1.0)), rr * math.sin(a + da * (0.8 if rr == R else 1.0))))
    return pts


def cog(g, body, hub, hole="Navy", R=1.6, r=1.22, n=8):
    c = bevslab(cog_pts(n, R, r), -0.32, 0.64, 0.12)
    cut = cyl((0, 0, 0), 0.5, 3.0, rot=Y90, verts=48)
    bo = c.modifiers.new("cut", "BOOLEAN")
    bo.operation = "DIFFERENCE"
    bo.object = cut
    mc.apply_mods(c)
    bpy.data.objects.remove(cut)
    g.setdefault(body, []).append(c)
    g.setdefault(hub, []).append(torus((0, -0.33, 0), 0.82, 0.13, rot=Y90, seg=64, minor=14))
    g.setdefault(hub, []).append(torus((0, 0, 0), 0.5, 0.1, rot=Y90, seg=48, minor=12))
    g.setdefault(hole, []).append(cyl((0, 0.2, 0), 0.52, 0.1, rot=Y90, verts=48))


def big_coin(g, sign="$", r=1.5):
    c = cyl((0, 0, 0), r, 0.44, rot=Y90, verts=96)
    mc.bevel(c, 0.08, 3)
    g.setdefault("Gold", []).append(c)
    g.setdefault("CoinField", []).append(cyl((0, 0, 0), r * 0.8, 0.46, rot=Y90, verts=96))
    for sy in (-1, 1):
        g.setdefault("GoldShine", []).append(torus((0, sy * 0.21, 0), r * 0.89, 0.1, rot=Y90, seg=96, minor=14))
    g.setdefault("CoinSign", []).append(text3d(sign, (0, -0.25, -0.04), r * 1.55, extrude=0.12, bev=0.03))


def toy(name, g, f=None, rz=None):
    roots["toy_" + name] = finish("toy_" + name, g)
    if f is not None:
        front(roots["toy_" + name], f)
    if rz is not None:
        roots["toy_" + name].rotation_euler = (0, 0, rz)


# coin
g = {}
big_coin(g)
toy("coin", g, 0.8)

# cash_rate: gold coin with a big green arrow going up and speed streaks
g = {}
big_coin(g, r=1.25)
place(g["Gold"] + g["CoinField"] + g["GoldShine"] + g["CoinSign"], 1.0, None, (-0.45, 0.1, -0.35))
rimmed(g, arrow_up(0, 0, 2.6, 1.7), "PlusGreen", depth=0.45, bev=0.1, rim_w=0.14)
place(g["PlusGreen"] + g["ToyWhite"], 1.0, Quaternion((0, 1, 0), 0.4), (1.0, -0.45, -0.75))
for z, L in ((0.75, 0.9), (0.2, 1.3), (-0.35, 0.8)):
    g["ToyWhite"].append(box((-2.0 - L / 2 + 0.4, -0.3, z - 0.3), (L, 0.18, 0.2), bev=0.08))
toy("cash_rate", g, 0.8)

# upgrade: big blue chunky up-arrow with a white rim
g = {}
rimmed(g, arrow_up(0, -1.5, 3.2, 2.9), "UpBlue", depth=0.7, bev=0.16, rim_w=0.24)
toy("upgrade", g, 0.8)

# plus
g = {}
a, b_ = 0.48, 1.45
rimmed(g, [(-a, -b_), (a, -b_), (a, -a), (b_, -a), (b_, a), (a, a), (a, b_), (-a, b_), (-a, a), (-b_, a), (-b_, -a), (-a, -a)], "PlusGreen", depth=0.7, bev=0.16, rim_w=0.24)
toy("plus", g, 0.8)

# close: red round button with a white X
g = {"Accent": [], "RedDeep": [], "ToyWhite": []}
d = cyl((0, 0, 0), 1.5, 0.55, rot=Y90, verts=96)
mc.bevel(d, 0.16, 3)
g["Accent"].append(d)
g["RedDeep"].append(cyl((0, 0.1, 0), 1.62, 0.5, rot=Y90, verts=96))
g["ToyWhite"].append(torus((0, -0.05, 0), 1.5, 0.1, rot=Y90, seg=96, minor=12))
for a in (math.pi / 4, -math.pi / 4):
    g["ToyWhite"].append(box((0, -0.32, 0), (2.0, 0.3, 0.46), bev=0.13, rot=(0, a, 0)))
toy("close", g, 0.85)

# stars: full (gold), half (gold left / silver right), empty (silver)
SO, SI = star_pts(5, 1.75, 0.82), star_pts(5, 1.3, 0.62)
for nm, parts in (("star_full", ((SO, SI, "GoldDeep", "StarGold"),)),
                  ("star_empty", ((SO, SI, "SilverDeep", "Silver"),)),
                  ("star_half", ((clip_x(SO, True), clip_x(SI, True), "GoldDeep", "StarGold"), (clip_x(SO, False), clip_x(SI, False), "SilverDeep", "Silver")))):
    g = {}
    for so, si, lo, li in parts:
        g.setdefault(lo, []).append(bevslab(so, -0.3, 0.6, 0.14))
        g.setdefault(li, []).append(bevslab(si, -0.38, 0.6, 0.1))
    toy(nm, g, 0.8)

# sparkle: big 4-point star burst with two small ones
g = {"Twinkle": [], "SparkCore": []}
g["Twinkle"].append(bevslab(star_pts(4, 1.7, 0.42), -0.25, 0.5, 0.14))
g["SparkCore"].append(bevslab(star_pts(4, 0.95, 0.24), -0.33, 0.5, 0.08))
for x, z, R in ((1.45, 1.35, 0.55), (-1.35, -1.25, 0.45)):
    g["Twinkle"].append(bevslab(star_pts(4, R, R * 0.28, x, z), -0.15, 0.3, 0.06))
toy("sparkle", g, 0.8)

# gear: cyan cog with a sparkle / settings: silver cog
g = {}
cog(g, "CyanCog", "ToyWhite")
g.setdefault("Twinkle", []).append(bevslab(star_pts(4, 0.6, 0.15, 1.45, 1.4), -0.5, 0.3, 0.06))
toy("gear", g, 0.75)
g = {}
cog(g, "Silver", "SilverShine", R=1.6, r=1.25, n=10)
toy("settings", g, 0.75)

# wand: purple stick with white tips, gold star on top, sparkles
g = {"Purple": [], "ToyWhite": [], "Gold": [], "GoldShine": [], "Twinkle": []}
g["Purple"].append(rod((-1.5, 0, -1.5), (0.55, 0, 0.55), 0.2, verts=32))
g["ToyWhite"].append(rod((-1.75, 0, -1.75), (-1.3, 0, -1.3), 0.23, verts=32))
g["ToyWhite"].append(sphere((-1.75, 0, -1.75), 0.23))
g["ToyWhite"].append(rod((0.35, 0, 0.35), (0.65, 0, 0.65), 0.23, verts=32))
st = star_pts(5, 1.05, 0.5, 0.95, 0.95, math.pi / 2 - 0.3)
g["GoldDeep"] = [bevslab(st, -0.3, 0.6, 0.12)]
g["StarGold"] = [bevslab(star_pts(5, 0.72, 0.35, 0.95, 0.95, math.pi / 2 - 0.3), -0.38, 0.6, 0.08)]
for x, z, R in ((-0.55, 1.4, 0.4), (1.9, -0.1, 0.36), (-0.15, 2.15, 0.24)):
    g["Twinkle"].append(bevslab(star_pts(4, R, R * 0.28, x, z), -0.2, 0.3, 0.05))
toy("wand", g, 0.8)

# shield (GOD MODE): blue shield, gold rim, white check
g = {"Gold": [], "Shield": [], "ToyWhite": []}
g["Gold"].append(bevslab(shield_pts(1.0), -0.25, 0.5, 0.1))
g["Shield"].append(bevslab([(x, z + 0.06) for x, z in shield_pts(0.86)], -0.3, 0.5, 0.06))
for (x0, z0), (x1, z1) in (((-0.62, 0.32), (-0.12, -0.28)), ((-0.12, -0.28), (0.68, 0.82))):
    L = math.hypot(x1 - x0, z1 - z0) + 0.3
    a = math.atan2(z1 - z0, x1 - x0)
    g["ToyWhite"].append(box(((x0 + x1) / 2, -0.45, (z0 + z1) / 2), (L, 0.3, 0.36), bev=0.12, rot=(0, -a, 0)))
toy("shield", g, 0.75)

# money_bag (INFINITE MONEY): green bag with a gold $, gold tie, coins
g = {"BagGreen": [], "Gold": [], "GoldShine": []}
g["BagGreen"].append(sphere((0, 0, 1.15), 1.3, scale=(1, 0.9, 0.95)))
g["BagGreen"].append(cone((0, 0, 2.35), 0.55, 0.34, 0.55, verts=48))
g["BagGreen"].append(cone((0, 0, 2.8), 0.34, 0.78, 0.42, verts=48))
g["Gold"].append(torus((0, 0, 2.5), 0.43, 0.13, seg=48, minor=12))
g["GoldShine"].append(text3d("$", (0, -1.18, 1.1), 1.9, extrude=0.18))
for loc, r_ in (((1.4, -0.75, 0.22), 0.38), ((-1.3, -0.85, 0.18), 0.34)):
    coin_y(g, loc, r_, 0.14, rot=(1.2, 0, random.uniform(-0.5, 0.5)))
toy("money_bag", g, rz=HW * 0.6)

# sprout (NEWBIE): two leaves in a terracotta pot
g = {"Terra": [], "Soil": [], "Leaf": [], "Lime": [], "LeafDeep": []}
g["Terra"].append(cone((0, 0, 0.6), 0.85, 1.12, 1.2, verts=64))
rim_ = cyl((0, 0, 1.32), 1.25, 0.4, verts=64)
mc.bevel(rim_, 0.08, 3)
g["Terra"].append(rim_)
g["Soil"].append(cyl((0, 0, 1.5), 1.08, 0.1, verts=64))
g["Leaf"].append(rod((0, 0, 1.4), (0, 0, 2.45), 0.12, verts=16))
for s_ in (-1, 1):
    lf = sphere((s_ * 0.72, 0, 2.6), 0.75, scale=(1, 0.38, 0.55), rot=(0, -s_ * 0.45, 0))
    g["Lime"].append(lf)
    g["LeafDeep"].append(box((s_ * 0.62, -0.25, 2.55), (0.9, 0.06, 0.07), rot=(0, -s_ * 0.45, 0)))
toy("sprout", g, rz=HW)

# eye (HIDE UI): cartoon eye with navy outline, blue iris, glint
g = {"Navy": [], "EyeWhite": [], "Iris": [], "Spark": []}
g["Navy"].append(sphere((0, 0.15, 0), 1.0, scale=(1.75, 0.5, 1.25)))
g["EyeWhite"].append(sphere((0, 0, 0), 1.0, scale=(1.55, 0.55, 1.05)))
ir = cyl((0.05, -0.5, 0), 0.68, 0.16, rot=Y90, verts=64)
mc.bevel(ir, 0.04, 2)
g["Iris"].append(ir)
g["Navy"].append(cyl((0.05, -0.57, 0), 0.34, 0.06, rot=Y90, verts=48))
g["Spark"].append(sphere((0.3, -0.62, 0.28), 0.15, scale=(1, 0.5, 1)))
for k in range(3):
    a = math.radians(60 + k * 30)
    g["Navy"].append(box((math.cos(a) * 1.3, 0.0, math.sin(a) * 1.05 + 0.15), (0.14, 0.14, 0.45), bev=0.05, rot=(0, -(a - math.pi / 2), 0)))
toy("eye", g, 0.8)

# lock: gold padlock with a chrome shackle
g = {"Gold": [], "GoldShine": [], "Chrome": [], "Navy": []}
g["Gold"].append(box((0, 0, 0), (2.4, 1.0, 1.9), bev=0.3))
g["StarGold"] = [box((0, -0.12, 0), (2.0, 0.9, 1.5), bev=0.25)]
g["Silver"] = [arc_tube(0.78, 0.22, 0, math.pi, z0=0.95)]
for sx in (-1, 1):
    g["Silver"].append(cyl((sx * 0.78, 0, 0.8), 0.22, 0.5, verts=32))
g["Navy"].append(cyl((0, -0.6, 0.15), 0.24, 0.12, rot=Y90, verts=32))
g["Navy"].append(box((0, -0.6, -0.2), (0.2, 0.12, 0.6), bev=0.04))
toy("lock", g, 0.75)

# crown + trophy
g = {}
crown(g, (0, 0, 0), 1.5)
sparkle(g, 1.3, -1.2, 2.1, 0.3)
g["Twinkle"] = g.pop("Spark")
toy("crown", g)
g = {"Gold": [], "GoldShine": [], "GoldDeep": [], "Wax": []}
g["Gold"].append(cone((0, 0, 2.45), 0.32, 1.15, 1.5, verts=64))
g["Gold"].append(sphere((0, 0, 1.75), 0.45, scale=(1, 1, 0.6)))
g["GoldShine"].append(torus((0, 0, 3.2), 1.12, 0.12, seg=64, minor=12))
g["GoldDeep"].append(cyl((0, 0, 3.2), 1.05, 0.06, verts=64))
for sx in (-1, 1):
    g["Gold"].append(arc_tube(0.42, 0.11, 0, 2 * math.pi, z0=0))
    place([g["Gold"][-1]], 1.0, None, (sx * 1.05, 0, 2.55))
g["Gold"].append(cyl((0, 0, 1.25), 0.18, 0.7, verts=24))
g["Wax"].append(box((0, 0, 0.55), (1.6, 1.2, 0.8), bev=0.12))
g["GoldShine"].append(box((0, -0.62, 0.55), (1.0, 0.06, 0.4), bev=0.03))
g["GoldShine"].append(box((0, 0, 0.98), (1.1, 0.9, 0.15), bev=0.05))
g["GoldShine"].append(bevslab(star_pts(5, 0.42, 0.2, 0, 2.5), -0.85, 0.2, 0.04))
toy("trophy", g, rz=HW)

# store_box: closed cardboard box with tape
g = {"Card": [], "CardDeep": [], "Tape": []}
g["Card"].append(box((0, 0, 0.95), (2.6, 2.2, 1.9), bev=0.1))
g["CardDeep"].append(box((0, 0, 1.9), (2.62, 0.06, 0.04)))
g["Tape"].append(box((0, 0, 1.9), (0.6, 2.24, 0.06)))
g["Tape"].append(box((0, -1.1, 1.55), (0.6, 0.06, 0.75)))
g["Tape"].append(box((0, 1.1, 1.55), (0.6, 0.06, 0.75)))
for x in (-0.65, 0.65):
    g["CardDeep"].append(box((x, -1.11, 0.5), (0.5, 0.03, 0.12)))
toy("store_box", g)

# sell: stacked cash bundles with a red price tag
g = {"Cash": [], "CashDeep": [], "Cream": [], "Gold": []}
bundle(g, 0, -0.55, 0, 0.05)
bundle(g, 0.1, 0.55, 0, -0.08)
bundle(g, 0.05, 0.0, 0.68, 0.25)
sub = {"Accent": [], "Gold": [], "Navy": [], "ToyWhite": []}
tag = [(-0.75, 0.0), (-0.25, 0.55), (1.05, 0.55), (1.05, -0.55), (-0.25, -0.55)]
sub["Accent"].append(bevslab(tag, -0.12, 0.24, 0.07))
sub["Gold"].append(torus((-0.3, -0.13, 0), 0.15, 0.05, rot=Y90, seg=32, minor=8))
sub["Navy"].append(cyl((-0.3, -0.05, 0), 0.12, 0.3, rot=Y90, verts=24))
sub["ToyWhite"].append(text3d("$", (0.45, -0.16, -0.02), 0.85, extrude=0.06))
merge(g, sub, 1.25, DQ.slerp(Quaternion(), 0.2) @ Quaternion((0, 1, 0), 0.35), (0.9, -1.4, 1.2))
toy("sell", g)

# park: blue P road sign on a short post
g = {"ToyWhite": [], "SignBlue": [], "Metal": []}
g["ToyWhite"].append(box((0, 0, 2.2), (2.5, 0.26, 2.5), bev=0.22))
g["SignBlue"].append(box((0, -0.06, 2.2), (2.1, 0.26, 2.1), bev=0.18))
g["ToyWhite"].append(text3d("P", (0.04, -0.2, 2.2), 1.85, extrude=0.1))
g["Metal"].append(cyl((0, 0.25, 0.5), 0.14, 1.4, verts=24))
toy("park", g, 0.8)

# garage: cute garage, cream walls, red roof, orange roller door
g = {"Cream": [], "Accent": [], "DoorOrange": [], "CardDeep": [], "Navy": [], "Iris": [], "ToyWhite": []}
g["Cream"].append(box((0, 0, 0.95), (2.8, 2.2, 1.9), bev=0.1))
g["Cream"].append(mc.prism("gable", [(-1.4, 1.85), (1.4, 1.85), (0.0, 2.75)], -1.1, 2.2))
sl = math.atan2(0.9, 1.4)
L = math.hypot(1.4, 0.9) + 0.35
for s_ in (-1, 1):
    dd = Vector((0, s_ * math.cos(sl), -math.sin(sl)))
    nn = Vector((0, s_ * math.sin(sl), math.cos(sl)))
    c = Vector((0, s_ * 0.7, 1.85 + 0.45)) + nn * 0.12 + dd * 0.175
    rf = box(tuple(c), (2.6, L, 0.26), bev=0.08, rot=(-s_ * sl, 0, 0))
    g["Accent"].append(rf)
place(g["Cream"][-1:] + g["Accent"], 1.0, Quaternion((0, 0, 1), math.pi / 2), (0, 0, 0))
g["Navy"].append(box((0, -1.08, 0.78), (2.0, 0.1, 1.56), bev=0.03))
g["DoorOrange"].append(box((0, -1.12, 0.74), (1.8, 0.1, 1.45), bev=0.04))
for k in range(5):
    g["CardDeep"].append(box((0, -1.18, 0.2 + k * 0.26), (1.8, 0.04, 0.06), bev=0.015))
g["ToyWhite"].append(box((0, -1.19, 0.47), (0.5, 0.05, 0.1), bev=0.02))
toy("garage", g)

# car_toy: chunky red toy sports car
g = {}
sports_car(g, body="Accent", rim="Chrome", trim="Navy")
toy("car_toy", g, rz=-0.25)
roots["toy_car_toy"].scale = (1.0, 1.1, 1.25)

# slot: parking bay with white lines and a big gold key standing in it
g = {"Asphalt": [], "LineYellow": []}
g["Asphalt"].append(box((0, 0, 0.15), (3.4, 3.6, 0.3), bev=0.1))
for sx in (-1, 1):
    g["LineYellow"].append(box((sx * 1.35, 0, 0.32), (0.32, 3.1, 0.06), bev=0.03))
g["LineYellow"].append(box((0, 1.4, 0.32), (3.02, 0.32, 0.06), bev=0.03))
sub = {"Gold": [], "GoldShine": [], "Iris": []}
sub["Gold"].append(torus((0, 0, 2.45), 0.62, 0.24, rot=Y90, seg=64, minor=16))
sub["Iris"].append(sphere((0, 0, 2.45), 0.26, scale=(1, 0.6, 1)))
sub["Gold"].append(box((0, 0, 1.25), (0.34, 0.26, 1.9), bev=0.08))
sub["GoldShine"].append(box((0.3, 0, 0.55), (0.34, 0.22, 0.24), bev=0.05))
sub["GoldShine"].append(box((0.26, 0, 0.95), (0.26, 0.22, 0.2), bev=0.05))
sub["GoldShine"].append(torus((0, 0, 1.95), 0.24, 0.06, seg=32, minor=8))
merge(g, sub, 1.45, Quaternion((0, 0, 1), HW), (0, -0.1, 0.3))
toy("slot", g)

# scene: transparent background, key + rim + fill
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 48
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = 256
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"
sc.view_settings.look = "Medium High Contrast"  # a touch of contrast = darker edges / soft rim around the bright faces
sc.view_settings.exposure = 0.0
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.88, 0.95, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sc.world = world

# icon-only material tweaks (nothing is exported from here): lift the near-black looks, saturate the colours
ICON_LOOK = {
    "Rubber": ((0.2, 0.2, 0.22, 1), 0.0, 0.32), "Dark": ((0.16, 0.17, 0.2, 1), 0.5, 0.35), "Carbon": ((0.16, 0.16, 0.18, 1), 0.3, 0.3),
    "Metal": ((0.75, 0.77, 0.8, 1), 0.85, 0.3), "Chrome": ((0.95, 0.96, 0.98, 1), 1.0, 0.12),
    "Accent": ((0.95, 0.07, 0.05, 1), 0.1, 0.3), "Blue": ((0.05, 0.35, 1.0, 1), 0.2, 0.25), "Green": ((0.05, 0.6, 0.2, 1), 0.0, 0.4),
    "Gold": ((1.0, 0.75, 0.15, 1), 1.0, 0.22), "GoldDeep": ((0.85, 0.48, 0.04, 1), 1.0, 0.36),
    "GoldShine": ((1.0, 0.88, 0.4, 1), 1.0, 0.1), "Copper": ((0.9, 0.45, 0.2, 1), 1.0, 0.28),
}
for m in bpy.data.materials:
    look = m.name.split(".")[0]
    if look in ICON_LOOK and m.use_nodes:
        col, metal, rough = ICON_LOOK[look]
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
    if look in EMIT and m.use_nodes:
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Emission Color"].default_value = bsdf.inputs["Base Color"].default_value
        bsdf.inputs["Emission Strength"].default_value = EMIT[look]


def light(name, kind, energy, loc, size=4):
    l = bpy.data.lights.new(name, kind)
    l.energy = energy
    if kind == "AREA":
        l.size = size
    o = bpy.data.objects.new(name, l)
    o.location = loc
    o.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)


light("key", "AREA", 1200, (6, -8, 9), 6)
light("rim", "AREA", 900, (-7, 6, 6), 4)
light("fill", "AREA", 400, (-6, -8, 2), 8)
light("top", "AREA", 250, (0, 0, 12), 10)
cam = bpy.data.cameras.new("cam")
cam.type = "ORTHO"
co = bpy.data.objects.new("cam", cam)
sc.collection.objects.link(co)
sc.camera = co

for r in roots.values():
    r.hide_render = True
    for c in r.children:
        c.hide_render = True

bpy.context.view_layer.update()
for name, r in roots.items():
    key = name.replace("Part_", "")
    if ONLY and key not in ONLY:
        continue
    for o in roots.values():
        for c in o.children:
            c.hide_render = o is not r
    pts = [c.matrix_world @ Vector(v) for c in r.children for v in c.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    centre = (lo + hi) / 2
    ext = max(hi - lo)
    view = Vector((1.0, -1.25, 0.8)).normalized() if name not in ("coin",) else Vector((-1.0, -0.42, 0.28)).normalized()
    co.location = centre + view * (ext * 4)
    co.rotation_euler = (centre - co.location).to_track_quat("-Z", "Y").to_euler()
    # fit the real silhouette: long side = 88% of the frame (6% margin on each side), centred
    rot = co.rotation_euler.to_matrix()
    right, up = rot.col[0], rot.col[1]
    vs = [c.matrix_world @ v.co for c in r.children for v in c.data.vertices]
    xs, ys = [v.dot(right) for v in vs], [v.dot(up) for v in vs]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    co.location = co.location + right * (cx - co.location.dot(right)) + up * (cy - co.location.dot(up))
    cam.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) / 0.88
    sc.render.resolution_x = sc.render.resolution_y = 512 if key == "coin" or key.startswith(("donate_", "toy_")) else 256
    sc.render.filepath = os.path.join(OUT, key + ".png")
    bpy.ops.render.render(write_still=True)
print("icons ok", sorted(ONLY) if ONLY else sorted(os.listdir(OUT)))
