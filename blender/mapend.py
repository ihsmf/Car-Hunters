"""CUE HUNTERS — the end of the long table: a sealed star gate with the word SOON.
Built through build_models.py ("mapend" set). Roblox axes (helpers take Roblox x, y, z), studs. Front of every model
= +X (faces the hall), origin on the floor at the gate's centre; 68 wide (Z), 36 tall. Palette slot "Glow" becomes
Neon in the place, so the gate (cyan glow) and its portal swirl (magenta glow) are two models on one pivot.
Placement: tools/plaza_decor.py (end of the hall)."""
import math, random
import bpy, mathutils
from build_models import box, cyl, sphere, torus, lathe, rb, finish
from themes import mats, rot
from plaza import text3d

GOLD, NIGHT, STONE, MARBLE = (255, 200, 80), (20, 14, 40), (48, 36, 84), (236, 230, 248)
CY, PD = 14.0, 22.0  # portal centre height, portal diameter


def ring(d, t, c, m, normal=(1, 0, 0), seg=40):
    """Torus whose axis is the Roblox direction `normal`."""
    n = mathutils.Vector(rb(*normal)).normalized()
    q = n.to_track_quat("Z", "Y")
    bpy.ops.mesh.primitive_torus_add(major_radius=d / 2, minor_radius=t / 2, major_segments=seg, minor_segments=8,
                                     location=rb(*c), rotation=q.to_euler())
    return finish(bpy.context.object, m)


def chain(a, b, m):
    """A chain of alternating links from Roblox point a to b (both in front of the portal)."""
    a, b = mathutils.Vector(a), mathutils.Vector(b)
    d = (b - a)
    n = int(d.length / 1.05)
    u = d.normalized()
    side = u.cross(mathutils.Vector((1, 0, 0))).normalized()
    for k in range(n + 1):
        p = a + d * (k / n)
        normal = (1, 0, 0) if k % 2 == 0 else tuple(side)
        ring(1.35, 0.34, tuple(p), m, normal, 14)


