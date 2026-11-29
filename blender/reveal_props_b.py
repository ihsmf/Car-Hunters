"""Ball-drop props, tables 26-50 (see reveal_props.py for the conventions)."""
import math, random
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot
from ball_parts import cone, tube, leaf, cloud, star_shape, eyes
from reveal_props import prop, halves, cut, spin, built, cog, radial

GOLD = (255, 196, 60)


# 26 Rain Garden: a rain cloud waters a sprout; it shoots up into a flower whose heart is the ball.
@prop(26, "Cloud", "Plant", "Bed")
def rain_garden(piece):
    M = mats(Cloud=(150, 160, 190), Stem=(70, 170, 70), Leaf=(110, 210, 90), Petal=(255, 200, 70), Glow=(255, 240, 160), Soil=(110, 75, 50), Stone=(170, 170, 160))
    if piece == "Cloud":  # centred at the origin; the scene hangs it overhead
        cloud((0, 0, 0), 6, M["Cloud"], 8, 26)
        cloud((-3.5, -0.6, 1), 4, M["Cloud"], 6, 27)
        cloud((3.6, -0.4, -0.6), 4.4, M["Cloud"], 6, 28)
        return
    if piece == "Bed":
        cyl(12, 0.6, (0, 0.1, 0), M["Soil"], verts=36)
        for k in range(16):
            a = k * 2 * math.pi / 16
            sphere(1.4, (math.cos(a) * 6.2, 0.4, math.sin(a) * 6.2), M["Stone"], 8, 6, (1, 0.6, 1))
        return
    # plant grows from the origin (the scene scales it from 0): stem to y 1.6, a flower around the ball (0, 3, 0)
    tube([(0, 0, 0), (0.3, 0.8, 0), (0, 1.6, 0)], 0.35, 0.3, M["Stem"])
    for s in (-1, 1):
        leaf((0, 0.6, 0), (s, 0.6, 0.2), 2.6, 1.2, M["Leaf"], 0.35)
    for k in range(12):
        a = k * 2 * math.pi / 12
        leaf((math.cos(a) * 0.8, 1.7, math.sin(a) * 0.8), (math.cos(a), 0.55, math.sin(a)), 3.2, 1.6, M["Petal"], 0.4)
    torus(3.4, 0.35, (0, 1.6, 0), M["Glow"])


# 27 Waterlily Steps: three terraced pools stepping down to the camera; the ball bounces down them.
@prop(27, "Steps")
def lily_steps(piece):
    M = mats(Stone=(190, 185, 200), Water=(90, 190, 230), Pad=(70, 170, 80), Petal=(255, 140, 180), Glow=(255, 230, 140))
    for i, (y, z, r) in enumerate(((8.4, -14, 6.5), (4.6, -7, 6), (0.8, 0, 5.5))):
        cyl(r * 2, y, (0, y / 2, z), M["Stone"], verts=32)
        cyl(r * 2 - 1.2, 0.3, (0, y + 0.05, z), M["Water"], verts=32)
        torus(r * 2 - 0.5, 0.5, (0, y + 0.1, z), M["Stone"])
        for k in range(3):
            a = k * 2.1 + i
            x, zz = math.cos(a) * r * 0.55, z + math.sin(a) * r * 0.55
            cyl(2.2, 0.15, (x, y + 0.25, zz), M["Pad"], verts=16)
            if k == 0:
                for j in range(6):
                    b = j * math.pi / 3
                    leaf((x, y + 0.35, zz), (math.cos(b), 0.7, math.sin(b)), 1.0, 0.5, M["Petal"], 0.4)
                sphere(0.4, (x, y + 0.5, zz), M["Glow"], 8, 6)
        box((2.4, 0.5, 2.2), (0, y + 0.1, z + r - 0.4), M["Water"], 0.1)  # spillway lip toward the next pool


# 28 Joystick Alley: a giant pinball table; the plunger fires, bumpers ping, the flippers bat the ball out.
@prop(28, "Table", "FlipL", "FlipR")
def pinball(piece):
    M = mats(Body=(40, 30, 80), Field=(30, 60, 140), Glow=(255, 60, 200), Neon=(60, 255, 230), Chrome=(220, 225, 240))
    if piece in ("FlipL", "FlipR"):  # flipper pivots at (-/+2.4, 2.9, -3.2); lie on the field, pointing inward
        s = -1 if piece == "FlipL" else 1
        tube([(s * 2.4, 2.9, -3.2), (s * 0.7, 2.75, -2.7)], 0.45, 0.25, M["Chrome"], 10)
        return
    # play-field tilted up toward the back: front edge y 2.5 at z -2, back edge y 8 at z -20
    tilt = math.degrees(math.atan2(5.5, 18))
    o = box((9, 0.5, 18.8), (0, 5.2, -11), M["Field"], 0.05)
    rot(o, rx=tilt)
    for s in (-1, 1):
        rot(box((0.6, 1.6, 19), (s * 4.7, 5.9, -11), M["Body"], 0.1), rx=tilt)
        rot(box((0.15, 0.4, 18.5), (s * 4.4, 6.6, -11), M["Neon"], 0), rx=tilt)
    for (x, z) in ((-2, -13), (2, -13), (0, -16), (0, -10)):
        y = 2.5 + (-2 - z) * 5.5 / 18
        cyl(1.6, 1.0, (x, y + 0.6, z), M["Glow"], verts=16)
        cyl(1.9, 0.3, (x, y + 1.15, z), M["Chrome"], verts=16)
    box((10, 2.6, 1.2), (0, 9.3, -20.4), M["Body"], 0.2)
    box((8, 1.6, 0.3), (0, 9.5, -19.75), M["Neon"], 0.05)
    for s in (-1, 1):
        box((1.2, 2.6, 1.2), (s * 4.4, 1.3, -2.6), M["Body"], 0.1)
        box((1.2, 2.6, 1.2), (s * 4.4, 4.0, -19.4), M["Body"], 0.1)
    rot(box((0.7, 0.6, 3.4), (-2.9, 3.0, -4.6), M["Neon"], 0.05), ry=35, rx=tilt)
    rot(box((0.7, 0.6, 3.4), (2.9, 3.0, -4.6), M["Neon"], 0.05), ry=-35, rx=tilt)


