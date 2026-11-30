"""CAR HUNTERS - concept model: a 2000-2007 compact executive sedan in the spirit of the Mercedes-Benz C-Class W203.
Approval render only (nothing is exported to Roblox). No logos, badges, stars or text anywhere: the grille emblem is blank.

Run:  python3 blender/make_w203.py [--quick] [--samples N] [--views fq,rq,side,front] [--norender]
Out:  docs/concepts/w203_<view>.png (1280x720) + docs/concepts/w203_sheet.png, blender/concepts/w203_concept.blend

Real scale in metres: L 4.53, W 1.73, H 1.43, wheelbase 2.715, 205/55 R16. Nose +X, ground z = 0, wheelbase centre x = 0.
The body is a lofted shell (rows = cross-section stations, columns = length), the greenhouse a second loft of ribs from
belt line over the roof; arches are boolean cuts; lights, grille, gaps, strips and handles are projected onto the body
by ray casts. One object per material (Paint, Glass, Chrome, Trim, LensClear, LensRed, LensAmber, Tire, Rim, DarkMetal,
Interior). Everything is real geometry with smoothing baked into the normals (smooth by angle), <= ~20k triangles.
"""
import math, os, sys
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_DIR = os.path.join(ROOT, "docs", "concepts")
BLEND = os.path.join(ROOT, "blender", "concepts", "w203_concept.blend")
QUICK = "--quick" in sys.argv
NORENDER = "--norender" in sys.argv


