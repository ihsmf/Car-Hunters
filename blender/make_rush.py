"""v31 Rush Hour props (Blender): heavy loot + docks + boss. One FBX per model in assets/rush/, the .blend source in
assets/rush/rush.blend, sizes merged into ModelSizes.lua (same pipeline as make_garage.py).
  python3 blender/make_rush.py [--only R_A,R_B] [--render [--render-out path.png]]
Models (1 Blender unit = 1 stud; Blender +X = Roblox +X (front), +Z = up, -Y = Roblox +Z; origin = base centre):
  R_SportEngine    heavy loot: red-cam V8 with chrome intake, carried in both hands (HeavyLootService)
  R_OffroadSusp    heavy loot: pair of yellow coil-overs on a dark cross bar (HeavyLootService)
  R_ContainerShip  docks ship crossing: hull, bow, bridge, funnel, stacked containers (DocksService); 64 long, +X bow
  R_VaultGate      docks vault gate: red bars + yellow rails, 12 wide along Roblox Z, 10 high (BuildCityMap)
  R_SleepZzz       boss sleep prop: a big "Zzz" over the cab while it sleeps (BossFx)
  R_CoverBlock     desert wind cover: jersey-profile concrete block 8 x 3 x 4.5 with a yellow chevron band (BuildCityMap)
  R_BridgeLeaf     bridge drawbridge leaf: deck + girders + rails, origin on the hinge, 25 long to +Z (BuildCityMap)
  R_BaggageTug     airport baggage tug: 7 x 4.6, yellow body, cab, roof beacon, front +X, origin on the ground (BuildCityMap)
  R_BagTrailer     airport baggage cart: 8 x 4.6 flat bed with suitcases and a frame, tow bar to +X (BuildCityMap)
  R_FloodBeacon    storm flood beacon: banded post with depth marks and a lamp ("Glow" mesh, the client flashes it)
  R_Bollard        city safe-island bollard: white post, green reflective band, yellow cap, 3 high
Mesh names are looks (ModelLooks.lua): ModelService colours them in Luau."""
import math, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import make_cars as mc

OUT = os.path.join(mc.ROOT, "assets", "rush")
os.makedirs(OUT, exist_ok=True)
mc.reset()

LOOKS_LUA = os.path.join(mc.ROOT, "src", "ReplicatedStorage", "Shared", "ModelLooks.lua")
LOOK = {}
for name, mat_, r, g_, b in re.findall(r"(\w+) = \{ M\.(\w+), C\((\d+), (\d+), (\d+)\)", open(LOOKS_LUA).read()):
    col = tuple((int(v) / 255) ** 2.2 for v in (r, g_, b)) + (1,)
    LOOK[name] = (col, 0.85 if mat_ == "Metal" else 0.0, 0.3 if mat_ == "Metal" else 0.5)


def M(look):
    c, metal, rough = LOOK[look]
    return mc.mat(look, c, metal=metal, rough=rough, emit=c if look in ("Glow", "Violet") else None)


def finish(name, groups):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    for look, objs in groups.items():
        objs = [o for o in objs if o]
        if not objs:
            continue
        for o in objs:
            mc.set_mat(o, M(look))
        ob = mc.join(objs, look)
        ob.data.transform(ob.matrix_basis)
        ob.matrix_basis = Matrix.Identity(4)
        for p in ob.data.polygons:
            p.use_smooth = True
        ob.data.set_sharp_from_angle(angle=math.radians(40))
        ob.parent = root
    return root


def G(*looks):
    return {k: [] for k in looks}


def box(loc, size, bev=0.0, rot=(0, 0, 0)):
    b = mc.prim("box", "b", loc, size, rot=rot)
    if bev:
        mc.bevel(b, bev, 2)
    return b


def bx(x0, x1, y0, y1, z0, z1, bev=0.0):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), bev)