# 29 Saucer Bay: a flying saucer lowers the ball on its tractor beam.
@prop(29, "Ufo")
def ufo(piece):
    M = mats(Hull=(190, 200, 215), Dark=(60, 70, 90), Glass=(140, 240, 220), Glow=(120, 255, 150), Light=(255, 230, 100))
    # centre of the saucer at the origin
    sphere(12, (0, 0, 0), M["Hull"], 36, 14, (1, 0.22, 1))
    torus(12.2, 0.5, (0, 0, 0), M["Dark"])
    sphere(5, (0, 1.0, 0), M["Glass"], 24, 12, (1, 0.8, 1))
    cyl(4, 0.8, (0, -1.4, 0), M["Dark"], verts=24)
    cyl(3, 0.3, (0, -1.85, 0), M["Glow"], verts=24)
    for k in range(10):
        a = k * 2 * math.pi / 10
        sphere(0.7, (math.cos(a) * 5.3, -0.25, math.sin(a) * 5.3), M["Light"], 8, 6)
    for k in range(3):
        a = k * 2 * math.pi / 3
        tube([(math.cos(a) * 3, -1, math.sin(a) * 3), (math.cos(a) * 4.2, -3, math.sin(a) * 4.2)], 0.18, 0.15, M["Dark"], 6)
        cyl(1, 0.2, (math.cos(a) * 4.2, -3.1, math.sin(a) * 4.2), M["Dark"], verts=10)


# 30 Sapphire Court: a rough geode on a marble plinth cracks open into blue crystals.
@prop(30, "A", "B", "Plinth")
def geode(piece):
    M = mats(Rock=(120, 110, 105), Crag=(90, 82, 80), Crystal=(70, 120, 255), Glow=(140, 200, 255), Marble=(235, 232, 245), Gold=GOLD)
    if piece == "Plinth":
        lathe([(3.2, 0), (3.2, 0.4), (2.4, 0.6), (2.0, 1.2), (2.6, 1.4), (2.8, 1.6), (0.01, 1.6)], (0, -1.6, 0), M["Marble"], 8)
        torus(5.4, 0.2, (0, 0.0, 0), M["Gold"])
        for x in (-9, 9):
            lathe([(1.4, 0), (1.1, 0.5), (1.0, 8), (1.4, 8.6), (0.01, 8.8)], (x, -1.6, -6), M["Marble"], 12)
            star_shape((x, 7.8, -4.6), (0, 0, 1), 0.8, 0.35, 0.15, M["Glow"])
        return
    rnd = random.Random(30)
    sphere(6.2, (0, 3, 0), M["Rock"], 22, 12, (1, 0.95, 1))
    for k in range(18):
        a, b = rnd.uniform(0, 6.28), rnd.uniform(-1.1, 1.1)
        sphere(rnd.uniform(1, 1.8), (math.cos(a) * math.cos(b) * 2.9, 3 + math.sin(b) * 2.8, math.sin(a) * math.cos(b) * 2.9), M["Crag"], 7, 5)
    for k in range(16):  # crystal spikes inside, pointing to the centre (show on the cut)
        a, b = rnd.uniform(0, 6.28), rnd.uniform(-1, 1)
        p = (math.cos(a) * math.cos(b) * 2.4, 3 + math.sin(b) * 2.4, math.sin(a) * math.cos(b) * 2.4)
        cone(p, (-p[0], 3 - p[1], -p[2]), 1.3, 0.45, 0.02, M["Crystal"], 6)
    halves(piece, "X", M["Glow"])


# 31 Maple Canopy: a great maple with a sap bucket; a leaf tornado whirls and the bucket spits out the ball.
@prop(31, "Tree", "Bucket")
def maple(piece):
    M = mats(Bark=(110, 70, 45), Red=(230, 70, 40), Orange=(255, 150, 40), Metal=(170, 175, 185), Syrup=(200, 110, 30))
    if piece == "Bucket":  # hanging on the trunk's front at (-4, 2.4, -3.2)
        cyl(2.0, 2.2, (-4, 2.4, -2.6), M["Metal"], d2=2.4, verts=16)
        cyl(2.1, 0.2, (-4, 3.4, -2.6), M["Syrup"], verts=16)
        tube([(-4, 4.4, -3.4), (-4, 4.4, -2.6), (-4, 3.6, -2.4)], 0.12, 0.12, M["Metal"], 6)
        return
    lathe([(2.6, 0), (1.8, 1.2), (1.6, 7), (1.2, 10), (0.01, 10.6)], (-4, 0, -6), M["Bark"], 14)
    for d in ((1, 0.8, 0.3), (-1, 0.9, -0.2), (0.2, 1, 1), (0, 1, -1)):
        tube([(-4, 8, -6), (-4 + d[0] * 4, 8 + d[1] * 3.5, -6 + d[2] * 3)], 0.7, 0.35, M["Bark"])
    rnd = random.Random(31)
    for k in range(16):
        a, h = rnd.uniform(0, 6.28), rnd.uniform(10, 15)
        sphere(rnd.uniform(3.6, 5.4), (-4 + math.cos(a) * rnd.uniform(1, 5), h, -6 + math.sin(a) * rnd.uniform(1, 4)), M["Red" if k % 2 else "Orange"], 10, 6)
    for k in range(6):
        a = k * 1.05
        tube([(-4 + math.cos(a) * 2, 0.4, -6 + math.sin(a) * 2), (-4 + math.cos(a) * 4, 0, -6 + math.sin(a) * 4)], 0.7, 0.3, M["Bark"])


# 32 Windmill Lock: the windmill's sails spin, a grain sack drops off the hoist and the ball rolls out.
@prop(32, "Mill", "Sails", "Sack")
def windmill(piece):
    M = mats(Brick=(220, 200, 170), Roof=(140, 60, 40), Wood=(130, 85, 45), Cloth=(250, 245, 230), Sack=(200, 170, 110), Rope=(150, 110, 60))
    if piece == "Sails":  # hub at (0, 14, -5.2) facing +Z, four sails
        cyl(1.4, 1, (0, 14, -4.9), M["Wood"], axis="Z", verts=12)
        for k in range(4):
            a = k * math.pi / 2 + 0.4
            d = (math.cos(a), math.sin(a))
            tube([(d[0] * 0.5, 14 + d[1] * 0.5, -4.6), (d[0] * 9, 14 + d[1] * 9, -4.6)], 0.25, 0.2, M["Wood"], 6, False)
            perp = (-d[1], d[0])
            for j in range(6):
                r = 2.5 + j * 1.1
                c = (d[0] * r + perp[0] * 1.0, 14 + d[1] * r + perp[1] * 1.0, -4.55)
                o = box((1.0, 1.9, 0.1), c, M["Cloth"], 0)
                rot(o, rz=math.degrees(a) - 90)
        return
    if piece == "Sack":  # hanging from the hoist beam at (3.2, 9, -2.4), body centred at (3.2, 6, -2.4)
        sphere(3.2, (3.2, 6, -2.4), M["Sack"], 14, 10, (1, 1.3, 0.9))
        cone((3.2, 7.6, -2.4), (0, 1, 0), 0.8, 0.7, 0.3, M["Sack"], 10)
        tube([(3.2, 8.3, -2.4), (3.2, 9.4, -2.4)], 0.08, 0.08, M["Rope"], 6, False)
        return
    lathe([(4.6, 0), (4.0, 10), (3.6, 12), (0.01, 12)], (0, 0, -9), M["Brick"], 8)
    cone((0, 12, -9), (0, 1, 0), 4.2, 4.3, 0.5, M["Roof"], 8)
    box((2.4, 3.6, 0.4), (0, 1.8, -5.2), M["Wood"], 0.05)
    for y in (5, 8.5):
        box((1.6, 1.6, 0.3), (0, y, -5.4), M["Wood"], 0.05)
    cyl(0.5, 4, (0, 14, -7), M["Wood"], axis="Z", verts=10)
    box((4.6, 0.6, 0.6), (2.0, 9.6, -2.4), M["Wood"], 0.05)  # hoist beam
    box((0.6, 9.6, 0.6), (4.2, 4.8, -2.4), M["Wood"], 0.05)


