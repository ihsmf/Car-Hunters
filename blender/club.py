"""CUE HUNTERS club v2 — the spawn hall with the 4 player bases as a luxury night billiard lounge.
Built through build_models.py ("club" set). Roblox axes (helpers take Roblox x, y, z), studs. Palette slot "Glow"
becomes Neon in the place (tools/bake.py), everything else SmoothPlastic in its colour.
Placement: tools/plaza_decor.py (CLUB_LAYOUT)."""
import math
import bpy
from build_models import box, cyl, sphere, torus, lathe
from themes import mats, rot
from plaza import text3d

GOLD, WALNUT, CREAM, INK = (255, 200, 80), (70, 38, 20), (250, 236, 205), (22, 16, 30)


def tube(points, r, m, x=0.0):
    """Smooth round tube along a path of Roblox (y, z) points in the plane x (arches, frames)."""
    from build_models import rb, finish
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", r, 4, True
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, (y, z) in zip(sp.points, points):
        p.co = (*rb(x, y, z), 1)
    o = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    for ob in bpy.context.selected_objects:
        ob.select_set(False)
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return finish(bpy.context.object, m)


def arch_path(W, y0, rise, n=24):
    """Posts up to y0, then a round arch of the given rise: [(y, z)]."""
    pts = [(0.0, -W / 2), (y0, -W / 2)]
    for k in range(1, n):
        a = math.pi * k / n
        pts.append((y0 + math.sin(a) * rise, -math.cos(a) * W / 2))
    return pts + [(y0, W / 2), (0.0, W / 2)]


def coffer():
    """Ceiling tile 34 x 26, origin = centre of its top face (hangs down 2 studs): walnut beams, gilt frame,
    a cream coffer with a gold rosette and a warm glowing disc, 4 recessed downlights."""
    M = mats(Walnut=WALNUT, Gold=GOLD, Cream=CREAM, Glow=(255, 214, 150))
    W, D = 34.0, 26.0
    box((W, 0.4, D), (0, -0.2, 0), M["Cream"], 0)  # coffer back
    for s in (-1, 1):  # outer beams
        box((W, 1.6, 1.2), (0, -1.0, s * (D / 2 - 0.6)), M["Walnut"], 0.12)
        box((1.2, 1.6, D - 2.4), (s * (W / 2 - 0.6), -1.0, 0), M["Walnut"], 0.12)
        box((W - 2.4, 0.25, 0.35), (0, -1.75, s * (D / 2 - 1.4)), M["Gold"], 0.05)  # gilt bead under the beam edge
        box((0.35, 0.25, D - 3.0), (s * (W / 2 - 1.4), -1.75, 0), M["Gold"], 0.05)
    for s in (-1, 1):  # inner stepped frame
        box((W - 6, 0.5, 0.6), (0, -0.6, s * (D / 2 - 3.2)), M["Gold"], 0.08)
        box((0.6, 0.5, D - 6.4), (s * (W / 2 - 3.2), -0.6, 0), M["Gold"], 0.08)
    torus(6.4, 0.6, (0, -0.55, 0), M["Gold"])  # rosette
    for k in range(12):
        a = k * math.pi / 6
        sphere(0.55, (math.cos(a) * 3.2, -0.6, math.sin(a) * 3.2), M["Gold"], 8, 6)
    cyl(5.4, 0.3, (0, -0.5, 0), M["Glow"], verts=40)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl(1.6, 0.4, (sx * (W / 2 - 5.5), -0.55, sz * (D / 2 - 5.5)), M["Gold"], verts=20)
            cyl(1.1, 0.3, (sx * (W / 2 - 5.5), -0.7, sz * (D / 2 - 5.5)), M["Glow"], verts=20)