def gate():
    M = mats(Night=NIGHT, Stone=STONE, Gold=GOLD, Marble=MARBLE, Glow=(110, 225, 255))
    W, H = 68.0, 36.0
    # the back wall, trimmed in gold, and the side returns that close the hall
    box((2.0, H, W), (-1.0, H / 2, 0), M["Night"], 0.2)
    for y in (0.6, H - 1.2):
        box((0.6, 0.8, W - 1), (0.2, y, 0), M["Gold"], 0.1)
    for s in (-1, 1):
        box((9.0, H, 1.4), (3.5, H / 2, s * (W / 2 - 0.7)), M["Night"], 0.2)
        box((9.2, 0.7, 0.5), (3.5, 0.5, s * (W / 2 - 1.5)), M["Gold"], 0.08)
        box((9.2, 0.7, 0.5), (3.5, H - 1.2, s * (W / 2 - 1.5)), M["Gold"], 0.08)
    box((9.0, 1.6, W), (3.5, H - 0.4, 0), M["Night"], 0.2)  # lintel
    box((0.5, 0.35, W - 2), (7.9, H - 1.4, 0), M["Glow"], 0.05)
    # stars on the wall around the portal
    rnd = random.Random(7)
    for _ in range(70):
        z, y = rnd.uniform(-32, 32), rnd.uniform(2.5, H - 3)
        if math.hypot(z, y - CY) < PD / 2 + 3 or abs(z) < 15 and y > 25:
            continue
        sphere(rnd.uniform(0.2, 0.5), (0.12, y, z), M["Glow"] if rnd.random() < 0.6 else M["Gold"], 6, 4)
    # the steps
    for i, (dx, w) in enumerate(((5.0, 44.0), (3.4, 38.0), (1.8, 32.0))):
        box((dx, 0.5, w), (dx / 2, 0.25 + 0.5 * i, 0), M["Marble"], 0.06)
        box((0.25, 0.12, w), (dx - 0.1, 0.5 + 0.5 * i, 0), M["Gold"], 0.02)
    # the portal frame: stone ring, gold rims, a cyan glow rim, gold studs
    ring(PD + 3.4, 3.0, (0.6, CY, 0), M["Stone"])
    ring(PD + 5.4, 0.7, (1.0, CY, 0), M["Gold"])
    ring(PD + 0.6, 0.6, (1.2, CY, 0), M["Gold"])
    ring(PD - 0.6, 0.35, (0.9, CY, 0), M["Glow"])
    for k in range(16):
        a = k * math.pi / 8
        sphere(0.75, (1.8, CY + math.sin(a) * (PD / 2 + 1.7), math.cos(a) * (PD / 2 + 1.7)), M["Gold"], 10, 6)
    # keystone + crest above the portal
    box((2.2, 3.4, 2.6), (1.0, CY + PD / 2 + 2.2, 0), M["Gold"], 0.2)
    # columns either side: marble shaft, gold base and capital, glowing orb
    for s in (-1, 1):
        for z in (17.5, 27.0):
            zz = s * z
            box((3.6, 1.2, 3.6), (2.0, 2.1, zz), M["Gold"], 0.15)
            lathe([(1.5, 0), (1.35, 0.6), (1.25, 22.0), (1.5, 22.6), (0.01, 22.6)], (2.0, 2.6, zz), M["Marble"], 20)
            for k in range(8):  # fluting
                a = k * math.pi / 4
                box((0.18, 21, 0.18), (2.0 + math.cos(a) * 1.3, 13.6, zz + math.sin(a) * 1.3), M["Gold"], 0.02)
            box((3.6, 1.0, 3.6), (2.0, 25.6, zz), M["Gold"], 0.15)
            sphere(1.8, (2.0, 27.2, zz), M["Glow"], 14, 10)
            ring(2.6, 0.25, (2.0, 27.2, zz), M["Gold"], (0, 1, 0), 20)
        # braziers on the steps
        zb = s * 12.5
        lathe([(0.7, 0), (0.5, 0.4), (0.4, 2.2), (1.3, 2.9), (1.6, 3.4), (0.01, 3.4)], (3.2, 1.5, zb), M["Gold"], 16)
        cyl(2.4, 1.6, (3.2, 5.5, zb), M["Glow"], d2=0.2, verts=12)
    # SOON plaque over the portal: neon letters on a dark plate with gold and glowing frames
    PY, PW = 31.0, 32.0
    box((0.8, 7.6, PW), (0.3, PY, 0), M["Night"], 0.25)
    for y in (PY - 3.9, PY + 3.9):
        box((1.0, 0.45, PW + 0.6), (0.5, y, 0), M["Gold"], 0.1)
    for z in (-PW / 2, PW / 2):
        box((1.0, 8.2, 0.45), (0.5, PY, z), M["Gold"], 0.1)
    for y in (PY - 3.25, PY + 3.25):
        box((0.3, 0.2, PW - 1.4), (0.85, y, 0), M["Glow"], 0.02)
    text3d("SOON", (1.05, PY - 0.15, 0), 7.0, M["Glow"], 0.4, 0.08)
    text3d("SOON", (0.8, PY - 0.35, 0.18), 7.0, M["Gold"], 0.3, 0.14)  # gold shadow behind the neon
    for z in (-12.6, 12.6):  # sparkle stars beside the word
        for ang in (0, 90):
            rot(box((0.4, 3.0, 0.45), (1.0, PY, z), M["Glow"], 0.05), rx=ang)
        sphere(0.9, (1.0, PY, z), M["Gold"], 10, 6)
    # chains crossing the portal, a padlock where they meet
    r = PD / 2 - 1.0
    for s in (-1, 1):
        chain((2.2, CY - r * 0.7, -s * r * 0.7), (2.2, CY + r * 0.7, s * r * 0.7), M["Gold"])
    ring(2.4, 0.6, (2.6, CY - 0.6, 0), M["Gold"], (1, 0, 0), 20)
    box((1.4, 4.0, 4.4), (2.9, CY - 3.0, 0), M["Gold"], 0.35)
    cyl(0.8, 0.3, (3.65, CY - 2.5, 0), M["Night"], axis="X", verts=16)
    box((0.3, 1.1, 0.4), (3.65, CY - 3.2, 0), M["Night"], 0.02)


def portal():
    """The swirl inside the sealed portal (magenta glow): a deep disc, spiral arms of light, rings and a core."""
    M = mats(Deep=(18, 8, 44), Violet=(90, 40, 190), Glow=(255, 90, 220), Ice=(170, 230, 255))
    cyl(PD - 0.4, 0.3, (0.15, CY, 0), M["Deep"], axis="X", verts=48)
    for d, m in ((PD - 4, "Violet"), (PD - 9, "Violet"), (PD - 14, "Violet")):
        ring(d, 0.25, (0.35, CY, 0), M[m], (1, 0, 0), 36)
    for arm in range(5):
        for k in range(22):
            t = k / 21
            a = arm * 2 * math.pi / 5 + t * 3.6
            rr = 0.9 + t * (PD / 2 - 1.8)
            sphere(0.25 + 0.5 * (1 - t), (0.45, CY + math.sin(a) * rr, math.cos(a) * rr), M["Glow"] if k % 3 else M["Ice"], 8, 5)
    sphere(2.2, (0.4, CY, 0), M["Ice"], 16, 10, (0.4, 1, 1))


def kit():
    return [("MapEndGate", gate), ("MapEndPortal", portal)]