def cyl(loc, r, h, axis="z", verts=20, bev=0.0):
    rot = {"z": (0, 0, 0), "x": (0, math.pi / 2, 0), "y": (math.pi / 2, 0, 0)}[axis]
    o = mc.prim("cyl", "c", loc, (2 * r, 2 * r, h), rot=rot, verts=verts)
    if bev:
        mc.bevel(o, bev, 2)
    return o


def torus(loc, R, r, axis="z", seg=24, minor=6):
    rot = {"z": (0, 0, 0), "x": (0, math.pi / 2, 0), "y": (math.pi / 2, 0, 0)}[axis]
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=seg, minor_segments=minor, location=loc, rotation=rot)
    return bpy.context.active_object


roots = []

# ---------------------------------------------------------------- R_SportEngine: V8, ~3.2 long, 2.6 tall
g = G("Dark", "Red", "Chrome", "Metal", "Rubber", "Copper")
g["Dark"].append(bx(-1.5, 1.5, -0.8, 0.8, 0.0, 1.3, bev=0.08))  # block + sump
g["Dark"].append(bx(-1.3, 1.3, -0.6, 0.6, -0.0, 0.25, bev=0.05))
for s in (-1, 1):  # cylinder banks in a V, red cam covers on top
    bank = box((0, s * 0.62, 1.55), (2.8, 0.75, 0.7), bev=0.06, rot=(s * math.radians(-30), 0, 0))
    g["Dark"].append(bank)
    g["Red"].append(box((0, s * 0.8, 1.92), (2.9, 0.55, 0.28), bev=0.1, rot=(s * math.radians(-30), 0, 0)))
    for k in range(4):  # headers
        x = -1.05 + k * 0.7
        g["Copper"].append(cyl((x, s * 1.05, 1.2), 0.12, 0.5, axis="y", verts=10))
    g["Copper"].append(cyl((0, s * 1.32, 1.0), 0.15, 2.8, axis="x", verts=12))
g["Chrome"].append(bx(-1.1, 1.1, -0.35, 0.35, 1.8, 2.25, bev=0.1))  # intake plenum
g["Chrome"].append(cyl((0.2, 0, 2.45), 0.45, 0.3, verts=24, bev=0.05))  # air cleaner
g["Metal"].append(cyl((1.62, 0, 0.75), 0.42, 0.14, axis="x", verts=24))  # pulley
g["Metal"].append(cyl((1.62, 0.35, 1.45), 0.22, 0.14, axis="x", verts=16))
g["Rubber"].append(cyl((1.68, 0, 0.75), 0.46, 0.06, axis="x", verts=24))
roots.append(finish("R_SportEngine", g))

# ---------------------------------------------------------------- R_OffroadSusp: two coil-overs on a bar, ~4.2 wide
g = G("Dark", "Yellow", "Chrome", "Rubber")
g["Dark"].append(bx(-0.18, 0.18, -2.0, 2.0, 0.25, 0.6, bev=0.06))  # cross bar (along Roblox Z)
for s in (-1, 1):
    y = s * 1.6
    g["Chrome"].append(cyl((0, y, 1.5), 0.16, 2.2, verts=14))  # shock body
    g["Dark"].append(cyl((0, y, 0.95), 0.26, 0.9, verts=16))
    for k in range(7):  # spring coils
        g["Yellow"].append(torus((0, y, 0.95 + k * 0.24), 0.42, 0.07))
    g["Dark"].append(cyl((0, y, 2.65), 0.48, 0.14, verts=20))  # top hat
    for z in (0.45, 2.85):
        g["Rubber"].append(cyl((0, y, z), 0.2, 0.36, axis="x", verts=14))
roots.append(finish("R_OffroadSusp", g))

