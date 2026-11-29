"""Ball-drop props, tables 51-74 (see reveal_props.py for the conventions)."""
import math, random
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot
from ball_parts import cone, tube, leaf, cloud, star_shape, eyes
from reveal_props import prop, halves, cut, spin, built, cog, radial

GOLD = (255, 196, 60)


def ring_z(d, t, c, m):
    """A torus standing in the XY plane (facing +Z)."""
    o = torus(d, t, c, m, axis="X")
    spin([o], 90, "Y", c)
    return o


# 51 Aurora Needles: a field of ice needles; the tall central needle holds the ball and shatters.
@prop(51, "Field", "Needle")
def ice_needles(piece):
    M = mats(Ice=(180, 220, 255), Deep=(110, 160, 230), Snow=(245, 250, 255), Glow=(140, 255, 220))
    if piece == "Needle":  # a hexagonal crystal standing on the stage, the ball inside at (0, 3, 0)
        cyl(5.2, 9, (0, 4.5, 0), M["Ice"], verts=6)
        cone((0, 9, 0), (0, 1, 0), 3.6, 2.6, 0.05, M["Ice"], 6)
        for k in range(4):
            a = k * 1.6
            cone((math.cos(a) * 2.2, 0, math.sin(a) * 2.2), (math.cos(a) * 0.4, 1, math.sin(a) * 0.4), 4 + k, 0.9, 0.05, M["Deep"], 6)
        return
    cyl(40, 0.6, (0, -0.3, -4), M["Snow"], verts=40)
    rnd = random.Random(51)
    for k in range(22):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(7, 17)
        x, z = math.cos(a) * r, math.sin(a) * r - 4
        if z > 3 and abs(x) < 6:
            continue
        h = rnd.uniform(5, 16)
        cone((x, 0, z), (rnd.uniform(-0.15, 0.15), 1, rnd.uniform(-0.15, 0.15)), h, rnd.uniform(0.8, 1.6), 0.05, M["Ice" if k % 3 else "Deep"], 6)
    for k in range(5):
        sphere(rnd.uniform(3, 5), (rnd.uniform(-14, 14), 0, rnd.uniform(-16, -6)), M["Snow"], 12, 6, (1, 0.4, 1))


# 52 Firebird Forge: a firebird bursts out of the forge; an egg drops onto the anvil and hatches.
@prop(52, "Forge", "Bird", "EggTop", "EggBot")
def firebird(piece):
    M = mats(Iron=(60, 55, 60), Stone=(110, 80, 70), Glow=(255, 130, 30), Fire=(255, 200, 60), Red=(230, 60, 40))
    if piece == "Bird":  # body at the origin, wings spread along x, tail toward -z
        sphere(2.4, (0, 0, 0), M["Red"], 14, 10, (1, 1, 1.5))
        sphere(1.6, (0, 1.2, 1.6), M["Red"], 12, 8)
        eyes((0, 1.5, 2.2), (0, 0, 1), 0.35, mats(Spot=(255, 255, 255), Ink=(20, 20, 20)), 0.8)
        cone((0, 1.2, 2.3), (0, -0.3, 1), 1.0, 0.35, 0.02, M["Fire"], 6)
        for s in (-1, 1):
            for k in range(5):
                leaf((s * 0.8, 0.3, 0.2 - k * 0.3), (s, 0.35 - k * 0.12, -0.3 - k * 0.1), 5.0 - k * 0.5, 1.4, M["Fire" if k % 2 else "Red"], 0.25)
        for k in range(5):
            leaf((0, 0, -1.6), (math.sin(k * 0.4 - 0.8), 0.2, -1), 5.6, 1.0, M["Fire" if k % 2 else "Glow"], 0.2)
        for k in range(3):
            leaf((0, 1.9, 1.4), (math.sin(k * 0.6 - 0.6) * 0.5, 1, -0.6), 1.6, 0.4, M["Fire"], 0.2)
        return
    if piece in ("EggTop", "EggBot"):  # an egg around the ball on the anvil, cracks along y 3.4
        Me = mats(Shell=(255, 230, 190), Spot=(255, 140, 60), Glow=(255, 200, 80))
        sphere(4.6, (0, 3.3, 0), Me["Shell"], 24, 14, (1, 1.3, 1))
        for k in range(7):
            a = k * 0.9
            sphere(0.8, (math.cos(a) * 2.2, 3.3 + math.sin(k * 1.7) * 2, math.sin(a) * 2.2), Me["Spot"], 8, 6, (0.4, 1, 1))
        cut((0, 3.6, 0), (0, 1 if piece == "EggTop" else -1, 0), Me["Glow"])
        return
    box((4.6, 1.0, 2.6), (0, 0.5, 0), M["Iron"], 0.1)  # anvil under the egg
    box((2.4, 1.0, 1.6), (0, 1.0, 0), M["Iron"], 0.1)
    sphere(14, (0, 0, -12), M["Stone"], 20, 10)
    cut((0, 0, 0), (0, 1, 0))
    box((6, 5, 2), (0, 2.5, -5.4), M["Stone"], 0.3)
    box((4.4, 3.8, 0.4), (0, 2.6, -4.3), M["Glow"], 0)
    cyl(3, 10, (0, 11, -12), M["Stone"], d2=2, verts=12)
    for s in (-1, 1):
        cyl(1.4, 5, (s * 7, 2.5, -4), M["Iron"], verts=8)
        cone((s * 7, 5, -4), (0, 1, 0), 2, 1.2, 0.2, M["Fire"], 8)


