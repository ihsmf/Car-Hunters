"""Hand-written recipes of the CUE HUNTERS prize balls v4: 4 balls per table, every one with its own signature.
RECIPES[table] = [(name, surface, colours, build), ...]
    surface: a key of ball_surfaces.SURFACES        colours: palette slot overrides {"Body": (r, g, b), ...}
    build(M): adds the ball's parts (blender/ball_parts.py); the number disc and the tier gold are added by balls.py
    disc: optional placement of the number disc ("front" default, "side", "top", "none")"""
import math
from build_models import box, cyl, sphere, torus, lathe
import bpy
from ball_parts import cone, tube, arc, on_sphere, eyes, leaf, gear, cloud, bubbles, stars, star_shape, ribbon

RECIPES = {}


def recipe(table, name, surface="smooth", colors=None, disc="front"):
    def wrap(fn):
        RECIPES.setdefault(table, []).append(dict(name=name, surface=surface, colors=colors or {}, build=fn, disc=disc))
        return fn
    return wrap


# ======================= 1  Apple Orchard =======================
@recipe(1, "Wormy Apple", "apple", {"Body": (215, 35, 45), "Band": (255, 240, 205), "Accent": (90, 55, 30), "Glow": (255, 150, 180)})
def _(M):
    tube([(0, 0.36, 0), (0.02, 0.5, 0), (0.07, 0.6, 0.02)], 0.03, 0.022, M["Accent"])
    leaf((0.04, 0.52, 0), (0.9, 0.35, -0.2), 0.34, 0.16, M["Green"])
    # the bite on the right: pale flesh with tooth marks, a worm peeking out of it
    sphere(0.42, (0.42, 0.02, -0.12), M["Band"], 20, 12, (0.45, 1, 1))
    for k in range(5):
        a = -0.9 + k * 0.45
        sphere(0.09, (0.46, 0.02 + math.sin(a) * 0.19, -0.12 + math.cos(a) * 0.19), M["Body"], 8, 6)
    tube([(0.5, 0.05, -0.12), (0.62, 0.14, -0.15), (0.66, 0.28, -0.2), (0.62, 0.38, -0.27)], 0.06, 0.055, M["Glow"])
    eyes((0.6, 0.4, -0.32), (0, 0.2, -1), 0.06, M)
    sphere(0.06, (0.55, 0.36, -0.33), M["Glow"], 8, 6)


@recipe(1, "Leaf Crown", "apple", {"Body": (255, 200, 50), "Band": (255, 235, 150), "Accent": (110, 70, 30), "Glow": (255, 230, 120)})
def _(M):
    for k in range(9):  # a crown of leaves around the stem
        a = k * 2 * math.pi / 9
        leaf((math.cos(a) * 0.12, 0.4, math.sin(a) * 0.12), (math.cos(a), 1.1, math.sin(a)), 0.32, 0.13, M["Green"])
    tube([(0, 0.38, 0), (0, 0.56, 0), (0.05, 0.64, 0)], 0.035, 0.025, M["Accent"])
    tube([(0.0, 0.6, 0), (0.12, 0.66, -0.05), (0.2, 0.62, -0.1)], 0.012, 0.012, M["Trim"], joints=False)  # gold chain
    sphere(0.12, (0.22, 0.56, -0.12), M["Trim"], 14, 8)  # a tiny golden apple charm


@recipe(1, "Caramel Apple", "apple", {"Body": (120, 200, 60), "Band": (200, 120, 40), "Accent": (225, 190, 140), "Glow": (255, 235, 200)})
def _(M):
    cyl(0.07, 0.65, (0, 0.62, 0), M["Accent"], verts=10)  # the wooden stick
    lathe([(0.0, 0.42), (0.3, 0.4), (0.47, 0.25), (0.52, 0.06), (0.5, 0.0), (0.0, 0.0)], (0, 0.0, 0), M["Band"], 40)
    for k in range(11):  # caramel drips
        a = k * 2 * math.pi / 11
        tube([(math.cos(a) * 0.5, 0.04, math.sin(a) * 0.5), (math.cos(a) * 0.5, -0.06 - (k % 3) * 0.05, math.sin(a) * 0.5)], 0.05, 0.04, M["Band"])
    for k in range(26):  # crushed nuts
        th, ph = k * 2.399963, 0.25 + (k % 5) * 0.2
        sphere(0.04, on_sphere(th, ph, 0.47 if ph < 1 else 0.4), M["Glow"], 6, 4)