# 33 Ribbon Carnival: a jack-in-the-box springs open; the jester tosses the ball out.
@prop(33, "Box", "Lid", "Jack")
def jack_box(piece):
    M = mats(Red=(235, 60, 80), Yellow=(255, 210, 60), Blue=(70, 140, 255), White=(255, 250, 240), Ink=(30, 30, 30), Spot=(255, 255, 255))
    if piece == "Lid":  # hinge at the back top edge (y 4.6, z -2.4)
        box((5, 0.5, 5), (0, 4.85, 0), M["Yellow"], 0.12)
        star_shape((0, 5.2, 0), (0, 1, 0), 1.4, 0.6, 0.2, M["Red"])
        return
    if piece == "Jack":  # spring from the floor of the box (y 0.6) up to the jester head at y ~6
        for k in range(10):
            torus(1.8, 0.25, (0, 0.8 + k * 0.42, 0), M["White"])
        sphere(3.2, (0, 6.2, 0), M["White"], 20, 12)
        eyes((0, 6.6, 1.2), (0, 0, 1), 0.55, M)
        sphere(0.8, (0, 6.1, 1.6), M["Red"], 10, 6)
        for k in range(3):  # jester hat with bells
            a = -0.9 + k * 0.9
            tube([(0, 7.4, 0), (math.sin(a) * 1.6, 8.6, 0), (math.sin(a) * 2.6, 8.0, 0.2)], 0.7, 0.2, [M["Red"], M["Blue"], M["Yellow"]][k], 8)
            sphere(0.6, (math.sin(a) * 2.6, 7.8, 0.2), M["Yellow"], 8, 6)
        torus(3.2, 0.4, (0, 5.0, 0), M["Blue"])
        return
    box((5, 4.4, 5), (0, 2.2, 0), M["Red"], 0.12)
    for s in (-1, 1):
        box((5.1, 0.4, 0.4), (0, 0.3, s * 2.4), M["Yellow"], 0.05)
        box((0.4, 0.4, 5.1), (s * 2.4, 4.3, 0), M["Yellow"], 0.05)
    for f, (n, c) in enumerate((((0, 0, 1), M["Blue"]), ((1, 0, 0), M["Yellow"]), ((-1, 0, 0), M["Blue"]))):
        star_shape((n[0] * 2.55, 2.3, n[2] * 2.55), n, 1.2, 0.5, 0.12, c)
    cyl(0.4, 1.2, (2.9, 2.2, 0), M["Yellow"], axis="X")
    rot(box((0.25, 1.4, 0.25), (3.5, 1.7, 0), M["Yellow"], 0.05), rz=0)


# 34 Seahorse Reef: a big seahorse carries the ball curled in its tail out of the kelp.
@prop(34, "Horse", "Kelp")
def seahorse(piece):
    M = mats(Body=(255, 170, 60), Belly=(255, 220, 140), Fin=(255, 120, 90), Ink=(30, 30, 30), Spot=(255, 255, 255))
    if piece == "Kelp":
        Mk = mats(Kelp=(60, 150, 80), Kelp2=(100, 190, 90), Sand=(230, 210, 160), Shell=(255, 200, 220))
        cyl(26, 0.4, (0, -0.2, -2), Mk["Sand"], verts=36)
        rnd = random.Random(34)
        for k in range(10):
            x, z = rnd.uniform(-12, 12), rnd.uniform(-12, -2)
            pts = [(x + math.sin(j * 0.9 + k) * 0.6, j * 1.6, z) for j in range(rnd.randint(5, 9))]
            tube(pts, 0.35, 0.2, Mk["Kelp" if k % 2 else "Kelp2"], 6, False)
            for j in range(1, len(pts), 3):
                leaf(pts[j], (1 if j % 4 == 1 else -1, 0.6, 0), 1.6, 0.6, Mk["Kelp2"], 0.2)
        for k in range(5):
            star_shape((rnd.uniform(-9, 9), 0.1, rnd.uniform(-8, 3)), (0, 1, 0), 0.8, 0.35, 0.2, Mk["Shell"])
        return
    # the ball sits at the origin; the tail curls around it from below, body rises above, head at y ~ +9
    pts = [(math.cos(a) * 2.0, math.sin(a) * 2.0, 0) for a in [math.radians(d) for d in range(-60, 260, 40)]]
    pts.append((-0.4, 3.0, 0))
    tube(pts, 0.25, 0.75, M["Body"], 10)
    tube([(-0.4, 3.0, 0), (0.6, 5.0, 0), (1.2, 7.0, 0), (0.6, 8.6, 0)], 1.1, 1.0, M["Body"], 14)
    sphere(2.8, (0.8, 9.4, 0), M["Body"], 16, 10)
    tube([(1.6, 9.6, 0), (3.6, 9.2, 0)], 0.5, 0.25, M["Body"], 10)
    for y in (4.2, 5.4, 6.6, 7.8):
        torus(2.0, 0.18, (0.9, y, 0), M["Belly"])
    eyes((1.8, 10.0, 0), (0.3, 0, 1), 0.6, M)
    for k in range(5):
        cone((0.4 - k * 0.2, 6.5 + k * 0.8, 0), (-1, 0.4, 0), 1.0, 0.3, 0.02, M["Fin"], 6)
    leaf((0.4, 6, 0.8), (-0.3, 0.2, 1), 1.6, 1.0, M["Fin"], 0.2)