# 53 Bonsai Sanctuary: a bonsai in a glazed pot grows in seconds; its fruit ripens into the ball.
@prop(53, "Pot", "Tree")
def bonsai(piece):
    M = mats(Glaze=(60, 120, 120), Rim=(220, 200, 150), Soil=(80, 55, 40), Moss=(120, 170, 80))
    if piece == "Pot":  # wide pot behind the stage
        box((9, 2, 5), (0, 1, -5), M["Glaze"], 0.3)
        box((9.4, 0.4, 5.4), (0, 2.1, -5), M["Rim"], 0.1)
        box((8.4, 0.2, 4.4), (0, 2.25, -5), M["Soil"], 0)
        for x in (-3.6, 3.6):
            box((1, 0.6, 4), (x, -0.2, -5), M["Glaze"], 0.1)
        for k in range(7):
            sphere(1.2, (-3 + k, 2.4, -5 + math.sin(k) * 1.4), M["Moss"], 8, 6, (1, 0.4, 1))
        sphere(1.6, (2.6, 2.6, -3.8), M["Rim"], 10, 6, (1, 0.6, 1))
        return
    Mt = mats(Bark=(110, 80, 60), Leaf=(90, 160, 80), Leaf2=(140, 200, 100), Blossom=(255, 190, 210))
    # grows from the soil at (0, 2.3, -5) (the scene scales it from that point); the fruit branch reaches over the
    # stage at (0, 8, 0) and the ball hangs there before it drops
    tube([(0, 2.3, -5), (-1.4, 4.4, -5), (0.6, 6.4, -4.4), (-0.4, 8.2, -4.6), (0.6, 9.4, -5)], 0.9, 0.4, Mt["Bark"], 10)
    tube([(0.6, 6.4, -4.4), (2.4, 7.6, -2.6), (1.2, 8.6, -0.6), (0, 8.6, 0)], 0.45, 0.2, Mt["Bark"], 8)
    tube([(-0.4, 8.2, -4.6), (-3.6, 9.2, -5)], 0.4, 0.2, Mt["Bark"], 8)
    for (x, y, z, s) in ((0.6, 10.4, -5, 4.4), (-3.8, 9.8, -5, 3.4), (2.8, 8.6, -2.6, 3.2), (1.2, 9.6, -1.2, 2.6), (-2, 7.6, -4, 2.4)):
        sphere(s, (x, y, z), Mt["Leaf"], 14, 8, (1.3, 0.55, 1.1))
        sphere(s * 0.6, (x + 0.6, y + 0.5, z + 0.4), Mt["Leaf2"], 10, 6, (1.3, 0.5, 1.1))
    for k in range(8):
        sphere(0.5, (math.cos(k) * 2 + 0.6, 10.8, -5 + math.sin(k) * 1.6), Mt["Blossom"], 6, 4)


# 54 Lunar Beacons: six beacon towers on the moon light up one after another; their beams meet over the stage.
@prop(54, "Beacons", "Lens")
def lunar_beacons(piece):
    M = mats(Moon=(190, 195, 210), Dark=(120, 125, 145), Metal=(220, 225, 235), Glow=(140, 220, 255), Red=(255, 90, 90))
    if piece == "Lens":  # a floating lens ring over the stage, the ball forms under it
        ring_z(5, 0.35, (0, 0, 0), M["Metal"])
        cyl(4.4, 0.15, (0, 0, 0), M["Glow"], axis="Z", verts=24)
        return
    cyl(44, 1, (0, -0.5, -6), M["Moon"], verts=40)
    rnd = random.Random(54)
    for k in range(8):
        x, z = rnd.uniform(-16, 16), rnd.uniform(-20, 4)
        if abs(x) < 5 and z > -4:
            continue
        torus(rnd.uniform(3, 6), 0.7, (x, 0.1, z), M["Dark"])
    for k in range(6):
        a = math.radians(200 + k * 28)
        x, z = math.cos(a) * 13, math.sin(a) * 13 - 2
        lathe([(1.6, 0), (1.2, 1), (0.8, 7), (1.2, 7.4), (0.01, 7.6)], (x, 0, z), M["Metal"], 10)
        sphere(1.6, (x, 8.4, z), M["Glow"], 12, 8)
        cone((x, 9.2, z), (0, 1, 0), 1.2, 0.8, 0.05, M["Metal"], 10)
        for y in (2.5, 5):
            torus(2 * (1.15 - y * 0.05), 0.15, (x, y, z), M["Red"])


# 55 Chronometer Vault: a giant pocket watch stands in the vault; the lid swings open, the hands spin,
# and the ball pops out of the dial.
@prop(55, "Watch", "WLid", "Hands")
def pocket_watch(piece):
    M = mats(Gold=GOLD, Face=(250, 245, 230), Ink=(40, 30, 30), Glow=(100, 160, 255), Steel=(170, 180, 200))
    C = (0, 7, -3)
    if piece == "WLid":  # front lid, hinge on the left rim (x -4.3)
        cyl(8.6, 0.4, (0, 7, -2.0), M["Gold"], axis="Z", verts=40)
        ring_z(7.8, 0.3, (0, 7, -1.75), M["Steel"])
        star_shape((0, 7, -1.7), (0, 0, 1), 1.8, 0.8, 0.2, M["Glow"])
        return
    if piece == "Hands":
        box((0.35, 3.2, 0.1), (0, 8.5, -2.25), M["Ink"], 0)
        box((0.45, 2.2, 0.1), (0, 8.0, -2.2), M["Ink"], 0)
        sphere(0.6, (0, 7, -2.15), M["Gold"], 8, 6)
        return
    cyl(8.8, 1.6, C, M["Gold"], axis="Z", verts=40)
    cyl(7.8, 0.2, (0, 7, -2.3), M["Face"], axis="Z", verts=40)
    for k in range(12):
        a = k * math.pi / 6
        box((0.3, 0.8 if k % 3 else 1.2, 0.1), (math.sin(a) * 3.3, 7 + math.cos(a) * 3.3, -2.25), M["Ink"], 0)
    cog((-1.6, 5.4, -2.3), 2.0, 10, 0.1, M["Steel"])
    cyl(1.2, 1.4, (0, 11.8, -3), M["Gold"], verts=16)
    torus(2.4, 0.4, (0, 13.1, -3), M["Gold"], axis="X")
    box((10, 1.0, 4), (0, 0.5, -3), M["Steel"], 0.2)
    box((1.6, 2.6, 1.6), (0, 2.2, -3), M["Steel"], 0.1)
    for s in (-1, 1):
        cog((s * 9, 6, -6), 6, 16, 0.6, M["Gold"])
        cog((s * 8, 12, -6.5), 3.6, 12, 0.6, M["Steel"])


