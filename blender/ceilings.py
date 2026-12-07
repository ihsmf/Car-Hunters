"""CUE HUNTERS unique ceilings: one per table, named after the table (Ceil_t01 ... Ceil_t75).
Frame (same slot as blender/themes.py Ceiling<Theme>): over one table x -35..35, z -40..40, the ceiling plate at
y 36..37 (the hall walls end at 36), shapes may rise above it (nothing is built over the hall) and hang down to
about y 20 at the lamp positions z -26.7 / 0 / 26.7 (keep x |x| > 4 clear below y 30 except the lamps).
Palette slot Accent is the table colour (recoloured by tools/hall.py), Glow becomes Neon."""
import math, random
import bpy
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot, leafball
from ball_parts import cone, tube, arc, leaf, gear, cloud, star_shape

CEILINGS = {}
LAMP_Z = (-26.7, 0.0, 26.7)


def ceiling(t):
    def wrap(fn):
        CEILINGS[t] = fn
        return fn
    return wrap


def plate(M, slot, beams=None, beam_slot=None, coffers=None):
    """The ceiling plate + optional beam grid and coffers (the base every ceiling sits on)."""
    box((70, 1, 80), (0, 36.5, 0), M[slot], 0)
    if beams:
        for x in (-35, -11.7, 11.7, 35):
            box((1.6, 1.4, 80), (x, 35.3, 0), M[beam_slot], 0.15)
        for z in (-40, -13.3, 13.3, 40):
            box((70, 1.4, 1.6), (0, 35.3, z), M[beam_slot], 0.15)
    if coffers:
        for x in (-23.3, 0, 23.3):
            for z in (-26.7, 0, 26.7):
                box((19, 0.3, 23), (x, 35.9, z), M[coffers], 0.1)


def rod(z, M, slot, top=36, bottom=21, x=0.0):
    cyl(0.2, top - bottom, (x, (top + bottom) / 2, z), M[slot], verts=6, bevel=0)
    cyl(1.6, 0.4, (x, top - 0.6, z), M[slot], verts=12)


# ======================= 1  Apple Orchard: apple-tree branches with hanging apples =======================
@ceiling(1)
def _():
    M = mats(Ceil=(236, 224, 196), Beam=(110, 70, 38), Bark=(95, 62, 36), Leaf=(78, 160, 70), Leaf2=(120, 190, 80),
             Apple=(215, 40, 45), Gold=(255, 200, 60), Wicker=(200, 150, 80), Glow=(255, 236, 180), Accent=(220, 60, 50))
    plate(M, "Ceil", True, "Beam")
    r = random.Random(1)
    for side in (-1, 1):  # two gnarled branches along the length, with side twigs
        main = [(side * (18 + 4 * math.sin(k * 0.7)), 33.5 - 1.2 * math.sin(k * 0.9), -40 + k * 8) for k in range(11)]
        tube(main, 0.9, 0.55, M["Bark"], 10)
        for k in range(1, 10):
            p = main[k]
            for s2 in (-1, 1):
                end = (p[0] + s2 * r.uniform(4, 8), p[1] - r.uniform(0.5, 2.5), p[2] + r.uniform(-3, 3))
                tube([p, ((p[0] + end[0]) / 2, p[1] - 0.6, (p[2] + end[2]) / 2), end], 0.42, 0.2, M["Bark"], 8)
                for j in range(2):  # leaf clusters
                    leafball(r.uniform(2.4, 3.2), (end[0] + r.uniform(-1, 1), end[1] + r.uniform(-0.6, 0.6), end[2] + r.uniform(-1, 1)),
                             M["Leaf"] if j % 2 else M["Leaf2"], k * 7 + j)
                for j in range(2):  # apples hanging on short stems
                    ax, az = end[0] + r.uniform(-1.6, 1.6), end[2] + r.uniform(-1.6, 1.6)
                    ay = end[1] - r.uniform(1.2, 2.4)
                    cyl(0.08, ay + 1.6 - ay, (ax, ay + 0.8, az), M["Bark"], verts=4, bevel=0)
                    sphere(0.95, (ax, ay, az), M["Gold"] if (k + j) % 7 == 0 else M["Apple"], 12, 8)
    for z in LAMP_Z:  # wicker basket lamps
        rod(z, M, "Bark", 36, 21)
        lathe([(1.2, 18.0), (2.2, 18.6), (2.6, 20.0), (2.3, 21.0), (0.4, 21.2)], (0, 0, z), M["Wicker"], 18)
        for k in range(4):
            torus(4.6 - k * 0.25, 0.08, (0, 18.6 + k * 0.6, z), M["Bark"])
        sphere(1.6, (0, 18.6, z), M["Glow"], 12, 8)