# ---------------------------------------------------------------- R_ContainerShip: 64 long (+X bow), 10 wide
L, W = 64.0, 10.0
g = G("Blue", "Red", "White", "Window", "Yellow", "Orange", "Green", "Chrome", "Dark")
g["Blue"].append(bx(-L / 2, L / 2 - 6, -W / 2, W / 2, 0.8, 5.0, bev=0.3))
g["Red"].append(bx(-L / 2 + 0.2, L / 2 - 6.2, -W / 2 - 0.05, W / 2 + 0.05, 0.0, 1.0, bev=0.2))
# bow: a tapered wedge (scaled box, rotated 45 deg), keel line kept low
bow = box((L / 2 - 4.2, 0, 2.9), (6.2, 6.2, 4.2), bev=0.3, rot=(0, 0, math.radians(45)))
bow.scale = (1.0, 0.55, 1.0)
bpy.context.view_layer.objects.active = bow
bpy.ops.object.transform_apply(scale=True)
g["Blue"].append(bow)
g["Dark"].append(bx(-L / 2 + 1, L / 2 - 6, -W / 2 + 0.6, W / 2 - 0.6, 5.0, 5.3))  # deck
g["White"].append(bx(-L / 2 + 1.5, -L / 2 + 9.5, -W / 2 + 0.8, W / 2 - 0.8, 5.3, 12.5, bev=0.2))  # bridge
g["White"].append(bx(-L / 2 + 2.5, -L / 2 + 9.0, -W / 2 - 0.6, W / 2 + 0.6, 12.5, 13.1, bev=0.1))  # wings
g["Window"].append(bx(-L / 2 + 9.45, -L / 2 + 9.6, -W / 2 + 1.2, W / 2 - 1.2, 10.6, 11.9))
g["Yellow"].append(cyl((-L / 2 + 3.5, 0, 15.0), 1.3, 4.0, verts=20))  # funnel
g["Dark"].append(cyl((-L / 2 + 3.5, 0, 17.1), 1.35, 0.3, verts=20))
cols = ["Red", "Blue", "Yellow", "Green", "Orange"]
for i in range(6):
    for j in range(2):
        for k in range(2):
            x0 = -L / 2 + 12 + i * 7.6
            c = cols[(i * 3 + j + k * 2) % len(cols)]
            g[c].append(bx(x0, x0 + 7.2, -W / 2 + 0.7 + j * 4.4, -W / 2 + 0.7 + j * 4.4 + 4.2, 5.3 + k * 2.9, 5.3 + k * 2.9 + 2.8, bev=0.08))
for s in (-1, 1):  # deck rails
    g["Chrome"].append(cyl((0, s * (W / 2 - 0.25), 6.1), 0.06, L - 8, axis="x", verts=6))
roots.append(finish("R_ContainerShip", g))

# ---------------------------------------------------------------- R_VaultGate: 12 wide along -Y (Roblox Z), 10 high
g = G("Red", "Yellow", "Dark")
for k in range(8):
    y = -6 + (k + 0.5) * 12 / 8
    g["Red"].append(cyl((0, y, 5.0), 0.2, 10.0, verts=10))
    g["Dark"].append(cyl((0, y, 10.1), 0.26, 0.3, verts=10))  # bar caps
for z in (1.0, 9.0):
    g["Yellow"].append(bx(-0.25, 0.25, -6.0, 6.0, z - 0.4, z + 0.4, bev=0.08))
for k in range(6):  # diagonal braces
    y0 = -6 + k * 2
    g["Yellow"].append(box((0, y0 + 1, 5.0), (0.2, 0.25, 8.4), rot=(math.atan2(2, 8) * (1 if k % 2 == 0 else -1), 0, 0)))
roots.append(finish("R_VaultGate", g))

