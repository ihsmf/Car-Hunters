"""Meshes of the "Void Strike" shot (studio/src/Throw.luau):
  ShotOctant - one eighth of the cue ball shell (diameter 1, origin = ball centre, the +X+Y+Z octant). Eight copies,
               rotated, fly in and assemble the ball. Slots: Shell (white; gold for the Golden Ball), Glow (the cut
               faces: they shine while the ball is assembling).
  ShotVoid   - an inside-out black dome (diameter 1, faces point inward, slot Glow = black neon) the shooter stands in
               while the screen is "switched off"."""
import math, random
import bpy, bmesh, mathutils
from build_models import sphere, cyl, lathe, rb, finish
from themes import mats
from reveal_props import cut


def octant():
    M = mats(Shell=(250, 248, 240), Glow=(255, 230, 150))
    sphere(1.0, (0, 0, 0), M["Shell"], 32, 16)
    for n in ((1, 0, 0), (0, 1, 0), (0, 0, 1)):
        cut((0, 0, 0), n, M["Glow"])


def void():
    M = mats(Glow=(0, 0, 0))
    o = sphere(1.0, (0, 0, 0), M["Glow"], 40, 20)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(o.data)
    bm.free()


def tube(points, radii, m, sides=8, flat=1.0):
    """A tube along Roblox points with a radius per point (0 = pointed tip); flat < 1 squashes the cross-section
    across the path's normal (blades, ribbons)."""
    bm = bmesh.new()
    P = [mathutils.Vector(rb(*p)) for p in points]
    rings = []
    ref = mathutils.Vector((0, 0, 1))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        if abs(t.dot(ref)) > 0.95:
            ref = mathutils.Vector((1, 0, 0))
        n = t.cross(ref).normalized()
        b = t.cross(n).normalized()
        r = radii[i]
        if r <= 1e-4:
            rings.append([bm.verts.new(p)])
            continue
        rings.append([bm.verts.new(p + (n * math.cos(a) * r * flat + b * math.sin(a) * r))
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for a, c in zip(rings, rings[1:]):
        for k in range(sides):
            if len(a) == 1 and len(c) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], c[k], c[(k + 1) % sides]))
            elif len(c) == 1:
                bm.faces.new((a[k], a[(k + 1) % sides], c[0]))
            else:
                bm.faces.new((a[k], a[(k + 1) % sides], c[(k + 1) % sides], c[k]))
    for ring in (rings[0], rings[-1]):
        if len(ring) > 2:
            bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("tube")
    bm.to_mesh(me)
    o = bpy.data.objects.new("tube", me)
    bpy.context.scene.collection.objects.link(o)
    return finish(o, m)


def taper(n, base, tip=0.0, belly=0.0):
    """Radii along a stroke: base -> tip, with an optional bulge in the middle."""
    return [base + (tip - base) * (i / (n - 1)) + belly * math.sin(math.pi * i / (n - 1)) for i in range(n)]


def helix():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    n = 90
    for s in range(2):
        pts = []
        for i in range(n):
            t = i / (n - 1)
            a = 2.5 * 2 * math.pi * t + s * math.pi
            r = 2.6 * (0.75 + 0.25 * math.sin(math.pi * t))
            pts.append((math.cos(a) * r, -5 + 10 * t, math.sin(a) * r))
        rad = [0.02 + 0.2 * math.sin(math.pi * i / (n - 1)) ** 0.6 for i in range(n)]
        tube(pts, rad, M["Glow"], 8, 0.35)
        tube(pts, [r * 0.35 for r in rad], M["Core"], 6)


def slash():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    n = 60
    pts, core = [], []
    for i in range(n):
        a = math.radians(-100 + 200 * i / (n - 1))
        pts.append((0, 3 * math.sin(a), 3 * math.cos(a)))
        core.append((0, 3.12 * math.sin(a), 3.12 * math.cos(a)))
    rad = [0.01 + 0.42 * math.sin(math.pi * i / (n - 1)) ** 1.5 for i in range(n)]
    tube(pts, rad, M["Glow"], 10, 0.25)
    tube(core, [r * 0.3 for r in rad], M["Core"], 6)


def funnel():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    prof = [(0.6 + 3.4 * (y / 8) ** 1.4, y) for y in [i * 0.5 for i in range(17)]]
    o = lathe([(r, y - 4) for r, y in prof], (0, 0, 0), M["Glow"], 36)
    for g in range(5):
        pts = []
        for i in range(70):
            t = i / 69
            y = t * 8
            r = (0.6 + 3.4 * (y / 8) ** 1.4) + 0.06
            a = g * 2 * math.pi / 5 + t * 2 * math.pi * 1.6
            pts.append((math.cos(a) * r, y - 4, math.sin(a) * r))
        tube(pts, taper(70, 0.04, 0.02, 0.1), M["Core"], 6)