def argval(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


SAMPLES = int(argval("--samples", "24" if QUICK else "160"))
VIEWS = argval("--views", "fq,rq,side,front").split(",")


# ---------------------------------------------------------------- smooth 1-D curves (monotone cubic, PCHIP)
class Curve:
    def __init__(self, pts):
        pts = sorted(pts)
        self.x = [p[0] for p in pts]
        self.y = [p[1] for p in pts]
        x, y, n = self.x, self.y, len(pts)
        h = [x[i + 1] - x[i] for i in range(n - 1)]
        d = [(y[i + 1] - y[i]) / h[i] for i in range(n - 1)]
        m = [0.0] * n
        m[0], m[-1] = d[0], d[-1]
        for i in range(1, n - 1):
            if d[i - 1] * d[i] <= 0:
                m[i] = 0.0
            else:
                w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
                m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
        self.h, self.m = h, m

    def __call__(self, t):
        x, y = self.x, self.y
        if t <= x[0]:
            return y[0]
        if t >= x[-1]:
            return y[-1]
        i = 0
        while t > x[i + 1]:
            i += 1
        h = self.h[i]
        s = (t - x[i]) / h
        h00, h10, h01, h11 = 2 * s**3 - 3 * s**2 + 1, s**3 - 2 * s**2 + s, -2 * s**3 + 3 * s**2, s**3 - s**2
        return h00 * y[i] + h10 * h * self.m[i] + h01 * y[i + 1] + h11 * h * self.m[i + 1]


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- package (metres)
WB = 2.715
AXF, AXR = WB / 2, -WB / 2
WHEEL_R = 0.316          # 205/55 R16
TRACK_Y = 0.7525         # half track
ARCH_R = 0.372
ZBOT = 0.165             # sill / floor height

# side profile: front-most / rear-most x of the body at height z
FRONT_X = Curve([(0.165, 1.94), (0.22, 2.06), (0.30, 2.125), (0.40, 2.152), (0.47, 2.1575), (0.54, 2.150), (0.60, 2.136),
                 (0.66, 2.117), (0.72, 2.098), (0.76, 2.078), (0.79, 2.048), (0.82, 1.96)])
REAR_X = Curve([(0.165, -2.17), (0.24, -2.30), (0.34, -2.352), (0.45, -2.3685), (0.56, -2.362), (0.63, -2.345), (0.68, -2.322),
                (0.80, -2.314), (0.92, -2.306), (0.99, -2.29), (1.03, -2.262), (1.08, -2.2)])
# shoulder / belt line height along x (front fender top -> hood edge, belt, trunk edge)
ZSH = Curve([(2.10, 0.775), (2.0, 0.795), (1.7, 0.842), (1.3, 0.893), (0.9, 0.930), (0.5, 0.950), (0.0, 0.962), (-0.6, 0.972),
             (-1.2, 0.988), (-1.8, 1.004), (-2.15, 1.003), (-2.32, 0.99)])
# crown of the top surface above the shoulder (hood dome, trunk lid)
CROWN = Curve([(2.06, 0.0), (1.96, 0.016), (1.7, 0.03), (1.0, 0.036), (0.8, 0.032), (0.5, 0.012), (-1.5, 0.012), (-1.8, 0.05),
               (-2.1, 0.046), (-2.26, 0.0)])
# half width of the lower body as a function of the side fraction f (0 = sill, 1 = shoulder)
WF = Curve([(0.0, 0.795), (0.04, 0.828), (0.10, 0.848), (0.30, 0.860), (0.55, 0.863), (0.75, 0.863), (0.855, 0.8635), (0.875, 0.858),
            (0.92, 0.848), (0.96, 0.834), (0.985, 0.820), (1.0, 0.806)])
SIDE_F = [0.0, 0.04, 0.10, 0.20, 0.32, 0.45, 0.58, 0.70, 0.79, 0.835, 0.858, 0.88, 0.92, 0.96, 0.985, 1.0]
BOT_A = [0.0, 0.85]
TOP_B = [("o", 0.07), ("o", 0.28), ("o", 0.6), ("o", 1.0), ("c", 0.0), ("c", -0.035), ("i", 0.33), ("i", 0.68), ("i", 1.0)]
ROWS = [("bot", a) for a in BOT_A] + [("side", f) for f in SIDE_F] + [("top", b) for b in TOP_B]
NCOL = 60


def plan(x, z):
    """plan-view rounding of the nose and tail (super-ellipse), 1 in the middle, 0 at the tip"""
    xf, xr = FRONT_X(z), REAR_X(z)
    lf, lr, p = 0.52, 0.46, 3.4
    if x > xf - lf:
        u = min(1.0, (x - (xf - lf)) / lf)
        return max(0.0, 1 - u**p) ** (1 / p)
    if x < xr + lr:
        u = min(1.0, ((xr + lr) - x) / lr)
        return max(0.0, 1 - u**p) ** (1 / p)
    return 1.0


def ysh(x):
    return WF(1.0) * plan(x, ZSH(x))


HOOD_CREASE = 0.035   # half width of the soft step of the two "power dome" lines on the hood


def ycrease(x):
    """y of the hood's V lines (from the grille corners back toward the A-pillars), scaled with the plan rounding"""
    t = max(0.0, min(1.0, (2.05 - x) / 1.25))
    return lerp(0.235, 0.47, t) * ysh(x) / WF(1.0)


def ridge(x):
    return 0.013 * smoothstep(2.09, 1.86, x) * smoothstep(0.62, 0.95, x)


def ztop(x, y):
    """top surface (hood / cabin deck / trunk lid) height at (x, |y|); the hood centre is raised between the V lines"""
    ys = ysh(x)
    r = min(1.0, abs(y) / ys) if ys > 1e-6 else 0.0
    z = ZSH(x) + CROWN(x) * (1 - r * r)
    yc = ycrease(x)
    return z + ridge(x) * smoothstep(yc + HOOD_CREASE, yc - HOOD_CREASE, abs(y))


def top_y(spec, x):
    zone, t = spec
    ys, yc = ysh(x), ycrease(x)
    if zone == "o":
        return lerp(ys, yc + HOOD_CREASE, t)
    if zone == "c":
        return yc + t
    return lerp(yc - HOOD_CREASE, 0.0, t)


def row_z(kind, p, x):
    if kind == "bot":
        return ZBOT
    if kind == "side":
        return ZBOT + p * (ZSH(x) - ZBOT)
    return ZSH(x)


def row_point(kind, p, x):
    if kind == "bot":
        return p * WF(0.0) * plan(x, ZBOT), ZBOT
    if kind == "side":
        z = ZBOT + p * (ZSH(x) - ZBOT)
        return WF(p) * plan(x, z), z
    y = max(0.0, top_y(p, x))
    return y, ztop(x, y)


def row_ends(kind, p):
    xf, xr = 2.1, -2.3
    for _ in range(12):
        xf = FRONT_X(row_z(kind, p, xf))
        xr = REAR_X(row_z(kind, p, xr))
    return xr, xf


# ---------------------------------------------------------------- greenhouse definition
XA, XCOWL = 0.66, 0.80        # A-pillar base at the belt / windshield base on the centre line
XC, XDECK = -1.76, -1.86      # C-pillar base / backlight base on the centre line
SA, SB = 0.27, 0.73           # rib parameter: windshield | roof | backlight


def yg(x):
    return ysh(x) - 0.034


def belt_pt(x):
    y = yg(x)
    return Vector((x, y, ztop(x, y) + 0.002))


WS_TOP_E = Vector((0.03, 0.588, 1.338))
ROOF_R_E = Vector((-1.11, 0.582, 1.318))
ROOF_T = Curve([(-0.02, 1.376), (-0.25, 1.412), (-0.5, 1.426), (-0.8, 1.417), (-1.0, 1.397), (-1.16, 1.364)])


def gh_edge(s):
    """roof edge / pillar line E(s) and centre line point T(s)"""
    if s <= SA:
        t = s / SA
        a = belt_pt(XA)
        e = a.lerp(WS_TOP_E, t)
        e.y += 0.012 * math.sin(math.pi * t)
        e.z += 0.018 * math.sin(math.pi * t)
        tc0 = Vector((XCOWL, 0, ztop(XCOWL, 0) + 0.002))
        tc1 = Vector((-0.02, 0, ROOF_T(-0.02)))
        tc = tc0.lerp(tc1, t)
        tc.z += 0.03 * math.sin(math.pi * t)
    elif s <= SB:
        t = (s - SA) / (SB - SA)
        e = WS_TOP_E.lerp(ROOF_R_E, t)
        e.y += 0.012 * math.sin(math.pi * t)
        e.z += 0.036 * math.sin(math.pi * t)
        x = lerp(-0.02, -1.16, t)
        tc = Vector((x, 0, ROOF_T(x)))
    else:
        t = (s - SB) / (1 - SB)
        c = belt_pt(XC)
        e = ROOF_R_E.lerp(c, t)
        e.y += 0.014 * math.sin(math.pi * t)
        e.z += 0.030 * math.sin(math.pi * t)
        tc0 = Vector((-1.16, 0, ROOF_T(-1.16)))
        tc1 = Vector((XDECK, 0, ztop(XDECK, 0) + 0.002))
        tc = tc0.lerp(tc1, t)
        tc.z += 0.035 * math.sin(math.pi * t)
    return e, tc


def gh_belt_x(s):
    if s <= SA:
        return lerp(XA, 0.36, s / SA)
    if s <= SB:
        return lerp(0.36, -1.10, (s - SA) / (SB - SA))
    return lerp(-1.10, XC, (s - SB) / (1 - SB))


DLO_Q0, DLO_Q1 = -0.90, -1.42   # rear end of the side glass (descent start / tip on the belt)


def dlo_frac(xb):
    return 0.86 * (1 - smoothstep(DLO_Q0, DLO_Q1, xb) ** 0.8) if xb > DLO_Q1 else 0.0


# ---------------------------------------------------------------- geometry accumulator (per material)
GEO = {}


def add(mat, verts, faces, mirror=False):
    V, F = GEO.setdefault(mat, ([], []))
    b = len(V)
    V.extend(Vector(v) for v in verts)
    F.extend(tuple(i + b for i in f) for f in faces)
    if mirror:
        b = len(V)
        V.extend(Vector((v[0], -v[1], v[2])) for v in verts)
        F.extend(tuple(i + b for i in reversed(f)) for f in faces)


def mesh_obj(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# ---------------------------------------------------------------- body shell
def build_body():
    J = len(ROWS)
    ends = [row_ends(k, p) for k, p in ROWS]
    cols = []
    for c in range(NCOL):
        s = c / (NCOL - 1)
        g = s - 0.58 * math.sin(2 * math.pi * s) / (2 * math.pi)
        col = []
        for j, (k, p) in enumerate(ROWS):
            xr, xf = ends[j]
            x = lerp(xr, xf, g)
            y, z = row_point(k, p, x)
            col.append((x, y, z))
        cols.append(col)
    verts, idx = [], {}
    ring = list(range(J)) + list(range(J - 2, 0, -1))
    R = len(ring)
    for c in range(NCOL):
        for i, j in enumerate(ring):
            x, y, z = cols[c][j]
            if i >= J:
                y = -y
            idx[c, i] = len(verts)
            verts.append((x, y, z))
    faces = []
    for c in range(NCOL - 1):
        for i in range(R):
            i2 = (i + 1) % R
            faces.append((idx[c, i], idx[c + 1, i], idx[c + 1, i2], idx[c, i2]))
    ob = mesh_obj("Body", verts, faces)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    # wheel arches: boolean cut with a cylinder per wheel (its inside surface becomes the arch liner)
    cut_v, cut_f = [], []
    n = 48
    for ax in (AXF, AXR):
        for sy in (1, -1):
            b = len(cut_v)
            for k in range(n):
                a = 2 * math.pi * k / n
                for yy in (0.46, 1.3):
                    cut_v.append((ax + ARCH_R * math.cos(a), sy * yy, WHEEL_R + 0.012 + ARCH_R * math.sin(a)))
            for k in range(n):
                k2 = (k + 1) % n
                cut_f.append((b + 2 * k, b + 2 * k2, b + 2 * k2 + 1, b + 2 * k + 1))
            cut_f.append(tuple(b + 2 * k for k in range(n)))
            cut_f.append(tuple(b + 2 * k + 1 for k in reversed(range(n))))
    cutter = mesh_obj("ArchCutter", cut_v, cut_f)
    bm = bmesh.new()
    bm.from_mesh(cutter.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(cutter.data)
    bm.free()
    mod = ob.modifiers.new("arches", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = cutter
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter)
    return ob


def body_face_mat(c, nrm):
    """material of a body face from its centre and normal"""
    x, y, z = c
    ay = abs(y)
    # arch liner (cylinder surface) and inner wall
    for ax in (AXF, AXR):
        d = math.hypot(x - ax, z - (WHEEL_R + 0.012))
        if d < ARCH_R + 0.004 and ay < 1.0 and ay > 0.40 and (abs(d - ARCH_R) < 0.01 or abs(ay - 0.46) < 0.01):
            return "Trim"
    if nrm.z < -0.55 and z < 0.35:
        return "Trim"
    # cabin deck hidden under the greenhouse = interior
    if z > 0.85 and ay < yg(x) - 0.012:
        xw = lerp(XCOWL, XA, (ay / max(yg(x), 0.1)) ** 2)
        xb = lerp(XDECK, XC, (ay / max(yg(x), 0.1)) ** 2)
        if xb + 0.01 < x < xw - 0.01:
            return None      # hidden under the greenhouse: replaced by a flat interior deck
    return "Paint"


def split_into_geo(ob, matfn):
    me = ob.data
    for p in me.polygons:
        c = p.center
        m = matfn(c, p.normal)
        if m is None:
            continue
        add(m, [me.vertices[v].co.copy() for v in p.vertices], [tuple(range(len(p.vertices)))])


# ---------------------------------------------------------------- greenhouse (pillars, roof, glass)
NRIB = (10, 22, 12)


def rib_params():
    out = []
    for zi, (s0, s1) in enumerate(((0, SA), (SA, SB), (SB, 1))):
        n = NRIB[zi]
        for k in range(n):
            out.append(s0 + (s1 - s0) * k / n)
    out.append(1.0)
    return out


BP_F = 0.05            # glass bottom fraction along belt->edge
ACROSS = [0.035, 0.12, 0.3, 0.52, 0.76, 1.0]


def rib(s):
    """list of half-rib points from belt (0) to centre line (last) and the DLO fraction"""
    e, tc = gh_edge(s)
    xb = gh_belt_x(s)
    b = belt_pt(xb)
    if s <= 0.0 + 1e-9:
        b = e.copy()
    if s >= 1 - 1e-9:
        b = e.copy()
    fd = max(dlo_frac(xb), BP_F + 0.004)
    side_fr = [0.0, BP_F, lerp(BP_F, fd, 0.34), lerp(BP_F, fd, 0.68), fd, lerp(fd, 1.0, 0.5), 1.0]
    pts = []
    for f in side_fr:
        p = b.lerp(e, f)
        p.y += 0.016 * math.sin(math.pi * f)       # slight outward bow of the side glass
        pts.append(p)
    for q in ACROSS:
        w = (1 - q)
        p = Vector((tc.x + (e.x - tc.x) * w * w, e.y * w, tc.z + (e.z - tc.z) * w**2.4))
        if q < 0.05:
            p.z += 0.006
            p.y += 0.002
        pts.append(p)
    if s <= 1e-9 or s >= 1 - 1e-9:   # windshield / backlight base lies on the body
        for p in pts[len(side_fr):]:
            p.z = ztop(p.x, p.y) + 0.003
    return pts, fd > BP_F + 0.01, xb


def gh_face_mat(band, s_mid, xb, glass_side):
    if band == 0:
        return "Trim" if glass_side else "Paint"
    if band in (1, 2, 3):
        if not glass_side:
            return "Paint"
        if -0.33 < xb < -0.22 or -1.035 < xb < -1.005 or xb > 0.53:
            return "Trim"
        return "Glass"
    if band in (4, 5, 6):
        return "Paint"
    if band == 7 and (s_mid < SA or s_mid > SB):
        return "Trim"        # black frit band at the glass edge
    if s_mid < SA or s_mid > SB:
        return "Glass"
    return "Paint"


def build_greenhouse():
    ss = rib_params()
    ribs = [rib(s) for s in ss]
    H = len(ribs[0][0])
    for k in range(len(ss) - 1):
        a, b = ribs[k], ribs[k + 1]
        sm = 0.5 * (ss[k] + ss[k + 1])
        glass_side = a[1] and b[1]
        xb = 0.5 * (a[2] + b[2])
        for r in range(H - 1):
            quad = [a[0][r], b[0][r], b[0][r + 1], a[0][r + 1]]
            mat = gh_face_mat(r, sm, xb, glass_side)
            cen = sum(quad, Vector()) / 4
            f = orient(quad, [(0, 1, 2, 3)], Vector((0, cen.y, cen.z - 0.7)))
            add(mat, quad, f, mirror=True)
    # chrome DLO surround: along glass bottom (row 1) then back along the DLO top (row 4)
    lo = [(ribs[k][0][1], ribs[k][0][0]) for k in range(len(ss)) if ribs[k][1] or k == 0]
    hi = [(ribs[k][0][4], ribs[k][0][5]) for k in range(len(ss)) if ribs[k][1] or k == 0]
    loop = [p for p, _ in lo] + [p for p, _ in reversed(hi)]
    # outward direction: away from the car centre line at roughly that height
    nrm = []
    for p in loop:
        n = Vector((0, 1, 0.25)).normalized()
        nrm.append(n)
    tube(loop, nrm, 0.014, 0.004, "Chrome", closed=True, mirror=True, prof=[(-0.5, 0.0), (-0.3, 1.0), (0.3, 1.0), (0.5, 0.0)])
    # belt chrome strip on the body below the glass (front door to quarter)
    return ribs


def tube(pts, nrms, w, h, mat, closed=False, mirror=False, round_top=True, prof=None):
    """flat strip with rounded top following pts; w = width across, h = height along the normal"""
    n = len(pts)
    verts, faces = [], []
    if prof is None:
        prof = [(-0.5, 0.0), (-0.42, 0.7), (0.0, 1.0), (0.42, 0.7), (0.5, 0.0)] if round_top else [(-0.5, 0), (-0.5, 1), (0.5, 1), (0.5, 0)]
    for i in range(n):
        p = Vector(pts[i])
        pa = Vector(pts[(i - 1) % n]) if (closed or i > 0) else p
        pb = Vector(pts[(i + 1) % n]) if (closed or i < n - 1) else p
        t = (pb - pa)
        if t.length < 1e-9:
            t = Vector((1, 0, 0))
        t.normalize()
        nn = Vector(nrms[i])
        side = nn.cross(t)
        if side.length < 1e-6:
            side = Vector((0, 0, 1))
        side.normalize()
        nn = t.cross(side).normalized()
        if nn.dot(Vector(nrms[i])) < 0:
            nn = -nn
        for a, b in prof:
            verts.append(p + side * (a * w) + nn * (b * h))
    m = len(prof)
    segs = n if closed else n - 1
    for i in range(segs):
        i2 = (i + 1) % n
        for j in range(m - 1):
            faces.append((i * m + j, i2 * m + j, i2 * m + j + 1, i * m + j + 1))
    add(mat, verts, faces, mirror=mirror)


# ---------------------------------------------------------------- projection helpers (decals with real thickness)
BVH = None
VIEW = {
    "front": (lambda a, b: Vector((6.0, a, b)), Vector((-1, 0, 0))),
    "rear": (lambda a, b: Vector((-6.0, a, b)), Vector((1, 0, 0))),
    "side": (lambda a, b: Vector((a, 3.0, b)), Vector((0, -1, 0))),
    "top": (lambda a, b: Vector((a, b, 4.0)), Vector((0, 0, -1))),
}


def hit(view, a, b):
    org, d = VIEW[view]
    loc, n, _, _ = BVH.ray_cast(org(a, b), d)
    if loc is None:
        return None, None
    if n.dot(d) > 0:
        n = -n
    return loc, n


def resample(poly, step=0.02, closed=False):
    pts = [Vector((a, b)) for a, b in poly]
    if closed:
        pts.append(pts[0])
    out = []
    for i in range(len(pts) - 1):
        p, q = pts[i], pts[i + 1]
        k = max(1, int(math.ceil((q - p).length / step)))
        for j in range(k):
            out.append(p.lerp(q, j / k))
    if not closed:
        out.append(pts[-1])
    return [(v.x, v.y) for v in out]


def rrect(cx, cy, w, h, r, n=4):
    pts = []
    for qx, qy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append((cx + qx * (w / 2 - r) + r * math.cos(a), cy + qy * (h / 2 - r) + r * math.sin(a)))
    return pts


def ellipse(cx, cy, rx, ry, n=20):
    return [(cx + rx * math.cos(2 * math.pi * k / n), cy + ry * math.sin(2 * math.pi * k / n)) for k in range(n)]


def orient(verts, faces, want):
    """flip faces whose normal points against `want` (list per face or single vector)"""
    out = []
    for i, f in enumerate(faces):
        if len(f) < 3:
            continue
        a, b, c = verts[f[0]], verts[f[1]], verts[f[2]]
        nrm = (b - a).cross(c - a)
        w = want[i] if isinstance(want, list) else want
        out.append(tuple(reversed(f)) if nrm.dot(w) < 0 else f)
    return out


def patch(view, outline, mat, off=0.004, dome=0.0, rings=(1.0, 0.6, 0.25), skirt="Trim", mirror=False, step=0.04,
          tilt=None):
    """surface patch inside a 2-D outline, raised `off` (+ dome at the centre) along the body normal, with a skirt down to
    the body. tilt(a, b) -> extra offset (for slanted lens faces)."""
    ol = resample(outline, step, closed=True)
    n = len(ol)
    cx = sum(p[0] for p in ol) / n
    cy = sum(p[1] for p in ol) / n
    verts, faces, wants = [], [], []
    base = []
    grid = []
    for sc in rings:
        row = []
        for a, b in ol:
            pa, pb = cx + (a - cx) * sc, cy + (b - cy) * sc
            loc, nn = hit(view, pa, pb)
            if loc is None:
                row.append(None)
                continue
            o = off + dome * (1 - sc * sc) + (tilt(pa, pb) if tilt else 0.0)
            row.append((loc + nn * o, nn, loc))
        grid.append(row)
    loc, nn = hit(view, cx, cy)
    if loc is None:
        return
    center = loc + nn * (off + dome + (tilt(cx, cy) if tilt else 0.0))
    vid = {}
    for r, row in enumerate(grid):
        for i, e in enumerate(row):
            if e is not None:
                vid[r, i] = len(verts)
                verts.append(e[0])
    ci = len(verts)
    verts.append(center)
    dview = -VIEW[view][1]
    for r in range(len(grid) - 1):
        for i in range(n):
            i2 = (i + 1) % n
            q = [(r, i), (r, i2), (r + 1, i2), (r + 1, i)]
            if all(k in vid for k in q):
                faces.append(tuple(vid[k] for k in q))
    last = len(grid) - 1
    for i in range(n):
        i2 = (i + 1) % n
        if (last, i) in vid and (last, i2) in vid:
            faces.append((vid[last, i], vid[last, i2], ci))
    faces = orient(verts, faces, dview)
    add(mat, verts, faces, mirror=mirror)
    if skirt:
        sv, sf = [], []
        row = grid[0]
        for i, e in enumerate(row):
            if e is None:
                continue
            sv.append(e[0])
            sv.append(e[2] - e[1] * 0.003)
        m = len(sv) // 2
        for i in range(m):
            i2 = (i + 1) % m
            sf.append((2 * i, 2 * i2, 2 * i2 + 1, 2 * i + 1))
        # skirt faces point outward from the patch centre
        cen = center
        wl = []
        for f in sf:
            mid = sum((sv[k] for k in f), Vector()) / 4
            wl.append(mid - cen)
        sf = orient(sv, sf, wl)
        add(skirt, sv, sf, mirror=mirror)


def strip(view, poly, mat, width=0.005, off=0.0012, closed=False, mirror=False, height=None, step=None):
    """raised strip (gap line, trim, slat) following a 2-D polyline projected onto the body; thin gap lines are flat
    ribbons hovering 1 mm above the paint"""
    gap = width <= 0.006
    pl = resample(poly, step or (0.05 if gap else 0.04), closed=closed)
    pts, nrms = [], []
    for a, b in pl:
        loc, nn = hit(view, a, b)
        if loc is None:
            continue
        pts.append(loc)
        nrms.append(nn)
    if len(pts) < 2:
        return
    h = off if height is None else height
    base = []
    for p, nn in zip(pts, nrms):
        base.append(p - nn * 0.002)
    tube(base, nrms, width, h + 0.002, mat, closed=closed, mirror=mirror, round_top=False,
         prof=[(-0.5, 1.0), (0.5, 1.0)] if gap else None)


# ---------------------------------------------------------------- details
def build_front():
    # headlights (teardrop: tall rounded outer end wrapping the corner, tapering inward toward the grille)
    hl = [(0.255, 0.705), (0.265, 0.735), (0.29, 0.752), (0.40, 0.760), (0.55, 0.765), (0.67, 0.767), (0.745, 0.762),
          (0.785, 0.745), (0.80, 0.712), (0.80, 0.668), (0.785, 0.630), (0.745, 0.603), (0.67, 0.592), (0.57, 0.600), (0.46, 0.622),
          (0.36, 0.648), (0.29, 0.668), (0.262, 0.684)]
    patch("front", hl, "Rim", off=0.004, rings=(1.0, 0.7, 0.4), skirt="Trim", mirror=True)
    # twin round reflector bowls under the one clear lens (big outer, smaller inner)
    for cy, cz, r in ((0.668, 0.682, 0.068), (0.445, 0.695, 0.052)):
        patch("front", ellipse(cy, cz, r, r, 20), "Chrome", off=0.006, dome=0.006, rings=(1.0, 0.7, 0.4), skirt=None, mirror=True)
        patch("front", ellipse(cy, cz, r * 0.36, r * 0.36, 12), "LensClear", off=0.014, dome=0.004, rings=(1.0, 0.5),
              skirt="DarkMetal", mirror=True)
    # clear outer lens (domed)
    patch("front", hl, "LensClear", off=0.016, dome=0.006, skirt="Trim", mirror=True)

    # grille: dark backing, chrome surround, three chrome slats, blank round emblem
    gr = rrect(0.0, 0.676, 0.44, 0.19, 0.03, 5)
    gr = [(a * (1 - 0.10 * (0.771 - b) / 0.19), b + 0.012 * (1 - (a / 0.22) ** 2) * (b > 0.676)) for a, b in gr]
    patch("front", gr, "Trim", off=0.003, rings=(1.0, 0.6, 0.3), skirt=None)
    strip("front", gr, "Chrome", width=0.03, off=0.02, closed=True)
    for z in (0.628, 0.676, 0.724):
        for sgn in (1, -1):
            strip("front", [(sgn * 0.062, z), (sgn * 0.205 * (1 - 0.10 * (0.771 - z) / 0.19), z)], "Chrome", width=0.02, off=0.016)
    patch("front", ellipse(0.0, 0.676, 0.058, 0.058, 24), "Chrome", off=0.022, dome=0.006, rings=(1.0, 0.8), skirt="Chrome")
    patch("front", ellipse(0.0, 0.676, 0.045, 0.045, 24), "Paint", off=0.029, dome=0.006, rings=(1.0, 0.6), skirt=None)

    # lower bumper: wide intake with a body-colour bar, fog lamps
    intake = rrect(0.0, 0.345, 0.86, 0.15, 0.05, 4)
    intake = [(a * (1 - 0.08 * (b - 0.27) / 0.15), b) for a, b in intake]
    patch("front", intake, "Trim", off=0.002, rings=(1.0, 0.7, 0.4), skirt=None)
    strip("front", [(-0.38, 0.352), (0.38, 0.352)], "Paint", width=0.03, off=0.012)
    for sgn in (1, -1):
        patch("front", ellipse(sgn * 0.635, 0.36, 0.058, 0.058, 20), "Trim", off=0.003, rings=(1.0, 0.7), skirt=None)
        patch("front", ellipse(sgn * 0.635, 0.36, 0.042, 0.042, 20), "LensClear", off=0.008, dome=0.004, rings=(1.0, 0.5),
              skirt="Chrome")
    # bumper top shut line and hood leading edge
    strip("front", [(-0.86, 0.575), (-0.6, 0.582), (-0.3, 0.578), (0.0, 0.577), (0.3, 0.578), (0.6, 0.582), (0.86, 0.575)],
          "Trim", width=0.005)
    strip("front", [(-0.775, 0.772), (-0.6, 0.776), (-0.3, 0.778), (0.0, 0.79), (0.3, 0.778), (0.6, 0.776), (0.775, 0.772)],
          "Trim", width=0.005)
    # hood side shut lines (seen from above) and cowl
    strip("top", [(2.02, 0.715), (1.8, 0.738), (1.4, 0.752), (1.0, 0.756), (0.74, 0.752)], "Trim", width=0.005, mirror=True)
    cowl = [(XCOWL + 0.04 - 0.14 * (y / 0.77) ** 2 - 0.0, y) for y in [0.74 * k / 10 for k in range(-10, 11)]]
    strip("top", cowl, "Trim", width=0.05, off=0.004)
    # wiper arms
    for y0, y1, x0 in ((-0.42, 0.12, 0.83), (0.12, 0.62, 0.80)):
        strip("top", [(x0, y0), (x0 - 0.05, y0 + 0.25), (x0 - 0.09, y1)], "Trim", width=0.012, off=0.016)


def build_rear():
    # L-shaped tail lamps: horizontal leg under the trunk shut line, vertical leg down the wrapped fender corner
    pieces = [
        ("LensClear", [(0.585, 0.985), (0.665, 0.990), (0.665, 0.903), (0.60, 0.905), (0.588, 0.915), (0.584, 0.95)]),
        ("LensRed", [(0.665, 0.990), (0.74, 0.992), (0.80, 0.990), (0.81, 0.978), (0.82, 0.95), (0.822, 0.86), (0.714, 0.86),
                     (0.714, 0.87), (0.70, 0.895), (0.675, 0.902), (0.665, 0.903)]),
        ("LensAmber", [(0.714, 0.86), (0.822, 0.86), (0.822, 0.822), (0.714, 0.822)]),
        ("LensRed", [(0.714, 0.822), (0.822, 0.822), (0.821, 0.80), (0.815, 0.768), (0.795, 0.750), (0.75, 0.748), (0.725, 0.757),
                     (0.716, 0.78)]),
    ]
    for mat, poly in pieces:
        patch("rear", poly, mat, off=0.012, rings=(1.0, 0.5), skirt="Trim", mirror=True, step=0.03)
    # thin chrome-free dark divider lines between the lamp segments
    strip("rear", [(0.665, 0.990), (0.665, 0.903)], "Trim", width=0.006, off=0.013, mirror=True)
    strip("rear", [(0.714, 0.86), (0.822, 0.86)], "Trim", width=0.006, off=0.013, mirror=True)
    strip("rear", [(0.714, 0.822), (0.822, 0.822)], "Trim", width=0.006, off=0.013, mirror=True)
    # trunk lid shut line: deck sides, down beside the lamps, across above the bumper
    strip("top", [(-1.83, 0.590), (-2.0, 0.590), (-2.2, 0.588), (-2.26, 0.585)], "Trim", width=0.005, mirror=True)
    strip("rear", [(-0.588, 1.02), (-0.588, 0.905), (-0.69, 0.900), (-0.69, 0.74), (-0.65, 0.705), (0.0, 0.705), (0.65, 0.705),
                   (0.69, 0.74), (0.69, 0.900), (0.588, 0.905), (0.588, 1.02)], "Trim", width=0.005)
    # bumper top line
    strip("rear", [(-0.86, 0.66), (-0.75, 0.665), (0.75, 0.665), (0.86, 0.66)], "Trim", width=0.005)
    # rear bumper: dark lower insert + reflectors
    patch("rear", rrect(0.0, 0.285, 1.25, 0.07, 0.03, 3), "Trim", off=0.003, rings=(1.0, 0.5), skirt=None)
    for sgn in (1, -1):
        patch("rear", rrect(sgn * 0.70, 0.43, 0.10, 0.025, 0.01, 2), "LensRed", off=0.004, rings=(1.0, 0.4), skirt=None)
    # exhaust tip (twin oval) under the right side of the bumper
    for y in (-0.50, -0.60):
        exhaust_tip(Vector((-2.20, y, 0.235)))
    # plate recess (blank, no characters)
    patch("rear", rrect(0.0, 0.80, 0.53, 0.125, 0.015, 3), "Trim", off=0.0015, rings=(1.0, 0.5), skirt=None)


def exhaust_tip(c):
    n = 18
    verts, faces = [], []
    for k in range(n):
        a = 2 * math.pi * k / n
        for x, r in ((0.0, 1.0), (-0.12, 1.0), (-0.11, 0.85), (0.02, 0.85)):
            verts.append(c + Vector((x, 0.042 * r * math.cos(a), 0.03 * r * math.sin(a))))
    for k in range(n):
        k2 = (k + 1) % n
        for j in range(3):
            faces.append((k * 4 + j, k2 * 4 + j, k2 * 4 + j + 1, k * 4 + j + 1))
    add("Chrome", verts, faces)


def build_side():
    # door shut lines
    strip("side", [(0.725, 0.935), (0.735, 0.80), (0.76, 0.62), (0.80, 0.48), (0.84, 0.31)], "Trim", width=0.005, mirror=True, step=0.12)
    strip("side", [(-0.245, 0.958), (-0.25, 0.70), (-0.255, 0.31)], "Trim", width=0.005, mirror=True, step=0.12)
    strip("side", [(-0.985, 0.975), (-0.985, 0.62), (-0.975, 0.45), (-0.96, 0.31)], "Trim", width=0.005, mirror=True, step=0.12)
    strip("side", [(0.84, 0.31), (0.3, 0.305), (-0.3, 0.305), (-0.96, 0.31)], "Trim", width=0.005, mirror=True, step=0.12)
    # bumper / fender splits
    strip("side", [(1.71, 0.60), (1.9, 0.592), (2.06, 0.585)], "Trim", width=0.005, mirror=True, step=0.12)
    strip("side", [(-1.74, 0.665), (-2.0, 0.665), (-2.25, 0.665)], "Trim", width=0.005, mirror=True, step=0.12)
    # protective door moulding with chrome insert
    mold = [(0.92, 0.505), (0.3, 0.502), (-0.3, 0.500), (-0.93, 0.498)]
    strip("side", mold, "Trim", width=0.034, off=0.007, mirror=True, step=0.12)
    strip("side", mold, "Chrome", width=0.007, off=0.0095, mirror=True, step=0.12)
    # door handles (body colour pull handles in a dark recess)
    for x, z in ((0.035, 0.862), (-0.80, 0.878)):
        patch("side", rrect(x, z, 0.215, 0.052, 0.022, 3), "Trim", off=0.0015, rings=(1.0, 0.5), skirt=None, mirror=True)
        patch("side", rrect(x, z + 0.002, 0.19, 0.033, 0.015, 3), "Paint", off=0.012, dome=0.004, rings=(1.0, 0.6),
              skirt="Paint", mirror=True)
    # fuel flap (right rear quarter only)
    strip("side", ellipse(-1.62, 0.86, 0.075, 0.075, 20), "Trim", width=0.004, closed=True)
    # sill chrome-free lower shadow: a dark rocker strip just above the sill bottom
    strip("side", [(0.98, 0.215), (0.0, 0.212), (-0.98, 0.215)], "Trim", width=0.012, off=0.002, mirror=True)


def build_mirrors():
    # door mirror: rounded housing (paint), dark glass face, base arm (trim), amber repeater in the housing edge
    n_u, n_v = 14, 9
    c = Vector((0.535, 0.895, 1.02))
    sx, sy, sz = 0.065, 0.115, 0.068
    verts, faces = [], []
    for i in range(n_v + 1):
        v = math.pi * i / n_v
        for j in range(n_u):
            u = 2 * math.pi * j / n_u
            x = sx * math.sin(v) * math.cos(u)
            y = sy * math.sin(v) * math.sin(u)
            z = sz * math.cos(v)
            # flatten the rear (mirror face) and sweep the outer end back
            if x < -0.022:
                x = -0.022 + (x + 0.022) * 0.08
            x -= 0.03 * max(0.0, y / sy) ** 2
            verts.append(c + Vector((x, y, z)))
    for i in range(n_v):
        for j in range(n_u):
            j2 = (j + 1) % n_u
            faces.append((i * n_u + j, i * n_u + j2, (i + 1) * n_u + j2, (i + 1) * n_u + j))
    faces = orient(verts, faces, [sum((verts[k] for k in f), Vector()) / 4 - c for f in faces])
    add("Paint", verts, faces, mirror=True)
    # mirror glass on the rear face
    gl = []
    gf = []
    m = 16
    for k in range(m):
        a = 2 * math.pi * k / m
        y = 0.093 * math.cos(a)
        z = 0.050 * math.sin(a)
        gl.append(c + Vector((-0.0255 - 0.03 * max(0.0, y / sy) ** 2, y, z)))
    gl.append(c + Vector((-0.0255, 0, 0)))
    for k in range(m):
        gf.append((k, (k + 1) % m, m))
    gf = orient(gl, gf, Vector((-1, 0, 0)))
    add("Chrome", gl, gf, mirror=True)
    # arm
    box("Trim", c + Vector((0.012, -0.085, -0.052)), (0.085, 0.09, 0.04), mirror=True)
    box("Trim", Vector((0.56, 0.79, 0.985)), (0.13, 0.05, 0.05), mirror=True)
    # repeater strip on the lower outer front
    rp = []
    for k in range(7):
        t = k / 6
        rp.append(c + Vector((0.045 * math.cos(1.2 * t) - 0.0, -0.02 + 0.13 * t, -0.03 - 0.01 * t)))
    tube(rp, [Vector((1, 0, -0.4)).normalized()] * len(rp), 0.012, 0.004, "LensAmber", mirror=True)


BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
SIGN = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]


def box(mat, c, s, mirror=False, rot=None):
    c = Vector(c)
    pts = []
    for sx_, sy_, sz_ in SIGN:
        p = Vector((sx_ * s[0] / 2, sy_ * s[1] / 2, sz_ * s[2] / 2))
        pts.append(c + (rot @ p if rot else p))
    add(mat, pts, BOX_F, mirror=mirror)


def build_interior():
    # only what shows through the tinted glass: seat backs + head rests, dash top, steering wheel
    for x0, ys, hb in ((-0.22, (0.36,), 0.98), (-1.02, (0.40, 0.0), 0.99)):
        for y in ys:
            box("Interior", (x0, y, hb + 0.06), (0.12, 0.46 if y else 0.3, 0.16), mirror=bool(y))
            box("Interior", (x0 - 0.02, y, hb + 0.22), (0.10, 0.24 if y else 0.18, 0.13), mirror=bool(y))
    box("Interior", (0.48, 0.0, 1.0), (0.32, 1.38, 0.08))
    # flat cabin floor at belt height closing the body under the greenhouse
    deck = []
    for k in range(9):
        t = k / 8
        y = yg(0) * (1 - t)
        deck.append(Vector((lerp(XCOWL, XA, (y / yg(0)) ** 2) + 0.02, y, 0.93)))
    for k in range(9):
        t = k / 8
        y = yg(0) * t
        deck.append(Vector((lerp(XDECK, XC, (y / yg(0)) ** 2) - 0.02, y, 0.93)))
    pts = deck + [Vector((v.x, -v.y, v.z)) for v in reversed(deck)]
    cen = sum(pts, Vector()) / len(pts)
    vv = pts + [cen]
    ff = [(i, (i + 1) % len(pts), len(pts)) for i in range(len(pts))]
    add("Interior", vv, orient(vv, ff, Vector((0, 0, 1))))
    # steering wheel (left-hand drive)
    n = 20
    verts, faces = [], []
    c = Vector((0.24, 0.37, 1.04))
    rot = Matrix.Rotation(math.radians(-62), 3, "Y")
    for k in range(n):
        a = 2 * math.pi * k / n
        for j in range(6):
            b = 2 * math.pi * j / 6
            r = 0.185 + 0.016 * math.cos(b)
            p = Vector((0.016 * math.sin(b), r * math.cos(a), r * math.sin(a)))
            verts.append(c + rot @ Vector((p.z, p.y, p.x)))
    for k in range(n):
        k2 = (k + 1) % n
        for j in range(6):
            j2 = (j + 1) % 6
            faces.append((k * 6 + j, k2 * 6 + j, k2 * 6 + j2, k * 6 + j2))
    add("Interior", verts, faces)


# ---------------------------------------------------------------- wheels
def lathe(mat, prof, center, segs, mirror_side=1, closed_ring=True):
    """revolve (axial_offset, radius) profile around the y axis at center; axial offset positive = outward"""
    verts, faces = [], []
    m = len(prof)
    for k in range(segs):
        a = 2 * math.pi * k / segs
        for w, r in prof:
            verts.append(center + Vector((r * math.cos(a), mirror_side * w, r * math.sin(a))))
    for k in range(segs):
        k2 = (k + 1) % segs
        for j in range(m - 1):
            faces.append((k * m + j, k2 * m + j, k2 * m + j + 1, k * m + j + 1))
    return verts, faces


def build_wheel(cx, side):
    c = Vector((cx, side * TRACK_Y, WHEEL_R))
    tire = [(-0.090, 0.207), (-0.102, 0.250), (-0.102, 0.298), (-0.085, 0.314), (0.0, 0.318),
            (0.085, 0.314), (0.102, 0.298), (0.102, 0.250), (0.090, 0.207)]
    v, f = lathe("Tire", tire, c, 30, side)
    want = [((v[f_[0]] - c) - Vector((0, (v[f_[0]] - c).y, 0))) * 0 + (sum((v[k] for k in f_), Vector()) / 4 - c) for f_ in f]
    # tyre faces outward from the wheel centre (torus-like)
    f = orient(v, f, want)
    add("Tire", v, f)
    # rim barrel + lip
    rim = [(-0.085, 0.192), (0.07, 0.192), (0.088, 0.206), (0.093, 0.201), (0.088, 0.190)]
    v, f = lathe("Rim", rim, c, 30, side)
    def radial(f_):
        m_ = sum((v[k] for k in f_), Vector()) / len(f_) - c
        return Vector((m_.x, 0, m_.z))
    f = orient(v, f, [radial(f_) * (-1 if f_[0] % len(rim) == 0 else 1) for f_ in f])
    add("Rim", v, f)
    # dark inner barrel + brake disc + caliper
    v, f = lathe("DarkMetal", [(-0.08, 0.188), (0.05, 0.188)], c, 20, side)
    f = orient(v, f, [-radial(f_) for f_ in f])
    add("DarkMetal", v, f)
    v, f = lathe("DarkMetal", [(0.0, 0.05), (0.0, 0.155), (-0.026, 0.155), (-0.026, 0.05)], c + Vector((0, side * 0.0, 0)), 20, side)
    add("DarkMetal", v, orient(v, f, [Vector((0, side, 0))] * len(f)))
    box("Trim", c + Vector((-0.11 if cx > 0 else 0.11, side * 0.0, 0.08)), (0.07, 0.05, 0.13))
    # five-spoke face, slightly concave, each spoke with a raised centre rib; blank centre cap
    face_w = 0.074
    rings = [0.0, 0.035, 0.075]
    n = 20
    verts, faces = [], []

    def fp(r, a, w):
        return c + Vector((r * math.cos(a), side * w, r * math.sin(a)))
    # hub
    for i, r in enumerate(rings):
        for k in range(n):
            a = 2 * math.pi * k / n
            w = face_w - 0.010 + (0.006 if r < 0.036 else 0.0) - 0.004 * (r / 0.075)
            verts.append(fp(r, a, w))
    for i in range(len(rings) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k))
    add("Rim", verts, orient(verts, faces, Vector((0, side, 0))))
    # spokes
    for sp in range(5):
        a0 = 2 * math.pi * sp / 5 + math.pi / 2
        verts, faces = [], []
        rs = [0.068, 0.1, 0.135, 0.165, 0.187]
        cols = [-1.0, -0.55, 0.0, 0.55, 1.0]
        for r in rs:
            half = (0.030 + 0.012 * (r - 0.068) / 0.12) / r
            for cc in cols:
                a = a0 + cc * half
                w = face_w - 0.016 * (r - 0.068) / 0.12 + 0.012 * (r - 0.068) / 0.12 * (r > 0.17) + 0.005 * (1 - abs(cc)) - 0.008
                verts.append(fp(r, a, w))
        m = len(cols)
        for i in range(len(rs) - 1):
            for j in range(m - 1):
                faces.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
        add("Rim", verts, orient(verts, faces, Vector((0, side, 0))))
        # spoke side walls
        for j, sgn in ((0, -1), (m - 1, 1)):
            sv, sf = [], []
            for i in range(len(rs)):
                p = verts[i * m + j]
                sv.append(p)
                sv.append(p - Vector((0, side * 0.03, 0)))
            for i in range(len(rs) - 1):
                sf.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
            outward = (verts[j] - verts[m // 2])
            add("Rim", sv, orient(sv, sf, [outward] * len(sf)))
    # outer face ring connecting spokes to the lip
    n = 30
    verts, faces = [], []
    for k in range(n):
        a = 2 * math.pi * k / n
        for r, w in ((0.168, face_w - 0.018), (0.185, face_w - 0.01), (0.193, 0.082)):
            verts.append(fp(r, a, w))
    for k in range(n):
        k2 = (k + 1) % n
        for j in range(2):
            faces.append((k * 3 + j, k2 * 3 + j, k2 * 3 + j + 1, k * 3 + j + 1))
    add("Rim", verts, orient(verts, faces, Vector((0, side, 0))))
    # five lug nuts
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2 + math.pi / 5
        p = fp(0.05, a, face_w - 0.004)
        v, f = lathe("DarkMetal", [(0.0, 0.0), (0.0, 0.009), (-0.006, 0.009)], p, 6, side)
        add("DarkMetal", v, orient(v, f, Vector((0, side, 0))))


# ---------------------------------------------------------------- materials
def principled(name, color, metal=0.0, rough=0.5, coat=0.0, coat_rough=0.03, emit=None, back=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if coat:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = coat_rough
    if emit:
        b.inputs["Emission Color"].default_value = emit[0]
        b.inputs["Emission Strength"].default_value = emit[1]
    if back:   # backfaces (seen from inside through the glass) get a dark headliner look
        out = nt.nodes["Material Output"]
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dark = nt.nodes.new("ShaderNodeBsdfDiffuse")
        dark.inputs["Color"].default_value = back
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
        nt.links.new(b.outputs[0], mix.inputs[1])
        nt.links.new(dark.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    return m


def glassy(name, tint, gloss=1.0, ior=1.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    tr.inputs["Color"].default_value = tint
    gl = nt.nodes.new("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = 0.0
    gl.inputs["Color"].default_value = (gloss, gloss, gloss, 1)
    fr = nt.nodes.new("ShaderNodeFresnel")
    fr.inputs["IOR"].default_value = ior
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(fr.outputs[0], mix.inputs[0])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(gl.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
    return m


def materials():
    return {
        "Paint": principled("W203_Paint_BrilliantSilver", (0.40, 0.415, 0.43, 1), metal=0.8, rough=0.3, coat=1.0, coat_rough=0.02,
                            back=(0.02, 0.02, 0.02, 1)),
        "Glass": glassy("W203_Glass_Tinted", (0.16, 0.19, 0.20, 1), gloss=0.55),
        "Chrome": principled("W203_Chrome", (0.92, 0.92, 0.93, 1), metal=1.0, rough=0.1),
        "Trim": principled("W203_Trim_Black", (0.014, 0.014, 0.015, 1), rough=0.5),
        "LensClear": glassy("W203_Lens_Clear", (0.92, 0.94, 0.95, 1)),
        "LensRed": principled("W203_Lens_Red", (0.20, 0.004, 0.005, 1), rough=0.08, coat=1.0, coat_rough=0.01),
        "LensAmber": principled("W203_Lens_Amber", (0.55, 0.20, 0.012, 1), rough=0.1, coat=1.0, coat_rough=0.01),
        "Tire": principled("W203_Tyre", (0.012, 0.012, 0.013, 1), rough=0.86),
        "Rim": principled("W203_Rim_Alloy", (0.62, 0.63, 0.64, 1), metal=1.0, rough=0.22),
        "DarkMetal": principled("W203_DarkMetal", (0.12, 0.12, 0.12, 1), metal=1.0, rough=0.45),
        "Interior": principled("W203_Interior", (0.03, 0.03, 0.032, 1), rough=0.75),
    }


# ---------------------------------------------------------------- assembly
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish_objects(mats, root):
    objs = []
    for name, (V, F) in GEO.items():
        ob = mesh_obj("W203_" + name, V, F)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.materials.append(mats[name])
        for p in ob.data.polygons:
            p.use_smooth = True
        ob.parent = root
        objs.append(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38), keep_sharp_edges=True)
    # the smooth-by-angle node modifier is applied so the normals are baked into plain mesh data
    for ob in objs:
        bpy.context.view_layer.objects.active = ob
        for m in list(ob.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=m.name)
            except Exception as e:  # noqa
                print("modifier apply failed", ob.name, e)
    return objs


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def build():
    global BVH
    reset()
    sc = bpy.context.scene
    root = bpy.data.objects.new("W203_Concept", None)
    sc.collection.objects.link(root)
    body = build_body()
    dg = bpy.context.evaluated_depsgraph_get()
    BVH = BVHTree.FromObject(body, dg)
    split_into_geo(body, body_face_mat)
    bpy.data.objects.remove(body)
    build_greenhouse()
    build_front()
    build_rear()
    build_side()
    build_mirrors()
    build_interior()
    for cx in (AXF, AXR):
        for side in (1, -1):
            build_wheel(cx, side)
    mats = materials()
    objs = finish_objects(mats, root)
    total = 0
    for ob in sorted(objs, key=lambda o: o.name):
        t = tris(ob)
        total += t
        print(f"  {ob.name:18s} {t:6d} tris")
    print("TOTAL TRIS", total)
    bb = [Vector(v) for ob in objs for v in ob.bound_box]
    mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
    mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    print("BBOX", tuple(round(a, 3) for a in mn), tuple(round(a, 3) for a in mx), "size", tuple(round(a, 3) for a in (mx - mn)))
    return root, objs, total


# ---------------------------------------------------------------- studio + renders
def studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 10
    sc.cycles.glossy_bounces = 6
    sc.cycles.transmission_bounces = 10
    sc.cycles.transparent_max_bounces = 16
    sc.render.resolution_x, sc.render.resolution_y = (640, 360) if QUICK else (1280, 720)
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:  # noqa
        pass
    sc.view_settings.exposure = 0.0
    w = bpy.data.worlds.new("studio")
    w.use_nodes = True
    # soft gradient environment (bright overhead, dark below) seen only in reflections; camera rays see the dark studio
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.006, 0.006, 0.007, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.30, 0.31, 0.33, 1)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1.0
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixRGB")
    mix.inputs["Color2"].default_value = (0.012, 0.013, 0.015, 1)
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["Color1"])
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(mix.outputs["Color"], bg.inputs["Color"])
    bg.inputs[1].default_value = 1.0
    sc.world = w
    # cyclorama: floor sweeping up into the back wall (camera looks toward +Y)
    prof = [(-40.0, 0.0), (5.0, 0.0)]
    for k in range(1, 13):
        a = math.pi / 2 * k / 12
        prof.append((5.0 + 6.0 * math.sin(a), 6.0 * (1 - math.cos(a))))
    prof.append((11.0, 30.0))
    verts, faces = [], []
    for x in (-40.0, 40.0):
        for y, z in prof:
            verts.append((x, y, z))
    m = len(prof)
    for j in range(m - 1):
        faces.append((j, j + 1, m + j + 1, m + j))
    cyc = mesh_obj("Cyclorama", verts, faces)
    for p in cyc.data.polygons:
        p.use_smooth = True
    mat = bpy.data.materials.new("Studio_Floor")
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.24
    b.inputs["Specular IOR Level"].default_value = 0.5
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.016, 0.017, 0.019, 1)
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (0.20, 0.21, 0.23, 1)
    mapr = nt.nodes.new("ShaderNodeMapRange")
    mapr.inputs["From Min"].default_value = 0.0
    mapr.inputs["From Max"].default_value = 9.0
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mapr.inputs["Value"])
    nt.links.new(mapr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    cyc.data.materials.append(mat)

    def area(name, loc, target, size, energy, shape="RECTANGLE", size_y=None, color=(1, 1, 1)):
        L = bpy.data.lights.new(name, "AREA")
        L.shape = shape
        L.size = size
        if size_y:
            L.size_y = size_y
        L.energy = energy
        L.color = color
        o = bpy.data.objects.new(name, L)
        o.location = loc
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
        return o
    area("Softbox_Top", (0, 0, 4.6), (0, 0, 0), 6.5, 700, size_y=2.6)
    area("Key", (-4.5, -5.0, 2.6), (0, 0, 0.6), 3.0, 380, size_y=1.6, color=(1.0, 0.98, 0.95))
    area("Fill", (5.0, -4.5, 1.4), (0, 0, 0.6), 3.0, 120, size_y=1.2, color=(0.92, 0.96, 1.0))
    area("Rim_L", (-6.0, 3.5, 2.2), (0, 0, 0.8), 3.0, 260, size_y=1.0)
    area("Rim_R", (6.0, 3.5, 2.2), (0, 0, 0.8), 3.0, 260, size_y=1.0)
    area("Backdrop_Glow", (0, 3.6, 0.6), (0, 11, 5), 7.0, 500, size_y=2.0, color=(0.85, 0.9, 1.0))
    # thin strip light low at the front for a crisp reflection line along the flanks
    area("Strip", (0, -6.5, 0.9), (0, 0, 0.6), 9.0, 90, size_y=0.25)
    cam = bpy.data.cameras.new("Cam")
    cam.lens = 50
    cam.sensor_width = 36
    co = bpy.data.objects.new("Cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return co


VIEW_SET = {
    # name: (car yaw deg, camera distance, camera height, look-at height, lens)
    "fq": (-138, 8.3, 1.55, 0.62, 50),
    "rq": (138, 8.3, 1.55, 0.62, 50),
    "side": (180, 8.0, 0.92, 0.66, 50),
    "front": (-90, 7.6, 1.05, 0.66, 55),
    "cfront": (-128, 5.4, 1.25, 0.7, 50),   # debug close-ups
    "crear": (128, 5.4, 1.35, 0.75, 50),
    "rear": (90, 7.6, 1.15, 0.7, 55),
}


def render_views(root, co):
    os.makedirs(IMG_DIR, exist_ok=True)
    out = []
    # centre the car's bounding box on the turntable
    root.location = (0.105, 0, 0)
    for name in VIEWS:
        yaw, dist, h, look, lens = VIEW_SET[name]
        piv = bpy.data.objects.get("Pivot")
        if piv is None:
            piv = bpy.data.objects.new("Pivot", None)
            bpy.context.scene.collection.objects.link(piv)
            root.parent = piv
        piv.rotation_euler = (0, 0, math.radians(yaw))
        co.data.lens = lens
        co.location = (0, -dist, h)
        co.rotation_euler = (Vector((0, 0, look)) - co.location).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(IMG_DIR, f"w203_{name}.png")
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        print("render", path)
        out.append(path)
    return out


def contact_sheet(paths):
    try:
        from PIL import Image
    except ImportError:
        return
    order = [os.path.join(IMG_DIR, f"w203_{n}.png") for n in ("fq", "rq", "side", "front")]
    order = [p for p in order if os.path.exists(p)]
    if not order:
        return
    tw, th, pad = 960, 540, 12
    sheet = Image.new("RGB", (tw * 2 + pad * 3, th * 2 + pad * 3), (14, 15, 17))
    for i, p in enumerate(order):
        im = Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS)
        sheet.paste(im, (pad + (i % 2) * (tw + pad), pad + (i // 2) * (th + pad)))
    sp = os.path.join(IMG_DIR, "w203_sheet.png")
    sheet.save(sp)
    print("sheet", sp)


def main():
    root, objs, total = build()
    co = studio()
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    if not NORENDER:
        paths = render_views(root, co)
        contact_sheet(paths)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    print("saved", BLEND)


if __name__ == "__main__":
    main()