def chandelier():
    """Three-tier crystal chandelier, origin at the ceiling mount; about 10 studs tall, 8 wide."""
    M = mats(Gold=GOLD, Crystal=(215, 240, 255), Glow=(255, 226, 170), Candle=(252, 248, 236))
    cyl(1.4, 0.4, (0, -0.2, 0), M["Gold"], verts=20)
    for k in range(6):  # chain links
        torus(0.6, 0.14, (0, -0.8 - k * 0.55, 0), M["Gold"], "X" if k % 2 else "Y")
    lathe([(0.0, -4.4), (0.55, -4.2), (0.9, -3.9), (0.4, -3.6), (0.0, -3.5)], (0, 0, 0), M["Gold"], 20)
    for tier, (r, y, n) in enumerate(((3.8, -6.2, 12), (2.7, -5.0, 9), (1.6, -3.9, 6))):
        torus(2 * r, 0.32, (0, y, 0), M["Gold"])
        for k in range(n):  # arms, candles and flames
            a = k * 2 * math.pi / n + tier * 0.3
            x, z = math.cos(a) * r, math.sin(a) * r
            cyl(0.42, 0.2, (x, y + 0.1, z), M["Gold"], verts=10)
            cyl(0.22, 0.75, (x, y + 0.55, z), M["Candle"], verts=8)
            sphere(0.3, (x, y + 1.05, z), M["Glow"], 8, 6, (1, 1.6, 1))
        for k in range(n * 2):  # hanging crystal drops
            a = (k + 0.5) * math.pi / n
            x, z = math.cos(a) * (r + 0.1), math.sin(a) * (r + 0.1)
            sphere(0.34, (x, y - 0.45 - (k % 2) * 0.35, z), M["Crystal"], 4, 2, (1, 1.8, 1))
    for k in range(5):  # central crystal cascade
        sphere(0.9 - k * 0.12, (0, -6.8 - k * 0.7, 0), M["Crystal"], 6, 3, (1, 1.4, 1))
    sphere(1.3, (0, -6.2, 0), M["Glow"], 16, 10)


def marble_walk():
    """Walkway floor between the bases and the long table: 192 x 34 marble with diamond tiles, gold inlay lines and
    the CUE HUNTERS 8-ball medallion in the middle. Origin at floor level, centre of the strip."""
    M = mats(Marble=(36, 58, 52), Dark=(14, 18, 22), Gold=(196, 150, 62), Green=(12, 70, 50), White=(220, 214, 200))
    W, D = 192.0, 34.0
    box((W, 0.12, D), (0, 0.06, 0), M["Marble"], 0)
    for k in range(-11, 12):  # dark diamond tiles along the strip
        x = k * 8.4
        if abs(x) < 15:
            continue
        o = box((3.4, 0.06, 3.4), (x, 0.13, 0), M["Dark"], 0)
        rot(o, ry=45)
    for s in (-1, 1):  # gold inlay borders
        box((W - 2, 0.05, 0.35), (0, 0.14, s * (D / 2 - 1.6)), M["Gold"], 0)
        box((W - 2, 0.05, 0.15), (0, 0.14, s * (D / 2 - 2.4)), M["Gold"], 0)
    # medallion: green felt disc, gold rings, 8-ball, 3D lettering laid flat
    cyl(24, 0.05, (0, 0.15, 0), M["Gold"], verts=72)  # stacked discs, each clearly above the one below (no z-fight)
    cyl(23, 0.06, (0, 0.21, 0), M["Green"], verts=72)
    torus(17, 0.35, (0, 0.2, 0), M["Gold"])
    torus(22.2, 0.25, (0, 0.2, 0), M["Gold"])
    cyl(9, 0.06, (0, 0.275, 0), M["Dark"], verts=48)
    cyl(4.2, 0.08, (0, 0.35, 0), M["White"], verts=40)
    t = text3d("8", (0, 0.42, 0), 3.2, M["Dark"], 0.06, 0.02, facing="Z")
    t.rotation_euler = (0, 0, math.pi)
    t.location = (0, 0, 0.42)
    for k in range(16):  # gold star points around the medallion
        a = k * math.pi / 8
        o = box((0.5, 0.05, 2.0 if k % 2 == 0 else 1.2), (math.cos(a) * 10.2, 0.28, math.sin(a) * 10.2), M["Gold"], 0)
        rot(o, ry=-math.degrees(a) + 90)