# ======================= 3  Candy Fair: striped circus-tent canopy with bunting =======================
@ceiling(3)
def _():
    M = mats(Ceil=(255, 240, 245), Red=(235, 50, 70), White=(255, 250, 245), Gold=(255, 200, 70), Pole=(240, 230, 210),
             Flag1=(80, 200, 255), Flag2=(255, 220, 60), Flag3=(140, 220, 90), Glow=(255, 240, 200), Accent=(255, 120, 170))
    box((70, 1, 80), (0, 45.5, 0), M["Ceil"], 0)  # high above the tent
    for side in (-1, 1):  # tent walls fill the gap down to the hall walls
        box((1, 10, 80), (side * 35, 40.5, 0), M["White"], 0)
        box((70, 10, 1), (0, 40.5, side * 40), M["White"], 0)
    n = 24  # the canopy: alternating stripes rising from the rim to the centre
    for k in range(n):
        a = k * 2 * math.pi / n
        rim = (math.cos(a) * 40, 34.5, math.sin(a) * 44)
        mid = (math.cos(a) * 20, 38.5, math.sin(a) * 22)
        top = (math.cos(a) * 1.5, 42.5, math.sin(a) * 1.5)
        tube([rim, mid, top], 2.6, 0.4, M["Red"] if k % 2 else M["White"], 6, False)
    lathe([(0.0, 42.0), (1.6, 42.0), (1.2, 44.0), (0.0, 44.5)], (0, 0, 0), M["Gold"], 16)
    cyl(0.6, 6.0, (0, 39.5, 0), M["Pole"], verts=10)
    for k in range(12):  # scalloped valance around the rim
        a = k * 2 * math.pi / 12
        sphere(5.0, (math.cos(a) * 33, 34.0, math.sin(a) * 33), M["Red"] if k % 2 else M["Gold"], 12, 6, (1, 0.35, 1))
    for g, (z0, z1) in enumerate(((-38, 38), (-30, 30))):  # bunting garlands across the length
        for side in (-1, 1):
            x = side * (12 + g * 8)
            pts = [(x, 33.5 - 3.5 * math.sin(math.pi * k / 16), z0 + (z1 - z0) * k / 16) for k in range(17)]
            tube(pts, 0.08, 0.08, M["Pole"], 4, False)
            for k in range(1, 16):
                p = pts[k]
                cone((p[0], p[1], p[2]), (0, -1, 0), 1.6, 0.8, 0.0, [M["Flag1"], M["Flag2"], M["Flag3"], M["Red"]][k % 4], 3)
    for z in LAMP_Z:  # lollipop lamps
        rod(z, M, "Gold", 36, 22.5)
        cyl(4.2, 0.9, (0, 20.8, z), M["White"], axis="Z", verts=32)
        for k in range(6):
            o = torus(3.4 - k * 0.55, 0.25, (0, 20.8, z - 0.5), M["Red"] if k % 2 else M["Flag1"], "X")
        sphere(1.4, (0, 19.0, z), M["Glow"], 12, 8)