# ---------------------------------------------------------------- R_SleepZzz: three "Z" plates rising, ~6 tall
g = G("White", "Blue")
for i, (sz, x, z) in enumerate(((1.6, 0.0, 0.8), (2.2, 1.0, 2.6), (3.0, 2.2, 5.0))):
    t = 0.32 * sz / 2
    g["White"].append(bx(-0.15, 0.15, x - sz / 2, x + sz / 2, z + sz / 2 - t, z + sz / 2))
    g["White"].append(bx(-0.15, 0.15, x - sz / 2, x + sz / 2, z - sz / 2, z - sz / 2 + t))
    diag = box((0, x, z), (0.3, t, sz * 1.25), rot=(-math.atan2(sz, sz), 0, 0))
    g["White"].append(diag)
    g["Blue"].append(bx(-0.22, -0.16, x - sz / 2 - 0.12, x + sz / 2 + 0.12, z - sz / 2 - 0.12, z + sz / 2 + 0.12))
roots.append(finish("R_SleepZzz", g))

# ---------------------------------------------------------------- R_CoverBlock: desert wind cover, jersey-barrier
# profile, 8 wide (Roblox X) x 3 deep (Roblox Z) x 4.5 tall, yellow band near the top on both long faces
g = G("Concrete", "Yellow", "Dark")
prof = [(-1.5, 0), (1.5, 0), (1.5, 0.5), (0.75, 1.7), (0.6, 4.5), (-0.6, 4.5), (-0.75, 1.7), (-1.5, 0.5)]
g["Concrete"].append(mc.prism("cb", prof, -4.0, 8.0))
for s in (-1, 1):
    g["Yellow"].append(bx(-3.9, 3.9, s * 0.62, s * 0.7, 3.4, 4.0))
    for k in range(4):  # dark chevrons on the band: wind cover reads as a shape too
        x = -3.0 + k * 2.0
        g["Dark"].append(box((x, s * 0.72, 3.7), (0.35, 0.06, 0.55), rot=(0, math.radians(35), 0)))
g["Dark"].append(bx(-4.0, 4.0, -1.5, 1.5, 0.0, 0.08))
roots.append(finish("R_CoverBlock", g))

# ---------------------------------------------------------------- R_BridgeLeaf: drawbridge leaf, origin on the hinge
# (deck mid-height), 16 wide (X), 25 long towards Roblox +Z (= Blender -Y), deck top at +0.5; steel girders under it,
# rails + posts, a counterweight drum on the hinge
g = G("Wood", "Frame", "White", "Metal", "Dark")
L, W = 25.0, 16.0
g["Wood"].append(bx(-W / 2, W / 2, -L, 0, -0.5, 0.5))
for x in (-W / 2 + 1.2, 0, W / 2 - 1.2):
    g["Frame"].append(bx(x - 0.35, x + 0.35, -L + 0.4, -0.2, -1.6, -0.5))
for k in range(5):
    y = -2.5 - k * 5.0
    g["Frame"].append(bx(-W / 2 + 0.6, W / 2 - 0.6, y - 0.3, y + 0.3, -1.2, -0.5))
for s in (-1, 1):
    x = s * (W / 2 - 0.2)
    g["White"].append(bx(x - 0.2, x + 0.2, -L, 0, 3.6, 4.0))
    for k in range(5):
        y = -1.0 - k * 5.75
        g["White"].append(bx(x - 0.2, x + 0.2, y - 0.2, y + 0.2, 0.5, 3.6))
    g["Metal"].append(cyl((x, -0.2, 0), 0.9, 0.8, axis="x", verts=20))
g["Dark"].append(cyl((0, -0.2, 0), 0.55, W - 2.4, axis="x", verts=16))
roots.append(finish("R_BridgeLeaf", g))

