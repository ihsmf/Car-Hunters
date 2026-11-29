"""Ball surfaces for the prize balls v4: the body of the ball itself (unit diameter, origin at the centre).
Each returns nothing; it builds the body (+ surface relief) with the palette materials M."""
import math, random
import bpy, bmesh
from build_models import cyl, sphere, torus, rb


def _body(M, seg=48, rings=24, slot="Body"):
    return sphere(1.0, (0, 0, 0), M[slot], seg, rings)


def _bm_sphere(subdiv, radius=0.5):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    return bm


def _obj(bm, m, smooth=True, name="s"):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


def smooth(M):
    _body(M)


def facets(M):
    """Low-poly gem: an icosphere with flat facets and a gold edge between them."""
    o = _obj(_bm_sphere(2), M["Body"], smooth=False)


def scales(M, rows=10):
    """Fish / dragon scales: overlapping flattened domes in rows."""
    _body(M, 32, 16)
    for r in range(rows):
        ph = -1.25 + 2.5 * r / (rows - 1)
        n = max(5, int(22 * math.cos(ph)))
        for k in range(n):
            th = k * 2 * math.pi / n + (r % 2) * math.pi / n
            p = (math.cos(ph) * math.cos(th) * 0.5, math.sin(ph) * 0.5, math.cos(ph) * math.sin(th) * 0.5)
            o = sphere(0.16, p, M["Band"] if (r + k) % 5 == 0 else M["Body"], 10, 6, (1, 1, 0.45))
            import mathutils
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = mathutils.Vector(rb(*p)).normalized().to_track_quat("Z", "Y")


def quilted(M):
    """Puffy quilted cushions with gold studs at the corners."""
    bm = _bm_sphere(2, 0.49)
    res = bmesh.ops.inset_individual(bm, faces=bm.faces[:], thickness=0.012, depth=0.0)
    for f in bm.faces:
        c = f.calc_center_median()
        if c.length > 0:
            for v in f.verts:
                pass
    _obj(bm, M["Body"])
    bm2 = _bm_sphere(2, 0.5)
    for v in bm2.verts:
        sphere(0.035, tuple((v.co.x, v.co.z, -v.co.y)), M["Trim"], 6, 4)
    bm2.free()


def ribbed(M, n=12):
    """Melon / lantern ribs: torus meridians over the body."""
    _body(M)
    for k in range(n):
        o = torus(1.0, 0.035, (0, 0, 0), M["Band"], "X")
        o.rotation_euler[2] = k * math.pi / n


def swirl(M, n=6):
    """Peppermint swirl: alternating spiral bands."""
    _body(M, 48, 24, "Spot")
    for k in range(n):
        for s in range(14):
            t = s / 13
            ph = -1.4 + 2.8 * t
            th = k * 2 * math.pi / n + t * 3.2
            p = (math.cos(ph) * math.cos(th) * 0.502, math.sin(ph) * 0.502, math.cos(ph) * math.sin(th) * 0.502)
            sphere(0.16 * math.cos(ph) + 0.03, p, M["Body"], 10, 6, (1, 1, 0.35))


def dotted(M, n=40, seed=2):
    _body(M)
    r = random.Random(seed)
    for k in range(n):
        th, ph = k * 2.399963, math.asin(-1 + 2 * (k + 0.5) / n)
        p = (math.cos(ph) * math.cos(th) * 0.5, math.sin(ph) * 0.5, math.cos(ph) * math.sin(th) * 0.5)
        sphere(r.uniform(0.06, 0.11), p, M["Band"] if k % 3 else M["Glow"], 8, 4, (1, 1, 0.5))


def cracked(M, n=9, seed=4):
    """Dark shell with glowing veins (lava / energy)."""
    _body(M)
    r = random.Random(seed)
    for k in range(n):
        o = torus(1.005, 0.022, (0, 0, 0), M["Glow"], "X")
        o.rotation_euler = (r.uniform(0, 3.1), r.uniform(0, 3.1), r.uniform(0, 3.1))
        o.scale = (1, 1, r.uniform(0.92, 1.0))


def honeycomb(M):
    """Hexagonal cells: the faces of a subdivided icosphere inset with a gold rim."""
    bm = _bm_sphere(2, 0.5)
    bmesh.ops.inset_individual(bm, faces=bm.faces[:], thickness=0.02, depth=-0.01)
    _obj(bm, M["Body"], smooth=False)
    torus(1.01, 0.02, (0, 0, 0), M["Trim"], "X")


def cobble(M, seed=6):
    """Cobblestone: bumpy stones with mortar between them."""
    _body(M, 32, 16, "Accent")
    r = random.Random(seed)
    n = 46
    for k in range(n):
        th, ph = k * 2.399963, math.asin(-1 + 2 * (k + 0.5) / n)
        p = (math.cos(ph) * math.cos(th) * 0.49, math.sin(ph) * 0.49, math.cos(ph) * math.sin(th) * 0.49)
        sphere(r.uniform(0.17, 0.22), p, M["Body"], 8, 5, (1, 1, 0.55))


def starglass(M, n=28):
    """Deep glassy body with a field of tiny glowing stars on it."""
    _body(M)
    r = random.Random(9)
    for k in range(n):
        th, ph = r.uniform(0, 6.28), r.uniform(-1.4, 1.4)
        p = (math.cos(ph) * math.cos(th) * 0.505, math.sin(ph) * 0.505, math.cos(ph) * math.sin(th) * 0.505)
        sphere(r.uniform(0.02, 0.045), p, M["Glow"], 6, 4)


def stripes(M, width=0.22):
    _body(M)
    cyl(1.004, width, (0, 0, 0), M["Band"], verts=48)
    for y in (-width / 2, width / 2):
        torus(2 * math.sqrt(0.25 - y * y) + 0.012, 0.022, (0, y, 0), M["Trim"])


def apple(M):
    """Apple-shaped body: wider shoulders, dimpled top and bottom."""
    from build_models import lathe
    prof = [(0.0, -0.46), (0.12, -0.47), (0.33, -0.42), (0.47, -0.25), (0.52, -0.02), (0.5, 0.2), (0.42, 0.36), (0.28, 0.43), (0.12, 0.4), (0.0, 0.34)]
    lathe(prof, (0, 0, 0), M["Body"], 40)


def woodgrain(M):
    _body(M)
    for k, y in enumerate((-0.36, -0.22, -0.08, 0.06, 0.2, 0.34)):
        torus(2 * math.sqrt(0.25 - y * y) + 0.01, 0.012 + (k % 2) * 0.008, (0, y, 0), M["Accent"])


SURFACES = {"smooth": smooth, "facets": facets, "scales": scales, "quilted": quilted, "ribbed": ribbed, "swirl": swirl,
            "dotted": dotted, "cracked": cracked, "honeycomb": honeycomb, "cobble": cobble, "starglass": starglass,
            "stripes": stripes, "apple": apple, "woodgrain": woodgrain}