@recipe(1, "Harvest Basket", "apple", {"Body": (230, 60, 60), "Band": (190, 140, 80), "Accent": (120, 80, 40), "Glow": (255, 230, 150)})
def _(M):
    for k in range(5):  # woven basket around the bottom half
        y = -0.42 + k * 0.08
        torus(2 * math.sqrt(max(0.01, 0.27 - y * y)) + 0.05, 0.035, (0, y, 0), M["Band"] if k % 2 else M["Accent"])
    for k in range(16):
        a = k * 2 * math.pi / 16
        tube([(math.cos(a) * 0.36, -0.46, math.sin(a) * 0.36), (math.cos(a) * 0.53, -0.08, math.sin(a) * 0.53)], 0.02, 0.02, M["Band"], 6)
    tube(arc((0, 0.0, 0), 0.58, 0, math.pi, 14, "XY"), 0.03, 0.03, M["Band"])  # handle over the top
    for s in (-1, 1):  # a little ladder leaning on the side
        tube([(0.62 + 0.0, -0.45, s * 0.08 - 0.05), (0.42, 0.42, s * 0.08 - 0.05)], 0.015, 0.015, M["Accent"], 6)
    for k in range(5):
        t = 0.1 + k * 0.18
        x, y = 0.62 - 0.2 * t, -0.45 + 0.87 * t
        cyl(0.03, 0.16, (x, y, -0.05), M["Accent"], axis="Z", verts=6)


# ======================= 3  Candy Fair =======================
@recipe(3, "Gumball Dome", "smooth", {"Body": (235, 45, 60), "Band": (255, 255, 255), "Accent": (200, 160, 60), "Glow": (255, 230, 90)})
def _(M):
    import random
    r = random.Random(11)
    cols = [M["Glow"], M["Green"], M["Band"], M["Blue"], M["Pink"]]
    for k in range(70):  # the gumballs packed into the glass dome on top
        th, ph = k * 2.399963, math.asin(0.1 + 0.88 * (k + 0.5) / 70)
        sphere(0.11, on_sphere(th, ph, 0.47), cols[k % 5], 10, 6)
    torus(1.04, 0.05, (0, 0.04, 0), M["Accent"])  # the brass rim of the dome
    cyl(0.18, 0.05, (0, -0.15, -0.5), M["Accent"], axis="Z", verts=16)  # coin slot plate + crank
    box((0.08, 0.02, 0.03), (0, -0.15, -0.53), M["Ink"], 0)
    cyl(0.04, 0.12, (0.0, -0.3, -0.52), M["Accent"], axis="Z", verts=8)
    sphere(0.08, (0.0, -0.3, -0.59), M["Glow"], 10, 6)
    sphere(0.12, (0, 0.52, 0), M["Accent"], 12, 8)


@recipe(3, "Cotton Cloud", "smooth", {"Body": (255, 150, 210), "Band": (255, 200, 235), "Accent": (240, 230, 210), "Glow": (180, 230, 255)})
def _(M):
    cone((0, -0.45, 0), (0, -1, 0), 0.5, 0.2, 0.03, M["Accent"], 16)  # the paper cone below
    for k in range(4):
        torus(0.35 - k * 0.07, 0.018, (0, -0.55 - k * 0.1, 0), M["Glow"])
    import random
    r = random.Random(4)
    for k in range(22):  # fluffy candy floss puffs around the top
        th, ph = r.uniform(0, 6.28), r.uniform(-0.2, 1.4)
        sphere(r.uniform(0.18, 0.3), on_sphere(th, ph, 0.47), M["Band"] if k % 3 else M["Glow"], 12, 8)


@recipe(3, "Peppermint", "swirl", {"Body": (230, 30, 50), "Spot": (255, 255, 255), "Band": (255, 255, 255), "Glow": (120, 220, 255)}, disc="side")
def _(M):
    for s in (-1, 1):  # clear wrapper twists on both sides
        cone((s * 0.48, 0, 0), (s, 0, 0), 0.18, 0.12, 0.04, M["Glow"], 14)
        for k in range(7):
            a = k * 2 * math.pi / 7
            cone((s * 0.64, 0, 0), (s, math.cos(a) * 0.8, math.sin(a) * 0.8), 0.22, 0.06, 0.0, M["Glow"], 4)


