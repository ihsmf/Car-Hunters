"""Ball-drop props, tables 1-25 (see reveal_props.py for the conventions)."""
import math, random
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot
from ball_parts import cone, tube, arc, leaf, cloud, star_shape, eyes
from reveal_props import prop, halves, cut, spin, built, cog, radial

GOLD = (255, 196, 60)


# 1 Apple Orchard: a golden apple hanging from a branch; it falls and splits, the ball is its core.
@prop(1, "A", "B", "Branch")
def apple(piece):
    M = mats(Gold=GOLD, Flesh=(255, 238, 186), Stem=(110, 70, 35), Leaf=(90, 190, 70), Seed=(90, 50, 25))
    if piece == "Branch":  # a gnarled branch reaching in from the left, the stem hangs at (0, 14, 0)
        tube([(-14, 18, -2), (-9, 17, -1), (-4, 16.4, 0), (0, 16, 0), (3, 16.6, 0.4)], 1.0, 0.35, M["Stem"])
        tube([(-7, 17.2, -0.6), (-6, 19, 1), (-4.5, 20, 1.6)], 0.4, 0.15, M["Stem"])
        tube([(0, 16, 0), (0, 14.6, 0)], 0.16, 0.14, M["Stem"])
        rnd = random.Random(1)
        for k in range(14):
            x = -12 + k * 1.1
            leaf((x, 16.8 + rnd.uniform(-0.6, 1.2), rnd.uniform(-1.4, 1.4)), (rnd.uniform(-1, 1), rnd.uniform(0.2, 1), rnd.uniform(-1, 1)), 1.9, 0.9, M["Leaf"])
        return
    # apple: lathe silhouette with the dimples top and bottom, diameter ~6.4, centre (0, 3, 0)
    prof = [(0.01, 0.15), (0.9, 0.0), (2.2, 0.35), (3.0, 1.3), (3.25, 2.6), (3.15, 3.9), (2.75, 5.0), (2.0, 5.6), (1.0, 5.75), (0.4, 5.45), (0.01, 5.3)]
    lathe(prof, (0, 0.2, 0), M["Gold"], 32)
    tube([(0, 5.3, 0), (0.2, 6.2, 0), (0.5, 6.8, 0)], 0.16, 0.12, M["Stem"])
    leaf((0.4, 6.4, 0), (1, 0.4, 0.3), 2.0, 1.0, M["Leaf"])
    for k in range(5):  # seeds around the core, visible on the cut
        a = k * 2 * math.pi / 5
        sphere(0.5, (0, 3 + math.sin(a) * 1.9, math.cos(a) * 1.9), M["Seed"], 8, 6, (0.6, 1.4, 0.8))
    halves(piece, "X", M["Flesh"])


# 2 Stone Canal: a canal lock - stone walls, two wooden mitre gates, a little stone barge carrying the ball.
@prop(2, "Walls", "GateL", "GateR", "Barge")
def canal(piece):
    M = mats(Stone=(150, 140, 128), Dark=(90, 84, 78), Wood=(120, 76, 40), Iron=(60, 60, 68), Glow=(255, 200, 90))
    if piece == "Walls":
        for s in (-1, 1):
            box((3, 7, 30), (s * 7, 2.5, -6), M["Stone"], 0.2)
            for z in range(-20, 9, 3):
                box((3.2, 0.25, 0.25), (s * 7, 6.1, z), M["Dark"], 0)
            for z in (-14, 4):
                box((1.2, 3, 1.2), (s * 7, 7.5, z), M["Stone"], 0.1)
                cyl(0.9, 0.9, (s * 7, 9.4, z), M["Glow"], verts=12)
        box((17, 1, 2), (0, -1, 6.5), M["Dark"], 0.1)
        return
    if piece == "Barge":  # deck at y 1.4, the ball nests on it; origin is the stage origin (it slides in along z)
        lathe([(0.01, -0.8), (2.6, -0.6), (3.0, 0.6), (3.1, 1.2), (0.01, 1.2)], (0, 0, 0), M["Stone"], 24)
        torus(6.2, 0.35, (0, 1.25, 0), M["Dark"])
        torus(3.2, 0.5, (0, 1.45, 0), M["Iron"])
        cyl(0.4, 2.2, (0, 2, -2.6), M["Wood"])
        cyl(0.9, 0.6, (0, 3.3, -2.6), M["Glow"], verts=10)
        return
    s = -1 if piece == "GateL" else 1  # hinge at x = s*5.3, z = -4; the leaf reaches toward the middle
    x0 = s * 5.3
    box((5.2, 7, 0.8), (x0 - s * 2.6, 3, -4), M["Wood"], 0.08)
    for y in (0.6, 3, 5.4):
        box((5.3, 0.35, 0.9), (x0 - s * 2.6, y, -4), M["Iron"], 0)
    cyl(0.6, 7.6, (x0, 3, -4), M["Iron"])
    tube([(x0 - s * 1, 6.8, -4), (x0 + s * 1.5, 7.6, -4), (x0 + s * 3.5, 7.8, -4)], 0.2, 0.2, M["Iron"])
    cog((x0 - s * 2.6, 3, -3.5), 1.6, 10, 0.25, M["Iron"], axis="Z")


# 3 Candy Fair: a claw machine full of candy; the claw grabs the ball and drops it down the chute.
@prop(3, "Cabinet", "Claw")
def claw_machine(piece):
    M = mats(Pink=(255, 120, 180), Mint=(120, 225, 200), Glow=(255, 240, 150), Chrome=(220, 220, 235), Candy=(255, 210, 80))
    if piece == "Claw":  # hub at the origin, three prongs below
        sphere(1.2, (0, 0, 0), M["Chrome"], 16, 10)
        cyl(0.3, 3, (0, 1.6, 0), M["Chrome"])
        for k in range(3):
            a = k * 2 * math.pi / 3
            d = (math.cos(a), 0, math.sin(a))
            tube([(d[0] * 0.4, -0.3, d[2] * 0.4), (d[0] * 1.7, -1.2, d[2] * 1.7), (d[0] * 1.4, -2.6, d[2] * 1.4), (d[0] * 0.8, -3.1, d[2] * 0.8)], 0.22, 0.14, M["Chrome"])
        return
    # cabinet behind the stage centre (z -7), 9 wide; glass box upper part (open front), chute at the front-right
    box((9, 5, 6), (0, 2.5, -7), M["Pink"], 0.2)
    box((9.4, 0.6, 6.4), (0, 5.2, -7), M["Mint"], 0.1)
    for x in (-4.4, 4.4):
        for z in (-9.8, -4.2):
            cyl(0.3, 8, (x, 9.4, z), M["Chrome"], verts=10)
    box((9.4, 1.6, 6.4), (0, 14, -7), M["Pink"], 0.2)
    box((8, 1.0, 0.3), (0, 14, -3.7), M["Glow"], 0.05)
    for k in range(12):
        sphere(0.25, (-4 + k * 0.72, 14.9, -3.8), M["Candy"], 8, 6)
    rnd = random.Random(3)
    for k in range(40):  # candy pile inside
        x, z = rnd.uniform(-3.8, 3.8), rnd.uniform(-9.5, -4.5)
        sphere(rnd.uniform(0.7, 1.2), (x, 5.8 + rnd.uniform(0, 0.8), z), [M["Pink"], M["Mint"], M["Candy"]][k % 3], 10, 6)
    box((2.6, 2.2, 2.4), (3, 1.1, -3.4), M["Mint"], 0.15)  # prize chute
    box((2.0, 1.4, 0.3), (3, 1.3, -2.2), M["Glow"], 0.05)
    box((0.5, 0.5, 9), (0, 15.2, -7), M["Chrome"], 0)