# 35 Agave Canyon: a mine cart bursts out of a canyon tunnel on its rails, the ball riding in it.
@prop(35, "Canyon", "Cart")
def mine_cart(piece):
    M = mats(Rock=(200, 110, 70), Dark=(140, 70, 45), Wood=(120, 80, 45), Iron=(80, 80, 90), Agave=(110, 170, 140), Glow=(255, 200, 90))
    if piece == "Cart":  # cart body around the ball (0, 3, 0), wheels on the rails at y 0.6
        box((3.8, 2.2, 4.6), (0, 2.1, 0), M["Wood"], 0.12)
        box((3.4, 0.3, 4.2), (0, 2.35, 0), M["Dark"], 0)
        for y in (1.2, 3.1):
            box((3.9, 0.25, 4.7), (0, y, 0), M["Iron"], 0)
        for x in (-1.6, 1.6):
            for z in (-1.4, 1.4):
                cyl(1.2, 0.3, (x * 1.05, 0.6, z), M["Iron"], axis="X", verts=12)
        cyl(0.5, 0.6, (1.9, 3.4, 2.2), M["Glow"], verts=8)
        return
    for s in (-1, 1):  # canyon walls and a tunnel mouth at z -16, rails from the tunnel to the stage
        box((10, 18, 40), (s * 13, 9, -8), M["Rock"], 0.6)
        for y in (3, 8, 13):
            box((10.4, 0.6, 40.4), (s * 13, y, -8), M["Dark"], 0)
    box((16, 18, 6), (0, 9, -22), M["Rock"], 0.6)
    box((6, 6.5, 0.6), (0, 3.25, -18.8), M["Dark"], 0)
    for x in (-3.4, 3.4):
        box((0.9, 7, 0.9), (x, 3.5, -18.4), M["Wood"], 0.05)
    box((7.8, 0.9, 0.9), (0, 7, -18.4), M["Wood"], 0.05)
    for x in (-1.6, 1.6):
        box((0.25, 0.25, 26), (x * 1.05, 0.25, -7), M["Iron"], 0)
    for z in range(-19, 6, 2):
        box((4.6, 0.2, 0.6), (0, 0.1, z), M["Wood"], 0)
    for (x, z) in ((-6, 2), (6.5, -4), (-6.5, -10)):
        for k in range(9):
            a = k * 0.7
            cone((x, 0, z), (math.cos(a) * 0.7, 1, math.sin(a) * 0.7), 2.6, 0.45, 0.02, M["Agave"], 5)


# 36 Glacier Observatory: an ice-domed observatory opens its shutters; the telescope beam condenses a star.
@prop(36, "Base", "DomeL", "DomeR", "Scope")
def observatory(piece):
    M = mats(Ice=(200, 235, 255), Snow=(250, 252, 255), Metal=(140, 160, 190), Dark=(50, 60, 90), Glow=(130, 230, 255))
    if piece in ("DomeL", "DomeR"):  # dome on the drum top (y 8) at (0, 8, -10); the halves slide apart along x
        sphere(10, (0, 8, -10), M["Metal"], 28, 14)
        cut((0, 8, 0), (0, 1, 0))
        o = torus(10.1, 0.25, (0, 8, -10), M["Dark"], axis="X")  # the shutter seam rib
        halves("A" if piece == "DomeL" else "B", "X", M["Dark"], (0, 0, -10))
        return
    if piece == "Scope":  # pivot at (0, 9, -10), tube aimed up and forward
        cyl(1.6, 9, (0, 12.5, -8.5), M["Snow"], d2=2.2, verts=16)
        rot(built()[-1], rx=35)
        cyl(2.2, 1.4, (0, 9, -10), M["Dark"], axis="X", verts=16)
        return
    cyl(12, 8, (0, 4, -10), M["Ice"], verts=32)
    torus(12, 0.6, (0, 8, -10), M["Snow"])
    box((3.4, 4.4, 1), (0, 2.2, -4.2), M["Dark"], 0.1)
    for k in range(10):
        a = k * 2 * math.pi / 10
        cone((math.cos(a) * 6.4, 0, -10 + math.sin(a) * 6.4), (0, 1, 0), 2 + (k % 3), 0.6, 0.02, M["Ice"], 6)
    for k in range(6):
        a = k * math.pi / 3 + 0.3
        box((0.8, 1.6, 0.2), (math.cos(a) * 6.05, 5.6, -10 + math.sin(a) * 6.05), M["Glow"], 0)


# 37 Magma Pipes: the pressure gauge redlines, the wheel valve spins, the pipe blows the ball out.
@prop(37, "Pipes", "Wheel", "Needle")
def magma_pipes(piece):
    M = mats(Iron=(70, 66, 75), Copper=(200, 110, 60), Glow=(255, 120, 30), Face=(250, 240, 220), Red=(220, 40, 40))
    if piece == "Wheel":  # valve wheel at (3.4, 7, -3.4) facing +Z
        torus(2.6, 0.3, (3.4, 7, -3.4), M["Red"], axis="X")
        spin([built()[-1]], 90, "Y", (3.4, 7, -3.4))
        for k in range(3):
            o = box((2.4, 0.22, 0.22), (3.4, 7, -3.4), M["Red"], 0)
            rot(o, rz=k * 60)
        return
    if piece == "Needle":  # gauge centre (-3.4, 9, -3.0)
        rot(box((0.18, 1.5, 0.08), (-3.4, 9.6, -2.95), M["Red"], 0), rz=0)
        sphere(0.35, (-3.4, 9, -2.9), M["Iron"], 8, 6)
        return
    # a big elbow pipe whose mouth points at the stage (outlet at (0, 3, -3) facing +Z)
    tube([(-8, 1.5, -10), (-8, 9, -10), (-3, 12, -8), (0, 9, -6), (0, 4, -5), (0, 3, -3.5)], 2.2, 2.2, M["Iron"], 16)
    for p in ((-8, 4, -10), (-8, 8, -10), (0, 7, -5.6)):
        torus(5.2, 0.6, p, M["Copper"])
    o = torus(5.2, 0.6, (0, 3, -3.4), M["Copper"], axis="X")
    spin([o], 90, "Y", (0, 3, -3.4))
    cyl(4.4, 0.5, (0, 3, -3.2), M["Glow"], axis="Z", verts=20)
    tube([(8, 0, -9), (8, 6, -9), (3.4, 7, -6), (3.4, 7, -3.4)], 1.2, 1.2, M["Copper"], 12)
    cyl(4, 0.6, (-3.4, 9, -3.4), M["Iron"], axis="Z", verts=24)
    cyl(3.4, 0.2, (-3.4, 9, -3.1), M["Face"], axis="Z", verts=24)
    for k in range(5):
        a = math.radians(-60 + k * 30)
        rot(box((0.12, 0.5, 0.05), (-3.4 + math.sin(a) * 1.3, 9 + math.cos(a) * 1.3, -3.0), M["Red" if k == 4 else "Iron"], 0), rz=-math.degrees(a))
    tube([(-3.4, 7.2, -3.4), (-3.4, 5, -4.4), (-1.4, 4.4, -5.2)], 0.3, 0.3, M["Iron"], 8)