# 56 Storm Kites: in a thunderstorm a big kite dives down out of the clouds, the ball in its tail basket.
@prop(56, "Kite", "Hill")
def kite(piece):
    M = mats(Red=(240, 70, 70), Yellow=(255, 220, 80), Frame=(120, 80, 50), Ribbon=(80, 160, 255), String=(240, 240, 240))
    if piece == "Kite":  # kite centre at the origin, facing +Z; tail and a basket hanging to (0, -6, 0)
        sphere(1, (0, 0, 0), M["Red"], 4, 2, (6, 10, 0.3))
        box((0.25, 10, 0.25), (0, -0.5, 0.25), M["Frame"], 0)
        box((6, 0.25, 0.25), (0, 0, 0.25), M["Frame"], 0)
        star_shape((0, 1.2, 0.4), (0, 0, 1), 1.2, 0.5, 0.15, M["Yellow"])
        pts = [(math.sin(j * 0.8) * 0.8, -5 - j * 1.1, 0) for j in range(8)]
        tube(pts, 0.08, 0.08, M["String"], 5, False)
        for j in range(1, 8):
            rot(box((1.2, 0.3, 0.1), pts[j], M["Ribbon" if j % 2 else "Yellow"], 0), rz=30 if j % 2 else -30)
        return
    Mh = mats(Grass=(80, 120, 90), Dark=(50, 80, 60), Wood=(110, 80, 60), Cloud=(90, 95, 120))
    sphere(40, (0, -9, -6), Mh["Grass"], 32, 14, (1, 0.5, 1))
    cut((0, 0, 0), (0, 1, 0))
    for x in range(-12, 13, 3):
        box((0.3, 2, 0.3), (x, 1.0, -8), Mh["Wood"], 0)
    box((25, 0.25, 0.25), (0, 1.6, -8), Mh["Wood"], 0)
    for k in range(5):
        cloud((-16 + k * 8, 24 + (k % 2) * 2, -14), 7, Mh["Cloud"], 6, 56 + k)


# 57 Lotus Lanterns: lotus lanterns (one mesh, many copies) drift together on the dark water into a big lotus.
@prop(57, "Lantern", "Big")
def lotus_lanterns(piece):
    M = mats(Petal=(255, 170, 200), Tip=(255, 120, 170), Glow=(255, 220, 140), Leaf=(80, 160, 90))
    if piece == "Lantern":  # small lotus lantern, diameter ~2.4, origin at the water line
        for k in range(8):
            a = k * math.pi / 4
            leaf((math.cos(a) * 0.3, 0.1, math.sin(a) * 0.3), (math.cos(a), 0.9, math.sin(a)), 1.4, 0.7, M["Petal" if k % 2 else "Tip"], 0.4)
        cyl(0.6, 0.9, (0, 0.5, 0), M["Glow"], verts=10)
        cyl(2.6, 0.12, (0, 0.05, 0), M["Leaf"], verts=16)
        return
    for ring, (n, r, up, ln, w) in enumerate(((8, 1.0, 1.4, 3.6, 2.0), (10, 1.8, 0.8, 4.2, 2.2), (12, 2.6, 0.3, 4.4, 2.2))):
        for k in range(n):
            a = k * 2 * math.pi / n + ring * 0.25
            leaf((math.cos(a) * r, 0.6, math.sin(a) * r), (math.cos(a), up, math.sin(a)), ln, w, M["Petal" if (k + ring) % 2 else "Tip"], 0.45)
    cyl(9, 0.2, (0, 0.1, 0), M["Leaf"], verts=24)
    torus(4.4, 0.3, (0, 1.0, 0), M["Glow"])


# 58 Synthwave Towers: a retro car races down the neon grid toward the striped sunset; the ball rises out of the sun.
@prop(58, "Car", "Sun", "Grid")
def synthwave(piece):
    if piece == "Car":  # low wedge sports car, nose to +Z, origin under its centre
        M = mats(Body=(255, 60, 160), Dark=(30, 20, 50), Glow=(60, 240, 255), Tail=(255, 60, 60), Chrome=(220, 220, 240))
        box((4, 0.9, 8), (0, 0.9, 0), M["Body"], 0.2)
        rot(box((3.6, 0.8, 3.2), (0, 1.6, -0.6), M["Dark"], 0.3), rx=-8)
        box((3.8, 0.2, 0.3), (0, 1.0, 4.05), M["Glow"], 0)
        box((3.8, 0.3, 0.3), (0, 1.1, -4.05), M["Tail"], 0)
        box((4.2, 0.3, 0.8), (0, 1.6, -3.8), M["Body"], 0.05)
        for x in (-2, 2):
            for z in (-2.6, 2.6):
                cyl(1.4, 0.7, (x, 0.7, z), M["Dark"], axis="X", verts=14)
                cyl(0.8, 0.75, (x, 0.7, z), M["Chrome"], axis="X", verts=10)
        return
    M = mats(Sun=(255, 200, 60), Sun2=(255, 80, 150), Grid=(40, 10, 70), Glow=(255, 60, 220), Cyan=(60, 240, 255), Palm=(30, 20, 60))
    if piece == "Sun":  # big striped sun disc far behind, centre (0, 14, -50)
        for k in range(9):
            y0 = 14 - 12 + k * 2.8
            col = M["Sun"] if k > 4 else M["Sun2"]
            hw = math.sqrt(max(0.1, 12 ** 2 - (y0 + 1 - 14) ** 2))
            box((2 * hw, 2.0, 0.4), (0, y0 + 1, -50), col, 0)
        return
    cyl(80, 0.2, (0, -0.1, -20), M["Grid"], verts=40)
    for x in range(-30, 31, 4):
        box((0.15, 0.1, 80), (x, 0.05, -20), M["Glow"], 0)
    for z in range(-60, 21, 4):
        box((60, 0.1, 0.15), (0, 0.05, z), M["Glow"], 0)
    for s in (-1, 1):
        for k in range(3):
            x, z, h = s * (14 + k * 5), -18 - k * 8, 14 + k * 5
            box((4, h, 4), (x, h / 2, z), M["Palm"], 0.1)
            for y in range(2, int(h), 3):
                box((4.1, 0.2, 4.1), (x, y, z), M["Cyan" if (y + k) % 2 else "Glow"], 0)
        tube([(s * 8, 0, -6), (s * 8.4, 5, -6), (s * 7.6, 9, -6)], 0.4, 0.3, M["Palm"], 8)
        for k in range(6):
            a = k * math.pi / 3
            leaf((s * 7.6, 9, -6), (math.cos(a), -0.2, math.sin(a)), 3.2, 0.9, M["Palm"], 0.2)


