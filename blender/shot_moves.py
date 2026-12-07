"""CUE HUNTERS — the props of the per-cue shot moves (studio/src/ShotPose.luau MOVES, ShotAura.MoveFx).
Built with `python3 build_models.py shot moves`. Roblox axes (helpers take Roblox x, y, z), studs. Every mesh has a
"Glow" slot (neon, recoloured in game with the cue colour) and most a white "Core" slot; a few keep a fixed dark slot.
  ShotLeaf    maple leaf, flat in XZ, ~1.4 across, origin = centre
  ShotCoin    coin, axis Y, d 1
  ShotWave    curling wave, 8 wide along X, crest curls toward -Z (forward), origin on the floor at its middle
  ShotStep    hexagonal crystal step, top at y 0, d 1.8
  ShotRamp    ice spiral track: one turn of r 3 around the origin, rising from y 0 to 3.6 (matches the Glacier move)
  ShotWings   a pair of feathered wings, origin between the shoulders, spread along +-X, sweeping back (+Z) and up
  ShotPortal  portal ring d 5 in the XZ plane (normal Y) with a dark swirling disc
  ShotTendril a curling shadow tentacle, base at the origin, ~5 tall
  ShotFlake   snowflake, flat in XZ, r 3
  ShotGeyser  lava geyser column y 0..8 with a splash crown
  ShotSpikes  ring of obsidian spikes around the origin (r ~2), 1.6-3.6 tall
  ShotDragon  a ghost dragon: serpentine body ~14 long along Z (head at -Z), horns, wings, origin = middle
  ShotMoon    crescent moon in the XY plane, r 3
  ShotSun     sun disc with 16 rays in the XY plane, r 4.2
  ShotStar    five-point star in the XY plane, r 0.6
  ShotCube    glitch cube frame, size 1"""
import math, random
import bpy, bmesh, mathutils
from build_models import sphere, cyl, lathe, rb, finish, box
from themes import mats
from shot_props import tube, taper

GLOW, CORE = (120, 230, 255), (255, 255, 255)