def shock():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    bm = bmesh.new()
    n = 96
    inner, outer = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        ro = 1.0 + (0.18 if i % 4 == 0 else 0.06 if i % 2 == 0 else 0.0)
        inner.append(bm.verts.new(rb(math.cos(a) * 0.82, 0, math.sin(a) * 0.82)))
        outer.append(bm.verts.new(rb(math.cos(a) * ro, 0.03, math.sin(a) * ro)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((inner[i], inner[j], outer[j], outer[i]))
    me = bpy.data.meshes.new("shock")
    bm.to_mesh(me)
    o = bpy.data.objects.new("shock", me)
    bpy.context.scene.collection.objects.link(o)
    finish(o, M["Glow"])
    pts = [(math.cos(2 * math.pi * i / 80) * 0.9, 0.02, math.sin(2 * math.pi * i / 80) * 0.9) for i in range(81)]
    tube(pts, [0.03] * 81, M["Core"], 6)


def crown():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    rnd = random.Random(3)
    for k in range(16):
        a = 2 * math.pi * k / 16
        h = 1.2 + rnd.random() * 0.6
        pts = []
        for i in range(14):
            t = i / 13
            r = 1.0 + 0.55 * t ** 1.6
            pts.append((math.cos(a) * r, h * t, math.sin(a) * r))
        tube(pts, taper(14, 0.18, 0.0), M["Glow"], 6)
    pts = [(math.cos(2 * math.pi * i / 64) * 1.0, 0.04, math.sin(2 * math.pi * i / 64) * 1.0) for i in range(65)]
    tube(pts, [0.07] * 65, M["Core"], 6)


def burst():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    rnd = random.Random(5)
    n = 24
    for k in range(n):  # fibonacci sphere directions
        y = 1 - 2 * (k + 0.5) / n
        r = math.sqrt(1 - y * y)
        a = k * math.pi * (3 - math.sqrt(5))
        d = mathutils.Vector((math.cos(a) * r, y, math.sin(a) * r))
        L = 1.2 + rnd.random() * 0.9
        pts = [tuple(d * (0.3 + L * i / 7)) for i in range(8)]
        tube(pts, taper(8, 0.14, 0.0), M["Glow"], 6)
    sphere(0.8, (0, 0, 0), M["Core"], 12, 8)


def bolt():
    M = mats(Glow=(255, 250, 200), Core=(255, 255, 255))
    rnd = random.Random(9)
    main = [(0, 0, 0)]
    for i in range(1, 11):
        main.append((rnd.uniform(-0.8, 0.8), i, rnd.uniform(-0.8, 0.8)))
    tube(main, taper(11, 0.22, 0.06), M["Glow"], 6)
    tube(main, taper(11, 0.09, 0.03), M["Core"], 5)
    for start in (3, 6):
        x, y, z = main[start]
        br = [(x, y, z)]
        for j in range(1, 4):
            br.append((x + j * rnd.choice((-0.7, 0.7)) + rnd.uniform(-0.3, 0.3), y - j * 0.6, z + rnd.uniform(-0.6, 0.6)))
        tube(br, taper(4, 0.12, 0.0), M["Glow"], 5)


def streaks():
    M = mats(Glow=(255, 255, 255))
    rnd = random.Random(11)
    for k in range(48):
        a = 2 * math.pi * k / 48 + rnd.uniform(-0.05, 0.05)
        r0 = 2.0 + rnd.random() * 1.6
        r1 = r0 + 1.8 + rnd.random() * 3.2
        pts = [(math.cos(a) * (r0 + (r1 - r0) * i / 6), math.sin(a) * (r0 + (r1 - r0) * i / 6), -0.6 * i / 6) for i in range(7)]
        w = 0.03 + rnd.random() * 0.05
        tube(pts, [0.0, w * 0.6, w, w, w * 0.8, w * 0.5, 0.0], M["Glow"], 4)


def core():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    sphere(0.7, (0, 0, 0), M["Core"], 8, 5)
    for ax in ("X", "Y", "Z"):
        for s in (-1, 1):
            c = {"X": (s * 0.45, 0, 0), "Y": (0, s * 0.45, 0), "Z": (0, 0, s * 0.45)}[ax]
            o = cyl(0.42, 0.9, c, M["Glow"], axis=ax, d2=0.02, verts=6, bevel=0)
            if s < 0:
                o.rotation_euler[{"X": 1, "Y": 0, "Z": 0}[ax]] += math.pi
    for k in range(8):  # diagonal small spikes
        d = mathutils.Vector(((k & 1) * 2 - 1, (k >> 1 & 1) * 2 - 1, (k >> 2 & 1) * 2 - 1)).normalized()
        tube([tuple(d * 0.25), tuple(d * 0.75)], [0.12, 0.0], M["Glow"], 5)


def crack():
    M = mats(Glow=(120, 230, 255), Core=(255, 255, 255))
    rnd = random.Random(13)

    def branch(p, a, length, w, depth):
        pts, rad = [p], [w]
        for i in range(5):
            a += rnd.uniform(-0.45, 0.45)
            p = (p[0] + math.cos(a) * length / 5, 0.02, p[2] + math.sin(a) * length / 5)
            pts.append(p)
            rad.append(w * (1 - (i + 1) / 5.5))
        tube(pts, rad, M["Glow"], 4, 0.25)
        tube([(q[0], 0.05, q[2]) for q in pts], [r * 0.35 for r in rad], M["Core"], 4, 0.25)
        if depth > 0:
            for _ in range(2):
                k = rnd.randint(1, 3)
                branch(pts[k], a + rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.0), length * 0.45, w * 0.6, depth - 1)

    for k in range(9):
        branch((0, 0.02, 0), 2 * math.pi * k / 9 + rnd.uniform(-0.2, 0.2), 2.4 + rnd.random() * 0.9, 0.16, 1)


def kit():
    return [("ShotOctant", octant), ("ShotVoid", void), ("ShotHelix", helix), ("ShotSlash", slash),
            ("ShotFunnel", funnel), ("ShotShock", shock), ("ShotCrown", crown), ("ShotBurst", burst),
            ("ShotBolt", bolt), ("ShotStreaks", streaks), ("ShotCore", core), ("ShotCrack", crack)]