# 59 Nebula Fleet: fighters warp in, then the mothership arrives and drops its hangar door; the ball floats out.
@prop(59, "Ship", "Mother", "Door")
def fleet(piece):
    M = mats(Hull=(200, 205, 225), Dark=(50, 50, 80), Accent=(160, 90, 255), Glow=(255, 120, 230), Engine=(120, 220, 255))
    if piece == "Ship":  # small fighter, nose to +Z, length ~5
        cone((0, 0, -2), (0, 0, 1), 5, 1.0, 0.1, M["Hull"], 8)
        for s in (-1, 1):
            rot(box((3.4, 0.2, 2.4), (s * 1.6, 0, -1.2), M["Accent"], 0.05), ry=s * 15)
            cyl(0.6, 1.4, (s * 0.7, 0, -2.4), M["Dark"], axis="Z", verts=8)
            cyl(0.45, 0.2, (s * 0.7, 0, -3.15), M["Engine"], axis="Z", verts=8)
        sphere(0.9, (0, 0.4, 0.6), M["Glow"], 10, 6, (1, 0.6, 1.6))
        return
    if piece == "Door":  # hangar ramp, hinge at the bottom of the bay (y 6, z -6), drops to the stage
        box((6, 0.5, 8.4), (0, 6, -1.8), M["Dark"], 0.05)
        for z in (-4.5, -2, 0.5):
            box((5.6, 0.15, 0.3), (0, 6.3, z), M["Engine"], 0)
        return
    # mothership hull behind and above the stage, hangar mouth at (0, 10, -6)
    sphere(30, (0, 14, -22), M["Hull"], 32, 14, (1, 0.35, 1))
    sphere(14, (0, 18, -22), M["Dark"], 20, 10, (1, 0.6, 1))
    box((7, 8, 8), (0, 10, -8), M["Dark"], 0.2)
    box((6.2, 0.4, 0.4), (0, 14, -4.0), M["Glow"], 0)
    for k in range(10):
        a = k * 2 * math.pi / 10
        sphere(1.0, (math.cos(a) * 14.5, 13, -22 + math.sin(a) * 14.5), M["Engine"], 8, 6)
    for s in (-1, 1):
        cone((s * 13, 14, -22), (s, 0, 0.3), 10, 3, 0.4, M["Accent"], 8)


# 60 Opal Conservatory: an iridescent opal egg on a nest inside a glass conservatory hatches.
@prop(60, "House", "EggTop", "EggBot")
def opal_egg(piece):
    if piece in ("EggTop", "EggBot"):
        M = mats(Opal=(220, 230, 255), Fire=(255, 160, 220), Mint=(150, 255, 220), Gold=GOLD, Straw=(210, 180, 120))
        sphere(4.8, (0, 3.4, 0), M["Opal"], 24, 14, (1, 1.3, 1))
        for k in range(9):
            a = k * 0.7
            sphere(1.2, (math.cos(a) * 2.2, 3.4 + math.sin(k * 2.1) * 2.2, math.sin(a) * 2.2), M["Fire" if k % 2 else "Mint"], 8, 6, (0.4, 1.2, 1.2))
        cut((0, 3.8, 0), (0, 1 if piece == "EggTop" else -1, 0), M["Gold"])
        if piece == "EggBot":
            torus(5.6, 0.9, (0, 1.1, 0), M["Straw"])
        return
    M = mats(Frame=(240, 240, 235), Glass=(190, 230, 240), Leaf=(80, 170, 90), Pot=(200, 120, 80), Floor=(220, 210, 190))
    cyl(26, 0.4, (0, 0, -2), M["Floor"], verts=8)
    for k in range(8):  # ribs of the glass dome
        a = k * math.pi / 4
        pts = [(math.cos(a) * 12 * math.cos(t), 12 * math.sin(t) + 0.2, -2 + math.sin(a) * 12 * math.cos(t)) for t in [j * math.pi / 2 / 8 for j in range(9)]]
        tube(pts, 0.3, 0.3, M["Frame"], 6, False)
    for y in (4, 8):
        r = math.sqrt(144 - y * y)
        torus(2 * r, 0.25, (0, y, -2), M["Frame"])
    for k in range(6):
        a = math.radians(150 + k * 48)
        x, z = math.cos(a) * 8, math.sin(a) * 8 - 2
        cyl(1.6, 1.6, (x, 0.8, z), M["Pot"], d2=2.0, verts=10)
        for j in range(6):
            b = j * 1.05
            leaf((x, 1.6, z), (math.cos(b), 1, math.sin(b)), 2.6, 0.8, M["Leaf"], 0.3)


# 61 Golden Grove: a golden goose waddles onto her nest in the golden grove and lays the ball.
@prop(61, "Goose", "Nest")
def golden_goose(piece):
    if piece == "Goose":  # body at the origin, head toward +Z
        M = mats(Gold=GOLD, Beak=(255, 140, 40), Ink=(30, 20, 10), Spot=(255, 255, 255), Shine=(255, 240, 170))
        sphere(4.2, (0, 2.6, 0), M["Gold"], 20, 12, (1, 0.85, 1.35))
        tube([(0, 3.2, 2), (0, 4.6, 2.6), (0, 6.2, 2.4)], 0.8, 0.6, M["Gold"], 10)
        sphere(1.8, (0, 6.6, 2.6), M["Gold"], 14, 10)
        cone((0, 6.5, 3.4), (0, -0.1, 1), 1.2, 0.45, 0.1, M["Beak"], 8)
        eyes((0, 6.9, 3.1), (0, 0, 1), 0.4, M, 1.0)
        for s in (-1, 1):
            leaf((s * 1.8, 3.0, 0), (s * 0.3, 0.3, -1), 3.4, 1.8, M["Shine"], 0.3)
            cyl(0.3, 1.6, (s * 0.8, 0.8, 0.3), M["Beak"], verts=6)
            box((0.9, 0.15, 1.1), (s * 0.8, 0.05, 0.7), M["Beak"], 0.05)
        cone((0, 3.0, -2.6), (0, 0.6, -1), 1.4, 0.8, 0.05, M["Gold"], 8)
        return
    M = mats(Straw=(220, 180, 100), Gold=GOLD, Bark=(170, 120, 60), Leaf=(255, 210, 90), Grass=(170, 190, 80))
    torus(7, 1.2, (0, 0.6, 0), M["Straw"])
    cyl(5.6, 0.4, (0, 0.3, 0), M["Straw"], verts=24)
    rnd = random.Random(61)
    for k in range(18):
        a = rnd.uniform(0, 6.28)
        tube([(math.cos(a) * 3, 0.9, math.sin(a) * 3), (math.cos(a + 0.6) * 3.8, 1.3, math.sin(a + 0.6) * 3.8)], 0.08, 0.06, M["Straw"], 4, False)
    for (x, z) in ((-10, -8), (9, -10), (-4, -15)):
        lathe([(1.4, 0), (0.9, 1), (0.8, 6), (0.01, 6.4)], (x, 0, z), M["Bark"], 10)
        for k in range(5):
            sphere(3.4, (x + math.cos(k * 1.3) * 1.6, 7.2 + (k % 2), z + math.sin(k * 1.3) * 1.4), M["Leaf" if k % 2 else "Gold"], 10, 6)
    cyl(30, 0.3, (0, -0.2, -4), M["Grass"], verts=36)