def statue():
    """Centre-piece fountain: a giant 8-ball on a gilt cup, two crossed gold cues, a round marble basin with
    glowing water. Origin at floor centre; about 16 tall, basin 12 wide."""
    M = mats(Marble=(238, 232, 222), Gold=GOLD, Water=(80, 190, 255), Glow=(120, 220, 255), Dark=INK, White=(250, 248, 240), Wood=(200, 150, 90))
    lathe([(6.2, 0), (6.4, 0.4), (6.0, 1.6), (5.6, 1.7), (5.6, 1.2), (0.01, 1.2)], (0, 0, 0), M["Marble"], 48)
    torus(12.2, 0.4, (0, 1.65, 0), M["Gold"])
    cyl(11.0, 0.15, (0, 1.35, 0), M["Water"], verts=48)
    lathe([(1.8, 1.2), (1.2, 2.5), (0.9, 5.5), (1.5, 6.5), (3.2, 7.4), (3.6, 7.8), (0.01, 7.8)], (0, 0, 0), M["Gold"], 32)
    sphere(8.4, (0, 11.8, 0), M["Dark"], 40, 24)
    cyl(3.8, 0.3, (4.05, 11.8, 0), M["White"], axis="X", verts=32)
    text3d("8", (4.25, 11.8, 0), 2.6, M["Dark"], 0.12, 0.03)
    for s in (-1, 1):  # two gold-tipped cues crossed behind the ball (the statue faces +X), like a crest
        o = cyl(0.42, 14, (-4.9, 12.0, 0), M["Wood"], d2=0.24, verts=16)
        rot(o, rx=s * 40)
    torus(9.6, 0.4, (0, 11.8, 0), M["Gold"], "X")  # gilt ring around the ball, facing the front
    for k in range(8):  # water jets
        a = k * math.pi / 4
        cyl(0.35, 2.2, (math.cos(a) * 4.2, 2.3, math.sin(a) * 4.2), M["Glow"], verts=8)


def neon_column():
    """Wall column 2.6 wide, 28 tall, origin at floor on the wall plane, front = +X: marble shaft, gilt base and
    capital, two neon strips (pink + cyan glow)."""
    M = mats(Marble=(28, 24, 40), Gold=GOLD, Glow=(255, 90, 200))
    box((1.2, 26, 2.6), (0.6, 13, 0), M["Marble"], 0.1)
    box((1.6, 1.2, 3.2), (0.8, 0.6, 0), M["Gold"], 0.1)
    box((1.8, 1.4, 3.4), (0.9, 26.3, 0), M["Gold"], 0.12)
    for s in (-1, 1):
        box((0.25, 24, 0.25), (1.28, 13, s * 0.9), M["Glow"], 0.04)


def lounge():
    """Lounge corner: a curved velvet sofa, a round table with a glowing 8-ball lamp, two potted palms.
    Origin at floor, the sofa faces +X."""
    M = mats(Velvet=(120, 20, 60), Gold=GOLD, Dark=INK, Glow=(255, 220, 150), Pot=(240, 232, 220), Leaf=(40, 150, 70))
    for k in range(7):  # curved sofa from segments
        a = math.radians(-60 + k * 20)
        x, z = -math.cos(a) * 6, math.sin(a) * 6
        o = box((2.0, 1.4, 2.4), (x, 0.9, z), M["Velvet"], 0.4)
        rot(o, ry=-math.degrees(a))
        o = box((0.8, 2.6, 2.4), (x - math.cos(a) * 1.1, 2.0, z + math.sin(a) * 1.1), M["Velvet"], 0.35)
        rot(o, ry=-math.degrees(a))
    torus(12.4, 0.2, (0, 0.25, 0), M["Gold"])
    cyl(3.6, 0.3, (0, 2.0, 0), M["Gold"], verts=32)
    cyl(0.5, 1.8, (0, 1.0, 0), M["Gold"], verts=12)
    sphere(1.4, (0, 2.9, 0), M["Glow"], 20, 12)
    for z in (-7.5, 7.5):  # palms
        lathe([(1.0, 0), (1.3, 1.8), (1.4, 2.2), (0.01, 2.2)], (-2, 0, z), M["Pot"], 16)
        cyl(0.3, 4.5, (-2, 4.2, z), M["Leaf"], verts=6)
        for k in range(7):
            a = k * 2 * math.pi / 7
            o = box((3.2, 0.12, 0.9), (-2 + math.cos(a) * 1.5, 6.6, z + math.sin(a) * 1.5), M["Leaf"], 0.05)
            rot(o, ry=-math.degrees(a), rz=-25)


def arcade():
    """Retro arcade cabinet, 3.4 wide, 7.5 tall, screen faces +X, origin at floor."""
    M = mats(Body=(40, 20, 90), Trim=(255, 60, 170), Glow=(90, 230, 255), Dark=INK, Gold=GOLD)
    box((3.2, 5.0, 3.4), (0, 2.5, 0), M["Body"], 0.2)
    box((2.4, 2.6, 3.4), (-0.4, 6.2, 0), M["Body"], 0.2)
    o = box((0.2, 2.0, 2.6), (0.95, 5.9, 0), M["Glow"], 0.05)
    rot(o, rz=12)
    box((1.6, 0.3, 3.0), (1.0, 4.4, 0), M["Dark"], 0.1)
    for z in (-0.6, 0.6):
        cyl(0.18, 0.5, (1.2, 4.75, z), M["Dark"], verts=8)
        sphere(0.4, (1.2, 5.05, z), M["Trim"], 10, 6)
    box((0.2, 7.4, 0.2), (1.5, 3.7, 1.75), M["Trim"], 0.04)
    box((0.2, 7.4, 0.2), (1.5, 3.7, -1.75), M["Trim"], 0.04)
    box((1.2, 0.8, 3.0), (0.5, 7.9, 0), M["Glow"], 0.1)