# 38 Tea Terrace: a porcelain teapot pours; the ball rises out of a giant tea cup.
@prop(38, "Pot", "Cup")
def teapot(piece):
    M = mats(Porcelain=(245, 245, 250), Blue=(60, 110, 200), Gold=GOLD, Tea=(170, 110, 40), Jade=(110, 200, 160))
    if piece == "Pot":  # body at (-5, 9, -3); tilt pivot at its centre
        lathe([(0.01, 6.6), (2.2, 6.7), (3.0, 8.0), (3.1, 9.4), (2.4, 10.8), (1.4, 11.2), (0.01, 11.2)], (-5, 0, -3), M["Porcelain"], 24)
        lathe([(1.5, 11.2), (1.2, 11.7), (0.01, 11.9)], (-5, 0, -3), M["Blue"], 16)
        sphere(0.6, (-5, 12, -3), M["Gold"], 8, 6)
        tube([(-2.6, 8.2, -3), (-1.2, 9.2, -3), (-0.6, 10.6, -3)], 0.6, 0.35, M["Porcelain"], 10)
        tube([(-7.6, 10.2, -3), (-9.2, 9.8, -3), (-9.0, 8.0, -3), (-7.8, 7.6, -3)], 0.35, 0.35, M["Porcelain"], 10)
        for y in (7.6, 10.4):
            torus(2 * (2.6 if y < 9 else 2.3), 0.2, (-5, y, -3), M["Blue"])
        return
    lathe([(0.01, 0), (1.6, 0), (1.4, 0.4), (2.6, 0.8), (3.6, 2.4), (3.9, 4.2), (3.7, 4.3), (3.3, 2.6), (2.2, 1.2), (0.01, 1.1)], (0, 0, 0), M["Porcelain"], 32)
    cyl(6.8, 0.2, (0, 3.6, 0), M["Tea"], verts=32)
    torus(7.8, 0.22, (0, 4.25, 0), M["Gold"])
    torus(6.4, 0.2, (0, 2.4, 0), M["Blue"])
    tube([(3.7, 3.6, 0), (5.2, 3.4, 0), (5.2, 1.8, 0), (3.4, 1.6, 0)], 0.35, 0.35, M["Porcelain"], 10)
    cyl(10, 0.4, (0, 0, 0), M["Porcelain"], verts=36)
    torus(9.6, 0.2, (0, 0.2, 0), M["Blue"])
    for k in range(6):
        leaf((math.cos(k) * 4.4, 0.3, math.sin(k) * 4.4), (math.cos(k), 0.2, math.sin(k)), 1.2, 0.6, M["Jade"], 0.2)


# 39 Comet Outpost: the radar dish swings and locks on; a comet streaks down into the catch net.
@prop(39, "Base", "Dish", "Net")
def comet_outpost(piece):
    M = mats(Hull=(220, 225, 235), Dark=(60, 66, 80), Glow=(120, 220, 255), Orange=(255, 150, 50), Net=(180, 230, 255))
    if piece == "Dish":  # dish on a yoke, pivot at (-7, 10, -6)
        sphere(9, (-7, 10, -6), M["Hull"], 24, 12, (1, 0.35, 1))
        cut((-7, 10, -6), (0, 1, 0), M["Dark"])
        cone((-7, 10.2, -6), (0, 1, 0), 3, 0.3, 0.1, M["Dark"], 8)
        sphere(0.8, (-7, 13.4, -6), M["Glow"], 8, 6)
        cyl(1, 2, (-7, 9, -6), M["Dark"], verts=10)
        return
    if piece == "Net":  # a hoop net in front of the stage, ball lands in it at (0, 3, 0)
        torus(6, 0.3, (0, 3.2, 0), M["Orange"])
        for k in range(10):
            a = k * 2 * math.pi / 10
            tube([(math.cos(a) * 3, 3.2, math.sin(a) * 3), (math.cos(a) * 1.2, 1.4, math.sin(a) * 1.2), (0, 1.0, 0)], 0.06, 0.06, M["Net"], 5, False)
        for r, y in ((2.2, 2.4), (1.3, 1.6)):
            torus(2 * r, 0.06, (0, y, 0), M["Net"])
        for k in range(3):
            a = k * 2.1 + 0.5
            tube([(math.cos(a) * 3, 3.2, math.sin(a) * 3), (math.cos(a) * 3.8, 0, math.sin(a) * 3.8)], 0.15, 0.15, M["Dark"], 6)
        return
    cyl(10, 4, (-7, 2, -6), M["Hull"], verts=24)
    sphere(10, (-7, 4, -6), M["Hull"], 24, 12, (1, 0.4, 1))
    torus(10.2, 0.4, (-7, 4, -6), M["Orange"])
    cyl(1.4, 4, (-7, 6.5, -6), M["Dark"], verts=12)
    for k in range(6):
        a = k * math.pi / 3
        box((1.2, 0.8, 0.2), (-7 + math.cos(a) * 5.05, 2.4, -6 + math.sin(a) * 5.05), M["Glow"], 0)
    tube([(6, 0, -10), (6, 14, -10)], 0.3, 0.15, M["Dark"], 6)
    sphere(0.8, (6, 14.2, -10), M["Orange"], 8, 6)


# 40 Copper Turbine: the turbine spools up; its glowing core capsule cracks and ejects the ball.
@prop(40, "Housing", "Rotor", "CoreA", "CoreB")
def turbine(piece):
    M = mats(Copper=(210, 120, 60), Dark=(60, 50, 55), Brass=(230, 180, 80), Glow=(90, 240, 255), Glass=(170, 230, 255))
    if piece == "Rotor":  # hub at (0, 10, -7), blades in the XY plane
        cyl(2, 1.2, (0, 10, -7), M["Brass"], axis="Z", verts=16)
        for k in range(8):
            a = k * math.pi / 4
            o = box((1.4, 5.6, 0.25), (math.cos(a) * 3.6, 10 + math.sin(a) * 3.6, -7), M["Copper"], 0.08)
            rot(o, rz=math.degrees(a) - 90, ry=18)
        return
    if piece in ("CoreA", "CoreB"):  # capsule around the ball (0, 3, 0) in a cradle, split on X
        cyl(4.6, 4.6, (0, 3, 0), M["Glass"], verts=24)
        for y in (0.9, 5.1):
            cyl(5.2, 0.6, (0, y, 0), M["Brass"], verts=24)
        for k in range(6):
            a = k * math.pi / 3
            box((0.3, 4.4, 0.3), (math.cos(a) * 2.45, 3, math.sin(a) * 2.45), M["Brass"], 0)
        torus(4.8, 0.2, (0, 3, 0), M["Glow"])
        halves(piece, "X", M["Glow"])
        return
    torus(16, 1.6, (0, 10, -7), M["Copper"], axis="X")
    spin([built()[-1]], 90, "Y", (0, 10, -7))
    torus(15.4, 0.4, (0, 10, -6.2), M["Brass"], axis="X")
    spin([built()[-1]], 90, "Y", (0, 10, -6.2))
    for s in (-1, 1):
        box((1.6, 10, 2), (s * 6.4, 5, -7), M["Dark"], 0.1)
        cog((s * 9.4, 4, -6), 3.6, 12, 0.5, M["Brass"], axis="Z")
    box((16, 1, 4), (0, 0.5, -7), M["Dark"], 0.1)
    for k in range(6):
        tube([(-6 + k * 2.4, 1, -4.6), (-6 + k * 2.4, 0.4, -2), (-1 + k * 0.4, 0.3, -0.8)], 0.2, 0.2, M["Copper"], 6)