@recipe(3, "Ferris Wheel", "smooth", {"Body": (255, 230, 80), "Band": (255, 90, 160), "Accent": (90, 200, 255), "Glow": (255, 255, 200)})
def _(M):
    o = torus(1.5, 0.04, (0, 0, 0), M["Band"])
    o.rotation_euler[0] = math.pi / 2
    for k in range(10):  # spokes + cabins
        a = k * 2 * math.pi / 10
        tube([(math.cos(a) * 0.5, math.sin(a) * 0.5, 0), (math.cos(a) * 0.75, math.sin(a) * 0.75, 0)], 0.012, 0.012, M["Band"], 6, False)
        box((0.12, 0.1, 0.1), (math.cos(a) * 0.78, math.sin(a) * 0.78 - 0.05, 0), [M["Accent"], M["Pink"], M["Green"], M["Glow"]][k % 4], 0.02)
        sphere(0.04, (math.cos(a) * 0.75, math.sin(a) * 0.75, -0.03), M["Glow"], 6, 4)
    for s in (-1, 1):  # the stand
        tube([(s * 0.1, -0.1, 0.1), (s * 0.55, -0.85, 0.1)], 0.03, 0.03, M["Accent"], 8)


# ======================= 4  Coral Nursery =======================
@recipe(4, "Clownfish Home", "smooth", {"Body": (190, 80, 240), "Band": (255, 255, 255), "Accent": (255, 120, 20), "Glow": (255, 120, 200)})
def _(M):
    for k in range(30):  # anemone tentacles waving on top
        th, ph = k * 2.399963, 0.6 + (k % 6) * 0.15
        p = on_sphere(th, ph, 0.46)
        tube([p, (p[0] * 1.3, p[1] + 0.12, p[2] * 1.3), (p[0] * 1.45 + 0.03, p[1] + 0.25, p[2] * 1.45)], 0.035, 0.02, M["Glow"], 6)
    # a clownfish peeking out in front
    sphere(0.3, (0.14, 0.42, -0.36), M["Accent"], 16, 10, (1.3, 0.85, 0.7))
    for x in (0.05, 0.2):
        torus(0.24, 0.025, (x, 0.42, -0.36), M["Band"], "X")
    cone((0.32, 0.42, -0.36), (1, 0, 0), 0.12, 0.1, 0.02, M["Accent"], 8)
    eyes((0.02, 0.45, -0.46), (0, 0, -1), 0.06, M)


@recipe(4, "Brain Coral", "smooth", {"Body": (255, 150, 120), "Band": (255, 200, 170), "Accent": (200, 70, 60), "Glow": (255, 230, 120)})
def _(M):
    for k in range(12):  # maze-like ridges
        o = torus(1.0, 0.04, (0, 0, 0), M["Band"], "X")
        o.rotation_euler = (k * 0.5, k * 1.3, k * 0.27)
    star_shape((0.25, 0.38, -0.35), (0.4, 0.4, -1), 0.14, 0.06, 0.03, M["Glow"])


@recipe(4, "Pearl Crown", "smooth", {"Body": (250, 246, 238), "Band": (255, 170, 190), "Accent": (190, 120, 160), "Glow": (255, 255, 255)})
def _(M):
    for k in range(13):  # a tiara of pearls growing taller to the front
        a = k * 2 * math.pi / 13
        h = 0.1 + 0.12 * (1 + math.cos(a + math.pi / 2)) / 2
        p = (math.cos(a) * 0.3, 0.42, math.sin(a) * 0.3)
        tube([p, (p[0] * 1.1, p[1] + h, p[2] * 1.1)], 0.02, 0.02, M["Trim"], 6, False)
        sphere(0.1, (p[0] * 1.1, p[1] + h + 0.04, p[2] * 1.1), M["Glow"], 12, 8)
    torus(0.64, 0.03, (0, 0.42, 0), M["Trim"])
    # a pink scallop shell on the side: ribbed fan + hinge
    hinge = (0.46, -0.2, -0.18)
    for k in range(9):
        a = -1.0 + k * 0.25
        cone(hinge, (math.sin(a) * 0.4 + 0.3, math.cos(a), -0.35), 0.42, 0.05, 0.03, M["Band"], 8)
    box((0.12, 0.08, 0.1), hinge, M["Accent"], 0.02)
    sphere(0.08, (0.55, 0.15, -0.4), M["Glow"], 10, 6)