# ======================= 36  Glacier Observatory: star dome with a brass telescope =======================
@ceiling(36)
def _():
    M = mats(Ice=(215, 240, 255), Night=(20, 30, 70), Star=(255, 250, 210), Brass=(226, 178, 84), Line=(140, 200, 255),
             Glow=(190, 235, 255), Accent=(120, 200, 255))
    lathe([(30.2, 36.6), (56, 36.6), (56, 36.0), (30.2, 36.0)], (0, 0, 0), M["Ice"], 48)  # ceiling around the dome
    lathe([(30, 36), (29, 40), (26, 44), (20, 48), (12, 51), (0, 52)], (0, 0, 0), M["Night"], 48)  # the dome
    r = random.Random(36)
    pts = []
    for k in range(160):  # stars on the inside of the dome
        th, ph = r.uniform(0, 6.28), r.uniform(0.05, 1.4)
        rr = 29 * math.cos(ph)
        p = (math.cos(th) * rr, 36 + 15.5 * math.sin(ph) - 0.6, math.sin(th) * rr)
        sphere(r.uniform(0.25, 0.6), p, M["Star"], 6, 4)
        if k < 9:
            pts.append(p)
    for a, b in zip(pts, pts[1:]):  # a constellation
        tube([a, b], 0.08, 0.08, M["Line"], 4, False)
    for k in range(12):  # brass meridian ribs of the dome
        a = k * math.pi / 6
        tube([(math.cos(a) * (30 - 0.6), 36.2, math.sin(a) * (30 - 0.6)), (math.cos(a) * 25.5, 43.5, math.sin(a) * 25.5),
              (math.cos(a) * 12, 50.5, math.sin(a) * 12), (0, 51.6, 0)], 0.3, 0.3, M["Brass"], 6, False)
    tube([(-12, 47, -6), (-4, 41, -2), (2, 37, 1)], 1.6, 1.0, M["Brass"], 16)  # the great telescope
    torus(3.6, 0.4, (2.2, 36.8, 1.1), M["Brass"])
    for side in (-1, 1):  # icicles along the rim
        for k in range(34):
            z = -38 + k * 2.3
            cone((side * 34, 36, z), (0, -1, 0), 1.2 + (k % 4) * 0.8, 0.45, 0.0, M["Ice"], 6)
    for z in LAMP_Z:  # crystal lanterns
        rod(z, M, "Brass", 36, 22)
        for k in range(6):
            a = k * math.pi / 3
            cone((math.cos(a) * 0.6, 19.5, z + math.sin(a) * 0.6), (math.cos(a) * 0.4, 1, math.sin(a) * 0.4), 3.2, 0.7, 0.0, M["Ice"], 6)
            cone((math.cos(a) * 0.6, 19.5, z + math.sin(a) * 0.6), (math.cos(a) * 0.3, -1, math.sin(a) * 0.3), 1.6, 0.6, 0.0, M["Ice"], 6)
        sphere(1.4, (0, 19.6, z), M["Glow"], 12, 8)


# ======================= 74  Galaxy Gate: a portal ring in a nebula sky =======================
@ceiling(74)
def _():
    M = mats(Space=(12, 8, 30), Neb1=(120, 50, 200), Neb2=(40, 110, 220), Neb3=(220, 60, 160), Ring=(255, 210, 120),
             Portal=(120, 230, 255), Star=(255, 255, 255), Planet=(255, 150, 80), Planet2=(120, 220, 160), Glow=(150, 240, 255), Accent=(160, 120, 255))
    box((70, 1, 80), (0, 37.5, 0), M["Space"], 0)
    r = random.Random(74)
    for k in range(26):  # nebula clouds
        sphere(r.uniform(7, 14), (r.uniform(-30, 30), 36.5 + r.uniform(0, 0.6), r.uniform(-36, 36)), [M["Neb1"], M["Neb2"], M["Neb3"]][k % 3], 14, 6, (1, 0.12, 1))
    for k in range(140):
        sphere(r.uniform(0.15, 0.45), (r.uniform(-34, 34), 35.8, r.uniform(-39, 39)), M["Star"], 6, 4)
    for d, t, y in ((30, 1.4, 35), (26, 0.5, 35.2)):  # the gate: a huge double ring around a glowing disc
        torus(d, t, (0, y, 0), M["Ring"])
    cyl(24.5, 0.3, (0, 35.6, 0), M["Portal"], verts=64)
    for k in range(16):  # runes on the ring
        a = k * 2 * math.pi / 16
        box((1.4, 0.6, 2.2), (math.cos(a) * 15, 34.2, math.sin(a) * 15), M["Glow"], 0.1)
    for k, (x, z, d, m) in enumerate(((-24, -30, 6, "Planet"), (25, 28, 4.5, "Planet2"), (-26, 24, 3, "Neb2"))):  # planets
        sphere(d, (x, 32 - d / 2, z), M[m], 20, 12)
        o = torus(d * 1.9, 0.18, (x, 32 - d / 2, z), M["Ring"])
        o.rotation_euler[0] = 0.4
    for z in LAMP_Z:  # moon lamps with rings
        rod(z, M, "Ring", 36, 22)
        sphere(3.2, (0, 20.0, z), M["Glow"], 18, 10)
        o = torus(6.2, 0.2, (0, 20.0, z), M["Ring"])
        o.rotation_euler[0] = 0.5


def kit(only=None):
    return [(f"Ceil_t{t:02d}", fn) for t, fn in sorted(CEILINGS.items()) if not only or t in only]
