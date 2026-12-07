"""CAR HUNTERS spawn: BEFORE (current code layout) / AFTER (proposal) renders.
usage: venv/bin/python scene.py --view before|after|garage --out file.png [--res 1200x1000] [--samples 32]"""
import math, os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, "/home/user/Car-Hunters/blender")
import bpy
from mathutils import Vector
import make_cars as mc  # car builder only (no exports happen on import)
import geo as g
from geo import box, cyl, disc, annulus, slab, sphere, ico, beam, text, Frame, mat, B

args = sys.argv
VIEW = args[args.index("--view") + 1] if "--view" in args else "before"
OUTP = args[args.index("--out") + 1] if "--out" in args else os.path.join(HERE, VIEW + ".png")
RES = args[args.index("--res") + 1] if "--res" in args else "1200x1000"
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 32
NOCARS = "--nocars" in args
AFTER = VIEW in ("after", "garage")

mc.reset()
rng = random.Random(7)

# ---------------------------------------------------------------- config (MapConfig / BaseLayout numbers)
HW = 190
ZS, ZE = -330, 74
PW = 68
HX, HZ, HR, HTOP = 0, -128, 54, 0.42
ARCHZ = 75.5
APRON = dict(half=48, z1=38, z2=90)
BASES = [(-125, 19), (125, 19), (-125, -79), (125, -79), (-125, -177), (125, -177), (-125, -275), (125, -275)]
ROWS = [19, -79, -177, -275]
PX, PZ = 55, 47.5


def on_ring(deg, r):
    a = math.radians(deg)
    return dict(x=HX + r * math.cos(a), z=HZ + r * math.sin(a), yaw=math.pi / 2 - a, angle=deg, r=r)


SHOP, MAGNAT, DONATE, LEADER, TONY = on_ring(28, 45), on_ring(62, 42), on_ring(118, 45), on_ring(152, 49), on_ring(232, 45)
GARDENS = [on_ring(200, 46), on_ring(308, 46), on_ring(340, 46)]

# ---------------------------------------------------------------- palette
C = lambda r, gg, b: (r, gg, b)
GRASS = mat((110, 205, 95), 0.9, kind="grass")
GRASS2 = mat((96, 176, 84), 0.9, kind="grass")
OUTSIDE = mat((100, 180, 88), 0.9, kind="grass")
WHITE = mat((246, 244, 238), 0.5)
OFFWHITE = mat((236, 232, 224), 0.5)
DARK = mat((30, 32, 40), 0.45)
CHAR = mat((38, 40, 46), 0.7)
CHARBRICK = mat((58, 56, 60), 0.9, kind="brick")
BRICK = mat((158, 78, 60), 0.9, kind="brick")
STONE = mat((214, 206, 192), 0.8, kind="stone")
SLATE = mat((120, 116, 110), 0.85, kind="stone")
CONCRETE = mat((150, 150, 146), 0.85)
GOLD = mat((232, 178, 50), 0.25, 1.0)
RED = mat((214, 52, 44), 0.45)
YELLOW = mat((255, 196, 40), 0.45)
NAVY = mat((30, 36, 58), 0.5)
STEEL = mat((96, 100, 108), 0.4, 0.6)
METAL = mat((140, 144, 152), 0.35, 0.8)
WOOD = mat((150, 104, 62), 0.7)
LEAF = mat((60, 150, 60), 0.8)
LEAF2 = mat((80, 175, 70), 0.8)
TRUNK = mat((110, 76, 50), 0.8)
GLOW = mat((255, 236, 190), 0.3, emit=6.0)
GLOWW = mat((255, 255, 255), 0.3, emit=3.0)
GLOWY = mat((255, 210, 63), 0.3, emit=3.0)
WATER = mat((90, 170, 230), 0.05)
GLASS = mat((150, 195, 225), 0.05, alpha=0.22)
SIGNTXT = mat((255, 210, 63), 0.3, emit=2.0)
ASPHALT = mat((56, 58, 66), 0.85, kind="asphalt")
PAINT = mat((248, 248, 244), 0.6)
MARBLE = mat((240, 236, 228), 0.3)


# ---------------------------------------------------------------- props
def tree(x, z, y=0.2, s=1.0, kind="tree"):
    if kind == "palm":
        for k in range(7):
            t = k / 6
            cyl((x + math.sin(t * 1.2) * 0.9 * s, y + (1 + k * 1.6) * s, z), (0.5 - t * 0.15) * s, 1.7 * s, TRUNK, n=10)
        tx, ty = x + math.sin(1.2) * 0.9 * s, y + 11.5 * s
        for k in range(7):
            a = k / 7 * 2 * math.pi
            box((tx + math.cos(a) * 2.6 * s, ty - 0.6 * s, z + math.sin(a) * 2.6 * s), (5.2 * s, 0.25 * s, 1.4 * s), LEAF2,
                yaw=-a, tilt=(0, math.radians(18), 0))
        return
    h = rng.uniform(5, 7) * s
    cyl((x, y + h / 2, z), 0.7 * s, h, TRUNK, n=10)
    r = rng.uniform(4.2, 5.2) * s
    ico((x, y + h + r * 0.55, z), r, LEAF if rng.random() < 0.5 else LEAF2, sub=1)
    ico((x + 1.2 * s, y + h + r * 1.15, z - 0.8 * s), r * 0.65, LEAF2, sub=1)


def bush(x, z, y=0.2, r=1.6):
    ico((x, y + r * 0.6, z), r, LEAF2, sub=1, scale=(1, 1, 0.75))


def lamp(x, z, yaw=0.0, y=0.2, double=True):
    f = Frame(x, y, z, yaw)
    f.cyl((0, 0.4, 0), 0.8, 0.8, DARK, n=16)
    f.cyl((0, 7, 0), 0.22, 13, DARK, n=12)
    for s in ((-1, 1) if double else (1,)):
        f.beam((0, 12.2, 0), (s * 2.2, 13.0, 0), 0.12, DARK)
        f.cyl((s * 2.2, 13.0, 0), 0.7, 0.6, DARK, n=16, r2=0.2)
        sphere(f.p(s * 2.2, 12.5, 0), 0.45, GLOW, seg=10)
    sphere(f.p(0, 13.6, 0), 0.3, GOLD, seg=10)


def bench(x, z, yaw, y=0.2):
    f = Frame(x, y, z, yaw)
    for k in range(3):
        f.box((0, 1.6, -0.5 + k * 0.5), (6, 0.15, 0.4), WOOD)
    for k in range(2):
        f.box((0, 2.2 + k * 0.5, 0.75), (6, 0.35, 0.12), WOOD)
    for s in (-1, 1):
        f.box((s * 2.6, 0.8, 0), (0.25, 1.6, 1.6), DARK)


FLOWERS = [mat(c, 0.6) for c in ((255, 90, 120), (255, 200, 60), (190, 110, 240), (255, 140, 60), (255, 255, 255))]