@recipe(4, "Seahorse Guard", "dotted", {"Body": (60, 200, 210), "Band": (255, 255, 255), "Accent": (255, 170, 60), "Glow": (160, 240, 255)})
def _(M):
    pts = [(0.55, 0.5, -0.1), (0.62, 0.3, -0.12), (0.62, 0.1, -0.12), (0.56, -0.1, -0.1), (0.48, -0.25, -0.1), (0.52, -0.38, -0.1), (0.62, -0.4, -0.1)]
    tube(pts, 0.1, 0.03, M["Accent"], 10)  # the seahorse body curled along the side
    sphere(0.18, (0.52, 0.58, -0.1), M["Accent"], 12, 8)
    cone((0.44, 0.6, -0.1), (-1, -0.1, 0), 0.14, 0.04, 0.03, M["Accent"], 8)
    for k in range(5):
        cone((0.62, 0.45 - k * 0.15, -0.1), (1, 0.2, 0), 0.08, 0.03, 0.0, M["Glow"], 4)
    eyes((0.5, 0.64, -0.2), (-0.3, 0, -1), 0.045, M, 0.1)
    bubbles((-0.3, 0.45, -0.3), 0.08, 5, M["Glow"])


# ======================= 36  Glacier Observatory =======================
@recipe(36, "Star Dome", "smooth", {"Body": (215, 240, 255), "Band": (150, 160, 190), "Accent": (60, 70, 110), "Glow": (255, 240, 160)})
def _(M):
    lathe([(0.0, 0.1), (0.5, 0.1), (0.5, 0.2), (0.45, 0.33), (0.32, 0.45), (0.0, 0.52)], (0, 0, 0), M["Band"], 40)  # dome
    box((0.12, 0.42, 0.02), (0, 0.32, -0.42), M["Ink"], 0)  # the open slit
    tube([(0, 0.25, -0.15), (0.05, 0.55, -0.5)], 0.07, 0.05, M["Accent"], 12)  # the telescope poking out
    torus(0.12, 0.03, (0.055, 0.57, -0.52), M["Trim"], "X")
    stars((0, 0.75, -0.1), 0.3, 9, M["Glow"], 0.06)


@recipe(36, "Mammoth Tusks", "smooth", {"Body": (170, 120, 90), "Band": (245, 240, 225), "Accent": (110, 70, 50), "Glow": (200, 240, 255)})
def _(M):
    import random
    r = random.Random(2)
    for k in range(60):  # shaggy fur tufts
        th, ph = r.uniform(0, 6.28), r.uniform(-1.2, 1.3)
        p = on_sphere(th, ph, 0.48)
        cone(p, (p[0], p[1] - 0.2, p[2]), 0.16, 0.05, 0.0, M["Accent"], 4)
    for s in (-1, 1):  # two ivory tusks curling forward and up from below the number
        tube([(s * 0.12, -0.28, -0.4), (s * 0.18, -0.44, -0.58), (s * 0.26, -0.38, -0.75), (s * 0.3, -0.18, -0.8)], 0.06, 0.02, M["Band"], 14)
    for s in (-1, 1):  # little ears
        sphere(0.26, (s * 0.46, 0.2, 0.05), M["Accent"], 12, 8, (0.35, 1, 0.8))
    cloud((0, 0.48, 0), 0.25, M["Glow"], 6, 7)  # a snow cap


@recipe(36, "Aurora Ribbon", "starglass", {"Body": (25, 40, 90), "Band": (90, 255, 200), "Accent": (160, 90, 255), "Glow": (255, 255, 255)})
def _(M):
    for j, (m, ph, r0) in enumerate(((M["Band"], 0.0, 0.6), (M["Accent"], 0.9, 0.66), (M["Band"], 1.8, 0.72))):
        pts = [(math.cos(a) * r0, 0.14 * math.sin(a * 3 + ph) + 0.12 * j - 0.08, math.sin(a) * r0) for a in [k * 2 * math.pi / 48 for k in range(49)]]
        tube(pts, 0.035 - j * 0.006, 0.035 - j * 0.006, m, 8, False)
    for k in range(5):
        star_shape(on_sphere(k * 1.25 + 0.3, 0.55, 0.62), (0, 0, -1), 0.06, 0.025, 0.015, M["Glow"])