# 62 Tidal Beacon: a giant wave curls over the rocks under the lighthouse and leaves the ball in its beam.
@prop(62, "Light", "Rocks", "Wave")
def tidal_beacon(piece):
    M = mats(White=(250, 250, 250), Red=(220, 50, 50), Rock=(90, 90, 100), Glow=(255, 240, 160), Water=(40, 140, 200), Foam=(230, 245, 255))
    if piece == "Light":  # lighthouse to the left behind; lamp room at (-10, 17, -10)
        lathe([(2.6, 0), (2.0, 14), (2.4, 14.4), (0.01, 14.4)], (-10, 0, -10), M["White"], 16)
        for y in (3, 8, 12):
            cyl(2 * (2.55 - y * 0.04), 1.6, (-10, y, -10), M["Red"], verts=16)
        cyl(3, 2.6, (-10, 15.7, -10), M["Glow"], verts=12)
        cone((-10, 17, -10), (0, 1, 0), 2, 2, 0.1, M["Red"], 12)
        return
    if piece == "Wave":  # a curling wall of water behind the rocks, its lip over the stage (scene slides it)
        for k in range(19):
            x = -14.4 + k * 1.6
            h = 1 - abs(k - 9) / 14  # the crest is highest in the middle
            pts = [(x, 0, -8), (x, 6 * h + 1, -9.5), (x, 11 * h, -6.5), (x, 12 * h, -2.5), (x, 10 * h, 0)]
            tube(pts, 1.5, 0.7, M["Water"], 8, False)
            sphere(1.8, pts[-1], M["Foam"], 8, 6)
            sphere(1.4, pts[-2], M["Foam"], 8, 6)
        return
    rnd = random.Random(62)
    for k in range(10):
        a = k * 0.63
        sphere(rnd.uniform(3, 5), (math.cos(a) * 4.6, 0.2, math.sin(a) * 3 - 1.5), M["Rock"], 10, 6, (1, 0.6, 1))
    box((4, 1.4, 4), (0, 0.8, 0), M["Rock"], 0.6)
    cyl(60, 0.3, (0, -0.4, -6), M["Water"], verts=36)


# 63 Sugar Comet: a candy comet streaks down with a sprinkle tail and splashes into a frosted cake.
@prop(63, "Comet", "Cake")
def sugar_comet(piece):
    M = mats(Candy=(255, 120, 180), Stripe=(255, 255, 255), Glow=(255, 230, 120), Mint=(140, 240, 210), Lilac=(200, 160, 255))
    if piece == "Comet":  # head at the origin (the ball inside), tail along -Z
        sphere(4.2, (0, 0, 0), M["Candy"], 18, 12)
        torus(4.4, 0.25, (0, 0, 0), M["Stripe"])
        for k in range(3):
            pts = [(math.sin(j * 0.6 + k * 2) * (0.6 + j * 0.15), math.cos(j * 0.6 + k * 2) * (0.6 + j * 0.15), -1.5 - j * 1.3) for j in range(9)]
            tube(pts, 1.3, 0.15, [M["Candy"], M["Mint"], M["Lilac"]][k], 8)
        for k in range(14):
            sphere(0.35, (math.sin(k) * 1.8, math.cos(k * 1.3) * 1.8, -2 - k * 0.7), M["Glow" if k % 2 else "Stripe"], 6, 4, (1, 1, 2))
        return
    Mc = mats(Sponge=(250, 220, 170), Frost=(255, 200, 230), Cream=(255, 250, 240), Cherry=(230, 30, 60), Plate=(240, 240, 250))
    cyl(13, 0.3, (0, 0.15, 0), Mc["Plate"], verts=36)
    cyl(11, 1.2, (0, 0.9, 0), Mc["Sponge"], verts=36)
    cyl(11.2, 0.4, (0, 1.6, 0), Mc["Frost"], verts=36)
    for k in range(14):
        a = k * 2 * math.pi / 14
        sphere(0.9, (math.cos(a) * 5.2, 1.9, math.sin(a) * 5.2), Mc["Cream"], 8, 6)
        sphere(0.7, (math.cos(a) * 5.5, 1.2, math.sin(a) * 5.5), Mc["Frost"], 8, 6, (1, 1.6, 1))
    for k in range(5):
        a = k * 1.26 + 0.3
        sphere(0.7, (math.cos(a) * 3.6, 2.1, math.sin(a) * 3.6), Mc["Cherry"], 8, 6)


# 64 Nautilus Crown: a crowned nautilus shell rolls open; the ball sits in its pearly mouth.
@prop(64, "Shell", "Crown")
def nautilus(piece):
    M = mats(Shell=(255, 230, 200), Stripe=(200, 110, 70), Pearl=(240, 235, 255), Gold=GOLD, Gem=(90, 220, 255))
    if piece == "Crown":  # crown resting on the ball (ring at y 4.6)
        cyl(3.2, 1.0, (0, 5.0, 0), M["Gold"], verts=24)
        for k in range(8):
            a = k * math.pi / 4
            cone((math.cos(a) * 1.5, 5.4, math.sin(a) * 1.5), (0, 1, 0), 1.2 if k % 2 else 0.8, 0.35, 0.05, M["Gold"], 6)
            sphere(0.35, (math.cos(a) * 1.6, 5.0, math.sin(a) * 1.6), M["Gem"], 6, 4)
        return
    # log spiral of spheres in the XY plane behind the ball; mouth at the stage (opening toward +Z, -X)
    for k in range(40):
        th = k * 0.22
        r = 0.6 * math.exp(0.13 * th)
        x, y = math.cos(th) * r * 1.6, math.sin(th) * r * 1.6
        s = 0.5 + 0.28 * r
        sphere(s * 2, (x - 2.5, 5.5 + y, -2.5), M["Shell" if k % 4 else "Stripe"], 12, 8, (1, 1, 0.9))
    cut((0, 0, -0.6), (0, 0, -1), M["Pearl"])
    torus(5, 0.4, (0, 2.4, -1.2), M["Pearl"])