def flower_bed(x, z, w, d, y=0.2):
    box((x, y + 0.5, z), (w, 1.0, d), STONE)
    box((x, y + 1.05, z), (w - 0.8, 0.15, d - 0.8), mat((90, 64, 44), 0.9))
    for _ in range(int(w * d / 2.5)):
        sphere((x + rng.uniform(-w / 2 + 0.8, w / 2 - 0.8), y + 1.4, z + rng.uniform(-d / 2 + 0.8, d / 2 - 0.8)), 0.45,
               rng.choice(FLOWERS), seg=6)


def string_pole(x, z, yaw, y=0.2):
    f = Frame(x, y, z, yaw)
    f.cyl((0, 6, 0), 0.18, 12, DARK, n=8)
    f.cyl((0, 0.3, 0), 0.6, 0.6, DARK, n=10)
    for k in range(9):
        xx = -4 + k
        sag = 11.4 - 0.5 * (1 - (xx / 4) ** 2)
        if xx:
            sphere(f.p(xx, sag, 0), 0.25, GLOW, seg=6)
    f.beam((-4, 11.4, 0), (4, 11.4, 0), 0.04, DARK, n=4)


def food_truck(x, z, yaw, y=0.2):
    f = Frame(x, y, z, yaw)
    f.box((-1.2, 4.2, 0), (10, 6.0, 6.2), YELLOW, bev=0.4)
    f.box((5.3, 3.0, 0), (3.2, 3.6, 6.0), YELLOW, bev=0.5)
    f.box((-1.2, 4.6, -3.12), (6, 2.4, 0.2), DARK)
    for k in range(8):
        f.box((-4.0 + k * 0.8, 6.2, -4.05), (0.8, 0.1, 2.2), RED if k % 2 == 0 else WHITE)
    for xx in (-4.5, 4.8):
        for s in (-1, 1):
            w = f.cyl((xx, 1.1, s * 2.9), 1.1, 0.8, mat((20, 20, 22), 0.8), n=16)
            w.rotation_euler = (math.pi / 2, 0, f.yaw + math.pi / 2)
    f.box((-1.2, 7.6, 0), (3.4, 1.4, 1.4), RED, bev=0.3)


def fountain(x, y, z, fancy=False):
    annulus(x, z, 8.2, 9.0, y + 1.2, 1.2, MARBLE, n=64)
    cyl((x, y + 0.3, z), 8.6, 0.6, MARBLE, n=64)
    cyl((x, y + 0.84, z), 8.25, 0.48, WATER, n=64)
    cyl((x, y + 2.35, z), 2.2, 3.5, MARBLE, n=32)
    cyl((x, y + 4.25, z), 2.8, 0.3, MARBLE, n=32)
    cyl((x, y + 4.7, z), 1.6, 0.6, GOLD, n=32)
    cyl((x, y + 5.8, z), 0.45, 1.8, GOLD, n=16)
    sphere((x, y + 6.8, z), 0.8, GOLD)
    cyl((x, y + 8.6, z), 1.2, 3.4, GOLD, n=32, r2=2.6)
    for k in range(8):
        a = k / 8 * 2 * math.pi
        cyl((x + math.cos(a) * 6.5, y + 1.1, z + math.sin(a) * 6.5), 0.25, 0.4 if not fancy else 3.0, GLOWW if fancy else GLOW, n=8)


# ---------------------------------------------------------------- cars (built once per design, then linked copies)
CAR_CACHE = {}


def car(design, x, z, yaw, y=0.5, color=None):
    if NOCARS:
        return
    key = (design, color)
    if key not in CAR_CACHE:
        r = mc.build_car(design + str(len(CAR_CACHE)), design, color=color)
        CAR_CACHE[key] = r
        root = r
    else:
        src = CAR_CACHE[key]
        root = bpy.data.objects.new("car", None)
        g.coll().objects.link(root)
        for ch in src.children:
            o = ch.copy()
            g.coll().objects.link(o)
            o.parent = root
    root.location = B(x, y, z)
    root.rotation_euler = (0, 0, yaw)


CAR_DESIGNS = ["bmv_m3", "furd_mustank", "lamborgini_hurakan", "ranje_rover", "tezla_model3", "dodje_chalenjer",
               "awdi_r8", "mini_kooper", "jagwar_ftype", "furd_f150"]


def bay_cars(f, n_cars, seed):
    r = random.Random(seed)
    cols = r.sample(range(6), n_cars)
    for c in cols:
        lz = -37.5 + c * 15
        p = f.p(-31, 0, lz)
        car(r.choice(CAR_DESIGNS), p[0], p[2], f.yaw, y=0.6)


# ---------------------------------------------------------------- world context: grass, walls, city
def world():
    box((0, -1.2, -100), (2000, 2, 2000), OUTSIDE)
    box((0, -0.5, (ZS + ZE) / 2), (2 * HW, 1.0, ZE - ZS), GRASS)
    # perimeter walls (+ south end wall), piers, hedge
    for sx in (-1, 1):
        a, bz = ZS - 2, ZE + 2
        L, zm = bz - a, (a + bz) / 2
        box((sx * (HW + 2), 12, zm), (4, 24, L), BRICK)
        box((sx * (HW + 2), 24.5, zm), (4.8, 1, L), STONE)
        box((sx * (HW + 2), 0.8, zm), (4.6, 1.6, L), STONE)
        for k in range(int(L / 24) + 1):
            pz = a + k * L / int(L / 24)
            box((sx * (HW + 2), 13, pz), (6, 26, 6), STONE)
            box((sx * (HW + 2), 26.6, pz), (7, 1.2, 7), OFFWHITE)
        box((sx * (HW - 2.5), 1.6, zm), (3, 3.2, L - 8), mat((72, 140, 70), 0.9, kind="grass"))
    box((0, 12, ZS - 2), (2 * HW + 8, 24, 4), BRICK)
    box((0, 24.5, ZS - 2), (2 * HW + 8, 1, 4.8), STONE)
    # entry fence either side of the arch
    for s in (-1, 1):
        L = HW - 42.5
        box((s * (42.5 + L / 2), 4, ZE + 1.5), (L, 8, 3), mat((180, 172, 156), 0.6, 0.3))
        box((s * (42.5 + L / 2), 8.2, ZE + 1.5), (L, 0.5, 3.4), DARK)
        box((s * 44.2, 4.8, ZE + 1.5), (3.6, 9.6, 4.2), STONE)
    # city beyond the arch: grass, road z 150, a few colourful blocks
    box((0, -0.5, 180), (2 * HW, 1.0, 200), GRASS)
    box((0, 0.2, 150), (2 * HW, 0.4, 36), ASPHALT)
    for s in (-1, 1):
        box((0, 0.42, 150 + s * 17.2), (2 * HW, 0.1, 0.5), PAINT)
        box((0, 0.5, 150 + s * 21), (2 * HW, 0.6, 6), mat((222, 212, 192), 0.8))
    for k in range(-9, 10):
        box((k * 20, 0.42, 150), (8, 0.1, 0.5), PAINT)
    pal = [(255, 196, 120), (255, 120, 100), (110, 200, 255), (255, 226, 110), (255, 160, 180), (130, 225, 150)]
    r = random.Random(3)
    for x in range(-170, 171, 42):
        if abs(x) < 50:
            continue
        for zc in (112, 195):
            h = r.uniform(18, 46)
            c = mat(r.choice(pal), 0.6)
            box((x, h / 2, zc), (30, h, 22), c)
            box((x, h + 0.5, zc), (31, 1, 23), OFFWHITE)
            for wy in range(6, int(h) - 3, 7):
                box((x, wy, zc - 11.1), (24, 3, 0.3), mat((120, 170, 210), 0.1))