# 41 Thunder Spires: three tesla spires charge; arcs meet over the stage and the ball forms from plasma.
@prop(41, "Spires", "Ring")
def tesla(piece):
    M = mats(Metal=(110, 120, 150), Coil=(200, 140, 70), Dark=(40, 44, 60), Glow=(170, 255, 120), Orb=(220, 230, 255))
    if piece == "Ring":  # levitating ring around the ball
        torus(6.4, 0.35, (0, 3, 0), M["Glow"])
        for k in range(6):
            a = k * math.pi / 3
            sphere(0.6, (math.cos(a) * 3.2, 3, math.sin(a) * 3.2), M["Metal"], 8, 6)
        return
    for k in range(3):
        a = math.radians(90 + k * 120)
        x, z = math.cos(a) * 9, math.sin(a) * 9 - 2
        lathe([(2.4, 0), (1.6, 1.2), (1.0, 3), (0.8, 10), (0.5, 12), (0.01, 12.4)], (x, 0, z), M["Metal"], 12)
        for j in range(8):
            torus(2.6 - j * 0.1, 0.2, (x, 3.4 + j * 0.8, z), M["Coil"])
        torus(3.6, 0.7, (x, 12.6, z), M["Orb"])
        sphere(1.6, (x, 12.8, z), M["Glow"], 12, 8)
    cyl(26, 0.4, (0, -0.2, -2), M["Dark"], verts=36)
    for k in range(3):
        a = math.radians(90 + k * 120)
        tube([(math.cos(a) * 7, 0.1, math.sin(a) * 7 - 2), (math.cos(a) * 2.5, 0.1, math.sin(a) * 2.5)], 0.18, 0.18, M["Glow"], 6, False)


# 42 Dragonfly Marsh: a swarm of dragonflies (one mesh, recoloured) lifts the ball out of the reeds.
@prop(42, "Fly", "Reeds")
def dragonfly(piece):
    if piece == "Fly":  # body along +Z, length ~3.2, wings in the XZ plane
        M = mats(Body=(60, 200, 160), Eye=(30, 60, 120), Wing=(210, 245, 255), Glow=(150, 255, 220))
        for k in range(8):
            sphere(0.42 - k * 0.025, (0, 0, 0.6 - k * 0.36), M["Body"], 8, 6)
        sphere(0.7, (0, 0, 1.2), M["Body"], 10, 6)
        for s in (-1, 1):
            sphere(0.45, (s * 0.3, 0.1, 1.5), M["Eye"], 8, 6)
            for z, ln in ((0.7, 2.4), (0.2, 2.1)):
                o = sphere(1, (s * (0.2 + ln / 2), 0.15, z), M["Wing"], 10, 6, (ln, 0.05, 0.55))
        sphere(0.2, (0, 0, -2.4), M["Glow"], 6, 4)
        return
    M = mats(Reed=(120, 160, 70), Cattail=(120, 70, 40), Water=(70, 130, 110), Pad=(80, 160, 80), Glow=(200, 255, 140))
    cyl(28, 0.3, (0, -0.1, -2), M["Water"], verts=36)
    rnd = random.Random(42)
    for k in range(40):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(5, 12)
        x, z = math.cos(a) * r, math.sin(a) * r - 3
        if z > 2 and abs(x) < 5:
            continue
        h = rnd.uniform(4, 8)
        tube([(x, 0, z), (x + rnd.uniform(-0.6, 0.6), h, z)], 0.15, 0.1, M["Reed"], 5, False)
        if k % 3 == 0:
            cyl(0.5, 1.4, (x, h - 0.4, z), M["Cattail"], verts=8)
    for k in range(6):
        cyl(2.4, 0.15, (rnd.uniform(-6, 6), 0.1, rnd.uniform(-6, 2)), M["Pad"], verts=14)
    cyl(5, 0.4, (0, 0.2, 0), M["Pad"], verts=20)


# 43 Hologram Lab: a scanning ring sweeps up and down over the projector pad and prints the ball layer by layer.
@prop(43, "Lab", "Ring")
def hologram(piece):
    M = mats(Base=(40, 50, 80), Trim=(200, 210, 230), Glow=(60, 200, 255), Pink=(255, 80, 200))
    if piece == "Ring":  # scanner ring centred at the origin (the scene moves it up and down)
        torus(5.6, 0.4, (0, 0, 0), M["Trim"])
        torus(5.0, 0.15, (0, 0, 0), M["Glow"])
        for k in range(4):
            a = k * math.pi / 2
            box((0.6, 0.6, 0.6), (math.cos(a) * 2.8, 0, math.sin(a) * 2.8), M["Pink"], 0.1)
        return
    cyl(7, 1, (0, 0.5, 0), M["Base"], verts=32)
    cyl(5, 0.2, (0, 1.05, 0), M["Glow"], verts=32)
    torus(7.2, 0.25, (0, 1.0, 0), M["Trim"])
    for k in range(3):  # three arms holding emitters
        a = math.radians(90 + k * 120)
        x, z = math.cos(a) * 5, math.sin(a) * 5
        tube([(x, 0, z), (x * 1.1, 5, z * 1.1), (x * 0.7, 7.4, z * 0.7)], 0.4, 0.3, M["Trim"], 8)
        sphere(0.9, (x * 0.7, 7.4, z * 0.7), M["Glow"], 10, 6)
    for s in (-1, 1):  # lab consoles
        box((3, 3, 1.6), (s * 9, 1.5, -6), M["Base"], 0.15)
        rot(box((2.6, 1.6, 0.2), (s * 9, 3.6, -5.6), M["Glow"], 0), rx=-25)
    box((22, 12, 0.6), (0, 6, -12), M["Base"], 0)
    for y in (3, 6, 9):
        box((22, 0.2, 0.2), (0, y, -11.6), M["Pink"], 0)


# 44 Saturn Rings: a huge ringed planet behind; three rings orbit the stage and collapse into the ball.
@prop(44, "Planet", "Rings")
def saturn(piece):
    M = mats(Planet=(240, 200, 120), Band=(200, 140, 80), Ring=(255, 230, 170), Ring2=(200, 180, 255), Glow=(255, 240, 200))
    if piece == "Rings":  # three rings around the origin (scene tilts and shrinks them)
        for d, t, m in ((7, 0.35, "Ring"), (9, 0.25, "Ring2"), (11, 0.3, "Ring")):
            torus(d, t, (0, 0, 0), M[m])
        for k in range(12):
            a = k * math.pi / 6
            sphere(0.4, (math.cos(a) * 5.5, 0, math.sin(a) * 5.5), M["Glow"], 6, 4)
        return
    sphere(26, (8, 14, -36), M["Planet"], 36, 18)
    for y in (-4, 0, 4, 7):
        r = math.sqrt(max(0, 13 ** 2 - y ** 2))
        torus(2 * r + 0.2, 0.9, (8, 14 + y, -36), M["Band"])
    o = torus(46, 2.2, (8, 14, -36), M["Ring"])
    o2 = torus(38, 1.2, (8, 14, -36), M["Ring2"])
    spin([o, o2], 18, "Z", (8, 14, -36))