def slab(pts, y, th, m, plane="XZ"):
    """Extruded polygon: pts = [(a, b)] in the given Roblox plane (XZ: x, z at height y; XY: x, y at depth y)."""
    bm = bmesh.new()
    def P(a, b, d):
        return rb(a, d, b) if plane == "XZ" else rb(a, b, d)
    top = [bm.verts.new(P(a, b, y + th / 2)) for a, b in pts]
    bot = [bm.verts.new(P(a, b, y - th / 2)) for a, b in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[i], bot[i], bot[j], top[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("slab")
    bm.to_mesh(me)
    o = bpy.data.objects.new("slab", me)
    bpy.context.scene.collection.objects.link(o)
    return finish(o, m)


def ring(r, t, c, m, normal="Y", n=48):
    pts = []
    for i in range(n + 1):
        a = 2 * math.pi * i / n
        if normal == "Y":
            pts.append((c[0] + math.cos(a) * r, c[1], c[2] + math.sin(a) * r))
        else:  # Z normal: ring in XY
            pts.append((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r, c[2]))
    return tube(pts, [t] * len(pts), m, 8)


def leaf():
    M = mats(Glow=GLOW, Core=CORE)
    pts = []
    for i in range(60):
        a = 2 * math.pi * i / 60
        r = 0.32 + 0.38 * abs(math.cos(2.5 * (a - math.pi / 2))) ** 0.7
        if abs(math.sin(a) + 1) < 0.15:  # the stem notch
            r *= 0.5
        pts.append((math.cos(a) * r, math.sin(a) * r))
    slab(pts, 0, 0.06, M["Glow"])
    for k in range(5):  # veins
        a = math.pi / 2 + (k - 2) * 2 * math.pi / 5
        tube([(0, 0.04, 0), (math.cos(a) * 0.6, 0.04, math.sin(a) * 0.6)], [0.035, 0.0], M["Core"], 4)
    tube([(0, 0.04, 0), (0, 0.04, -0.75)], [0.04, 0.02], M["Core"], 4)


def coin():
    M = mats(Glow=(255, 200, 60), Core=CORE)
    cyl(1.0, 0.12, (0, 0, 0), M["Glow"], verts=24, bevel=0.02)
    ring(0.4, 0.04, (0, 0.07, 0), M["Core"])
    ring(0.4, 0.04, (0, -0.07, 0), M["Core"])
    slab([(math.cos(a) * r, math.sin(a) * r) for a, r in
          ((2 * math.pi * i / 10 - math.pi / 2, 0.24 if i % 2 == 0 else 0.1) for i in range(10))], 0.07, 0.02, M["Core"])


def wave():
    M = mats(Glow=GLOW, Core=CORE)
    # the profile in the YZ plane: rises from behind (+Z), curls over toward -Z
    prof = []
    for i in range(30):
        t = i / 29
        if t < 0.6:
            s = t / 0.6
            prof.append((3.5 - 3.5 * s, 4.2 * math.sin(s * math.pi / 2) ** 1.2))
        else:
            s = (t - 0.6) / 0.4
            a = s * math.pi * 1.1
            prof.append((-1.1 * math.sin(a), 4.2 - 1.1 + 1.1 * math.cos(a)))
    bm = bmesh.new()
    W, nx = 8.0, 24
    grid = []
    for ix in range(nx + 1):
        x = -W / 2 + W * ix / nx
        fall = 1 - (2 * ix / nx - 1) ** 2  # lower at the sides
        grid.append([bm.verts.new(rb(x, y * (0.35 + 0.65 * fall), z)) for z, y in prof])
    for a, b in zip(grid, grid[1:]):
        for k in range(len(prof) - 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    me = bpy.data.meshes.new("wave")
    bm.to_mesh(me)
    o = bpy.data.objects.new("wave", me)
    bpy.context.scene.collection.objects.link(o)
    mod = o.modifiers.new("S", "SOLIDIFY")
    mod.thickness = 0.12
    finish(o, M["Glow"])
    z, y = prof[18]
    crest = []
    for ix in range(nx + 1):
        x = -W / 2 + W * ix / nx
        fall = 1 - (2 * ix / nx - 1) ** 2
        crest.append((x, y * (0.35 + 0.65 * fall) + 0.08, z))
    tube(crest, taper(len(crest), 0.02, 0.02, 0.16), M["Core"], 6)
    rnd = random.Random(4)
    for _ in range(26):  # foam droplets off the lip
        x = rnd.uniform(-3, 3)
        sphere(rnd.uniform(0.15, 0.35), (x, 3.4 + rnd.uniform(-0.4, 0.8), -1.2 + rnd.uniform(-0.6, 0.4)), M["Core"], 8, 5)


def step():
    M = mats(Glow=GLOW, Core=CORE)
    cyl(1.8, 0.35, (0, -0.175, 0), M["Glow"], verts=6, bevel=0.03)
    cyl(1.3, 0.05, (0, 0.01, 0), M["Core"], verts=6, bevel=0)
    rnd = random.Random(8)
    for k in range(6):
        a = k * math.pi / 3 + 0.3
        r = rnd.uniform(0.2, 0.55)
        cyl(0.35, 1.0 + rnd.random() * 0.6, (math.cos(a) * r, -0.9, math.sin(a) * r), M["Glow"], d2=0.01, verts=6, bevel=0)


def ramp():
    M = mats(Glow=(170, 235, 255), Core=CORE)
    n = 120
    def p(t, dr=0.0, dy=0.0):
        a = 2 * math.pi * t
        return ((3 + dr) * math.sin(a), 3.6 * t + dy, -(3 + dr) * math.cos(a))
    # the track: a flat ribbon, rails along both edges, icicles under it
    tube([p(i / n, 0, -0.12) for i in range(n + 1)], [0.5] * (n + 1), M["Glow"], 8, 0.25)
    for dr in (-0.55, 0.55):
        tube([p(i / n, dr, 0.05) for i in range(n + 1)], [0.08] * (n + 1), M["Core"], 6)
    rnd = random.Random(2)
    for i in range(0, n, 6):
        x, y, z = p(i / n, rnd.uniform(-0.3, 0.3), -0.2)
        tube([(x, y, z), (x, y - 0.6 - rnd.random() * 0.8, z)], [0.12, 0.0], M["Glow"], 5)
    # a launch lip at the top
    x, y, z = p(1.0)
    tube([p(0.97), (x, y + 0.5, z - 0.2)], [0.5, 0.4], M["Glow"], 8, 0.25)


def wings():
    M = mats(Glow=GLOW, Core=CORE)
    for s in (-1, 1):
        bone = []
        for i in range(10):  # the wing arm: out, up, then down to the tip
            t = i / 9
            bone.append((s * (0.4 + 4.2 * t), 0.3 + 2.2 * math.sin(t * math.pi * 0.8), 0.4 + 0.8 * t))
        tube(bone, taper(10, 0.18, 0.05), M["Core"], 6)
        for k in range(11):  # primary feathers hanging from the arm
            t = 0.12 + 0.88 * k / 10
            bx, by, bz = bone[min(9, int(t * 9))]
            L = 1.4 + 2.2 * t
            ang = -1.35 + 0.35 * t
            tip = (bx + s * math.cos(ang) * 0.4 * t, by + math.sin(ang) * L, bz + 0.25)
            mid = ((bx + tip[0]) / 2 + s * 0.15, (by + tip[1]) / 2, bz + 0.15)
            tube([(bx, by, bz), mid, tip], [0.22, 0.2, 0.0], M["Glow"], 6, 0.3)


def portal():
    M = mats(Glow=GLOW, Core=CORE, Deep=(16, 6, 40))
    cyl(4.6, 0.08, (0, 0, 0), M["Deep"], verts=40, bevel=0)
    ring(2.5, 0.22, (0, 0, 0), M["Glow"], "Y", 64)
    ring(2.75, 0.07, (0, 0, 0), M["Core"], "Y", 64)
    for arm in range(5):
        pts = []
        for i in range(30):
            t = i / 29
            a = arm * 2 * math.pi / 5 + t * 3.8
            r = 0.2 + 2.1 * t
            pts.append((math.cos(a) * r, 0.06, math.sin(a) * r))
        tube(pts, taper(30, 0.03, 0.02, 0.14), M["Glow"], 5, 0.4)
    for k in range(12):  # runes / sparks on the ring
        a = 2 * math.pi * k / 12
        sphere(0.3, (math.cos(a) * 2.5, 0.15, math.sin(a) * 2.5), M["Core"], 8, 5)


def tendril():
    M = mats(Glow=(150, 70, 255), Core=(20, 6, 30))
    n = 40
    pts = []
    for i in range(n):
        t = i / (n - 1)
        a = t * 3.2
        pts.append((math.sin(a) * 0.9 * t, 5.2 * t, (math.cos(a) - 1) * 0.6 * t))
    tube(pts, taper(n, 0.38, 0.0), M["Core"], 8)
    tube([(x + 0.02, y, z - 0.05) for x, y, z in pts], taper(n, 0.42, 0.0), M["Glow"], 8, 0.35)
    for k in range(6, n - 6, 6):  # suckers
        x, y, z = pts[k]
        sphere(0.16 * (1 - k / n) + 0.05, (x + 0.25, y, z), M["Glow"], 6, 4)


def flake():
    M = mats(Glow=(170, 235, 255), Core=CORE)
    for k in range(6):
        a = k * math.pi / 3
        c, s = math.cos(a), math.sin(a)
        tube([(0, 0, 0), (c * 3, 0, s * 3)], taper(2, 0.16, 0.04), M["Glow"], 6)
        for d, L in ((1.0, 0.9), (1.8, 0.7), (2.5, 0.45)):
            for sg in (-1, 1):
                b = a + sg * 0.75
                tube([(c * d, 0, s * d), (c * d + math.cos(b) * L, 0, s * d + math.sin(b) * L)], [0.09, 0.02], M["Glow"], 5)
        sphere(0.3, (c * 3, 0, s * 3), M["Core"], 8, 5)
    cyl(0.9, 0.1, (0, 0, 0), M["Core"], verts=6, bevel=0)


def geyser():
    M = mats(Glow=(255, 120, 30), Core=(255, 230, 140))
    lathe([(1.6, 0), (1.0, 0.4), (0.8, 2.5), (0.7, 6.5), (1.0, 7.6), (0.01, 8.0)], (0, 0, 0), M["Glow"], 24)
    for g in range(6):  # bright streams spiralling up
        pts = []
        for i in range(40):
            t = i / 39
            a = g * math.pi / 3 + t * 2.4
            r = 0.95 - 0.2 * t
            pts.append((math.cos(a) * r, 0.3 + 7.2 * t, math.sin(a) * r))
        tube(pts, taper(40, 0.08, 0.04, 0.06), M["Core"], 5)
    rnd = random.Random(6)
    for k in range(14):  # the splash crown
        a = 2 * math.pi * k / 14
        h = rnd.uniform(1.0, 2.0)
        pts = [(math.cos(a) * (0.7 + 1.6 * t), 7.6 + h * math.sin(t * math.pi * 0.9), math.sin(a) * (0.7 + 1.6 * t)) for t in (i / 7 for i in range(8))]
        tube(pts, taper(8, 0.22, 0.0), M["Glow"], 6)
        sphere(0.35, pts[-1], M["Core"], 8, 5)


def spikes():
    M = mats(Glow=(140, 90, 255), Rock=(22, 18, 30))
    rnd = random.Random(12)
    for k in range(11):
        a = 2 * math.pi * k / 11 + rnd.uniform(-0.15, 0.15)
        r = rnd.uniform(1.4, 2.4)
        h = rnd.uniform(1.6, 3.6)
        lean = rnd.uniform(0.25, 0.5)
        base = (math.cos(a) * r, -0.3, math.sin(a) * r)
        tip = (math.cos(a) * (r + h * lean), h, math.sin(a) * (r + h * lean))
        tube([base, tip], [0.55, 0.0], M["Rock"], 5)
        mid = tuple((b + t) / 2 for b, t in zip(base, tip))
        tube([base, (mid[0] * 1.02, mid[1], mid[2] * 1.02), tip], [0.2, 0.12, 0.0], M["Glow"], 4, 0.3)


def dragon():
    M = mats(Glow=(90, 255, 130), Core=CORE)
    n = 60
    body = []
    for i in range(n):
        t = i / (n - 1)
        body.append((1.6 * math.sin(t * math.pi * 2.2), 0.9 * math.sin(t * math.pi * 3.1), -7 + 14 * t))
    rad = [0.75 * (math.sin(math.pi * min(1, t * 1.15)) ** 0.5 if t < 0.9 else (1 - t) * 4) + 0.05 for t in (i / (n - 1) for i in range(n))]
    rad[0] = 0.7
    tube(body, rad, M["Glow"], 10, 1.0)
    for k in range(4, n - 8, 3):  # the spine ridge
        x, y, z = body[k]
        tube([(x, y + rad[k] * 0.8, z), (x, y + rad[k] * 0.8 + 0.6, z + 0.3)], [0.14, 0.0], M["Core"], 4)
    hx, hy, hz = body[0]
    # head: snout, jaw, horns, eyes
    tube([(hx, hy, hz), (hx, hy + 0.1, hz - 1.6), (hx, hy - 0.05, hz - 2.4)], [0.75, 0.5, 0.18], M["Glow"], 10)
    tube([(hx, hy - 0.45, hz - 0.3), (hx, hy - 0.8, hz - 2.0)], [0.35, 0.1], M["Glow"], 8)
    for s in (-1, 1):
        tube([(hx + s * 0.4, hy + 0.5, hz + 0.1), (hx + s * 0.8, hy + 1.3, hz + 0.9), (hx + s * 0.9, hy + 1.6, hz + 1.8)], [0.18, 0.12, 0.0], M["Core"], 6)
        sphere(0.22, (hx + s * 0.42, hy + 0.3, hz - 1.0), M["Core"], 8, 5)
        # wings off the shoulders
        sx, sy, sz = body[14]
        arm = [(sx + s * 0.6, sy + 0.4, sz), (sx + s * 2.6, sy + 2.2, sz + 0.8), (sx + s * 5.0, sy + 1.4, sz + 1.8)]
        tube(arm, [0.2, 0.14, 0.04], M["Core"], 6)
        for f in range(5):
            t = (f + 1) / 6
            ax = arm[1][0] + (arm[2][0] - arm[1][0]) * t
            ay = arm[1][1] + (arm[2][1] - arm[1][1]) * t
            az = arm[1][2] + (arm[2][2] - arm[1][2]) * t
            tube([(ax, ay, az), (ax - s * 0.6, ay - 2.2 + t, az + 1.6)], [0.25, 0.0], M["Glow"], 5, 0.25)


def moon():
    M = mats(Glow=(220, 235, 255), Core=CORE)
    pts = []
    for i in range(41):
        a = math.pi / 2 + math.pi * i / 40
        pts.append((math.cos(a) * 3, math.sin(a) * 3))
    for i in range(41):
        a = 3 * math.pi / 2 - math.pi * i / 40
        pts.append((math.cos(a) * 1.4 - 0.2, math.sin(a) * 3))
    slab(pts, 0, 0.3, M["Glow"], "XY")
    rnd = random.Random(1)
    for _ in range(7):
        a = rnd.uniform(math.pi * 0.6, math.pi * 1.4)
        r = rnd.uniform(1.9, 2.6)
        cyl(rnd.uniform(0.25, 0.5), 0.05, (math.cos(a) * r, math.sin(a) * r, 0.17), M["Core"], axis="Z", verts=10, bevel=0)


def sun():
    M = mats(Glow=(255, 210, 90), Core=CORE)
    cyl(4.0, 0.3, (0, 0, 0), M["Glow"], axis="Z", verts=40, bevel=0.05)
    cyl(2.8, 0.36, (0, 0, 0), M["Core"], axis="Z", verts=40, bevel=0.02)
    for k in range(16):
        a = 2 * math.pi * k / 16
        L = 4.2 if k % 2 == 0 else 3.2
        w = 0.5 if k % 2 == 0 else 0.35
        c, s = math.cos(a), math.sin(a)
        slab([(c * 2.1 - s * w, s * 2.1 + c * w), (c * L, s * L), (c * 2.1 + s * w, s * 2.1 - c * w)], 0, 0.2, M["Glow"], "XY")


def star():
    M = mats(Glow=(255, 240, 150))
    pts = [(math.cos(a) * r, math.sin(a) * r) for a, r in
           ((math.pi / 2 + 2 * math.pi * i / 10, 0.6 if i % 2 == 0 else 0.25) for i in range(10))]
    slab(pts, 0, 0.18, M["Glow"], "XY")


def cube():
    M = mats(Glow=(0, 220, 255), Core=CORE)
    h = 0.5
    corners = [(x, y, z) for x in (-h, h) for y in (-h, h) for z in (-h, h)]
    for i, a in enumerate(corners):
        for b in corners[i + 1:]:
            if sum(1 for p, q in zip(a, b) if p != q) == 1:
                tube([a, b], [0.06, 0.06], M["Glow"], 4)
    box((0.45, 0.45, 0.45), (0, 0, 0), M["Core"], 0.02)


def kit():
    return [("ShotLeaf", leaf), ("ShotCoin", coin), ("ShotWave", wave), ("ShotStep", step), ("ShotRamp", ramp),
            ("ShotWings", wings), ("ShotPortal", portal), ("ShotTendril", tendril), ("ShotFlake", flake),
            ("ShotGeyser", geyser), ("ShotSpikes", spikes), ("ShotDragon", dragon), ("ShotMoon", moon),
            ("ShotSun", sun), ("ShotStar", star), ("ShotCube", cube)]