# ---------------------------------------------------------------- finish arch (Blender model of make_spawn.py, turned to face the plaza)
def arch():
    def P(mx, my, mz):
        return (-mx, mz + 0.2, my + ARCHZ)

    H, X = 24, 40
    MET = METAL

    def truss(a, b, w=2.6, step=2.4, axis="z"):
        L = math.dist(a, b)
        n = max(1, int(L / step))
        offs = [(-w / 2, -w / 2), (w / 2, -w / 2), (w / 2, w / 2), (-w / 2, w / 2)]

        def Q(t, o):
            x, y, z = [a[i] + (b[i] - a[i]) * t for i in range(3)]
            if axis == "z":
                return (x + o[0], y + o[1], z)
            return (x, y + o[0], z + o[1])
        for o in offs:
            beam(P(*Q(0, o)), P(*Q(1, o)), 0.16, MET)
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            for k in range(4):
                o0, o1 = offs[k], offs[(k + 1) % 4]
                beam(P(*Q(t0, o0)), P(*Q(t1, o1)), 0.08, MET, n=6)
    for s in (-1, 1):
        truss((s * X, 0, 1.2), (s * X, 0, H))
        box(P(s * X, 0, 0.6), (5, 1.2, 5), CONCRETE)
        box(P(s * X, 0, H + 0.6), (3.4, 1.2, 3.4), RED)
        for k in range(4):
            box(P(s * X, 0, 1.6 + k * 0.6), (3.0, 0.6, 3.0), YELLOW if k % 2 == 0 else DARK)
    truss((-X, 0, H - 1.5), (X, 0, H - 1.5), step=2.6, axis="x")
    n = 40
    for i in range(n):
        for rr in range(2):
            box(P(-X + 2 + (i + 0.5) * (2 * X - 4) / n, -1.45, H - 4.4 + rr * 1.1), ((2 * X - 4) / n, 1.1, 0.15),
                WHITE if (i + rr) % 2 == 0 else DARK)
    GZ = H - 0.2 - 0.2 + 1.2
    box(P(0, -1.6, GZ), (14, 2.4, 1.2), DARK)
    for k in range(5):
        sphere(P(-5.2 + k * 2.6, -2.3, GZ), 0.7, mat((255, 60, 50), 0.3, emit=4.0), seg=10)
    # RUN START sign on top
    box((0, 30.2, ARCHZ), (40, 4.4, 0.8), mat((20, 24, 34), 0.5))
    text("RUN START", (0, 30.0, ARCHZ - 0.45), 3.4, SIGNTXT, yaw_face=(0, -1))
    # apron + start line
    ap = APRON
    L, zm = ap["z2"] - ap["z1"], (ap["z1"] + ap["z2"]) / 2
    box((0, 0, zm), (2 * ap["half"], 0.6, L), mat((184, 176, 164), 0.8, kind="stone"))
    for s in (-1, 1):
        box((s * (ap["half"] - 0.5), 0.27, zm), (1, 0.3, L), SLATE)
    box((0, 0.3, ZE + 1.5), (74, 0.2, 3), DARK)
    for i in range(48):
        for rr in range(2):
            if (i + rr) % 2 == 0:
                box((-37 + (i + 0.5) * 74 / 48, 0.4, ZE + 0.75 + rr * 1.5), (74 / 48, 0.2, 1.5), WHITE)


# ---------------------------------------------------------------- hub stands (from BuildCityMap: shop, donate, leaderboard, magnat, tony)
def hub_frame(cfg, flip=False):
    return Frame(cfg["x"], HTOP, cfg["z"], cfg["yaw"] + (math.pi if flip else 0))


def shop(clean=False):
    f = hub_frame(SHOP)
    W, D, H, G0 = 12, 8, 8.5, 0.5
    if not clean:
        f.box((0, 0.2, -1.5), (20, 0.6, 14), mat((206, 204, 198), 0.7))
    f.box((0, G0 + H / 2, D / 2 - 0.3), (W, H, 0.6), WHITE)
    for sx in (-1, 1):
        f.box((sx * (W / 2 - 0.3), G0 + H / 2, -0.3), (0.6, H, D - 0.6), WHITE)
        f.box((sx * (W / 2 - 0.25), G0 + (H + 0.4) / 2, -D / 2 + 0.2), (0.9, H + 0.4, 0.8), RED)
    f.box((0, G0 + 1.8, -D / 2 + 0.75), (W - 1.6, 3.6, 1.1), RED)
    f.box((0, G0 + 3.75, -D / 2 + 0.7), (W - 1.2, 0.3, 1.8), WOOD)
    f.box((0, G0 + H + 0.3, -0.6), (W + 1.6, 0.6, D + 2), mat((36, 40, 48), 0.5))
    f.box((0, G0 + H + 0.15, -D / 2 - 1.75), (W + 1.8, 0.3, 0.3), YELLOW)
    for k in range(6):
        f.box((-W / 2 + (k + 0.5) * W / 6, G0 + H - 1.9, -D / 2 - 1.3), (W / 6, 0.25, 3.2), RED if k % 2 == 0 else WHITE,
              tilt=(math.radians(18) * 0, 0, 0))
    f.box((0, G0 + H + 1.9, -D / 2 + 0.6), (W - 1, 2.6, 0.5), mat((36, 40, 48), 0.5))
    f.text("PIT STOP", (0, G0 + H + 1.9, -D / 2 + 0.3), 1.9, SIGNTXT, (0, -1))
    if not clean:
        for k in range(3):
            f.cyl((-W / 2 - 1.6, 0.5 + k * 0.7, -2), 1.1, 0.65, mat((30, 30, 34), 0.8), n=14)


def donate(clean=False):
    f = hub_frame(DONATE)
    DEEP, CREAM = mat((28, 32, 44), 0.5), mat((250, 240, 214), 0.5)
    if not clean:
        f.box((0, 0.05, -1.5), (17, 0.12, 12), mat((150, 30, 40), 0.9))
    f.box((0, 2.05, -4), (14, 4, 3.4), mat((110, 70, 40), 0.7))
    f.box((0, 4.4, -4), (14.6, 0.5, 4), GOLD)
    f.box((0, 5.55, 4), (14, 11, 1), DEEP)
    for s in (-1, 1):
        f.box((s * 7.4, 6.7, 4), (1.2, 13.4, 1.2), GOLD)
        f.box((s * 7.4, 5.5, -5.6), (1, 11, 1), GOLD)
    for k in range(7):
        f.box((-8 + (k + 0.5) * 16 / 7, 12.2, -0.8), (16 / 7, 0.4, 11), GOLD if k % 2 == 0 else CREAM)
    f.box((0, 14.9, 4), (16.4, 3, 0.8), DEEP)
    f.text("GOLDEN MAGNATE", (0, 14.9, 3.55), 1.6, SIGNTXT, (0, -1))
    for k in range(5):
        f.cyl((-5 + k * 2.4, 4.95 + (k % 2) * 0.3, -4), 0.7, 0.6, GOLD, n=12)