# 45 Ruby Bastion: the drawbridge drops with a crash; the cannon in the gate fires the ball across.
@prop(45, "Castle", "Bridge", "Cannon")
def bastion(piece):
    M = mats(Stone=(190, 170, 180), Dark=(110, 90, 100), Ruby=(220, 30, 60), Wood=(120, 75, 40), Iron=(60, 60, 70), Glow=(255, 80, 100))
    if piece == "Bridge":  # hinge at the gate bottom (y 0.3, z -10), lies up against the gate when closed
        box((6, 0.6, 9), (0, 0.3, -5.5), M["Wood"], 0.05)
        for z in range(-9, -1, 2):
            box((6.1, 0.15, 0.3), (0, 0.65, z), M["Iron"], 0)
        for s in (-1, 1):
            tube([(s * 2.8, 0.7, -1.4), (s * 2.8, 9, -10.3)], 0.12, 0.12, M["Iron"], 6, False)
        return
    if piece == "Cannon":  # in the gate at (0, 1.6, -12), barrel along +Z
        cyl(2.0, 5, (0, 1.9, -12), M["Iron"], d2=1.6, axis="Z", verts=16)
        torus(2.2, 0.3, (0, 1.9, -9.6), M["Iron"], axis="X")
        spin([built()[-1]], 90, "Y", (0, 1.9, -9.6))
        for s in (-1, 1):
            cyl(2.4, 0.4, (s * 1.3, 1.2, -12.6), M["Wood"], axis="X", verts=12)
        return
    box((30, 12, 4), (0, 6, -12), M["Stone"], 0.2)
    for x in range(-14, 15, 3):
        box((1.6, 1.6, 4.2), (x, 12.8, -12), M["Stone"], 0.1)
    for s in (-1, 1):
        cyl(7, 18, (s * 9, 9, -12), M["Stone"], verts=16)
        cone((s * 9, 18, -12), (0, 1, 0), 6, 4.6, 0.1, M["Ruby"], 16)
        star_shape((s * 9, 10, -8.4), (0, 0, 1), 1.4, 0.6, 0.25, M["Glow"])
        box((1.2, 2.4, 0.4), (s * 9, 6, -8.5), M["Dark"], 0.05)
    box((6.4, 9.4, 0.6), (0, 4.7, -10.2), M["Dark"], 0)
    star_shape((0, 10.6, -9.8), (0, 0, 1), 1.8, 0.8, 0.3, M["Ruby"])


# 46 Blossom Ridge: a sakura tree and a red torii on the ridge; the petal storm spins into the ball.
@prop(46, "Tree", "Torii")
def sakura(piece):
    M = mats(Bark=(90, 60, 55), Pink=(255, 170, 200), Pink2=(255, 210, 225), Red=(220, 50, 50), Dark=(40, 30, 30))
    if piece == "Torii":
        for s in (-1, 1):
            cyl(0.9, 9, (s * 4, 4.5, -10), M["Red"], verts=12)
            cyl(1.3, 0.6, (s * 4, 0.3, -10), M["Dark"], verts=12)
        box((11.6, 0.8, 1.0), (0, 9.2, -10), M["Dark"], 0.1)
        box((10.4, 0.6, 0.7), (0, 7.6, -10), M["Red"], 0.1)
        box((0.6, 1.6, 0.6), (0, 8.4, -10), M["Red"], 0.05)
        return
    tube([(-7, 0, -6), (-7.4, 3, -6), (-6.4, 6, -5.6), (-4.2, 8, -5)], 1.2, 0.6, M["Bark"], 12)
    for d in ((1, 0.6, 0.4), (-0.6, 1, 0), (0.6, 1, -0.6)):
        tube([(-6.4, 6, -5.6), (-6.4 + d[0] * 4, 6 + d[1] * 3.4, -5.6 + d[2] * 3)], 0.5, 0.25, M["Bark"], 8)
    rnd = random.Random(46)
    for k in range(18):
        sphere(rnd.uniform(2.6, 4.2), (-6 + rnd.uniform(-4.5, 4.5), rnd.uniform(8, 11.5), -5.5 + rnd.uniform(-3, 3)), M["Pink" if k % 2 else "Pink2"], 10, 6)


# 47 Sail Loft: a ship's sail rips open in the wind; the ball drops from the crow's nest onto the deck.
@prop(47, "Ship", "SailA", "SailB")
def ship(piece):
    M = mats(Wood=(140, 85, 45), Dark=(90, 55, 30), Canvas=(250, 240, 215), Rope=(170, 140, 90), Gold=GOLD, Red=(200, 50, 50))
    if piece in ("SailA", "SailB"):  # square sail on the mast at x 0, z -4, between y 6 and 13; rips down the middle
        box((7, 7, 0.2), (0, 9.5, -3.8), M["Canvas"], 0)
        box((7.2, 0.3, 0.3), (0, 13, -3.8), M["Dark"], 0)
        box((1.2, 7, 0.22), (0, 9.5, -3.75), M["Red"], 0)
        halves(piece, "X", M["Canvas"])
        return
    # deck at y 1.5 (the ball lands at (0, 3, 0)); hull bow toward -X so the camera sees the deck from the side
    lathe([(0.01, -1.6), (3.8, -1.2), (4.6, 0.6), (4.8, 1.5), (0.01, 1.5)], (0, 0, 0), M["Wood"], 20)
    for o in built():
        o.scale = (2.4, 1, 1)
    box((20, 0.2, 8.6), (0, 1.5, 0), M["Dark"], 0)
    cyl(0.7, 20, (0, 10, -4), M["Dark"], verts=10)
    box((9, 0.4, 0.4), (0, 13.6, -4), M["Dark"], 0)
    lathe([(1.6, 0), (2.0, 1.4), (0.01, 1.4)], (0, 16, -4), M["Wood"], 12)
    torus(4.0, 0.2, (0, 17.4, -4), M["Gold"])
    for s in (-1, 1):
        tube([(s * 4.5, 13.6, -4), (s * 9, 1.6, -3.6)], 0.06, 0.06, M["Rope"], 5, False)
        tube([(0, 19.5, -4), (s * 10, 1.6, 0)], 0.06, 0.06, M["Rope"], 5, False)
    for x in (-7, -3, 3, 7):
        box((0.4, 1.2, 0.4), (x, 2.1, 4.2), M["Dark"], 0)
    box((18, 0.3, 0.4), (0, 2.8, 4.2), M["Gold"], 0)