# 65 Sun Arch: the sun slides into the stone arch; its beam ignites the glyph disc on the altar.
@prop(65, "Arch", "Altar")
def sun_arch(piece):
    M = mats(Stone=(230, 170, 110), Dark=(170, 110, 70), Glow=(255, 210, 80), Sand=(240, 200, 140), Paint=(200, 80, 60))
    if piece == "Altar":  # rotating glyph disc on the altar (top at y 1.4)
        cyl(5.4, 0.3, (0, 1.55, 0), M["Glow"], verts=32)
        for k in range(8):
            a = k * math.pi / 4
            radial(box((0.4, 0.15, 1.4), (math.cos(a) * 2.0, 1.75, math.sin(a) * 2.0), M["Paint"], 0), a)
        return
    box((6.4, 1.4, 6.4), (0, 0.7, 0), M["Stone"], 0.2)
    for s in (-1, 1):
        box((3, 16, 3), (s * 9, 8, -10), M["Stone"], 0.2)
        for y in (3, 7, 11):
            box((3.2, 0.4, 3.2), (s * 9, y, -10), M["Dark"], 0)
    for k in range(14):  # the arch
        a = math.pi * (k + 0.5) / 14
        o = box((2.4, 2.4, 3), (math.cos(a) * 9, 16 + math.sin(a) * 6, -10), M["Stone"], 0.1)
        rot(o, rz=math.degrees(a) - 90)
    cyl(40, 0.4, (0, -0.2, -6), M["Sand"], verts=36)
    for s in (-1, 1):
        lathe([(1.4, 0), (1.2, 3), (0.01, 3.2)], (s * 4.4, 0, 2), M["Dark"], 4)


# 66 Polar Crown: a colossal ice crown rises out of the polar sea between the ice floes.
@prop(66, "Crown", "Floes")
def polar_crown(piece):
    M = mats(Ice=(190, 230, 255), Deep=(120, 170, 230), Snow=(250, 252, 255), Glow=(160, 255, 240), Water=(30, 70, 120))
    if piece == "Crown":  # crown around the ball, base at y 0
        cyl(8, 2.2, (0, 1.1, 0), M["Ice"], verts=10)
        torus(8.4, 0.6, (0, 2.2, 0), M["Snow"])
        for k in range(10):
            a = k * 2 * math.pi / 10
            cone((math.cos(a) * 3.6, 2.2, math.sin(a) * 3.6), (math.cos(a) * 0.15, 1, math.sin(a) * 0.15), 4 if k % 2 else 2.6, 0.9, 0.05, M["Deep" if k % 2 else "Ice"], 6)
            sphere(0.6, (math.cos(a) * 4.05, 1.2, math.sin(a) * 4.05), M["Glow"], 6, 4)
        return
    cyl(80, 0.3, (0, -0.4, -10), M["Water"], verts=36)
    rnd = random.Random(66)
    for k in range(9):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(10, 24)
        x, z = math.cos(a) * r, math.sin(a) * r - 8
        if z > 2 and abs(x) < 8:
            continue
        cyl(rnd.uniform(5, 9), rnd.uniform(1, 2.4), (x, 0.2, z), M["Snow"], verts=7)
    for k in range(3):
        cone((-14 + k * 14, 0, -26), (0, 1, 0), 10 + k * 3, 6, 0.4, M["Ice"], 6)


# 67 Solar Furnace: a ring of mirrors (one mesh, many copies) tilts to the sun and focuses it on the crucible.
@prop(67, "Mirror", "Crucible")
def solar_furnace(piece):
    M = mats(Mirror=(220, 240, 255), Frame=(120, 120, 140), Glow=(255, 160, 40), Metal=(90, 90, 105), Sand=(230, 200, 150))
    if piece == "Mirror":  # heliostat: post + square mirror, pivot at (0, 3, 0)
        cyl(0.5, 3, (0, 1.5, 0), M["Frame"], verts=8)
        box((3.2, 3.2, 0.2), (0, 3.4, 0), M["Mirror"], 0.05)
        box((3.4, 3.4, 0.15), (0, 3.4, -0.15), M["Frame"], 0.05)
        return
    lathe([(0.01, 0), (2.0, 0), (2.6, 1.2), (2.8, 1.6), (2.4, 1.6), (2.0, 0.6), (0.01, 0.6)], (0, 0, 0), M["Metal"], 24)
    cyl(4.6, 0.2, (0, 1.2, 0), M["Glow"], verts=24)
    for k in range(3):
        a = k * 2.1
        cyl(0.5, 1.4, (math.cos(a) * 2.2, -0.3, math.sin(a) * 2.2), M["Metal"], verts=6)
    cyl(60, 0.3, (0, -0.6, -6), M["Sand"], verts=36)


# 68 Jade Pagoda: the pagoda's roof tiers lift one by one (one tier mesh, scaled), the gong sounds, the ball shines.
@prop(68, "Base", "Tier", "Gong")
def pagoda(piece):
    M = mats(Jade=(80, 180, 140), Dark=(40, 100, 80), Red=(200, 50, 50), Gold=GOLD, Stone=(200, 195, 180))
    if piece == "Tier":  # one roof tier centred at the origin, 10 wide
        lathe([(5.4, 0), (4.4, 0.5), (3.0, 1.3), (2.6, 1.4), (0.01, 1.4)], (0, 0, 0), M["Jade"], 4)
        spin([built()[-1]], 45, "Y")
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            cone((math.cos(a) * 5.0, 0.1, math.sin(a) * 5.0), (math.cos(a), 0.8, math.sin(a)), 1.2, 0.3, 0.05, M["Gold"], 6)
        box((5.4, 1.4, 5.4), (0, -0.7, 0), M["Red"], 0.1)
        return
    if piece == "Gong":  # gong to the right
        for s in (-1, 1):
            cyl(0.5, 7, (8 + s * 2.6, 3.5, -2), M["Red"], verts=8)
        box((6, 0.6, 0.6), (8, 7.0, -2), M["Dark"], 0.1)
        cyl(4, 0.3, (8, 4, -2), M["Gold"], axis="Z", verts=28)
        ring_z(3.6, 0.2, (8, 4, -1.8), M["Dark"])
        return
    box((10, 0.8, 10), (0, 0.4, 0), M["Stone"], 0.1)
    for x in (-3.6, 3.6):
        for z in (-3.6, 3.6):
            cyl(0.6, 4, (x, 2.8, z), M["Red"], verts=10)
    box((9, 0.6, 9), (0, 0.9, 0), M["Stone"], 0.1)
    for k in range(4):
        sphere(1, (math.cos(k * 1.57) * 4.6, 5.2, math.sin(k * 1.57) * 4.6), M["Gold"], 8, 6)