# ---------------------------------------------------------------- R_BaggageTug: 7 long (+X front), 4.6 wide, ~4.4 high
g = G("Yellow", "Dark", "Rubber", "Window", "Orange", "Metal")
L, W = 7.0, 4.6
g["Dark"].append(bx(-L / 2, L / 2, -W / 2, W / 2, 0.45, 0.85))
g["Yellow"].append(bx(-L / 2 + 0.1, L / 2 - 0.2, -W / 2 + 0.1, W / 2 - 0.1, 0.85, 2.4, bev=0.25))
g["Dark"].append(bx(L / 2 - 0.3, L / 2 + 0.05, -W / 2 + 0.3, W / 2 - 0.3, 0.6, 1.6, bev=0.1))  # bumper
g["Yellow"].append(bx(-2.6, -0.2, -W / 2 + 0.25, W / 2 - 0.25, 2.4, 2.7))
for x in (-2.5, -0.3):
    for y in (-W / 2 + 0.35, W / 2 - 0.35):
        g["Dark"].append(bx(x - 0.1, x + 0.1, y - 0.1, y + 0.1, 2.7, 4.2))
g["Yellow"].append(bx(-2.7, -0.1, -W / 2 + 0.15, W / 2 - 0.15, 4.2, 4.4, bev=0.08))
g["Window"].append(bx(-0.3, -0.15, -W / 2 + 0.45, W / 2 - 0.45, 2.75, 4.1))
g["Orange"].append(cyl((-1.4, 0, 4.65), 0.35, 0.5, verts=14))
for x in (-L / 2 + 1.3, L / 2 - 1.3):
    for y in (-W / 2 + 0.25, W / 2 - 0.25):
        g["Rubber"].append(cyl((x, y, 0.7), 0.7, 0.55, axis="y", verts=18))
g["Metal"].append(bx(-L / 2 - 0.9, -L / 2, -0.15, 0.15, 0.8, 1.0))  # tow hitch
roots.append(finish("R_BaggageTug", g))

# ---------------------------------------------------------------- R_BagTrailer: 8 long, 4.6 wide flat cart with bags
g = G("Metal", "Frame", "Rubber", "Red", "Blue", "Green", "Yellow", "Dark")
L, W = 8.0, 4.6
g["Frame"].append(bx(-L / 2, L / 2, -W / 2, W / 2, 1.25, 1.75))
for x in (-L / 2 + 0.15, L / 2 - 0.15):
    for y in (-W / 2 + 0.15, W / 2 - 0.15):
        g["Metal"].append(bx(x - 0.12, x + 0.12, y - 0.12, y + 0.12, 1.75, 3.9))
for y in (-W / 2 + 0.15, W / 2 - 0.15):
    g["Metal"].append(bx(-L / 2, L / 2, y - 0.1, y + 0.1, 3.7, 3.9))
bags = [("Red", -2.6, -1.1, 1.3), ("Blue", -2.6, 1.0, 1.0), ("Green", -0.6, -1.0, 1.5), ("Yellow", -0.5, 1.1, 1.1),
        ("Dark", 1.5, -1.0, 1.2), ("Red", 1.6, 1.0, 1.4), ("Blue", 3.0, 0.0, 0.9)]
for look, x, y, h in bags:
    g[look].append(bx(x - 0.8, x + 0.8, y - 0.9, y + 0.9, 1.75, 1.75 + h, bev=0.12))
g["Metal"].append(bx(L / 2, L / 2 + 1.6, -0.12, 0.12, 0.9, 1.1))  # tow bar to the unit in front
for x in (-L / 2 + 1.2, L / 2 - 1.2):
    for y in (-W / 2 + 0.25, W / 2 - 0.25):
        g["Rubber"].append(cyl((x, y, 0.7), 0.7, 0.5, axis="y", verts=18))
roots.append(finish("R_BagTrailer", g))

# ---------------------------------------------------------------- R_FloodBeacon: banded post, depth marks, lamp on top
g = G("Dark", "Yellow", "White", "Glow", "Concrete")
g["Concrete"].append(cyl((0, 0, 0.2), 0.8, 0.4, verts=16))
g["Dark"].append(cyl((0, 0, 3.2), 0.25, 6.0, verts=12))
for k in range(4):
    g["Yellow"].append(cyl((0, 0, 0.7 + k * 0.5), 0.3, 0.25, verts=12))  # depth bands: the water climbs past them