def leaderboard(clean=False):
    f = hub_frame(LEADER, flip=True)  # local +Z faces the hub centre
    LBD = mat((30, 32, 40), 0.4, 0.5)
    for s in (-1, 1):
        f.box((s * 12.1, 10.25, 0), (2.2, 20.5, 2.2), LBD)
        f.box((s * 12, 20.8, 0), (2.8, 0.6, 2.8), GOLD)
    f.box((0, 13, -0.4), (23, 12, 0.4), GOLD)
    f.box((0, 13, 0), (22, 11, 0.6), mat((12, 14, 20), 0.3))
    for k in range(5):  # rows on the screen
        f.box((0, 16.5 - k * 1.9, 0.32), (19, 1.1, 0.05), mat((60, 140, 230) if k else (255, 200, 60), 0.4, emit=1.5))
    f.box((0, 0.3, 11), (18, 0.6, 7), MARBLE)
    for x, h, c in ((0, 4.5, GOLD), (-5.5, 3, mat((206, 210, 218), 0.4, 0.6)), (5.5, 2, mat((200, 126, 72), 0.4, 0.6))):
        f.box((x, 0.6 + h / 2, 11), (5, h, 5), c)


def magnat(clean=False):
    cfg = MAGNAT
    x, z = cfg["x"], cfg["z"]
    sc = 0.85
    y = HTOP
    cyl((x, y + 0.35 * sc, z), 11 * sc, 0.7 * sc, MARBLE, n=64)
    cyl((x, y + 0.95 * sc, z), 10 * sc, 0.5 * sc, mat((40, 36, 30), 0.4, 0.6), n=64)
    annulus(x, z, 9.9 * sc, 10.2 * sc, y + 1.25 * sc, 0.2, GLOWY, n=96)
    car("lamborgini_hurakan", x, z, cfg["yaw"] + math.pi / 2 + 0.5, y=y + 1.37 * sc, color=g.col((232, 178, 50)))
    fr = Vector((-math.sin(cfg["yaw"]), -math.cos(cfg["yaw"])))
    px, pz = x + fr.x * 11.8, z + fr.y * 11.8
    pf = Frame(px, y, pz, cfg["yaw"])
    pf.box((0, 3.2, 0), (11.8, 3.2, 0.3), mat((26, 22, 16), 0.4))
    pf.text("GOLDEN MAGNAT GT", (0, 3.2, -0.2), 1.0, SIGNTXT, (0, -1))
    for s in (-1, 1):
        pf.box((s * 6.2, 2.8, 0), (0.6, 6, 0.6), GOLD)