# 48 Macaron Palace: on a tiered cake stand under a macaron tower, the top macaron lifts open.
@prop(48, "Stand", "MacTop", "MacBot")
def macaron(piece):
    M = mats(Pink=(255, 160, 190), Mint=(160, 235, 200), Lilac=(200, 170, 255), Cream=(255, 248, 235), Gold=GOLD)
    if piece in ("MacTop", "MacBot"):  # a big macaron around the ball (0, 3, 0); the top shell lifts
        up = piece == "MacTop"
        y = 3.6 if up else 2.4
        sphere(7, (0, y, 0), M["Pink"], 32, 14, (1, 0.32, 1))
        torus(6.6, 0.45, (0, y - (0.3 if up else -0.3), 0), M["Pink"])
        if not up:
            cyl(6.2, 0.6, (0, 3.0, 0), M["Cream"], verts=32)
        return
    cyl(10, 0.4, (0, 0.6, 0), M["Gold"], verts=36)
    cyl(1, 0.6, (0, 0.2, 0), M["Gold"], verts=12)
    for k in range(7):  # macaron tower behind
        d = 6 - k * 0.65
        y = 1 + k * 1.6
        c = ["Mint", "Lilac", "Pink"][k % 3]
        sphere(d, (0, y, -9), M[c], 20, 10, (1, 0.35, 1))
        cyl(d * 0.92, 0.45, (0, y + 0.7, -9), M["Cream"], verts=20)
    star_shape((0, 13.6, -9), (0, 0, 1), 1.2, 0.5, 0.2, M["Gold"])
    for s in (-1, 1):  # palace spires
        cyl(2.6, 10, (s * 7, 5, -11), M["Lilac"], verts=12)
        cone((s * 7, 10, -11), (0, 1, 0), 4, 1.8, 0.1, M["Pink"], 12)
        sphere(0.8, (s * 7, 14.2, -11), M["Gold"], 8, 6)


# 49 Jellyfish Grotto: a giant glowing jellyfish drifts down the grotto, the ball pulsing in its bell.
@prop(49, "Jelly", "Grotto")
def jellyfish(piece):
    M = mats(Bell=(200, 140, 255), Inner=(255, 180, 240), Glow=(120, 240, 255), Tent=(230, 170, 255))
    if piece == "Jelly":  # bell centred at the origin (the ball inside), tentacles below
        sphere(7, (0, 0.8, 0), M["Bell"], 28, 14, (1, 0.75, 1))
        cut((0, -0.6, 0), (0, 1, 0), M["Inner"])
        torus(7, 0.4, (0, -0.5, 0), M["Glow"])
        for k in range(10):
            a = k * 2 * math.pi / 10
            pts = [(math.cos(a) * (3 - j * 0.15) + math.sin(j + k) * 0.4, -0.6 - j * 1.1, math.sin(a) * (3 - j * 0.15)) for j in range(7)]
            tube(pts, 0.25, 0.08, M["Tent"], 6, False)
        for k in range(4):
            a = k * math.pi / 2 + 0.4
            pts = [(math.cos(a) * 1 + math.sin(j) * 0.3, -0.6 - j * 1.4, math.sin(a) * 1) for j in range(6)]
            tube(pts, 0.5, 0.15, M["Glow"], 8, False)
        return
    Mg = mats(Rock=(60, 50, 90), Dark=(35, 30, 60), Cap=(120, 255, 210), Stem=(220, 220, 240))
    for s in (-1, 1):
        for k in range(4):
            sphere(8, (s * (11 + k % 2), 4 + k * 4, -6 - k * 2), Mg["Rock"], 12, 8, (1, 1.4, 1))
    sphere(30, (0, 18, -18), Mg["Dark"], 18, 10, (1, 0.8, 0.4))
    rnd = random.Random(49)
    for k in range(10):
        x, z = rnd.uniform(-9, 9), rnd.uniform(-9, -2)
        h = rnd.uniform(0.8, 2.2)
        cyl(0.3, h, (x, h / 2, z), Mg["Stem"], verts=8)
        sphere(rnd.uniform(1.0, 1.8), (x, h, z), Mg["Cap"], 10, 6, (1, 0.5, 1))


# 50 Sandstone Mesa: a stone totem on the mesa grinds its jaw open; the ball rolls off its tongue.
@prop(50, "Totem", "Jaw")
def totem(piece):
    M = mats(Stone=(210, 140, 90), Dark=(140, 80, 50), Paint=(60, 160, 170), Glow=(255, 210, 90), Red=(200, 60, 50))
    if piece == "Jaw":  # lower jaw, hinge at the back (y 2.4, z -4.2); tongue under the ball (0, 3, 0)
        box((6, 1.2, 5.2), (0, 1.8, -1.6), M["Stone"], 0.2)
        box((3.6, 0.3, 3.4), (0, 2.45, -1.2), M["Red"], 0.15)
        for x in (-2.2, -0.7, 0.7, 2.2):
            cone((x, 2.4, 0.7), (0, 1, 0), 0.8, 0.4, 0.05, M["Dark"], 4)
        return
    box((7, 1.2, 7), (0, 0.6, -3), M["Dark"], 0.1)
    box((6.4, 9.4, 5.6), (0, 7.8, -2.4), M["Stone"], 0.2)  # head above the jaw
    for x in (-1.6, 1.6):
        box((1.8, 1.4, 0.3), (x, 8.6, 0.4), M["Paint"], 0.1)
        sphere(0.9, (x, 8.6, 0.55), M["Glow"], 10, 6)
    box((1.4, 2.2, 1.2), (0, 6.6, 0.6), M["Stone"], 0.2)
    for x in (-2.2, -0.7, 0.7, 2.2):
        cone((x, 3.2, 0.3), (0, -1, 0), 0.8, 0.4, 0.05, M["Dark"], 4)
    box((7.6, 1.2, 6.2), (0, 12.8, -2.4), M["Paint"], 0.2)
    for s in (-1, 1):
        rot(box((4, 1.2, 0.6), (s * 5, 10.4, -2.4), M["Red"], 0.2), rz=s * 20)
        rot(box((3.4, 1.0, 0.5), (s * 4.6, 11.8, -2.4), M["Paint"], 0.2), rz=s * 35)
    box((6, 3, 4.4), (0, 1.6, -4.4), M["Stone"], 0.1)
    for k in range(5):  # mesa rocks around
        a = k * 1.25 + 0.5
        box((4, 2 + k % 3, 4), (math.cos(a) * 12, 1 + (k % 3) * 0.5, math.sin(a) * 10 - 6), M["Stone"], 0.4)