# 4 Coral Nursery: a giant scalloped clam; the ball is its pearl.
@prop(4, "Top", "Bot")
def clam(piece):
    M = mats(Shell=(255, 190, 200), Ridge=(240, 140, 160), Inner=(255, 235, 245), Glow=(255, 160, 200))
    up = piece == "Top"
    # scalloped half-dome: ribs fanning from the hinge at (0, 1.5, -3.6)
    for k in range(11):
        a = math.radians(-75 + k * 15)
        tip = (math.sin(a) * 5.2, 1.5, -3.6 + math.cos(a) * 5.6)
        mid = (math.sin(a) * 3.6, 1.5 + (2.4 if up else -1.2), -3.6 + math.cos(a) * 3.8)
        tube([(0, 1.5, -3.6), mid, tip], 0.5, 0.75, M["Ridge" if k % 2 else "Shell"], 12, False)
    sphere(10.6, (0, 1.5, 0.6), M["Shell"], 32, 16, (1, 0.42 if up else 0.22, 0.9))
    cut((0, 1.5, 0), (0, 1 if up else -1, 0), M["Inner"])
    if not up:
        torus(3.4, 0.5, (0, 1.55, 0.4), M["Glow"])
        for s in (-1, 1):
            box((1.4, 0.8, 1.2), (s * 0.9, 1.0, -3.8), M["Ridge"], 0.2)