def tony(clean=False):
    f = hub_frame(TONY)
    W, H, ZF, ZB, FT = 18, 12, -7, 6, 0.4
    WALLM = OFFWHITE
    f.box((0, 0.15, (ZF + ZB) / 2), (W, 0.5, ZB - ZF), mat((92, 96, 104), 0.6))
    if not clean:
        for k in range(9):
            f.box((-W / 2 + (k + 0.5) * W / 9, 0.15, ZF - 0.05), (W / 9, 0.4, 0.12), YELLOW if k % 2 == 0 else DARK)
    f.box((0, FT + H / 2, ZB - 0.4), (W, H, 0.8), WALLM)
    for sx in (-1, 1):
        f.box((sx * (W / 2 - 0.4), FT + H / 2, 1.6), (0.8, H, 8), WALLM)
        f.box((sx * (W / 2 - 0.45), FT + H / 2, ZF + 0.6), (0.9, H, 0.9), NAVY)
        f.box((sx * (W / 2 - 0.4), 6.2, 1.6), (0.96, 0.8, 8.16), RED)
    f.box((0, FT + H + 0.3, -0.7), (W + 1, 0.6, 13.8), NAVY)
    f.box((0, FT + H + 2.2, ZF + 0.2), (W - 1, 2.6, 0.5), NAVY)
    f.text("TONY'S GEARS", (0, FT + H + 2.2, ZF - 0.1), 1.8, SIGNTXT, (0, -1))
    cg = f.cyl((0, FT + H + 4.5, ZF + 0.2), 1.6, 0.8, GOLD, n=16)
    cg.rotation_euler = (math.pi / 2, 0, f.yaw)
    f.box((0, 7.15, 5.08), (14.8, 8.5, 0.3), mat((36, 44, 70), 0.5))
    for i in range(6):
        f.box(((4.9, 0, -4.9)[i % 3], (7.9, 4.6)[i // 3], 4.87), (4.6, 3.0, 0.2), mat((255, 248, 228), 0.5))
    f.box((0, FT + 1.6, -4.6), (9, 3.2, 1.6), NAVY)
    f.box((0, FT + 3.35, -4.6), (9.6, 0.3, 2.0), WOOD)
    if not clean:
        for sx in (-1, 1):
            for by in (1.0, 2.4, 3.8):
                f.box((sx * 7.4, FT + by, 1.3), (1.3, 0.15, 5.9), WOOD)
        for k in range(3):
            f.cyl((W / 2 + 1.8, 0.4 + k * 0.7, -4.5), 1.1, 0.65, mat((30, 30, 34), 0.8), n=14)


# ================================================================ BEFORE
def garage_before(i, cx, cz):
    yaw = 0 if cx < 0 else math.pi
    f = Frame(cx, 0, cz, yaw)
    EDGE, H = -10, 14
    deckW, deckCX = EDGE + PX, (EDGE - PX) / 2
    f.box((0, 0, 0), (PX * 2, 1, PZ * 2), mat((212, 214, 218), 0.35))
    f.box((deckCX, 0.55, 0), (deckW, 0.1, PZ * 2), mat((60, 63, 70), 0.4))
    f.box((14, 0.55, 0), (0.4, 0.1, PZ * 2 - 6), PAINT)
    # bays
    for n in range(6):
        lz = -37.5 + n * 15
        f.box((-31, 0.62, lz), (22, 0.04, 12.4), mat((80, 84, 92), 0.6))
        for s in (-1, 1):
            f.box((-31, 0.63, lz + s * 6.4), (22, 0.05, 0.3), PAINT)
        f.box((-41.6, 0.8, lz), (0.6, 0.4, 5), YELLOW)
    # shell
    f.box((-PX + 1, H / 2, 0), (2, H - 1, PZ * 2), CHAR)
    for s in (-1, 1):
        f.box((deckCX + 1, 0.5 + (H - 1) / 2, s * (PZ - 0.6)), (deckW - 2, H - 1, 0.8), CHARBRICK)
        f.box((deckCX + 1, 0.5 + 9.3, s * (PZ - 0.6)), (deckW - 8, 2.6, 1.0), DARK)
        f.box((deckCX + 1, 0.5 + 9.3, s * (PZ - 0.6)), (deckW - 8.6, 2.0, 1.2), mat((120, 170, 205), 0.1))
    f.box((deckCX, H, 0), (deckW, 1, PZ * 2), mat((238, 238, 236), 0.5))
    f.box((EDGE + 0.4, H + 0.2, 0), (1.2, 2.4, PZ * 2 + 0.4), mat((28, 30, 34), 0.5))
    f.text("FREE GARAGE", (EDGE + 1.05, H + 0.2, 0), 1.8, mat((255, 255, 255), 0.4, emit=1.0), (1, 0))
    f.box((EDGE + 1.2, H - 2.25, 0), (0.4, 2.4, 24), mat((28, 30, 34), 0.5))
    for z in (-PZ + 1, -15, 15, PZ - 1):
        f.box((EDGE - 0.8, H / 2, z), (1.2, H - 1, 1.2), mat((28, 30, 34), 0.5))
    # roller doors (raised): rails + hood + hazard stripe
    for c in range(6):
        lz = -37.5 + c * 15
        for s in (-1, 1):
            f.box((EDGE - 0.9, 6.6, lz + s * 7), (0.6, 13.2, 0.5), DARK)
        f.box((EDGE - 0.9, 12.1, lz), (1.6, 1.6, 14.4), DARK)
        for k in range(8):
            f.box((EDGE - 0.0, 11.6, lz - 7 + (k + 0.5) * 14 / 8), (0.2, 0.5, 14 / 8), YELLOW if k % 2 == 0 else DARK)
    # back-wall clutter
    back = -PX + 2
    for z in (-40, 19):
        for k in range(3):
            f.box((back + 1.4, 1.5 + k * 2, z), (1.6, 1.8, 4), mat((30, 30, 34), 0.8))
    for z in (-27, 4):
        f.box((back + 1.5, 2.0, z), (2.4, 3, 7), WOOD)
        f.box((back + 0.2, 6.5, z), (0.3, 4, 7), mat((200, 180, 140), 0.7))
    for z in (-19, 29):
        f.box((back + 1.1, 3, z), (2, 5, 4), RED)
    for z in (-12, 34):
        f.cyl((back + 1.2, 2, z), 1.1, 3, mat((40, 110, 200), 0.5), n=12)
    # lift cab
    el = (-3, 38)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box((el[0] + sx * 4.3, H / 2, el[1] + sz * 4.3), (0.6, H, 0.6), DARK)
    f.box((el[0] + 4.3, H / 2, el[1]), (0.2, H - 1.2, 8), GLASS)
    for sz in (-1, 1):
        f.box((el[0], H / 2, el[1] + sz * 4.3), (8, H - 1.2, 0.2), GLASS)
    f.box((el[0], H - 0.3, el[1]), (9.4, 0.5, 9.4), DARK)
    f.box((el[0], 0.7, el[1]), (8, 0.4, 8), DARK)
    # trap: plinth, diamond pad, yellow edges, red posts + beams, crane, magnet, lamps, sign
    t = (30, -26)
    f.box((t[0], 0.75, t[1]), (21, 0.5, 21), mat((40, 42, 48), 0.5))
    f.box((t[0], 1.2, t[1]), (18, 0.8, 18), STEEL)
    for s in (-1, 1):
        f.box((t[0], 1.3, t[1] + s * 9.05), (18.2, 0.5, 0.3), YELLOW)
        f.box((t[0] + s * 9.05, 1.3, t[1]), (0.3, 0.5, 17.8), YELLOW)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box((t[0] + sx * 9.6, 7, t[1] + sz * 9.6), (1.2, 13, 1.2), RED)
            f.box((t[0] + sx * 9.6, 14.7, t[1] + sz * 9.6), (0.8, 0.5, 0.8), GLOW)
        f.box((t[0] + sx * 9.6, 14, t[1]), (1, 1, 20.4), RED)
    f.box((t[0], 14.2, t[1]), (20.4, 1.2, 1.2), DARK)
    f.box((t[0], 12, t[1]), (0.2, 3.4, 0.2), DARK)
    f.cyl((t[0], 9.8, t[1]), 3, 1.2, mat((64, 68, 76), 0.4, 0.6), n=20)
    f.box((t[0] + 10.2, 13.2, t[1]), (0.4, 2.4, 12), DARK)
    f.text("THROW PARTS HERE", (t[0] + 10.45, 13.2, t[1]), 1.0, mat((255, 196, 40), 0.4, emit=1.0), (1, 0))
    # terminal, forecourt lamps
    f.box((30, 2.5, 40), (2.4, 4, 4), DARK)
    for s in (-1, 1):
        p = f.p(PX - 1.5, 0, s * (PZ - 3))
        lamp(p[0], p[2], yaw + math.pi, y=0.5, double=False)
    bay_cars(f, 3, i)


def plaza_before():
    pz0, pz1 = ZS + 2, ZE - 4
    nx = int(2 * PW / 12)
    sx = 2 * PW / nx
    nz = int((pz1 - pz0) / 12)
    sz = (pz1 - pz0) / nz
    S1, S2 = mat((214, 206, 192), 0.8, kind="stone"), mat((200, 192, 178), 0.8, kind="stone")
    box((0, -0.05, (pz0 + pz1) / 2), (2 * PW, 0.3, pz1 - pz0), mat((124, 118, 110), 0.9))
    for i in range(nx):
        for j in range(nz):
            cx, cz = -PW + (i + 0.5) * sx, pz0 + (j + 0.5) * sz
            under_apron = abs(cx) + sx / 2 <= APRON["half"] and cz - sz / 2 >= APRON["z1"] and cz + sz / 2 <= APRON["z2"]
            if not under_apron and (cx - HX) ** 2 + (cz - HZ) ** 2 > (HR - 9.5) ** 2:
                edge = i in (0, nx - 1)
                gap = 0 if edge else 0.25
                box((cx, 0, cz), (sx - gap, 0.4, sz - gap), SLATE if edge else (S1 if (i + j) % 2 == 0 else S2))
    for s in (-1, 1):
        box((s * PW, 0.3, (ZS + ZE) / 2 - 1), (1.2, 0.6, ZE - ZS - 6), CONCRETE)

    # hub discs + island + fountain
    def hdisc(r, top, m):
        disc(HX, HZ, r, top, 0.5, m, n=128)
    hdisc(HR, 0.32, SLATE)
    hdisc(HR - 1.5, HTOP, mat((226, 220, 206), 0.8, kind="stone"))
    hdisc(30.5, HTOP + 0.1, BRICK)
    hdisc(29, HTOP + 0.2, mat((214, 208, 196), 0.8, kind="stone"))
    hdisc(14, HTOP + 0.3, SLATE)
    IT = HTOP + 1.3
    cyl((HX, IT - 0.6, HZ), 11.5, 1.2, SLATE, n=64)
    cyl((HX, IT - 0.05, HZ), 10.9, 0.3, GRASS2, n=64)
    fountain(HX, IT, HZ)
    N = 48
    for k in range(N):
        deg = (k + 0.5) * 360 / N
        if 12 < deg % 90 < 78:
            a = math.radians(deg)
            box((HX + (HR - 0.6) * math.cos(a), 0.5, HZ + (HR - 0.6) * math.sin(a)), (1, 0.4, 2 * math.pi * (HR - 0.6) / N + 0.1),
                OFFWHITE, yaw=-a)
    shop(); donate(); leaderboard(); magnat(); tony()
    for axis in (0, 90, 180, 270):
        for d in (-9, 9):
            a = math.radians(axis + d)
            lamp(HX + (HR - 2.4) * math.cos(a), HZ + (HR - 2.4) * math.sin(a), math.pi - a, HTOP)
    for k in range(4):
        a = math.radians(45 + k * 90)
        bench(HX + 18 * math.cos(a), HZ + 18 * math.sin(a), math.atan2(math.cos(a), math.sin(a)), HTOP + 0.2)
    for gd in GARDENS:
        a = math.radians(gd["angle"])
        cyl((gd["x"], HTOP + 0.5, gd["z"]), 5.5, 1.2, STONE, n=32)
        cyl((gd["x"], HTOP + 1.05, gd["z"]), 4.9, 0.3, GRASS2, n=32)
        tree(gd["x"], gd["z"], HTOP + 1.1)
        for s in (-1, 1):
            bush(gd["x"] - s * math.sin(a) * 3, gd["z"] + s * math.cos(a) * 3, HTOP + 1.1)
        bench(gd["x"] - math.cos(a) * 7.5, gd["z"] - math.sin(a) * 7.5, math.atan2(-math.cos(a), -math.sin(a)), HTOP)
    # district sign over the north passage
    box((HX, 9, HZ + HR + 3), (34, 4, 1), RED)
    for s in (-1, 1):
        box((HX + s * 16, 4, HZ + HR + 3), (1, 8, 1), DARK)
    text("CAR HUNTERS PLAZA", (HX, 9, HZ + HR + 2.4), 2.4, mat((255, 255, 255), 0.4, emit=0.8), yaw_face=(0, -1))

    def clear(z, pad):
        return all(abs(z - rz) >= pad for rz in ROWS)
    tog = False
    for z in range(ZS + 14, ZE - 30 + 1, 22):
        if clear(z, 10):
            tog = not tog
            if tog:
                for s in (-1, 1):
                    lamp(s * (PW - 1.8), z, 0 if s < 0 else math.pi)
    # north boulevard
    z = HZ + HR + 12
    while z <= APRON["z1"] - 8:
        for s in (-1, 1):
            tree(s * 26, z)
        z += 26
    for z in (HZ + HR + 25, HZ + HR + 77):
        for s in (-1, 1):
            bench(s * 26, z, math.pi / 2 if s < 0 else -math.pi / 2)
            flower_bed(s * 37, z, 8, 5)
    # south car meet
    m1, m2 = ZS + 6, HZ - HR - 14
    z = m1 + 6
    while z <= m2:
        if clear(z, 9):
            for s in (-1, 1):
                string_pole(s * 16, z, math.pi / 2)
        z += 18
    food_truck(-36, ZS + 26, math.pi / 2)
    for p in ((36, ZS + 22), (36, ZS + 85)):
        flower_bed(p[0], p[1], 8, 5)
    for p in ((-26, ZS + 46, math.pi / 2), (26, ZS + 41, -math.pi / 2)):
        bench(*p)
    for s in (-1, 1):
        x, z = s * 31, HZ - HR - 31
        flower_bed(x, z, 10, 6)
        tree(x + s * 6, z - 7)
        tree(x + s * 6, z + 7, kind="palm")
        bush(x - s * 4, z - 7)
        bush(x - s * 4, z + 7)
        bench(x - s * 9, z, math.pi / 2 if s > 0 else -math.pi / 2)
        lamp(x - s * 10, z + 8, math.pi if s > 0 else 0, double=False)
    for i, (cx, cz) in enumerate(BASES):
        garage_before(i, cx, cz)


# ================================================================ AFTER
PLAYER_COLORS = [(226, 54, 54), (40, 130, 235), (40, 190, 110), (255, 150, 30), (150, 80, 230), (20, 185, 190),
                 (245, 200, 30), (240, 90, 170)]
PLAYER_NAMES = ["MAX_DRIFT", "NIKO77", "TURBO_KAT", "ALEX_GT", "VLAD_RS", "SPEEDY", "LUNA_V8", "FREE GARAGE"]


def plaza_floor_material():
    """light stone with a bold radial sunburst centred on the hub + concentric bands + big slab joints"""
    m = bpy.data.materials.new("PlazaRadial")
    m.use_nodes = True
    nt = m.node_tree
    N = nt.nodes
    L = nt.links
    bsdf = N.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.55
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(tc.outputs["Object"], sep.inputs[0])

    def op(o, a, b=None):
        n = N.new("ShaderNodeMath")
        n.operation = o
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                L.new(v, n.inputs[i])
        return n.outputs[0]
    dx = op("SUBTRACT", sep.outputs[0], HX)
    dy = op("SUBTRACT", sep.outputs[1], -HZ)  # Blender y of the hub = -HZ
    ang = op("ARCTAN2", dy, dx)
    dist = op("SQRT", op("ADD", op("MULTIPLY", dx, dx), op("MULTIPLY", dy, dy)))
    wedge = op("GREATER_THAN", op("SINE", op("MULTIPLY", ang, 16)), 0.0)  # 32 alternating rays
    band = op("LESS_THAN", op("MODULO", dist, 40.0), 2.2)  # 2.2-wide bands every 40
    jx = op("LESS_THAN", op("MODULO", op("ADD", sep.outputs[0], 1000), 24.0), 0.25)
    jy = op("LESS_THAN", op("MODULO", op("ADD", sep.outputs[1], 1000), 24.0), 0.25)
    joint = op("MAXIMUM", jx, jy)
    c1, c2, c3, c4 = col((240, 236, 226)), col((206, 194, 172)), col((178, 150, 112)), col((190, 184, 172))
    mix1 = N.new("ShaderNodeMix"); mix1.data_type = "RGBA"
    L.new(wedge, mix1.inputs["Factor"]); mix1.inputs["A"].default_value = c1; mix1.inputs["B"].default_value = c2
    mix2 = N.new("ShaderNodeMix"); mix2.data_type = "RGBA"
    L.new(band, mix2.inputs["Factor"]); L.new(mix1.outputs["Result"], mix2.inputs["A"]); mix2.inputs["B"].default_value = c3
    mix3 = N.new("ShaderNodeMix"); mix3.data_type = "RGBA"
    L.new(joint, mix3.inputs["Factor"]); L.new(mix2.outputs["Result"], mix3.inputs["A"]); mix3.inputs["B"].default_value = c4
    L.new(mix3.outputs["Result"], bsdf.inputs["Base Color"])
    return m


col = g.col


def arrow(x, z, dx, dz, y, s=1.0, m=None):
    yaw = math.atan2(dx, dz)
    pts = [(-0.7, -4.5), (0.7, -4.5), (0.7, 0), (2.0, 0), (0, 3.2), (-2.0, 0), (-0.7, 0)]
    out = []
    for px, pz in pts:
        px, pz = px * s, pz * s
        out.append((x + px * math.cos(yaw) + pz * math.sin(yaw), z - px * math.sin(yaw) + pz * math.cos(yaw)))
    slab(out, y, y + 0.06, m or PAINT)


def garage_after(i, cx, cz):
    yaw = 0 if cx < 0 else math.pi
    f = Frame(cx, 0, cz, yaw)
    EDGE, H = -10, 14
    pc = PLAYER_COLORS[i]
    ACC = mat(pc, 0.35)
    ACCG = mat(pc, 0.3, emit=2.5)
    deckW, deckCX = EDGE + PX, (EDGE - PX) / 2
    # forecourt: light concrete slab, lawn strip along the plot sides
    f.box((0, 0, 0), (PX * 2, 1, PZ * 2 - 4), mat((228, 226, 220), 0.6, kind="stone"))
    f.box((deckCX, 0.55, 0), (deckW, 0.1, PZ * 2 - 4), mat((150, 154, 162), 0.2))
    # driveway out to the side lane (asphalt) + white edges + out arrow
    f.box((24, 0.56, 0), (68, 0.1, 22), ASPHALT)
    for s in (-1, 1):
        f.box((24, 0.62, s * 10.6), (68, 0.03, 0.4), PAINT)
    pa = f.p(40, 0, 0)
    d = f.d(1, 0)
    arrow(pa[0], pa[2], d[0], d[1], 0.62, 1.2)
    # showroom shell: white side/back walls, thin dark mullions, full glass front, coloured canopy strip, lit sign
    f.box((-PX + 1, H / 2 + 0.5, 0), (2, H, PZ * 2 - 4), WHITE)
    for s in (-1, 1):
        f.box((deckCX + 1, H / 2 + 0.5, s * (PZ - 2.5)), (deckW - 2, H, 1.0), WHITE)
    f.box((deckCX + 2, H + 1, 0), (deckW + 4, 1.0, PZ * 2 - 3), WHITE)  # roof, 4 stud canopy overhang
    f.box((EDGE + 4.4, H + 0.9, 0), (2.0, 3.6, PZ * 2 - 2.6), ACC)  # coloured canopy strip
    f.box((EDGE + 5.45, H - 0.6, 0), (0.12, 0.4, PZ * 2 - 2.8), ACCG)  # glow line along the strip
    for s in (-1, 1):  # coloured corner pilasters
        f.box((EDGE - 0.2, H / 2 + 0.5, s * (PZ - 2.6)), (1.6, H, 1.6), ACC)
    for zc in (-45, -30, -15, 0, 15, 30, 45):
        f.box((EDGE - 0.2, H / 2 + 0.5, zc), (0.7, H, 0.6), mat((28, 30, 34), 0.4))
    for c in range(6):
        lz = -37.5 + c * 15
        f.box((EDGE - 0.2, H / 2 + 0.5, lz), (0.2, H - 0.4, 14.4), GLASS)
        for hy in (4.0, 7.5, 11.0):
            f.box((EDGE - 0.15, hy, lz), (0.3, 0.2, 14.4), mat((28, 30, 34), 0.4))
    # interior: light ceiling strips, bay lines
    for z in (-30, 0, 30):
        f.box((-31, H, z), (30, 0.2, 10), mat((255, 244, 225), 0.5, emit=4.0))
    for n in range(7):
        f.box((-31, 0.62, -45 + n * 15), (22, 0.03, 0.3), PAINT)
    # lit roof sign: dark panel, player name in glowing letters, accent frame
    f.box((-14, H + 6.5, 0), (1.2, 8, 46), mat((22, 24, 30), 0.4))
    f.box((-13.95, H + 10.7, 0), (1.3, 0.5, 46.4), ACCG)
    f.box((-13.95, H + 2.3, 0), (1.3, 0.5, 46.4), ACCG)
    f.text(PLAYER_NAMES[i], (-13.3, H + 6.5, 0), 4.6, GLOWW, (1, 0))
    for s in (-1, 1):
        f.box((-14, H + 2.0, s * 18), (0.8, 2.5, 0.8), DARK)
    # lift: slim glass tower with an accent cap
    el = (-3, 38)
    f.box((el[0], H / 2 + 0.5, el[1]), (8, H, 8), GLASS)
    f.box((el[0], H + 0.9, el[1]), (8.6, 0.8, 8.6), ACC)
    f.box((el[0], 0.7, el[1]), (8.4, 0.3, 8.4), DARK)
    # trap: clean dark platform, flush hazard ring, 4 posts + beams in the player colour, crane with magnet
    t = (30, -26)
    f.box((t[0], 0.75, t[1]), (21, 0.5, 21), mat((40, 42, 48), 0.5))
    f.box((t[0], 1.2, t[1]), (18, 0.8, 18), mat((70, 74, 82), 0.4, 0.5))
    annulus(*[f.p(t[0], 0, t[1])[k] for k in (0, 2)], 5.0, 6.0, 1.63, 0.05, YELLOW, n=48)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box((t[0] + sx * 9.6, 7.3, t[1] + sz * 9.6), (1.0, 13, 1.0), ACC)
        f.box((t[0] + sx * 9.6, 14.2, t[1]), (1.0, 1.0, 20.2), ACC)
    f.box((t[0], 14.4, t[1]), (20.2, 1.0, 1.0), mat((28, 30, 34), 0.4))
    f.box((t[0], 12.2, t[1]), (0.2, 3.4, 0.2), DARK)
    f.cyl((t[0], 10.0, t[1]), 3, 1.2, mat((64, 68, 76), 0.4, 0.6), n=24)
    # terminal pillar
    f.box((30, 2.5, 40), (2.4, 4.4, 4), WHITE)
    f.box((31.25, 3.2, 40), (0.1, 2.2, 3), ACCG)
    # lawn border between plots (the plot slab leaves 2-stud strips), low hedge at the back corners
    for s in (-1, 1):
        f.box((-50, 1.2, s * (PZ - 1)), (8, 2.4, 2), mat((72, 140, 70), 0.9, kind="grass"))
    bay_cars(f, 3, i)


def plaza_after():
    # whole paved plaza in big light stone slabs with the radial pattern
    fm = plaza_floor_material()
    z0, z1 = ZS + 16, ZE - 4
    v = [B(-PW, -0.2, z0), B(PW, -0.2, z0), B(PW, -0.2, z1), B(-PW, -0.2, z1),
         B(-PW, 0.2, z0), B(PW, 0.2, z0), B(PW, 0.2, z1), B(-PW, 0.2, z1)]
    fcs = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    g.mesh_obj(v, fcs, fm, "PlazaFloor")
    # slim stone curb along the plaza sides
    for s in (-1, 1):
        box((s * PW, 0.3, (z0 + z1) / 2), (1.0, 0.4, z1 - z0), OFFWHITE)
    # lawn border at the south end with a few trees
    for x in (-150, -100, -50, 0, 50, 100, 150):
        tree(x + rng.uniform(-6, 6), ZS + 7, s=1.1)
    # ring road round the hub, side lanes in front of the garages, north avenue to RUN START, north crossing
    RT = 0.3
    annulus(HX, HZ, 56, 68, RT + 0.02, 0.4, ASPHALT, n=160)
    for s in (-1, 1):
        box((s * 62, RT - 0.2, (ZS + 16 + 42) / 2), (12, 0.4, 42 - (ZS + 16)), ASPHALT)
    box((0, RT - 0.19, (HZ + 56 + 42) / 2), (20, 0.4, 42 - (HZ + 56)), ASPHALT)
    box((0, RT - 0.17, 32), (2 * PW, 0.4, 14), ASPHALT)
    # lane edge paint (skipped where roads meet)
    PT = RT + 0.05
    # gaps in degrees, wrapped to -180..180 (0 = +x, 90 = +z / north)
    for r, gaps in ((56.4, [(80, 100)]), (67.6, [(-30, 30), (150, 180), (-180, -150), (81, 99)])):
        for k in range(180):
            d0 = k * 2
            dm = d0 + 1
            dd = ((dm + 180) % 360) - 180
            if any(g0 <= dd <= g1 or g0 <= dm <= g1 for g0, g1 in gaps):
                continue
            annulus(HX, HZ, r - 0.2, r + 0.2, PT, 0.03, PAINT, n=2, a0=math.radians(d0), a1=math.radians(d0 + 2))
    for s in (-1, 1):
        for x in (56.4, 67.6):
            for za, zb in ((ZS + 17, HZ - 40), (HZ + 40, 25)):
                box((s * x, PT, (za + zb) / 2), (0.4, 0.04, zb - za), PAINT)
    for s in (-1, 1):
        box((s * 9.6, PT, (HZ + 68 + 25) / 2), (0.4, 0.04, 25 - (HZ + 68)), PAINT)
    for zc in range(HZ + 72, 22, 8):  # centre dashes on the avenue
        box((0, PT, zc), (0.35, 0.04, 4), PAINT)
    # direction arrows -> RUN START
    AY = RT + 0.05
    for s in (-1, 1):
        for z in range(ZS + 40, 20, 36):
            if abs(z - HZ) > 22 and all(abs(z - r) > 14 for r in ROWS):
                arrow(s * 62, z, 0, 1, AY, 1.3)
    for z in (-50, -20, 10):
        for s in (-1, 1):
            arrow(s * 4.8, z, 0, 1, AY, 1.1)
    for deg in list(range(-70, 71, 35)) + list(range(110, 251, 35)):
        a = math.radians(deg)
        x, z = HX + 62 * math.cos(a), HZ + 62 * math.sin(a)
        tx, tz = (-math.sin(a), math.cos(a)) if math.cos(a) > 0 else (math.sin(a), -math.cos(a))
        arrow(x, z, tx, tz, AY + 0.01, 1.1)
    for x in (-36, 36):
        arrow(x, 32, 0, 1, AY + 0.01, 1.2)
    # hub: clean marble disc, gold inlay rings, white curb
    disc(HX, HZ, 55.4, 0.45, 0.4, OFFWHITE, n=160)
    disc(HX, HZ, 54, HTOP + 0.1, 0.5, MARBLE, n=160)
    annulus(HX, HZ, 51.6, 52.4, HTOP + 0.13, 0.05, GOLD, n=160)
    annulus(HX, HZ, 25.5, 26.3, HTOP + 0.13, 0.05, GOLD, n=128)
    # fountain on a water basin island
    cyl((HX, HTOP + 0.4, HZ), 16, 0.6, OFFWHITE, n=96)
    cyl((HX, HTOP + 0.55, HZ), 15, 0.4, WATER, n=96)
    fountain(HX, HTOP + 0.6, HZ, fancy=True)
    # round pad under every stand
    for cfg in (SHOP, MAGNAT, DONATE, LEADER, TONY):
        a = math.radians(cfg["angle"])
        rr = 41 if cfg is not MAGNAT else 42
        px, pz = HX + rr * math.cos(a), HZ + rr * math.sin(a)
        cyl((px, HTOP + 0.2, pz), 13.2, 0.3, mat((200, 192, 178), 0.5), n=96)
        cyl((px, HTOP + 0.25, pz), 12.6, 0.3, MARBLE, n=96)
    shop(clean=True); donate(clean=True); leaderboard(clean=True); magnat(clean=True); tony(clean=True)
    # 4 lamps only, on the diagonals of the inner ring
    for k in range(4):
        a = math.radians(45 + k * 90)
        lamp(HX + 22 * math.cos(a), HZ + 22 * math.sin(a), -a, HTOP + 0.2)
    # big painted logo on the south plaza
    text("CAR HUNTERS", (0, 0.24, -262), 15, mat((214, 52, 44), 0.5), flat=True, flat_rot=math.pi, extrude=0.02)
    # lawn corners by the arch with a couple of trees
    for s in (-1, 1):
        box((s * 58, 0.25, 52), (20, 0.3, 28), GRASS2)
        tree(s * 58, 56, s=1.0)
    # cars rolling to the run start
    car("furd_mustank", -62, -20, -math.pi / 2, y=0.35)
    car("lamborgini_hurakan", 62, -230, -math.pi / 2, y=0.35)
    car("bmv_m3", 4.8, -35, -math.pi / 2, y=0.35)
    car("dodje_chalenjer", -86, -177, 0, y=0.62)
    for i, (cx, cz) in enumerate(BASES):
        garage_after(i, cx, cz)
    # a few trees behind the garages along the walls (edges only)
    for s in (-1, 1):
        for z in (-300, -128, 45):
            tree(s * 184, z, s=1.0)


# ---------------------------------------------------------------- render setup
def setup(resx, resy):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.transparent_max_bounces = 8
    sc.render.resolution_x, sc.render.resolution_y = resx, resy
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    sc.view_settings.exposure = 0.3
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.28, 0.52, 1.0, 1)
    bg.inputs[1].default_value = 0.9
    sc.world = w
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = math.radians(2.5)
    sun.color = (1.0, 0.93, 0.82)
    so = bpy.data.objects.new("sun", sun)
    # sun from the south-west, fairly high
    so.rotation_euler = (math.radians(42), 0, math.radians(-145))
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    cam.clip_end = 5000
    return sc, cam, co


def aim(co, pos_rbx, target_rbx):
    co.location = B(*pos_rbx)
    co.rotation_euler = (Vector(B(*target_rbx)) - co.location).to_track_quat("-Z", "Y").to_euler()


# ================================================================ main
rx, ry = map(int, RES.split("x"))
world()
arch()
if AFTER:
    plaza_after()
else:
    plaza_before()
sc, cam, co = setup(rx, ry)
if VIEW == "garage":
    cam.lens = 30
    aim(co, tuple(map(float, os.environ.get("CAMP", "-6,36,-121").split(","))), tuple(map(float, os.environ.get("CAMT", "-82,0,-180").split(","))))
else:
    cam.lens = float(os.environ.get("LENS", 34))
    aim(co, tuple(map(float, os.environ.get("CAMP", "70,300,-500").split(","))), tuple(map(float, os.environ.get("CAMT", "0,0,-118").split(","))))
sc.render.filepath = OUTP
bpy.ops.render.render(write_still=True)
print("rendered", OUTP)