# 69 Eclipse Temple: the moon covers the sun, a ring of fire blazes, the temple's stone doors grind open.
@prop(69, "Temple", "DoorL", "DoorR")
def eclipse_temple(piece):
    M = mats(Stone=(90, 85, 110), Dark=(50, 45, 70), Gold=GOLD, Glow=(255, 140, 60), Rune=(160, 120, 255))
    if piece in ("DoorL", "DoorR"):  # two slabs in the doorway (x -3..0 and 0..3, z -6); they slide outward
        s = -1 if piece == "DoorL" else 1
        box((3, 7, 0.8), (s * 1.5, 4.9, -6), M["Stone"], 0.05)
        star_shape((s * 1.5, 5.6, -5.55), (0, 0, 1), 0.9, 0.4, 0.1, M["Rune"])
        box((0.2, 7, 0.85), (s * 0.1, 4.9, -6), M["Gold"], 0)
        return
    for k in range(4):  # steps up to the doors
        box((14 - k * 2, 0.35, 10 - k * 1.5), (0, 0.175 + k * 0.35, -3.5 - k * 0.6), M["Stone"], 0.05)
    box((18, 12, 4), (0, 7.4, -8.4), M["Stone"], 0.2)
    box((7, 8, 0.6), (0, 5.4, -6.5), M["Dark"], 0)
    box((20, 1.4, 5), (0, 14, -8.4), M["Dark"], 0.1)
    cone((0, 14.7, -8.4), (0, 1, 0), 5, 9, 0.5, M["Stone"], 4)
    for x in (-7.5, -4.5, 4.5, 7.5):
        cyl(1.6, 11, (x, 6.9, -5.6), M["Stone"], verts=12)
        cyl(2.2, 0.6, (x, 12.4, -5.6), M["Gold"], verts=12)
    ring_z(7, 0.4, (0, 18, -8.6), M["Glow"])


# 70 Astral Clock: an astrolabe on a pedestal; its three rings spin, line up the zodiac and release the ball.
@prop(70, "Base", "Ring1", "Ring2", "Ring3")
def astrolabe(piece):
    M = mats(Brass=(230, 180, 80), Dark=(40, 40, 80), Glow=(130, 170, 255), Star=(255, 240, 180))
    if piece.startswith("Ring"):  # rings around the ball (0, 3, 0); ring 1 outermost
        i = int(piece[-1])
        d = 10 - i * 2
        ring_z(d, 0.35, (0, 3, 0), M["Brass"])
        ring_z(d - 0.8, 0.1, (0, 3, 0), M["Glow"])
        for k in range(12 if i == 1 else 6):
            a = k * 2 * math.pi / (12 if i == 1 else 6)
            star_shape((math.cos(a) * d / 2, 3 + math.sin(a) * d / 2, 0.3), (0, 0, 1), 0.45, 0.2, 0.08, M["Star"])
        return
    lathe([(3, 0), (3, 0.5), (1.4, 0.8), (1.0, 1.4), (0.01, 1.4)], (0, 0, 0), M["Dark"], 24)
    for s in (-1, 1):
        tube([(s * 1, 1.2, 0), (s * 5, 2, 0), (s * 5.6, 3, 0)], 0.3, 0.2, M["Brass"], 8)
    cyl(30, 0.3, (0, -0.2, -4), M["Dark"], verts=36)
    rnd = random.Random(70)
    for k in range(20):
        sphere(rnd.uniform(0.3, 0.7), (rnd.uniform(-14, 14), rnd.uniform(6, 18), rnd.uniform(-20, -10)), M["Star"], 6, 4)


# 71 Tempest Eye: a hurricane funnel spins around the stage; in its calm eye a tiny palm isle holds the ball.
@prop(71, "Funnel", "Isle")
def tempest(piece):
    if piece == "Funnel":  # open funnel around the origin, wide at the top
        M = mats(Cloud=(110, 120, 150), Cloud2=(150, 160, 190), Glow=(200, 220, 255))
        for k in range(9):
            y = k * 3.2
            torus(2 * (5 + k * 1.6), 1.4 + k * 0.25, (0, y, 0), M["Cloud" if k % 2 else "Cloud2"])
        for k in range(6):
            a = k * 1.05
            pts = [(math.cos(a + j * 0.5) * (5 + j * 1.6), j * 3.2, math.sin(a + j * 0.5) * (5 + j * 1.6)) for j in range(9)]
            tube(pts, 0.4, 0.8, M["Cloud2"], 6, False)
        return
    M = mats(Sand=(240, 210, 150), Water=(60, 150, 200), Bark=(130, 90, 50), Leaf=(80, 170, 70), Coco=(110, 70, 40))
    cyl(40, 0.3, (0, -0.4, 0), M["Water"], verts=36)
    sphere(9, (0, -1.6, 0), M["Sand"], 20, 10, (1, 0.35, 1))
    tube([(-2.4, 0.4, -1), (-2.8, 3, -1), (-2, 6, -0.6)], 0.4, 0.3, M["Bark"], 8)
    for k in range(6):
        a = k * math.pi / 3
        leaf((-2, 6, -0.6), (math.cos(a), -0.3, math.sin(a)), 3.4, 1.0, M["Leaf"], 0.25)
    for k in range(3):
        sphere(0.6, (-2 + math.cos(k * 2) * 0.5, 5.6, -0.6 + math.sin(k * 2) * 0.5), M["Coco"], 8, 6)