# 5 Saguaro Flats: a tall saguaro whose crown flower blooms; the ball falls out of the flower. Tumbleweed.
@prop(5, "Cactus", "Flower", "Weed")
def saguaro(piece):
    M = mats(Cactus=(70, 150, 80), Rib=(50, 115, 60), Petal=(255, 120, 150), Glow=(255, 230, 120), Straw=(190, 150, 90))
    if piece == "Cactus":  # trunk at x -3 (ball falls in front of it), crown at y 15
        lathe([(1.9, 0), (2.0, 4), (1.9, 10), (1.7, 13.4), (1.1, 14.6), (0.01, 15.0)], (-3, 0, -2), M["Cactus"], 16)
        for k in range(8):
            a = k * math.pi / 4
            cyl(0.35, 13, (-3 + math.cos(a) * 1.85, 6.8, -2 + math.sin(a) * 1.85), M["Rib"], verts=6)
        for s, h in ((-1, 6), (1, 8.5)):
            tube([(-3, h, -2), (-3 + s * 3.2, h + 0.2, -2), (-3 + s * 3.6, h + 1.8, -2), (-3 + s * 3.6, h + 4.2, -2)], 1.15, 1.0, M["Cactus"], 14)
        return
    if piece == "Flower":  # origin at the stage origin, flower sits on the crown at (-3, 15, -2)
        for k in range(10):
            a = k * 2 * math.pi / 10
            leaf((-3, 15.2, -2), (math.cos(a), 0.7, math.sin(a)), 2.4, 1.2, M["Petal"], 0.35)
        sphere(1.1, (-3, 15.5, -2), M["Glow"], 12, 8)
        return
    rnd = random.Random(5)  # tumbleweed: a tangle of dry twigs, diameter ~3
    for k in range(26):
        a, b = rnd.uniform(0, 6.28), rnd.uniform(-1.2, 1.2)
        p0 = (math.cos(a) * math.cos(b) * 1.5, math.sin(b) * 1.5, math.sin(a) * math.cos(b) * 1.5)
        p1 = (-p0[0] * 0.6 + rnd.uniform(-0.6, 0.6), -p0[1] * 0.6 + rnd.uniform(-0.6, 0.6), -p0[2] * 0.6 + rnd.uniform(-0.6, 0.6))
        tube([p0, ((p0[0] + p1[0]) / 2 + 0.4, (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2), p1], 0.09, 0.06, M["Straw"], 5, False)


# 6 Frost Garden: an ice rose on a crystal pedestal: the closed bud thaws, the open bloom holds the ball.
@prop(6, "Stem", "Bud", "Bloom")
def ice_rose(piece):
    M = mats(Ice=(170, 225, 255), Frost=(230, 248, 255), Glow=(120, 220, 255), Leaf=(120, 200, 220))
    if piece == "Stem":
        lathe([(2.6, 0), (2.8, 0.5), (2.0, 0.9), (1.2, 1.0), (0.01, 1.05)], (0, 0, 0), M["Frost"], 6)
        for k in range(6):
            a = k * math.pi / 3
            cone((math.cos(a) * 1.8, 0.4, math.sin(a) * 1.8), (math.cos(a) * 0.4, 1, math.sin(a) * 0.4), 1.6, 0.35, 0.02, M["Ice"], 6)
        tube([(0, 0.9, 0), (0.2, 1.4, 0)], 0.3, 0.3, M["Leaf"])
        leaf((0, 1.2, 0), (1, 0.5, 0.2), 2.4, 1.1, M["Leaf"])
        leaf((0, 1.3, 0), (-1, 0.6, -0.3), 2.2, 1.0, M["Leaf"])
        return
    if piece == "Bud":  # closed bud around the ball (centre 3)
        for k in range(7):
            a = k * 2 * math.pi / 7
            leaf((math.cos(a) * 0.6, 0.8, math.sin(a) * 0.6), (math.cos(a) * 0.25, 1, math.sin(a) * 0.25), 5.2, 3.0, M["Ice" if k % 2 else "Frost"], 0.5)
        sphere(3.6, (0, 3, 0), M["Ice"], 16, 10, (1, 1.2, 1))
        return
    for ring, (n, r, tilt, ln) in enumerate(((6, 1.4, 0.35, 3.0), (8, 2.4, 0.15, 3.6), (10, 3.2, -0.05, 3.4))):
        for k in range(n):
            a = k * 2 * math.pi / n + ring * 0.3
            leaf((math.cos(a) * r * 0.5, 1.4 + ring * 0.2, math.sin(a) * r * 0.5), (math.cos(a), tilt + 0.4, math.sin(a)), ln, 2.2, M["Frost" if (k + ring) % 2 else "Ice"], 0.45)
    torus(4.4, 0.25, (0, 1.6, 0), M["Glow"])


# 7 Ember Kiln: a domed brick kiln; the iron door swings, a glowing vase slides out and cracks open.
@prop(7, "Kiln", "Door", "VaseA", "VaseB")
def kiln(piece):
    M = mats(Brick=(170, 80, 50), Dark=(70, 40, 35), Iron=(50, 48, 55), Glow=(255, 140, 40), Clay=(220, 110, 60))
    if piece == "Kiln":  # dome behind the stage, mouth at z -2.5 facing +Z
        sphere(12, (0, 0, -8), M["Brick"], 24, 12)
        cut((0, 0, 0), (0, 1, 0))
        box((5, 5.4, 3), (0, 2.6, -2.4), M["Brick"], 0.2)
        box((3.6, 4.2, 0.5), (0, 2.3, -1.3), M["Glow"], 0)
        box((4.4, 0.6, 3.4), (0, 5.4, -2.4), M["Dark"], 0.1)
        cyl(2, 6, (3.5, 11, -10), M["Brick"], verts=12)
        cyl(2.4, 0.6, (3.5, 14, -10), M["Dark"], verts=12)
        return
    if piece == "Door":  # hinge at x -2.2, z -0.9
        box((4.3, 4.6, 0.4), (-0.05, 2.4, -0.9), M["Iron"], 0.06)
        for y in (0.8, 2.4, 4.0):
            box((4.4, 0.3, 0.55), (-0.05, y, -0.9), M["Dark"], 0)
        for x in (-1.4, 0, 1.4):
            for y in (1.6, 3.2):
                sphere(0.28, (x, y, -0.65), M["Dark"], 8, 6)
        tube([(1.6, 2.4, -0.6), (1.7, 2.4, -0.2), (1.7, 1.6, -0.2)], 0.14, 0.14, M["Iron"])
        return
    # vase centred on the ball (0, 3, 0), split along X
    lathe([(0.01, 0.6), (1.4, 0.6), (2.3, 1.6), (2.5, 3.0), (2.1, 4.3), (1.1, 4.9), (1.0, 5.6), (1.5, 5.9), (0.01, 5.9)], (0, 0, 0), M["Clay"], 24)
    torus(4.8, 0.2, (0, 3.0, 0), M["Glow"])
    torus(4.0, 0.15, (0, 4.2, 0), M["Glow"])
    halves(piece, "X", M["Glow"])


# 8 Bamboo Courtyard: a thick bamboo stalk; one slash, the top slides off the slanted cut, the ball sits inside.
@prop(8, "A", "B")
def bamboo(piece):
    M = mats(Bamboo=(150, 200, 80), Node=(110, 160, 60), Inner=(240, 235, 190), Leaf=(90, 170, 70))
    cyl(4.4, 16, (0, 8, 0), M["Bamboo"], verts=28)
    for y in (1.2, 5.6, 10.8, 15.2):
        torus(4.6, 0.5, (0, y, 0), M["Node"])
    for y, s in ((11, 1), (15.5, -1)):
        tube([(s * 2, y, 0), (s * 3.5, y + 1.5, 0.4), (s * 4.5, y + 3, 0.6)], 0.15, 0.08, M["Node"])
        for k in range(3):
            leaf((s * (3 + k * 0.6), y + 1 + k * 0.8, 0.5), (s, 0.2 - k * 0.1, 0.3), 2.6, 0.6, M["Leaf"], 0.2)
    # a hollow at the ball (the segment between 1.2 and 5.6): the cut runs diagonally through it
    n = (0.45, 1, 0.2)
    if piece == "A":  # bottom part keeps the side below the slanted plane
        cut((0, 3.6, 0), (-n[0], -n[1], -n[2]), M["Inner"])
    else:
        cut((0, 3.6, 0), n, M["Inner"])


# 9 Crescent Crater: a sleepy crescent moon on a rope swing lowers the ball into a crater.
@prop(9, "Moon", "Crater")
def crescent(piece):
    M = mats(Moon=(255, 240, 170), Rock=(110, 115, 140), Dark=(60, 62, 85), Rope=(200, 170, 120), Glow=(160, 240, 255), Ink=(40, 30, 50), Spot=(255, 255, 255))
    if piece == "Crater":
        torus(17, 2.4, (0, 0.2, 0), M["Rock"])
        rnd = random.Random(9)
        for k in range(18):
            a = k * 2 * math.pi / 18
            sphere(rnd.uniform(1.4, 2.6), (math.cos(a) * 9.6, 0.6, math.sin(a) * 9.6), M["Dark" if k % 3 else "Rock"], 8, 6)
        for k in range(6):
            a = k * 1.1
            sphere(0.6, (math.cos(a) * 5, 0.1, math.sin(a) * 5), M["Glow"], 8, 6)
        return
    # origin at the swing seat (ball rests on it at y +1.6); the crescent hangs above at y ~ +9
    for k in range(18):  # crescent: spheres along an arc, thick in the middle
        a = math.radians(-110 + k * 12)
        r = 0.9 + 1.6 * math.sin(math.radians(k * 10))
        sphere(r * 2, (math.cos(a) * 4, 9 + math.sin(a) * 4, -0.5), M["Moon"], 14, 8)
    eyes((3.6, 8.9, 0.6), (0.1, 0, 1), 0.7, M)
    for s in (-1, 1):
        tube([(s * 1.4, 7.6, -0.5), (s * 1.4, 0.2, -0.2)], 0.1, 0.1, M["Rope"], 6, False)
    box((3.6, 0.35, 2.2), (0, 0, 0), M["Rope"], 0.08)
    torus(2.6, 0.2, (0, 0.25, 0), M["Glow"])


# 10 Brass Workshop: a big brass music box; the crank turns, the lid lifts, the ball rises on the comb.
@prop(10, "Box", "Lid", "Crank")
def music_box(piece):
    M = mats(Wood=(110, 60, 40), Brass=(230, 180, 80), Velvet=(170, 30, 60), Glow=(120, 255, 230), Dark=(50, 35, 30))
    if piece == "Lid":  # hinge along the back top edge (y 1.6, z -2.6)
        box((7.2, 0.6, 5.4), (0, 1.9, 0), M["Wood"], 0.15)
        box((6.4, 0.2, 4.6), (0, 2.25, 0), M["Brass"], 0.05)
        star_shape((0, 2.4, 0), (0, 1, 0), 1.2, 0.5, 0.15, M["Glow"])
        box((5.8, 0.2, 4.0), (0, 1.55, 0), M["Velvet"], 0)
        return
    if piece == "Crank":  # axle at (3.9, 0.9, 0) along X
        cyl(0.3, 1.2, (4.2, 0.9, 0), M["Brass"], axis="X")
        box((0.25, 1.8, 0.25), (4.8, 0.2, 0), M["Brass"], 0.05)
        cyl(0.4, 0.8, (5.1, -0.5, 0), M["Dark"], axis="X")
        return
    box((7, 1.6, 5.2), (0, 0.8, 0), M["Wood"], 0.12)
    box((7.3, 0.25, 5.5), (0, 1.55, 0), M["Brass"], 0)
    box((7.3, 0.3, 5.5), (0, 0.05, 0), M["Brass"], 0)
    for x in (-3.6, 3.6):
        for z in (-2.7, 2.7):
            sphere(0.5, (x, -0.05, z), M["Brass"], 10, 6)
    cyl(1.6, 4.6, (0, 1.3, -1.3), M["Brass"], axis="X", verts=20)  # pinned drum
    for k in range(14):
        box((0.2, 0.15, 1.6), (-2.6 + k * 0.4, 1.4, 0.8 - (k % 3) * 0.15), M["Glow"] if k % 4 == 0 else M["Brass"], 0)
    cog((-2.6, 0.8, 2.65), 1.4, 10, 0.2, M["Brass"], axis="Z")
    cog((-1.4, 0.8, 2.65), 0.9, 8, 0.2, M["Brass"], axis="Z")


# 11 Cloud Coast: a striped hot-air balloon lands on a cloud cliff; the ball hops out of the basket.
@prop(11, "Balloon", "Cliff")
def balloon(piece):
    M = mats(Red=(240, 80, 80), Cream=(255, 240, 210), Wicker=(170, 120, 60), Rope=(120, 90, 60), Cloud=(250, 252, 255))
    if piece == "Cliff":
        rnd = random.Random(11)
        for k in range(6):
            cloud((rnd.uniform(-14, 14), rnd.uniform(-1.5, 0), rnd.uniform(-14, 4)), rnd.uniform(4, 7), M["Cloud"], 5, k)
        lathe([(0.8, 0), (0.6, 7), (1.2, 7.4), (0.01, 9.5)], (-11, 0, -8), M["Cream"], 12)  # lighthouse
        cyl(1.6, 1.2, (-11, 7.8, -8), M["Red"], verts=12)
        return
    # origin at the basket floor centre; envelope above
    box((3.6, 2.4, 3.6), (0, 1.2, 0), M["Wicker"], 0.2)
    torus(5.2, 0.4, (0, 2.4, 0), M["Rope"])
    for x in (-1.6, 1.6):
        for z in (-1.6, 1.6):
            tube([(x, 2.4, z), (x * 1.9, 6.5, z * 1.9)], 0.07, 0.07, M["Rope"], 6, False)
    prof = [(0.01, 0), (1.4, 0.4), (4.4, 3.4), (5.6, 6.6), (5.2, 9.4), (3.4, 11.6), (0.01, 12.4)]
    lathe(prof, (0, 6.2, 0), M["Red"], 24)
    for k in range(8):  # cream stripes running down the envelope
        a = k * 2 * math.pi / 8
        pts = [(math.cos(a) * (r + 0.05), 6.2 + y, math.sin(a) * (r + 0.05)) for r, y in prof[1:-1]]
        tube(pts, 0.45, 0.45, M["Cream"], 8, False)


# 12 Lotus Pond: a fat frog leaps onto a lily pad and burps the ball up.
@prop(12, "Frog", "Pad")
def frog(piece):
    M = mats(Frog=(90, 190, 80), Belly=(220, 240, 160), Ink=(30, 30, 30), Spot=(255, 255, 255), Mouth=(230, 90, 110))
    if piece == "Pad":
        Mp = mats(Pad=(60, 160, 70), Vein=(110, 200, 90), Petal=(255, 150, 200), Glow=(255, 230, 120))
        cyl(9, 0.3, (-3, 0.1, -3), Mp["Pad"], verts=40)
        for k in range(8):
            a = k * math.pi / 4
            radial(box((0.2, 0.1, 4.2), (-3 + math.cos(a) * 2.1, 0.3, -3 + math.sin(a) * 2.1), Mp["Vein"], 0), a)
        for (x, z) in ((5, -6), (-9, 1)):
            for k in range(8):
                a = k * 2 * math.pi / 8
                leaf((x, 0.3, z), (math.cos(a), 0.6, math.sin(a)), 1.8, 0.9, Mp["Petal"], 0.4)
            sphere(0.7, (x, 0.6, z), Mp["Glow"], 10, 6)
        return
    # frog sitting at the origin facing +Z, mouth at (0, 3.2, 2)
    sphere(5.4, (0, 2.2, 0), M["Frog"], 24, 14, (1, 0.8, 1))
    sphere(3.6, (0, 1.8, 1.2), M["Belly"], 20, 12, (1, 0.8, 0.7))
    sphere(4.6, (0, 4.2, 0.6), M["Frog"], 24, 14, (1, 0.65, 0.95))
    for s in (-1, 1):
        sphere(1.8, (s * 1.4, 5.5, 0.8), M["Frog"], 14, 10)
        sphere(1.4, (s * 1.4, 5.7, 1.3), M["Spot"], 14, 8)
        sphere(0.8, (s * 1.4, 5.75, 1.85), M["Ink"], 10, 6)
        sphere(2.6, (s * 2.4, 0.6, 1.4), M["Frog"], 12, 8, (0.8, 0.4, 1.4))
        sphere(2.4, (s * 2.8, 1.0, -1.2), M["Frog"], 12, 8, (0.8, 0.8, 1.4))
    box((3.2, 0.3, 0.4), (0, 3.6, 2.6), M["Mouth"], 0.12)


# 13 Pixel Plaza: an arcade cabinet; the ball pixelates out of the screen.
@prop(13, "Cabinet")
def arcade(piece):
    M = mats(Body=(60, 40, 120), Trim=(255, 60, 200), Glow=(50, 255, 230), Dark=(25, 20, 40), Btn=(255, 220, 60))
    box((6, 11, 4), (0, 5.5, -4), M["Body"], 0.2)
    box((6.4, 2, 4.4), (0, 11.4, -4), M["Trim"], 0.15)
    box((5, 1.2, 0.3), (0, 11.4, -1.75), M["Glow"], 0.05)
    box((5, 4.2, 0.3), (0, 7.2, -1.9), M["Dark"], 0.05)
    box((4.4, 3.6, 0.2), (0, 7.2, -1.72), M["Glow"], 0)
    box((6.2, 0.8, 2.4), (0, 4.6, -1.2), M["Trim"], 0.1)
    cyl(0.3, 1.2, (-1.6, 5.4, -1), M["Dark"], verts=8)
    sphere(0.7, (-1.6, 6.1, -1), M["Trim"], 10, 6)
    for k in range(4):
        cyl(0.6, 0.3, (0.2 + k * 0.8, 5.1, -1 + (k % 2) * 0.3), M["Btn"], verts=10)
    for s in (-1, 1):
        box((0.3, 11, 0.3), (s * 3.05, 5.5, -1.95), M["Trim"], 0)


# 14 Orbital Dock: a shuttle settles on a pad, its cargo-bay doors open and the ball rises out.
@prop(14, "Body", "BayL", "BayR", "Pad")
def shuttle(piece):
    M = mats(Hull=(235, 238, 245), Dark=(40, 44, 60), Accent=(255, 140, 40), Glow=(90, 220, 255))
    if piece == "Pad":
        cyl(18, 0.6, (0, -0.3, 0), M["Dark"], verts=48)
        torus(16, 0.3, (0, 0.05, 0), M["Glow"])
        for k in range(8):
            a = k * math.pi / 4
            radial(box((0.4, 0.1, 3), (math.cos(a) * 6, 0.05, math.sin(a) * 6), M["Accent"], 0), a)
        return
    if piece in ("BayL", "BayR"):  # hinges along the bay's long edges at x = -/+1.9, y 3.1
        s = -1 if piece == "BayL" else 1
        box((1.85, 0.25, 7), (s * 0.95, 3.15, 0), M["Hull"], 0.05)
        for z in (-2.5, 0, 2.5):
            box((1.85, 0.12, 0.2), (s * 0.95, 3.3, z), M["Dark"], 0)
        return
    # fuselage lying along z (nose +z), cut flat at deck level y 2.9; the open bay (z -3.5..3.5) is dark, the ball
    # waits in it at (0, 3, 0) and rises when the doors fold open
    lathe([(0.01, -8), (1.6, -7.6), (2.1, -6), (2.2, 4), (1.8, 6.5), (0.9, 8.2), (0.01, 8.7)], (0, 0, 0), M["Hull"], 24)
    spin([built()[-1]], 90, "X", (0, 0, 0))
    for o in built():
        o.location.z += 1.4  # Blender z = Roblox y
    cut((0, 2.9, 0), (0, -1, 0), M["Hull"])
    box((3.6, 0.2, 7.0), (0, 2.92, 0), M["Dark"], 0)
    box((2.2, 1.2, 2.4), (0, 3.4, 5.4), M["Hull"], 0.4)
    box((1.8, 0.5, 1.4), (0, 3.7, 6.1), M["Glow"], 0.15)
    for s in (-1, 1):  # delta wings, engines
        box((5, 0.3, 6), (s * 3.6, 1.0, -3.4), M["Hull"], 0.05)
        cyl(1.2, 1.0, (s * 0.9, 1.4, -8.4), M["Dark"], axis="Z", verts=12)
        cyl(0.9, 0.3, (s * 0.9, 1.4, -8.95), M["Glow"], axis="Z", verts=12)
    box((0.3, 3.6, 3), (0, 4.4, -6.6), M["Hull"], 0.05)
    box((4.6, 0.25, 0.5), (0, 0.2, 4), M["Accent"], 0)
    box((0.25, 0.2, 7.2), (-1.95, 2.95, 0), M["Accent"], 0)
    box((0.25, 0.2, 7.2), (1.95, 2.95, 0), M["Accent"], 0)


# 15 Royal Gallery: velvet curtains part on a golden-framed portrait; the ball rolls out of the painting.
@prop(15, "Frame", "CurtL", "CurtR")
def gallery(piece):
    M = mats(Gold=GOLD, Velvet=(150, 20, 50), Canvas=(30, 40, 80), Glow=(255, 230, 150), Wall=(80, 30, 50))
    if piece in ("CurtL", "CurtR"):  # hung from a rod at y 12; each curtain is gathered folds, x 0..-/+6
        s = -1 if piece == "CurtL" else 1
        for k in range(7):
            cyl(1.1, 11.6, (s * (0.6 + k * 0.85), 6.2, -2.2 + (k % 2) * 0.4), M["Velvet"], verts=10)
        box((6.4, 0.4, 0.5), (s * 3.2, 0.4, -2.0), M["Gold"], 0.05)
        return
    box((14, 14, 0.6), (0, 7, -3.4), M["Wall"], 0)
    box((9, 9, 0.3), (0, 6.5, -2.9), M["Canvas"], 0)
    for (sx, sy, x, y) in ((10.4, 0.9, 0, 11.4), (10.4, 0.9, 0, 1.6), (0.9, 10.4, -4.95, 6.5), (0.9, 10.4, 4.95, 6.5)):
        box((sx, sy, 0.8), (x, y, -2.7), M["Gold"], 0.2)
    for x in (-4.95, 4.95):
        for y in (1.6, 11.4):
            sphere(1.4, (x, y, -2.4), M["Gold"], 12, 8)
    star_shape((0, 12.4, -2.3), (0, 0, 1), 1.0, 0.45, 0.2, M["Glow"])
    torus(4.4, 0.25, (0, 6.5, -2.75), M["Glow"], axis="X")  # painted ball outline (it rolls out of here)
    cyl(0.4, 14, (0, 12.6, -2.2), M["Gold"], axis="X")
    box((6, 0.4, 2), (0, 0.6, -1.6), M["Gold"], 0.1)  # the painting's ledge


# 16 Acorn Hollow: a giant acorn in a stump hollow; the cap pops off and the ball jumps out.
@prop(16, "Nut", "Cap", "Stump")
def acorn(piece):
    M = mats(Nut=(200, 130, 60), Cap=(120, 80, 40), Bark=(100, 70, 45), Moss=(110, 170, 70), Inner=(240, 210, 150))
    if piece == "Stump":
        lathe([(5.6, 0), (4.6, 0.8), (4.2, 3), (4.4, 5.4), (0.01, 5.5)], (0, 0, -6.5), M["Bark"], 18)
        for k in range(7):
            a = k * 2 * math.pi / 7
            tube([(math.cos(a) * 4, 0.6, -6.5 + math.sin(a) * 4), (math.cos(a) * 6.5, 0.1, -6.5 + math.sin(a) * 6.5)], 0.9, 0.4, M["Bark"])
        sphere(3, (0, 3, -3.4), M["Inner"], 14, 8, (1, 1.3, 0.4))
        for k in range(9):
            sphere(1.2, (-3 + k * 0.8, 5.5, -6.5 + math.sin(k) * 2), M["Moss"], 10, 6)
        return
    if piece == "Cap":  # the cup sits on the nut (rim at y 4.4)
        lathe([(0.01, 6.6), (0.5, 6.4), (2.4, 5.6), (3.2, 4.5), (3.1, 4.2), (0.01, 4.4)], (0, 0, 0), M["Cap"], 24)
        tube([(0, 6.4, 0), (0.2, 7.3, 0), (0.6, 7.6, 0)], 0.3, 0.2, M["Cap"])
        for k in range(16):
            a = k * 2 * math.pi / 16
            sphere(0.6, (math.cos(a) * 2.6, 5.2, math.sin(a) * 2.6), M["Cap"], 6, 4)
        return
    lathe([(0.01, -0.2), (1.2, 0.1), (2.4, 1.2), (2.9, 2.8), (2.8, 4.4), (0.01, 4.4)], (0, 0, 0), M["Nut"], 24)
    torus(5.4, 0.3, (0, 4.4, 0), M["Inner"])


# 17 Lantern Wharf: a lantern boat drifts to the pier; the paper lantern folds open around the ball.
@prop(17, "Boat", "LanternA", "LanternB", "Pier")
def lantern_boat(piece):
    M = mats(Wood=(140, 80, 45), Dark=(80, 45, 30), Paper=(255, 90, 70), Glow=(255, 210, 120), Gold=GOLD)
    if piece == "Pier":
        box((6, 0.5, 18), (-8, 0.9, -4), M["Wood"], 0.05)
        for z in range(-12, 6, 4):
            for x in (-10.6, -5.4):
                cyl(0.7, 4, (x, -0.8, z), M["Dark"], verts=8)
        for z in (-10, -2, 4):
            cyl(0.3, 3, (-5.4, 2.6, z), M["Dark"], verts=8)
            sphere(1.2, (-5.4, 4.4, z), M["Glow"], 10, 6, (1, 1.2, 1))
        return
    if piece == "Boat":  # hull around the origin, deck at y 0.9
        lathe([(0.01, -0.6), (2.2, -0.4), (2.8, 0.6), (2.9, 1.0), (0.01, 1.0)], (0, 0, 0), M["Wood"], 20)
        for o in built():
            o.scale = (1, 2.0, 1)  # stretch along Roblox z (Blender y)
        cone((0, 0.6, 5.4), (0, 0.5, 1), 1.6, 0.6, 0.1, M["Dark"])
        cone((0, 0.6, -5.4), (0, 0.5, -1), 1.6, 0.6, 0.1, M["Dark"])
        torus(5.8, 0.25, (0, 1.0, 0), M["Gold"])
        return
    # lantern around the ball (0, 3, 0), split on X; ribs + caps
    lathe([(0.01, 0.7), (1.0, 0.8), (2.2, 1.8), (2.5, 3.0), (2.2, 4.2), (1.0, 5.2), (0.01, 5.3)], (0, 0, 0), M["Paper"], 24)
    for k in range(8):
        a = k * math.pi / 4
        tube([(math.cos(a) * 1.0, 0.8, math.sin(a) * 1.0), (math.cos(a) * 2.55, 3.0, math.sin(a) * 2.55), (math.cos(a) * 1.0, 5.2, math.sin(a) * 1.0)], 0.08, 0.08, M["Gold"], 6, False)
    cyl(2.0, 0.4, (0, 0.6, 0), M["Gold"])
    cyl(2.0, 0.4, (0, 5.4, 0), M["Gold"])
    halves(piece, "X", M["Glow"])


# 18 Waffle Market: a cast-iron waffle iron clamps, steams and opens; the ball is baked in the waffle.
@prop(18, "IronBot", "IronTop", "Waffle")
def waffle_iron(piece):
    M = mats(Iron=(60, 58, 64), Waffle=(230, 170, 80), Dark=(180, 120, 50), Red=(220, 50, 50), Cream=(255, 245, 220))
    if piece == "Waffle":  # round waffle on the lower plate (y 1.6), grid of pockets
        cyl(7, 0.8, (0, 1.6, 0), M["Waffle"], verts=36)
        for i in range(-3, 4):
            box((0.3, 0.25, 6.4 - abs(i) * 0.6), (i * 0.95, 2.05, 0), M["Dark"], 0)
            box((6.4 - abs(i) * 0.6, 0.25, 0.3), (0, 2.05, i * 0.95), M["Dark"], 0)
        for k in range(6):
            sphere(0.9, (math.cos(k) * 1.6, 2.2, math.sin(k) * 1.6), M["Cream"], 10, 6, (1, 0.4, 1))
        return
    if piece == "IronTop":  # hinge at the back (y 2.2, z -4.2)
        cyl(8.4, 1.0, (0, 2.7, 0), M["Iron"], verts=36)
        sphere(8, (0, 3.0, 0), M["Iron"], 28, 12, (1, 0.25, 1))
        box((1.2, 0.8, 4.4), (0, 3.4, 5.6), M["Iron"], 0.1)
        cyl(1.0, 3.2, (0, 3.5, 7.6), M["Red"], axis="X", verts=12)
        return
    cyl(8.4, 1.2, (0, 0.6, 0), M["Iron"], verts=36)
    box((2, 1.2, 2), (0, 1.6, -4.4), M["Iron"], 0.1)
    box((1.2, 0.6, 4.4), (0, 1.0, 5.6), M["Iron"], 0.1)
    cyl(1.0, 3.2, (0, 1.0, 7.6), M["Red"], axis="X", verts=12)
    for s in (-1, 1):
        box((0.8, 1.4, 0.8), (s * 3, -0.2, 0), M["Iron"], 0.1)


# 19 Pearl Lagoon: a craggy oyster rides up on a wave and cracks open.
@prop(19, "Top", "Bot")
def oyster(piece):
    M = mats(Shell=(130, 120, 110), Crag=(90, 85, 80), Nacre=(235, 225, 245), Glow=(200, 180, 255))
    up = piece == "Top"
    rnd = random.Random(19 if up else 20)
    sphere(9, (0, 1.6, 0), M["Shell"], 28, 14, (1, 0.45 if up else 0.32, 0.85))
    for k in range(22):  # craggy growth rings
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(1.5, 4.2)
        sphere(rnd.uniform(0.8, 1.5), (math.cos(a) * r, 1.6 + (1 if up else -1) * (1.9 - r * 0.32), math.sin(a) * r * 0.85), M["Crag"], 8, 5, (1.4, 0.5, 1))
    cut((0, 1.6, 0), (0, 1 if up else -1, 0), M["Nacre"])
    if not up:
        torus(3.2, 0.3, (0, 1.65, 0), M["Glow"])


# 20 Joshua Dunes: a dune slides away and uncovers an ancient urn; its lid lifts.
@prop(20, "Urn", "Lid", "Tree")
def urn(piece):
    M = mats(Clay=(200, 120, 70), Paint=(40, 30, 30), Gold=GOLD, Bark=(120, 100, 70), Spike=(120, 160, 80))
    if piece == "Tree":  # Joshua tree to the left
        tube([(-8, 0, -5), (-8.2, 4, -5), (-7.6, 6.5, -5)], 0.9, 0.6, M["Bark"])
        for d in ((-1, 1, 0), (1, 1.2, 0.3), (0.2, 1, -1)):
            tube([(-7.6, 6.5, -5), (-7.6 + d[0] * 2.2, 6.5 + d[1] * 2.6, -5 + d[2] * 2)], 0.55, 0.45, M["Bark"])
            for k in range(10):
                a = k * 0.63
                cone((-7.6 + d[0] * 2.2, 6.5 + d[1] * 2.6 + 0.4, -5 + d[2] * 2), (math.cos(a), 0.6, math.sin(a)), 1.4, 0.2, 0.01, M["Spike"], 5)
        return
    if piece == "Lid":  # lid on the urn mouth (y 5.8)
        lathe([(0.01, 6.6), (0.6, 6.5), (1.3, 6.0), (1.4, 5.7), (0.01, 5.7)], (0, 0, 0), M["Clay"], 20)
        sphere(0.7, (0, 6.9, 0), M["Gold"], 10, 6)
        return
    lathe([(0.01, 0), (1.3, 0), (1.0, 0.4), (2.4, 1.6), (2.9, 3.0), (2.4, 4.4), (1.2, 5.2), (1.3, 5.8), (0.9, 5.8), (0.01, 4.2)], (0, 0, 0), M["Clay"], 24)
    for y, w in ((1.7, 0.25), (3.0, 0.35), (4.3, 0.25)):
        torus(2 * (2.42 if y != 3.0 else 2.92), w, (0, y, 0), M["Paint"])
    for s in (-1, 1):
        tube([(s * 1.4, 5.2, 0), (s * 2.6, 5.0, 0), (s * 2.7, 3.8, 0), (s * 2.4, 3.6, 0)], 0.25, 0.25, M["Clay"])
    for k in range(8):
        a = k * math.pi / 4
        star_shape((math.cos(a) * 2.95, 3.0, math.sin(a) * 2.95), (math.cos(a), 0, math.sin(a)), 0.35, 0.15, 0.06, M["Gold"])


# 21 New Year Square: a clock tower strikes midnight; the hands sweep to twelve.
@prop(21, "Tower", "Hands")
def clock_tower(piece):
    M = mats(Stone=(200, 190, 230), Roof=(60, 80, 150), Face=(255, 250, 230), Gold=GOLD, Glow=(255, 90, 120), Snow=(250, 252, 255))
    if piece == "Hands":  # clock centre at (0, 15, -5.4)
        box((0.4, 3.0, 0.15), (0, 16.3, -5.25), M["Gold"], 0)
        box((0.5, 2.0, 0.15), (0, 15.8, -5.2), M["Gold"], 0)
        sphere(0.6, (0, 15, -5.15), M["Gold"], 10, 6)
        return
    box((7, 18, 7), (0, 9, -9), M["Stone"], 0.2)
    box((7.6, 1, 7.6), (0, 18.4, -9), M["Snow"], 0.2)
    cone((0, 18.9, -9), (0, 1, 0), 7, 5.4, 0.1, M["Roof"], 4)
    sphere(1.2, (0, 26.2, -9), M["Glow"], 12, 8)
    cyl(5.6, 0.4, (0, 15, -5.6), M["Face"], axis="Z", verts=36)
    cyl(6.0, 0.25, (0, 15, -5.75), M["Gold"], axis="Z", verts=36)
    for k in range(12):
        a = k * math.pi / 6
        box((0.3, 0.7, 0.1), (math.sin(a) * 2.3, 15 + math.cos(a) * 2.3, -5.35), M["Roof"], 0)
    for y in (4, 9):
        box((2.4, 3, 0.3), (0, y, -5.4), M["Glow"], 0.05)
    box((9, 1, 9), (0, 0.5, -9), M["Stone"], 0.1)


# 22 Obsidian Foundry: a crucible tips molten metal into a ball mould; the mould opens.
@prop(22, "Crucible", "MouldA", "MouldB")
def foundry(piece):
    M = mats(Iron=(55, 50, 60), Obsidian=(30, 25, 40), Glow=(255, 150, 40), Rim=(120, 60, 40))
    if piece == "Crucible":  # tilt pivot at (0, 11, -3) about X
        lathe([(0.01, 7.6), (2.0, 7.8), (2.6, 9.6), (2.8, 12), (2.6, 12.2), (2.3, 12.1), (2.2, 8.3), (0.01, 8.2)], (0, 0, -3), M["Iron"], 24)
        cyl(4.4, 0.3, (0, 11.6, -3), M["Glow"], verts=24)
        cyl(0.5, 7, (0, 11, -3), M["Rim"], axis="X")
        cone((0, 11.8, -0.4), (0, 0.3, 1), 1.2, 0.6, 0.3, M["Iron"])
        return
    # spherical mould on a stand around the ball (0, 3, 0), split on X; pour funnel on top
    sphere(5.2, (0, 3, 0), M["Obsidian"], 24, 14)
    cyl(1.4, 1.4, (0, 6, 0), M["Obsidian"], d2=2.2, verts=16)
    for s in (-1, 1):
        box((0.6, 4.6, 4.6), (s * 0.4, 3, 0), M["Iron"], 0.1)
    torus(5.4, 0.3, (0, 3, 0), M["Glow"], axis="X")
    box((5.6, 0.6, 3), (0, 0.3, 0), M["Iron"], 0.1)
    halves(piece, "X", M["Glow"])


# 23 Koi Pavilion: two koi (one mesh, recoloured) circle like yin-yang and leap; a pavilion by the pond.
@prop(23, "Koi", "Pavilion")
def koi(piece):
    if piece == "Koi":  # a koi along +Z (head at +z), centred at the origin, length ~6
        M = mats(Body=(255, 255, 255), Spot=(255, 110, 40), Fin=(255, 200, 170), Ink=(20, 20, 20))
        for k in range(9):
            z = 2.6 - k * 0.6
            r = 1.0 * math.sin(math.pi * (k + 1.5) / 10.5)
            sphere(r * 2 + 0.1, (0, 0, z), M["Body"], 14, 8, (0.8, 1, 1))
        for (y, z, s) in ((0.6, 1.2, 1.1), (0.4, -0.4, 0.9), (-0.2, 0.6, 0.7)):
            sphere(s, (0.35, y, z), M["Spot"], 10, 6, (0.6, 1, 1.4))
        for s in (-1, 1):
            leaf((s * 0.6, -0.2, 1.4), (s, -0.4, -0.3), 1.6, 0.9, M["Fin"], 0.2)
            sphere(0.35, (s * 0.55, 0.3, 2.6), M["Ink"], 8, 6)
        leaf((0, 0.8, 0.6), (0, 1, -0.5), 1.8, 0.6, M["Fin"], 0.2)
        for s in (-1, 1):
            leaf((0, 0, -2.6), (0, s * 0.8, -1), 2.2, 1.2, M["Fin"], 0.15)
        tube([(0.3, -0.2, 3.0), (0.8, -0.5, 3.4)], 0.06, 0.03, M["Fin"], 5, False)
        tube([(-0.3, -0.2, 3.0), (-0.8, -0.5, 3.4)], 0.06, 0.03, M["Fin"], 5, False)
        return
    M = mats(Wood=(170, 40, 40), Roof=(40, 60, 50), Stone=(180, 175, 165), Gold=GOLD, Glow=(255, 200, 120))
    torus(22, 1.4, (0, 0.2, 0), M["Stone"])
    for x in (-3.2, 3.2):
        for z in (-12.8, -7.2):
            cyl(0.6, 6, (x, 3, z), M["Wood"], verts=10)
    box((8, 0.6, 7), (0, 6.2, -10), M["Wood"], 0.1)
    lathe([(5.8, 0), (4.6, 0.6), (2.6, 1.8), (0.6, 2.8), (0.01, 3.0)], (0, 6.4, -10), M["Roof"], 4)
    sphere(0.8, (0, 9.6, -10), M["Gold"], 10, 6)
    for x in (-2.6, 2.6):
        sphere(1, (x, 5.2, -7.2), M["Glow"], 10, 6, (1, 1.3, 1))


# 24 Meteor Camp: a telescope by the tent tracks a meteor; it lands and cracks open.
@prop(24, "Camp", "Scope", "MetA", "MetB")
def meteor_camp(piece):
    M = mats(Tent=(240, 140, 60), Pole=(110, 80, 50), Stone=(120, 115, 120), Glow=(255, 170, 60), Brass=(210, 170, 90), Rock=(70, 60, 75))
    if piece == "Camp":
        cone((-8, 0, -6), (0, 1, 0), 5, 4, 0.05, M["Tent"], 4)
        box((1.6, 2.4, 0.3), (-8, 1.2, -3.2), M["Pole"], 0)
        for k in range(8):
            a = k * math.pi / 4
            sphere(0.8, (5 + math.cos(a) * 1.4, 0.3, -4 + math.sin(a) * 1.4), M["Stone"], 8, 6)
        for k in range(3):
            a = k * 2.1
            o = cyl(0.4, 2.4, (5 + math.cos(a) * 0.4, 0.5, -4 + math.sin(a) * 0.4), M["Pole"], verts=8)
            rot(o, rx=60 * math.sin(a), rz=60 * math.cos(a))
        cone((5, 0.3, -4), (0, 1, 0), 1.8, 0.9, 0.05, M["Glow"], 8)
        return
    if piece == "Scope":  # tripod at (-4, 0, 2), tube pivot at (-4, 4, 2)
        for k in range(3):
            a = k * 2.1
            tube([(-4, 4, 2), (-4 + math.cos(a) * 1.8, 0, 2 + math.sin(a) * 1.8)], 0.12, 0.12, M["Pole"], 6, False)
        cyl(1.0, 6, (-4, 4, 2), M["Brass"], d2=1.4, axis="Z", verts=16)
        cyl(1.5, 0.3, (-4, 4, 5), M["Rock"], axis="Z", verts=16)
        return
    rnd = random.Random(24)
    sphere(5.2, (0, 3, 0), M["Rock"], 18, 12)
    for k in range(14):
        a, b = rnd.uniform(0, 6.28), rnd.uniform(-1, 1)
        sphere(rnd.uniform(1.0, 1.8), (math.cos(a) * math.cos(b) * 2.4, 3 + math.sin(b) * 2.4, math.sin(a) * math.cos(b) * 2.4), M["Rock"], 8, 5)
    for k in range(6):
        a = k * 1.05
        tube([(math.cos(a) * 2.3, 1 + k * 0.7, math.sin(a) * 2.3), (math.cos(a + 0.6) * 2.5, 1.6 + k * 0.7, math.sin(a + 0.6) * 2.5)], 0.15, 0.1, M["Glow"], 5, False)
    halves(piece, "X", M["Glow"])


# 25 Pendulum Hall: a giant pendulum swings into a bronze bell; the bell rings and the ball drops out of it.
@prop(25, "Frame", "Pendulum", "Bell")
def pendulum(piece):
    M = mats(Brass=(220, 170, 70), Dark=(70, 50, 40), Glow=(100, 240, 230), Bronze=(180, 110, 60))
    if piece == "Pendulum":  # pivot at (-7, 20, -2), bob at the bottom (y 4)
        cyl(0.4, 16, (-7, 12, -2), M["Brass"], verts=10)
        cyl(3.4, 0.8, (-7, 4, -2), M["Brass"], axis="Z", verts=24)
        cyl(2.0, 0.9, (-7, 4, -2), M["Glow"], axis="Z", verts=24)
        sphere(1, (-7, 20, -2), M["Dark"], 10, 6)
        return
    if piece == "Bell":  # bell hanging at (0, 13, -2), mouth down at y 9; the ball drops out of it
        lathe([(0.01, 14.2), (1.4, 14.0), (1.8, 12.8), (2.2, 11), (3.2, 9.4), (3.3, 9.0), (2.9, 9.0), (2.0, 10.6), (1.5, 12.6), (0.01, 13.4)], (0, 0, -2), M["Bronze"], 28)
        torus(6.0, 0.3, (0, 9.4, -2), M["Brass"])
        torus(4.4, 0.2, (0, 11.2, -2), M["Brass"])
        cyl(0.6, 1.4, (0, 14.8, -2), M["Dark"])
        return
    for s in (-1, 1):  # gothic gantry
        box((1.2, 22, 1.2), (s * 10, 11, -2), M["Dark"], 0.1)
        cog((s * 10, 18, -1.3), 3, 12, 0.3, M["Brass"], axis="Z")
    box((22, 1.2, 1.6), (0, 21.6, -2), M["Dark"], 0.1)
    box((1, 6.4, 1), (0, 18.2, -2), M["Dark"], 0.1)
    for x in (-6, 6):
        cog((x, 21.6, -1.0), 2.2, 10, 0.25, M["Brass"], axis="Z")


# 0 Horizon ring shared by every ball-drop scene: far mountains (snow caps) and nearer rolling hills, recoloured per
# sky in Luau (slots Far / Near / Snow); radius ~330 / ~230 around the stage, the fog blends them into the sky.
@prop(0, "Horizon")
def horizon(piece):
    M = mats(Far=(90, 100, 140), Near=(70, 110, 90), Snow=(240, 245, 255))
    rnd = random.Random(7)
    for k in range(44):
        a = k * 2 * math.pi / 44 + rnd.uniform(-0.04, 0.04)
        r = rnd.uniform(310, 350)
        h = rnd.uniform(45, 120)
        w = rnd.uniform(45, 80)
        x, z = math.cos(a) * r, math.sin(a) * r
        cone((x, -2, z), (0, 1, 0), h, w, 2, M["Far"], 7)
        if h > 85:
            cone((x, -2 + h * 0.72, z), (0, 1, 0), h * 0.28 + 1, w * 0.3, 1.6, M["Snow"], 7)
    for k in range(36):
        a = k * 2 * math.pi / 36 + rnd.uniform(-0.05, 0.05)
        r = rnd.uniform(220, 250)
        sphere(rnd.uniform(60, 100), (math.cos(a) * r, -8, math.sin(a) * r), M["Near"], 14, 8, (1, rnd.uniform(0.3, 0.5), 1))
