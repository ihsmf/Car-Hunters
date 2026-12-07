"""Part library for the CUE HUNTERS prize balls v4 (blender/balls.py). Every builder dresses the unit ball
(diameter 1, centre at the origin, Roblox axes: y up, the front with the number disc faces -Z) and takes the
material dict M with the palette slots Body / Band / Spot / Trim / Accent / Glow (+ Ink for eyes and dark lines).
Builders are made of many small sub-parts so the detail reads even at thumbnail size."""
import math
import bpy, mathutils
from build_models import box, cyl, sphere, torus, lathe, rb

V = mathutils.Vector


def _orient(o, direction, up="Z"):
    d = V(rb(*direction)).normalized()
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat(up, "Z" if up in ("Y", "-Y") else "Y")


def cone(at, direction, length, r0, r1, m, verts=12):
    """Truncated cone from `at` along `direction` (Roblox axes)."""
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r0, radius2=r1, depth=length)
    o = bpy.context.object
    _orient(o, direction)
    o.location = V(rb(*at)) + V(rb(*direction)).normalized() * (length / 2)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def tube(points, r0, r1, m, verts=10, joints=True):
    """Tapered tube through Roblox points: cones between points, spheres at the joints (tusks, tentacles, stems)."""
    n = len(points) - 1
    for i in range(n):
        a, b = V(points[i]), V(points[i + 1])
        ra = r0 + (r1 - r0) * i / n
        rb_ = r0 + (r1 - r0) * (i + 1) / n
        d = b - a
        if d.length < 1e-4:
            continue
        cone(tuple(a), tuple(d), d.length, ra, rb_, m, verts)
        if joints and i > 0:
            sphere(ra * 2, tuple(a), m, verts, max(4, verts // 2))
    if joints:
        sphere(r1 * 2, tuple(points[-1]), m, verts, max(4, verts // 2))


def arc(center, radius, a0, a1, n, plane="XY", y=0.0):
    """Points on an arc (Roblox coords) in a plane through center."""
    pts = []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        c, s = math.cos(a) * radius, math.sin(a) * radius
        if plane == "XY":
            pts.append((center[0] + c, center[1] + s, center[2]))
        elif plane == "XZ":
            pts.append((center[0] + c, center[1], center[2] + s))
        else:
            pts.append((center[0], center[1] + c, center[2] + s))
    return pts


def on_sphere(theta, phi, r=0.5):
    return (math.cos(phi) * math.cos(theta) * r, math.sin(phi) * r, math.cos(phi) * math.sin(theta) * r)


def eyes(at, facing, size, M, gap=None):
    """Two cartoon eyes (white, black pupil, white glint) at `at`, looking along `facing`."""
    f = V(facing).normalized()
    side = f.cross(V((0, 1, 0)))
    if side.length < 1e-3:
        side = V((1, 0, 0))
    side.normalize()
    g = gap if gap is not None else size * 1.1
    for s in (-1, 1):
        c = V(at) + side * (s * g / 2)
        sphere(size, tuple(c), M["Spot"], 14, 8)
        sphere(size * 0.55, tuple(c + f * size * 0.3), M["Ink"], 12, 6)
        sphere(size * 0.18, tuple(c + f * size * 0.48 + V((0, size * 0.15, 0)) - side * size * 0.1), M["Spot"], 6, 4)


def leaf(at, direction, length, width, m, curl=0.25):
    """A curved leaf: flattened, pointed ellipsoid with a midrib."""
    d = V(direction).normalized()
    c = V(at) + d * (length / 2)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=16, ring_count=8, location=rb(*c))
    o = bpy.context.object
    o.scale = (width, length, width * curl)
    _orient(o, direction, "Y")
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def gear(center, d, teeth, thick, m, axis="Z", hole=True):
    """A gear: disc + teeth + hub (axis = the gear's spin axis)."""
    cyl(d * 0.86, thick, center, m, axis=axis, verts=max(24, teeth * 2))
    for k in range(teeth):
        a = k * 2 * math.pi / teeth
        if axis == "Z":
            p = (center[0] + math.cos(a) * d * 0.47, center[1] + math.sin(a) * d * 0.47, center[2])
            o = box((d * 0.1, d * 0.1, thick), p, m, 0)
            o.rotation_euler[1] = -a
        elif axis == "Y":
            p = (center[0] + math.cos(a) * d * 0.47, center[1], center[2] + math.sin(a) * d * 0.47)
            o = box((d * 0.1, thick, d * 0.1), p, m, 0)
            o.rotation_euler[2] = -a
        else:
            p = (center[0], center[1] + math.cos(a) * d * 0.47, center[2] + math.sin(a) * d * 0.47)
            o = box((thick, d * 0.1, d * 0.1), p, m, 0)
            o.rotation_euler[0] = a
    if hole:
        cyl(d * 0.25, thick * 1.3, center, m, axis=axis, verts=12)


def cloud(center, size, m, puffs=7, seed=1):
    import random
    r = random.Random(seed)
    for k in range(puffs):
        a = k * 2 * math.pi / puffs
        sphere(size * r.uniform(0.45, 0.7), (center[0] + math.cos(a) * size * 0.45, center[1] + r.uniform(-0.1, 0.15) * size,
                                             center[2] + math.sin(a) * size * 0.3), m, 14, 8)
    sphere(size * 0.8, (center[0], center[1] + size * 0.18, center[2]), m, 16, 10)


def bubbles(center, spread, n, m, seed=3):
    import random
    r = random.Random(seed)
    for k in range(n):
        d = r.uniform(0.05, 0.13)
        sphere(d, (center[0] + r.uniform(-spread, spread), center[1] + k * spread * 0.5, center[2] + r.uniform(-spread, spread)), m, 10, 6)


def stars(center, radius, n, m, size=0.05, seed=5):
    import random
    r = random.Random(seed)
    for k in range(n):
        th, ph = r.uniform(0, 6.28), r.uniform(-0.9, 1.3)
        p = on_sphere(th, ph, radius)
        sphere(size * r.uniform(0.6, 1.3), (center[0] + p[0], center[1] + p[1], center[2] + p[2]), m, 6, 4)


def star_shape(at, facing, r_out, r_in, thick, m, points=5):
    """A puffy 5-point star (extruded polygon) facing `facing`."""
    cu = bpy.data.curves.new("s", "CURVE")
    cu.dimensions, cu.fill_mode = "2D", "BOTH"
    cu.extrude, cu.bevel_depth, cu.bevel_resolution = thick, thick * 0.6, 3
    sp = cu.splines.new("POLY")
    sp.points.add(points * 2 - 1)
    for i, p in enumerate(sp.points):
        rr = r_out if i % 2 == 0 else r_in
        a = i * math.pi / points + math.pi / 2
        p.co = (math.cos(a) * rr, math.sin(a) * rr, 0, 1)
    sp.use_cyclic_u = True
    o = bpy.data.objects.new("s", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location = rb(*at)
    _orient(o, facing)
    o.data.materials.append(m)
    for ob in bpy.context.selected_objects:
        ob.select_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return bpy.context.object


def ribbon(points, width, thick, m):
    """Flat ribbon along points (boxes oriented along each segment)."""
    for a, b in zip(points, points[1:]):
        a, b = V(a), V(b)
        d = b - a
        o = box((width, thick, d.length * 1.08), tuple((a + b) / 2), m, 0.01)
        _orient(o, tuple(d), "Z")
        o.rotation_quaternion = V(rb(*d)).normalized().to_track_quat("Y", "Z")