def portal():
    """Arch over the entrance to the long table: 30 wide, 24 tall, gilt frame with a neon ring, crown 8-ball and
    the words THE LONG TABLE. Faces +X (the plaza side), origin at floor centre."""
    M = mats(Gold=GOLD, Dark=(30, 20, 48), Glow=(120, 230, 255), Pink=(255, 80, 190), White=(250, 248, 240))
    W, H = 30.0, 24.0
    for s in (-1, 1):
        box((2.4, H - 8, 3.2), (0, (H - 8) / 2, s * (W / 2 - 1.6)), M["Dark"], 0.2)
        box((2.8, 1.2, 3.6), (0, 0.6, s * (W / 2 - 1.6)), M["Gold"], 0.1)
        box((0.3, H - 9, 0.3), (1.3, (H - 8) / 2, s * (W / 2 - 3.0)), M["Glow"], 0.04)
    tube(arch_path(W - 3.2, H - 8, 9.0), 1.4, M["Dark"])
    tube(arch_path(W - 6.0, H - 8, 7.6), 0.3, M["Gold"], x=1.2)
    tube(arch_path(W - 0.6, H - 8, 10.3), 0.25, M["Glow"], x=1.2)
    for k in range(1, 18):
        a = math.pi * k / 18
        sphere(0.55, (1.5, H - 8 + math.sin(a) * 9.0, -math.cos(a) * (W - 3.2) / 2), M["Pink" if k % 2 else "Glow"], 8, 6)
    sphere(4.4, (0, H + 2.2, 0), M["Dark"], 28, 16)
    cyl(2.0, 0.2, (2.15, H + 2.2, 0), M["White"], axis="X", verts=24)
    text3d("8", (2.3, H + 2.2, 0), 1.5, M["Dark"], 0.1, 0.02)
    text3d("THE LONG TABLE", (1.4, H - 7.0, 0), 2.2, M["Gold"], 0.3, 0.06)


def base_rug():
    """Rug under a base table: 15 x 44, origin at floor centre. Burgundy field, gold border, diamond pattern."""
    M = mats(Field=(110, 24, 48), Gold=GOLD, Deep=(70, 12, 32), Cream=(245, 225, 190))
    box((15, 0.06, 44), (0, 0.03, 0), M["Gold"], 0)
    box((14.2, 0.07, 43.2), (0, 0.04, 0), M["Deep"], 0)
    box((12.6, 0.08, 41.6), (0, 0.05, 0), M["Field"], 0)
    for k in range(-4, 5):
        o = box((2.4, 0.04, 2.4), (0, 0.1, k * 4.4), M["Cream" if k % 2 else "Gold"], 0)
        rot(o, ry=45)
    for s in (-1, 1):
        box((0.25, 0.04, 40), (s * 5.4, 0.1, 0), M["Gold"], 0)


def pendant():
    """Billiard lamp over a base table: a brass bar with 3 green glass shades, gilt rims, frosted glowing diffusers and
    warm bulbs, hung on two chains with ceiling roses. Origin at the ceiling mount; hangs 14 studs down, 18 long (Z)."""
    M = mats(Brass=GOLD, Shade=(20, 120, 70), Glow=(255, 230, 170), Dark=INK, Frost=(255, 245, 215))
    for z in (-6, 6):
        lathe([(1.2, 0), (1.1, -0.3), (0.5, -0.5), (0.01, -0.55)], (0, 0, z), M["Brass"], 20)  # ceiling rose
        for k in range(14):  # chain links, alternating orientation
            o = torus(0.55, 0.12, (0, -1.0 - k * 0.82, z), M["Brass"], axis="X")
            if k % 2:
                rot(o, ry=90)
    box((0.6, 0.45, 18.5), (0, -12.6, 0), M["Brass"], 0.1)
    for z in (-9.25, 9.25):
        sphere(0.8, (0, -12.6, z), M["Brass"], 12, 8)
    for z in (-6.2, 0, 6.2):
        cyl(0.5, 0.6, (0, -12.95, z), M["Brass"], verts=12)
        lathe([(0.35, -13.2), (1.1, -13.45), (2.4, -14.35), (2.7, -14.6), (0.01, -14.6)], (0, 0, z), M["Shade"], 28)
        torus(5.5, 0.18, (0, -14.6, z), M["Brass"])
        cyl(4.6, 0.06, (0, -14.66, z), M["Frost"], verts=28)  # diffuser under the shade
        sphere(1.1, (0, -14.2, z), M["Glow"], 14, 8)