@recipe(36, "Penguin Rider", "facets", {"Body": (140, 210, 255), "Band": (255, 255, 255), "Accent": (255, 160, 30), "Glow": (230, 40, 60)})
def _(M):
    sphere(0.4, (0, 0.62, 0), M["Ink"], 16, 10, (1, 1.25, 1))  # the penguin sitting on top
    sphere(0.28, (0, 0.6, -0.08), M["Band"], 14, 8, (1, 1.2, 0.7))
    sphere(0.26, (0, 0.92, 0), M["Ink"], 14, 8)
    eyes((0, 0.96, -0.12), (0, 0, -1), 0.06, M, 0.11)
    cone((0, 0.9, -0.12), (0, -0.2, -1), 0.1, 0.04, 0.0, M["Accent"], 8)
    for s in (-1, 1):
        leaf((s * 0.18, 0.66, 0), (s, -0.6, 0), 0.22, 0.08, M["Ink"])
        sphere(0.1, (s * 0.08, 0.42, -0.12), M["Accent"], 8, 6, (1, 0.5, 1.3))
    torus(0.3, 0.06, (0, 0.8, 0), M["Glow"])  # a red scarf
    tube([(0.1, 0.8, -0.14), (0.16, 0.68, -0.2), (0.2, 0.58, -0.2)], 0.035, 0.03, M["Glow"], 8)


# ======================= 55  Chronometer Vault =======================
@recipe(55, "Pocket Watch", "smooth", {"Body": (230, 200, 120), "Band": (250, 245, 230), "Accent": (60, 40, 30), "Glow": (255, 230, 150)}, disc="none")
def _(M):
    cyl(0.84, 0.06, (0, 0, -0.47), M["Band"], axis="Z", verts=48)  # the dial
    torus(0.88, 0.05, (0, 0, -0.5), M["Trim"], "X").rotation_euler[0] = math.pi / 2
    for k in range(12):
        a = k * math.pi / 6
        box((0.025, 0.07 if k % 3 == 0 else 0.04, 0.02), (math.sin(a) * 0.34, math.cos(a) * 0.34, -0.51), M["Accent"], 0).rotation_euler[1] = a
    box((0.025, 0.24, 0.02), (0, 0.1, -0.52), M["Accent"], 0)
    o = box((0.025, 0.18, 0.02), (0.07, -0.04, -0.52), M["Accent"], 0)
    o.rotation_euler[1] = -2.2
    sphere(0.05, (0, 0, -0.53), M["Trim"], 8, 6)
    cyl(0.12, 0.12, (0, 0.55, 0), M["Trim"], verts=16)  # crown + bow
    torus(0.26, 0.04, (0, 0.68, 0), M["Trim"], "X")
    tube([(0.1, 0.7, 0), (0.3, 0.62, -0.1), (0.45, 0.45, -0.2), (0.55, 0.2, -0.25)], 0.02, 0.02, M["Trim"], 6)  # chain


@recipe(55, "Vault Door", "smooth", {"Body": (120, 125, 140), "Band": (190, 195, 210), "Accent": (60, 60, 75), "Glow": (255, 210, 90)}, disc="none")
def _(M):
    cyl(0.78, 0.1, (0, 0, -0.46), M["Band"], axis="Z", verts=48)
    for k in range(12):  # bolts
        a = k * math.pi / 6
        sphere(0.06, (math.cos(a) * 0.34, math.sin(a) * 0.34, -0.52), M["Trim"], 8, 6)
    for k in range(4):  # spoke handle
        a = k * math.pi / 4
        o = box((0.5, 0.04, 0.04), (0, 0, -0.56), M["Accent"], 0.01)
        o.rotation_euler[1] = a
    sphere(0.12, (0, 0, -0.56), M["Glow"], 12, 8)
    for y in (-0.3, 0.3):
        torus(2 * math.sqrt(0.25 - y * y) + 0.04, 0.04, (0, y, 0), M["Accent"])


@recipe(55, "Hourglass Cage", "smooth", {"Body": (60, 160, 200), "Band": (240, 210, 140), "Accent": (100, 70, 40), "Glow": (255, 230, 160)})
def _(M):
    for k in range(10):  # brass cage bars
        a = k * 2 * math.pi / 10
        pts = [(math.cos(a) * math.cos(p) * 0.56, math.sin(p) * 0.56, math.sin(a) * math.cos(p) * 0.56) for p in [-1.35 + i * 0.27 for i in range(11)]]
        tube(pts, 0.018, 0.018, M["Trim"], 6, False)
    for y in (-0.3, 0.3):
        torus(2 * math.sqrt(0.31 - y * y), 0.025, (0, y, 0), M["Trim"])
    # an hourglass on top
    cyl(0.32, 0.05, (0, 0.58, 0), M["Accent"], verts=16)
    cyl(0.32, 0.05, (0, 0.98, 0), M["Accent"], verts=16)
    lathe([(0.13, 0.6), (0.12, 0.7), (0.03, 0.78), (0.12, 0.86), (0.13, 0.96)], (0, 0, 0), M["Glow"], 20)
    for s in (-1, 1):
        cyl(0.03, 0.4, (s * 0.15, 0.78, 0), M["Accent"], verts=6)


