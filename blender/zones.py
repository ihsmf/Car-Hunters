"""CUE HUNTERS table zones: two landmarks beside every table, named after it (Zone_tNN_L / Zone_tNN_R).
They take the floor slot of the old per-theme Hero piece (tools/hall.py): origin on the floor, the front (+X) faces
the table, footprint about 8 (X) x 12 (Z), up to about 16 tall. Palette slot Accent = the table colour, Glow -> Neon."""
import math, random
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot, leafball
from ball_parts import cone, tube, arc, leaf, gear, cloud, star_shape, eyes

ZONES = {}


def zone(t, side):
    def wrap(fn):
        ZONES[(t, side)] = fn
        return fn
    return wrap


# ======================= 1  Apple Orchard =======================
@zone(1, "L")
def _():  # cider press: oak frame, big screw, barrel, buckets of apples
    M = mats(Oak=(130, 82, 45), Dark=(80, 50, 28), Iron=(80, 80, 90), Apple=(215, 40, 45), Apple2=(120, 190, 60), Cider=(235, 170, 60), Accent=(220, 60, 50))
    box((7, 0.8, 9), (0, 0.4, 0), M["Oak"], 0.1)
    for z in (-3.2, 3.2):
        box((1.0, 9, 1.0), (0, 5.2, z), M["Oak"], 0.1)
    box((1.4, 1.2, 8.6), (0, 9.4, 0), M["Oak"], 0.12)
    lathe([(0.45, 3.6), (0.45, 9.0)], (0, 0, 0), M["Iron"], 12)
    for k in range(10):  # screw thread
        torus(1.3, 0.16, (0, 4.2 + k * 0.5, 0), M["Iron"])
    cyl(4.4, 0.6, (0, 3.6, 0), M["Oak"], verts=24)
    tube([(0, 9.8, 0), (2.8, 10.2, 0)], 0.25, 0.25, M["Iron"], 8)
    sphere(0.7, (2.9, 10.2, 0), M["Iron"], 10, 6)
    lathe([(2.0, 0.8), (2.3, 1.8), (2.2, 3.2), (2.0, 3.4), (0, 3.4)], (0, 0, 0), M["Dark"], 24)  # the press tub
    for k in range(3):
        torus(4.5, 0.12, (0, 1.2 + k * 0.9, 0), M["Iron"])
    lathe([(1.3, 0), (1.6, 1.2), (1.5, 2.4), (0, 2.4)], (2.8, 0, -3.5), M["Oak"], 16)  # cider barrel + tap
    cyl(0.2, 0.8, (4.2, 0.7, -3.5), M["Iron"], axis="X", verts=8)
    cyl(1.6, 0.2, (4.4, 0.1, -3.5), M["Cider"], verts=16)
    r = random.Random(1)
    for b, (x, z) in enumerate(((2.6, 3.2), (-2.8, 3.6))):  # buckets brimming with apples
        lathe([(1.0, 0), (1.3, 1.6), (0, 1.6)], (x, 0, z), M["Oak"], 14)
        for k in range(9):
            sphere(0.75, (x + r.uniform(-0.6, 0.6), 1.8 + r.uniform(0, 0.5), z + r.uniform(-0.6, 0.6)), M["Apple"] if k % 3 else M["Apple2"], 10, 6)


@zone(1, "R")
def _():  # apple cart: two big wheels, crates piled with apples, a scale
    M = mats(Wood=(170, 115, 65), Dark=(105, 65, 35), Iron=(70, 70, 80), Apple=(215, 40, 45), Apple2=(250, 200, 60), Leaf=(80, 160, 70), Accent=(220, 60, 50))
    box((5.2, 0.5, 9.0), (0, 2.6, 0), M["Wood"], 0.08)
    for s in (-1, 1):
        box((5.2, 1.6, 0.3), (0, 3.6, s * 4.4), M["Wood"], 0.05)
        box((0.3, 1.6, 9.0), (s * 2.5, 3.6, 0), M["Wood"], 0.05)
        torus(5.4, 0.35, (s * 2.9, 2.7, -1.5), M["Dark"], "X") if False else None
        o = torus(5.2, 0.3, (s * 2.9, 2.7, 1.0), M["Dark"])
        o.rotation_euler[1] = math.pi / 2
        for k in range(8):
            a = k * math.pi / 4
            tube([(s * 2.9, 2.7, 1.0), (s * 2.9, 2.7 + math.sin(a) * 2.5, 1.0 + math.cos(a) * 2.5)], 0.12, 0.12, M["Dark"], 6, False)
        cyl(0.9, 0.6, (s * 2.9, 2.7, 1.0), M["Iron"], axis="X", verts=12)
    for s in (-1, 1):  # handles
        tube([(s * 1.8, 3.0, -4.4), (s * 1.8, 2.0, -8.0)], 0.18, 0.15, M["Wood"], 8)
    r = random.Random(2)
    for c, (x, y, z) in enumerate(((-1.2, 3.4, -2.4), (1.2, 3.4, -2.4), (0, 3.4, 1.2), (0, 5.1, -1.0))):  # crates
        box((2.2, 1.6, 2.2), (x, y + 0.8, z), M["Wood"], 0.06)
        for k in range(8):
            sphere(0.62, (x + r.uniform(-0.6, 0.6), y + 1.85 + r.uniform(0, 0.3), z + r.uniform(-0.6, 0.6)), M["Apple"] if (c + k) % 4 else M["Apple2"], 10, 6)
    for k in range(5):
        leaf((r.uniform(-1, 1), 6.9, r.uniform(-2, 0)), (r.uniform(-1, 1), 1, r.uniform(-1, 1)), 0.9, 0.35, M["Leaf"])
    box((0.6, 3.2, 0.6), (2.0, 4.6, 3.8), M["Iron"], 0.05)  # hanging scale
    cyl(1.8, 0.3, (2.0, 5.0, 3.8), M["Iron"], verts=16)