def bay_arch():
    """Light arch over the front entrance of a base, 16 wide, 13 tall; faces +X; origin at floor centre:
    a dark lacquered tube, a gold tube and a warm neon tube in front, gilt feet, bulbs along the curve."""
    M = mats(Dark=(30, 20, 48), Gold=GOLD, Glow=(255, 205, 110), Pink=(255, 90, 190))
    W, y0, rise = 15.0, 8.5, 4.5
    tube(arch_path(W, y0, rise), 0.75, M["Dark"])
    tube(arch_path(W - 1.9, y0, rise - 0.95), 0.22, M["Gold"], x=0.35)
    tube(arch_path(W + 1.9, y0, rise + 0.95), 0.18, M["Glow"], x=0.35)
    for s in (-1, 1):
        cyl(2.2, 0.9, (0, 0.45, s * W / 2), M["Gold"], verts=20)
    for k in range(1, 12):
        a = math.pi * k / 12
        sphere(0.45, (0.8, y0 + math.sin(a) * rise, -math.cos(a) * W / 2), M["Pink" if k % 2 else "Glow"], 10, 6)


def aura_ring():
    """Shot aura floor ring (ShotAura): radius 4.6, flat, origin at the floor centre. Gold rings, 15 numbered ball
    sockets, neon rune ticks and a star; the Glow slot is recoloured to the cue colour at runtime."""
    import os as _os
    M = mats(Gold=GOLD, Glow=(255, 230, 140), Dark=INK, White=(250, 248, 240))
    torus(9.2, 0.22, (0, 0.06, 0), M["Gold"])
    torus(8.4, 0.08, (0, 0.06, 0), M["Glow"])
    torus(6.0, 0.1, (0, 0.06, 0), M["Gold"])
    torus(3.2, 0.08, (0, 0.06, 0), M["Glow"])
    for k in range(30):  # rune ticks between the rings
        a = k * math.pi / 15
        o = box((0.12, 0.05, 0.7 if k % 2 else 0.4), (math.cos(a) * 3.6, 0.05, math.sin(a) * 3.6), M["Glow"], 0)
        rot(o, ry=-math.degrees(a))
    font = bpy.data.fonts.load(_os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "fonts", "LuckiestGuy.ttf"), check_existing=True)
    for k in range(15):  # numbered sockets
        a = k * 2 * math.pi / 15
        cyl(0.66, 0.06, (math.cos(a) * 3.85, 0.08, math.sin(a) * 3.85), M["White"], verts=16)
        bpy.ops.object.text_add()
        t = bpy.context.object
        t.data.body, t.data.font, t.data.size = str(k + 1), font, 0.36
        t.data.extrude, t.data.align_x, t.data.align_y, t.data.resolution_u = 0.01, "CENTER", "CENTER", 2
        t.data.materials.append(M["Dark"])
        t.location = (math.cos(a) * 3.85, -math.sin(a) * 3.85, 0.12)
        t.rotation_euler = (0, 0, a + math.pi / 2)
    for k in range(8):  # star in the middle
        a = k * math.pi / 4
        o = box((0.1, 0.04, 2.4 if k % 2 == 0 else 1.5), (math.cos(a) * 0.9, 0.05, math.sin(a) * 0.9), M["Glow"], 0)
        rot(o, ry=-math.degrees(a) + 90)


def kit():
    return [("ClubCoffer", coffer), ("ClubChandelier", chandelier), ("ClubMarble", marble_walk), ("ClubStatue", statue),
            ("ClubColumn", neon_column), ("ClubLounge", lounge), ("ClubArcade", arcade), ("ClubPortal", portal),
            ("ClubBaseRug", base_rug), ("ClubPendant", pendant), ("ClubBayArch", bay_arch),
            ("AuraRing", aura_ring)]