@recipe(55, "Gear Heart", "smooth", {"Body": (190, 90, 60), "Band": (230, 180, 80), "Accent": (90, 60, 40), "Glow": (255, 120, 60)}, disc="side")
def _(M):
    gear((0.0, 0.18, -0.48), 0.42, 12, 0.07, M["Trim"], "Z")
    gear((0.26, -0.12, -0.42), 0.3, 10, 0.06, M["Band"], "Z")
    gear((-0.25, -0.15, -0.42), 0.24, 8, 0.06, M["Trim"], "Z")
    gear((0.0, 0.5, 0.0), 0.36, 12, 0.06, M["Band"], "Y")
    for k in range(3):  # springs
        torus(0.1, 0.02, (0.42, 0.25 - k * 0.05, -0.15), M["Trim"])
    sphere(0.14, (0, 0.18, -0.55), M["Glow"], 12, 8)


# ======================= 74  Galaxy Gate =======================
@recipe(74, "Star Portal", "starglass", {"Body": (40, 20, 90), "Band": (120, 240, 255), "Accent": (255, 120, 230), "Glow": (255, 255, 255)})
def _(M):
    o = torus(1.6, 0.08, (0, 0.05, 0.1), M["Band"])
    o.rotation_euler[0] = math.pi / 2 - 0.25
    o = torus(1.75, 0.03, (0, 0.05, 0.1), M["Accent"])
    o.rotation_euler[0] = math.pi / 2 - 0.25
    for k in range(16):  # sparks around the gate
        a = k * 2 * math.pi / 16
        sphere(0.06, (math.cos(a) * 0.86, math.sin(a) * 0.86 + 0.05, 0.1 + math.sin(a) * 0.2), M["Glow"], 6, 4)
    stars((0, 0, 0), 0.75, 14, M["Glow"], 0.05)


@recipe(74, "Black Hole", "smooth", {"Body": (15, 10, 25), "Band": (255, 160, 60), "Accent": (255, 80, 40), "Glow": (255, 240, 200)})
def _(M):
    for k, (d, m) in enumerate(((1.25, M["Glow"]), (1.45, M["Band"]), (1.7, M["Accent"]), (1.95, M["Band"]))):
        o = torus(d, 0.05 - k * 0.006, (0, 0, 0), m)
        o.scale = (1, 1, 0.22)
        o.rotation_euler[0] = 0.25
    o = torus(1.1, 0.04, (0, 0, 0), M["Glow"])
    o.rotation_euler[0] = math.pi / 2 - 0.2


@recipe(74, "Comet Rider", "cracked", {"Body": (60, 160, 255), "Band": (200, 240, 255), "Accent": (120, 90, 255), "Glow": (220, 250, 255)})
def _(M):
    for k in range(14):  # the tail streaming behind
        t = k / 13
        sphere(0.42 * (1 - t) + 0.05, (0.15 * math.sin(t * 3), 0.1 * t, 0.45 + t * 1.3), M["Glow"] if k % 2 else M["Band"], 10, 6)
    for k in range(8):  # ice spikes at the front
        a = k * math.pi / 4
        cone((math.cos(a) * 0.3, math.sin(a) * 0.3, -0.38), (math.cos(a) * 0.4, math.sin(a) * 0.4, -1), 0.2, 0.05, 0.0, M["Band"], 6)


@recipe(74, "Constellation Crown", "starglass", {"Body": (80, 40, 160), "Band": (255, 220, 120), "Accent": (140, 220, 255), "Glow": (255, 255, 255)})
def _(M):
    pts = [on_sphere(k * 1.05 + 0.2, 0.35 + (k % 3) * 0.25, 0.75) for k in range(7)]
    for a, b in zip(pts, pts[1:]):
        tube([a, b], 0.012, 0.012, M["Accent"], 6, False)
    for p in pts:
        star_shape(p, (0, 0, -1), 0.08, 0.035, 0.02, M["Glow"])
    for k in range(7):  # crown of star points
        a = k * 2 * math.pi / 7
        cone(on_sphere(a, 1.0, 0.5), (math.cos(a) * 0.3, 1, math.sin(a) * 0.3), 0.28, 0.06, 0.0, M["Band"], 5)