# 72 Bloom Sanctuary: bees (one mesh, many copies) buzz around a giant bud; it bursts open around the ball.
@prop(72, "BudA", "BudB", "Bee", "Garden")
def bloom(piece):
    if piece == "Bee":  # body along +Z, ~1.6 long
        M = mats(Yellow=(255, 210, 50), Black=(30, 30, 30), Wing=(220, 240, 255))
        sphere(1.4, (0, 0, 0), M["Yellow"], 12, 8, (1, 1, 1.3))
        for z in (-0.3, 0.2):
            torus(1.3, 0.14, (0, 0, z), M["Black"], axis="X")
            spin([built()[-1]], 90, "Y", (0, 0, z))
        sphere(0.8, (0, 0.1, 0.95), M["Black"], 10, 6)
        for s in (-1, 1):
            sphere(1, (s * 0.7, 0.6, 0), M["Wing"], 8, 4, (1.1, 0.08, 0.6))
        return
    if piece == "Garden":
        M = mats(Grass=(110, 190, 90), Leaf=(70, 150, 70), Petal=(255, 120, 160), Petal2=(255, 220, 90), Stone=(210, 210, 200))
        cyl(36, 0.3, (0, -0.15, -4), M["Grass"], verts=36)
        rnd = random.Random(72)
        for k in range(14):
            a, r = rnd.uniform(0, 6.28), rnd.uniform(7, 15)
            x, z = math.cos(a) * r, math.sin(a) * r - 4
            if z > 2 and abs(x) < 7:
                continue
            h = rnd.uniform(1.5, 4)
            tube([(x, 0, z), (x, h, z)], 0.15, 0.12, M["Leaf"], 5, False)
            for j in range(6):
                b = j * 1.05
                leaf((x, h, z), (math.cos(b), 0.5, math.sin(b)), 1.2, 0.6, M["Petal" if k % 2 else "Petal2"], 0.3)
        return
    # the bud around the ball: closed petals from a sepal cup, split on X (BudA / BudB open sideways)
    M = mats(Petal=(255, 110, 170), Petal2=(255, 170, 210), Sepal=(80, 160, 80), Glow=(255, 240, 150))
    cyl(2, 1.2, (0, 0.6, 0), M["Sepal"], verts=12)
    for k in range(10):
        a = k * 2 * math.pi / 10
        leaf((math.cos(a) * 0.8, 0.9, math.sin(a) * 0.8), (math.cos(a) * 0.35, 1, math.sin(a) * 0.35), 6.2, 3.4, M["Petal" if k % 2 else "Petal2"], 0.5)
    for k in range(5):
        a = k * 2 * math.pi / 5 + 0.3
        leaf((math.cos(a) * 1, 0.8, math.sin(a) * 1), (math.cos(a), 0.5, math.sin(a)), 2.6, 1.4, M["Sepal"], 0.3)
    halves(piece, "X", M["Glow"])


# 73 Prism Circuit: a white beam hits a glass prism on the circuit board; rainbow beams converge on the stage.
@prop(73, "Prism", "Board")
def prism(piece):
    M = mats(Glass=(200, 240, 255), Frame=(200, 205, 220), Board=(20, 60, 50), Trace=(255, 200, 60), Glow=(120, 255, 200), Chip=(30, 30, 40))
    if piece == "Prism":  # triangular glass prism standing behind the stage at (0, 6, -7)
        cyl(5, 6, (0, 6, -7), M["Glass"], axis="Z", verts=3)
        spin([built()[-1]], 90, "Z", (0, 6, -7))
        for z in (-10, -4):
            cyl(5.4, 0.3, (0, 6, z), M["Frame"], axis="Z", verts=3)
            spin([built()[-1]], 90, "Z", (0, 6, z))
        return
    cyl(40, 0.4, (0, -0.2, -6), M["Board"], verts=8)
    rnd = random.Random(73)
    for k in range(18):
        x, z = rnd.uniform(-16, 16), rnd.uniform(-20, 6)
        if abs(x) < 4 and z > -3:
            continue
        box((rnd.choice([0.25, 6]), 0.08, rnd.choice([0.25, 6])), (x, 0.05, z), M["Trace"], 0)
    for k in range(6):
        x, z = rnd.uniform(-14, 14), rnd.uniform(-18, -8)
        box((2.6, 0.8, 2.6), (x, 0.4, z), M["Chip"], 0.1)
        for j in range(4):
            box((0.2, 0.2, 3.2), (x - 1.0 + j * 0.66, 0.15, z), M["Frame"], 0)
    box((6, 3, 4), (0, 1.5, -7), M["Chip"], 0.2)
    cyl(5.2, 0.3, (0, 0.1, 0), M["Glow"], verts=32)
    torus(6, 0.25, (0, 0.2, 0), M["Trace"])


# 74 Galaxy Gate: a stargate ring with chevrons; its inner glyph ring spins up and a wormhole emits the ball.
@prop(74, "Gate", "Inner")
def stargate(piece):
    M = mats(Stone=(90, 95, 120), Dark=(50, 52, 70), Glow=(255, 120, 60), Glyph=(140, 220, 255), Gold=GOLD)
    C = (0, 8, -6)
    if piece == "Inner":  # inner glyph ring, spins about the Z axis through C
        ring_z(12.4, 0.8, C, M["Dark"])
        for k in range(16):
            a = k * 2 * math.pi / 16
            star_shape((math.cos(a) * 6.2, 8 + math.sin(a) * 6.2, -5.4), (0, 0, 1), 0.5, 0.2, 0.08, M["Glyph"])
        return
    ring_z(15, 1.6, C, M["Stone"])
    for k in range(9):
        a = math.pi / 2 + k * 2 * math.pi / 9
        cone((math.cos(a) * 8.3, 8 + math.sin(a) * 8.3, -5.6), (math.cos(a), math.sin(a), 0.2), 1.6, 1.0, 0.4, M["Glow"], 4)
    box((12, 1.2, 4), (0, 0.6, -6), M["Stone"], 0.1)
    for s in (-1, 1):
        box((2.4, 4, 3), (s * 5, 2, -6), M["Stone"], 0.2)
    for k in range(4):  # ramp to the stage
        box((5, 0.3, 2), (0, 0.15, -3 + k * 2), M["Dark"], 0.05)
        box((0.3, 0.1, 2), (2.6, 0.32, -3 + k * 2), M["Glyph"], 0)
        box((0.3, 0.1, 2), (-2.6, 0.32, -3 + k * 2), M["Glyph"], 0)