# ======================= 3  Candy Fair =======================
@zone(3, "L")
def _():  # mini carousel with lollipop poles and candy horses
    M = mats(Base=(255, 240, 250), Red=(235, 50, 70), White=(255, 255, 255), Gold=(255, 200, 70), Pink=(255, 130, 190),
             Blue=(90, 190, 255), Mint=(140, 230, 190), Glow=(255, 240, 200), Accent=(255, 120, 170))
    cyl(10.5, 0.8, (0, 0.4, 0), M["Base"], verts=40)
    torus(10.6, 0.3, (0, 0.8, 0), M["Gold"])
    cyl(1.0, 11, (0, 6.3, 0), M["Gold"], verts=16)
    for k in range(16):  # striped cone roof
        a = k * 2 * math.pi / 16
        tube([(math.cos(a) * 5.6, 10.8, math.sin(a) * 5.6), (math.cos(a) * 0.3, 13.6, math.sin(a) * 0.3)], 1.1, 0.2, M["Red"] if k % 2 else M["White"], 6, False)
    for k in range(16):
        a = k * 2 * math.pi / 16
        sphere(0.5, (math.cos(a) * 5.4, 10.6, math.sin(a) * 5.4), M["Glow"], 8, 4)
    sphere(1.0, (0, 14.1, 0), M["Gold"], 12, 8)
    for k in range(6):  # poles with candy-horses (round bodies, heads, manes)
        a = k * math.pi / 3
        x, z = math.cos(a) * 3.6, math.sin(a) * 3.6
        cyl(0.25, 10, (x, 5.8, z), M["Gold"], verts=8)
        col = [M["Pink"], M["Blue"], M["Mint"]][k % 3]
        y = 3.0 + (k % 2) * 0.8
        sphere(2.0, (x, y, z), col, 14, 8, (1.4, 0.8, 0.7))
        sphere(0.9, (x + math.cos(a + 1.57) * 1.3, y + 0.9, z + math.sin(a + 1.57) * 1.3), col, 10, 6)
        for j in range(4):
            sphere(0.3, (x + math.cos(a + 1.57) * (0.6 - j * 0.3), y + 1.1, z + math.sin(a + 1.57) * (0.6 - j * 0.3)), M["Gold"], 6, 4)