g["White"].append(bx(0.25, 0.75, -0.05, 0.05, 0.6, 2.4))
g["Dark"].append(cyl((0, 0, 6.3), 0.55, 0.2, verts=16))
g["Glow"].append(cyl((0, 0, 6.85), 0.6, 1.0, verts=16, bev=0.1))
g["Dark"].append(cyl((0, 0, 7.45), 0.5, 0.2, verts=16))
roots.append(finish("R_FloodBeacon", g))

# ---------------------------------------------------------------- R_Bollard: safe-island bollard, 3 high
g = G("White", "Green", "Yellow", "Concrete")
g["Concrete"].append(cyl((0, 0, 0.1), 0.6, 0.2, verts=16))
g["White"].append(cyl((0, 0, 1.5), 0.45, 2.6, verts=18))
g["Green"].append(cyl((0, 0, 2.2), 0.48, 0.5, verts=18))
g["Yellow"].append(cyl((0, 0, 2.95), 0.47, 0.3, verts=18, bev=0.1))
roots.append(finish("R_Bollard", g))

for r in roots:
    r.location = (0, 0, 0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "rush.blend"))
ONLY = set(sys.argv[sys.argv.index("--only") + 1].split(",")) if "--only" in sys.argv else None
tris = {}
FLIP = Matrix.Rotation(math.pi, 4, "Z")  # Roblox's FBX import turns Blender +X into Roblox -X; pre-turn so +X stays +X
for r in roots:
    if ONLY and r.name not in ONLY:
        continue
    for c in r.children:
        c.data.transform(FLIP)
    mc.export([r], os.path.join(OUT, r.name + ".fbx"))
    for c in r.children:
        c.data.transform(FLIP)
        c.data.update()
    tris[r.name] = mc.triangles(r)
bpy.context.view_layer.update()  # bound boxes after the flip back (stale otherwise: wrong sign for one-sided models)
print("rush ok", tris)
sizes_path = os.path.join(mc.ROOT, "src", "ReplicatedStorage", "Shared", "ModelSizes.lua")
existing = open(sizes_path).read()
entries = dict(re.findall(r"\n\t(\w+) = (\{ size = [^\n]*\}),", existing))
head = existing[: existing.index("return {")].rstrip("\n").split("\n")
for r in roots:
    if ONLY and r.name not in ONLY:
        continue
    pts = [c.matrix_world @ Vector(v) for c in r.children for v in c.bound_box]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    ext = max(hi[i] - lo[i] for i in range(3))
    cx, cy, cz = [(lo[i] + hi[i]) / 2 for i in range(3)]
    entries[r.name] = f"{{ size = {ext:.2f}, c = {{ {cx:.2f}, {cz:.2f}, {-cy:.2f} }} }}"
    print(f"  {r.name}: Roblox X {lo[0]:.2f}..{hi[0]:.2f}  Y {lo[2]:.2f}..{hi[2]:.2f}  Z {-hi[1]:.2f}..{-lo[1]:.2f}")
lines = head + ["return {"] + [f"\t{k} = {entries[k]}," for k in sorted(entries)] + ["}"]
open(sizes_path, "w").write("\n".join(lines) + "\n")

if "--render" in sys.argv:
    out = sys.argv[sys.argv.index("--render-out") + 1] if "--render-out" in sys.argv else os.path.join(mc.ROOT, "docs", "renders", "rush.png")
    sc, cam, co = mc.setup_scene(1600, 1000)
    lay = {"R_ContainerShip": (0, 14, 0), "R_SportEngine": (-14, -8, 0), "R_OffroadSusp": (-6, -8, 0), "R_VaultGate": (8, -8, 0), "R_SleepZzz": (18, -8, 0)}
    for r in roots:
        r.location = lay.get(r.name, (0, 0, 0))
    cam.type = "ORTHO"
    cam.ortho_scale = 72
    tgt = Vector((0, 4, 4))
    co.location = tgt + Vector((60, -70, 50))
    co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