@zone(3, "R")
def _():  # candy stall: striped awning, glass jars, giant lollipops
    M = mats(Wood=(255, 220, 230), Red=(235, 50, 70), White=(255, 255, 255), Glass=(200, 235, 255), Gold=(255, 200, 70),
             C1=(255, 90, 160), C2=(90, 200, 255), C3=(255, 220, 60), C4=(140, 230, 100), Accent=(255, 120, 170))
    box((4.0, 3.6, 10), (0, 1.8, 0), M["Wood"], 0.15)
    box((4.4, 0.4, 10.4), (0, 3.8, 0), M["Gold"], 0.08)
    for k in range(8):  # awning
        o = box((5.4, 0.25, 1.3), (0.8, 8.2, -4.55 + k * 1.3), M["Red"] if k % 2 else M["White"], 0.04)
        rot(o, rz=-18)
    for k in range(8):
        sphere(1.3, (3.3, 7.3, -4.55 + k * 1.3), M["Red"] if k % 2 else M["White"], 10, 6, (0.5, 0.8, 1))
    for s in (-1, 1):
        cyl(0.35, 8.2, (2.8, 4.1, s * 4.8), M["Gold"], verts=10)
    cols = [M["C1"], M["C2"], M["C3"], M["C4"]]
    r = random.Random(3)
    for j, z in enumerate((-3.4, -1.1, 1.2, 3.5)):  # jars of sweets
        lathe([(1.0, 4.0), (1.1, 5.8), (0.7, 6.2), (0, 6.2)], (0, 0, z), M["Glass"], 16)
        cyl(1.2, 0.3, (0, 6.3, z), cols[j], verts=16)
        for k in range(10):
            sphere(0.4, (r.uniform(-0.6, 0.6), 4.3 + r.uniform(0, 1.4), z + r.uniform(-0.6, 0.6)), cols[(j + k) % 4], 6, 4)
    for s, (z, col) in enumerate(((-6.5, M["C1"]), (6.5, M["C2"]))):  # giant lollipops beside the stall
        cyl(0.4, 9, (1.0, 4.5, z), M["White"], verts=10)
        cyl(4.2, 0.8, (1.0, 10.0, z), M["White"], axis="X", verts=32)
        for k in range(5):
            torus(3.8 - k * 0.7, 0.35, (1.45, 10.0, z), col if k % 2 else M["C3"], "X")


# ======================= 36  Glacier Observatory =======================
@zone(36, "L")
def _():  # telescope tower: stone tower, brass dome with slit, a telescope looking up
    M = mats(Stone=(200, 215, 230), Dark=(120, 135, 160), Brass=(226, 178, 84), Dome=(160, 180, 210), Snow=(250, 252, 255), Glow=(255, 235, 160), Accent=(120, 200, 255))
    lathe([(3.4, 0), (3.2, 9), (3.6, 9.4), (3.6, 10.2), (0, 10.2)], (0, 0, 0), M["Stone"], 28)
    for k in range(6):
        torus(6.6 - k * 0.05, 0.1, (0, 1.5 + k * 1.5, 0), M["Dark"])
    for y in (3, 6.5):  # glowing windows
        box((0.3, 1.8, 1.0), (3.3, y, 0), M["Glow"], 0.05)
    lathe([(3.5, 10.2), (3.3, 11.8), (2.6, 13.2), (1.4, 14.0), (0, 14.3)], (0, 0, 0), M["Dome"], 32)
    box((1.4, 3.6, 1.2), (1.6, 12.4, 0), M["Dark"], 0.1)  # the slit
    tube([(0.4, 11.5, 0), (3.2, 14.6, 0)], 0.55, 0.4, M["Brass"], 12)
    cloud((0, 14.4, 0), 2.4, M["Snow"], 6, 2)  # snow on the dome
    for k in range(14):
        a = k * 2 * math.pi / 14
        cone((math.cos(a) * 3.6, 9.4, math.sin(a) * 3.6), (0, -1, 0), 1.0 + (k % 3) * 0.5, 0.25, 0.0, M["Snow"], 6)
    for k in range(5):  # stairs around the base
        box((1.4, 0.4, 2.0), (math.cos(k * 0.5) * 4.2, 0.2 + k * 0.4, math.sin(k * 0.5) * 4.2), M["Dark"], 0.05)


@zone(36, "R")
def _():  # ice cave arch with a penguin family
    M = mats(Ice=(190, 230, 255), Deep=(120, 180, 230), Snow=(250, 252, 255), Ink=(28, 26, 38), White=(255, 255, 255),
             Beak=(255, 160, 30), Spot=(255, 255, 255), Glow=(170, 240, 255), Accent=(120, 200, 255))
    for k in range(13):  # the arch from chunky ice blocks
        a = math.pi * k / 12
        o = box((3.4, 2.6, 2.6), (0, 1.3 + math.sin(a) * 7.5, math.cos(a) * 5.0), M["Ice"] if k % 2 else M["Deep"], 0.4)
        rot(o, rx=math.degrees(a) - 90)
    for k in range(9):
        a = math.pi * (k + 0.5) / 9
        cone((0.3, 1.3 + math.sin(a) * 6.0, math.cos(a) * 3.8), (0, -1, 0), 1.0 + (k % 3) * 0.6, 0.3, 0.0, M["Glow"], 6)
    cloud((0, 9.4, 0), 3.0, M["Snow"], 7, 3)
    for j, (z, s) in enumerate(((-6.0, 1.0), (-4.2, 0.6), (6.2, 0.75))):  # penguins: body, belly, head, beak, eyes, flippers
        x = 2.0
        sphere(2.2 * s, (x, 1.3 * s, z), M["Ink"], 16, 10, (1, 1.3, 1))
        sphere(1.6 * s, (x + 0.35 * s, 1.2 * s, z), M["White"], 14, 8, (0.7, 1.2, 1))
        sphere(1.4 * s, (x, 2.9 * s, z), M["Ink"], 14, 8)
        cone((x + 0.6 * s, 2.8 * s, z), (1, -0.15, 0), 0.6 * s, 0.25 * s, 0.0, M["Beak"], 8)
        M["Spot"] = M["White"]
        eyes((x + 0.6 * s, 3.1 * s, z), (1, 0, 0), 0.32 * s, M, 0.55 * s)
        for sz in (-1, 1):
            leaf((x, 1.8 * s, z + sz * 0.9 * s), (0, -0.5, sz), 1.2 * s, 0.45 * s, M["Ink"])
        sphere(0.5 * s, (x + 0.4 * s, 0.1, z - 0.4 * s), M["Beak"], 8, 4, (1.4, 0.4, 0.8))
        sphere(0.5 * s, (x + 0.4 * s, 0.1, z + 0.4 * s), M["Beak"], 8, 4, (1.4, 0.4, 0.8))


# ======================= 74  Galaxy Gate =======================
@zone(74, "L")
def _():  # rocket on its launch pad
    M = mats(Hull=(240, 240, 250), Red=(230, 50, 60), Metal=(150, 155, 170), Window=(120, 220, 255), Dark=(50, 50, 65), Glow=(255, 160, 60), Accent=(160, 120, 255))
    cyl(8, 0.6, (0, 0.3, 0), M["Dark"], verts=8)
    for k in range(4):
        a = k * math.pi / 2 + 0.785
        box((0.4, 12, 0.4), (math.cos(a) * 3.4, 6.6, math.sin(a) * 3.4), M["Metal"], 0.04)
    lathe([(1.5, 2.0), (1.8, 3.0), (1.9, 8.5), (1.6, 10.5), (1.0, 12.2), (0.3, 13.4), (0, 13.6)], (0, 0, 0), M["Hull"], 32)
    for y in (4.0, 8.0):
        torus(3.85, 0.18, (0, y, 0), M["Red"])
    for k in range(4):  # fins
        a = k * math.pi / 2
        o = box((0.25, 3.0, 2.2), (math.cos(a) * 2.2, 3.2, math.sin(a) * 2.2), M["Red"], 0.05)
        rot(o, ry=-math.degrees(a))
    cyl(1.4, 0.3, (1.85, 9.0, 0), M["Window"], axis="X", verts=20)
    torus(1.5, 0.12, (1.95, 9.0, 0), M["Metal"], "X")
    cone((0, 2.0, 0), (0, -1, 0), 1.6, 1.1, 0.5, M["Dark"], 16)
    for k in range(6):  # exhaust glow
        cone((0, 0.6, 0), (math.cos(k) * 0.3, -1, math.sin(k) * 0.3), 1.2, 0.5, 0.0, M["Glow"], 8)


@zone(74, "R")
def _():  # deep-space radar dish with blinking lights
    M = mats(Dish=(225, 230, 240), Metal=(140, 145, 160), Dark=(55, 55, 70), Glow=(120, 255, 200), Red=(255, 70, 70), Accent=(160, 120, 255))
    box((5, 1.2, 5), (0, 0.6, 0), M["Dark"], 0.1)
    for k in range(4):
        a = k * math.pi / 2 + 0.785
        tube([(math.cos(a) * 2.0, 1.2, math.sin(a) * 2.0), (0, 6.0, 0)], 0.25, 0.25, M["Metal"], 8)
    sphere(1.6, (0, 6.2, 0), M["Metal"], 14, 8)
    lathe([(0.0, 0.0), (2.0, 0.3), (4.0, 1.2), (5.5, 2.6), (5.6, 2.8), (0.0, 0.3)], (0, 0, 0), M["Dish"], 40)  # the dish, tilted up toward the table
    import bpy
    o = bpy.context.object
    o.location = (0.6, 0, 6.6)
    o.rotation_euler = (0, -0.6, 0)
    tube([(0.6, 6.6, 0), (3.2, 11.0, 0)], 0.15, 0.15, M["Metal"], 6)
    sphere(0.8, (3.3, 11.2, 0), M["Red"], 10, 6)
    for k in range(10):  # status lights along the base
        sphere(0.35, (2.6, 0.9, -2.2 + k * 0.5), M["Glow"] if k % 3 else M["Red"], 6, 4)


def kit(only=None):
    out = []
    for (t, side), fn in sorted(ZONES.items()):
        if not only or t in only:
            out.append((f"Zone_t{t:02d}_{side}", fn))
    return out
