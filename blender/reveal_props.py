"""CUE HUNTERS ball-drop scene props: one Blender centrepiece per table (Rv_tNN_<Piece>), animated by
studio/src/RevealTables*.luau. Conventions:
  * Roblox axes, studs. The prop origin is the stage origin S.O (floor level, centre). The camera looks from +Z.
  * The prize ball (diameter 3) is revealed at (0, 3, 0) unless the scene says otherwise.
  * All pieces of one prop share the same origin, so the Luau side moves a piece with
        propCF * CFrame.new(hinge) * rotation * CFrame.new(-hinge).
  * Palette slot Glow becomes Neon at bake. Keep <= 5 slots per piece (each slot is one uploaded mesh).
Builders live in reveal_props_a/b/c.py and register with @prop(table, "Piece", ...): fn(piece) builds that piece."""
import math
import bpy, bmesh, mathutils
from build_models import rb

PROPS = {}


def prop(t, *pieces):
    def wrap(fn):
        for p in pieces:
            PROPS[(t, p)] = (lambda fn=fn, p=p: fn(p))
        return fn
    return wrap


def convert_all():
    for ob in bpy.context.selected_objects:
        ob.select_set(False)
    objs = [o for o in bpy.context.scene.objects if o.type in ("MESH", "CURVE", "FONT")]
    if not objs:
        return []
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target="MESH")
    out = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in out:
        if o.data.users > 1:
            o.data = o.data.copy()
        o.data.transform(o.matrix_world)
        o.matrix_world = mathutils.Matrix.Identity(4)
    return out


def cut(co, no, cap=None):
    """Keep only what lies on the +normal side of the plane through `co` (Roblox coords) and fill the cut with `cap`."""
    for o in convert_all():
        bm = bmesh.new()
        bm.from_mesh(o.data)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=rb(*co), plane_no=rb(*no), clear_inner=True)
        edges = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if cap is not None and edges:
            f = bmesh.ops.holes_fill(bm, edges=edges, sides=0)
            if cap.name not in [m.name for m in o.data.materials if m]:
                o.data.materials.append(cap)
            idx = [m.name if m else "" for m in o.data.materials].index(cap.name)
            for face in f["faces"]:
                face.material_index = idx
        bm.to_mesh(o.data)
        bm.free()
        if not o.data.vertices:
            bpy.data.objects.remove(o)


def halves(piece, axis="X", cap=None, at=(0, 0, 0)):
    """Split the built prop into two halves along a plane through `at`: piece 'A' keeps the - side, 'B' the + side."""
    n = {"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axis]
    s = -1 if piece.endswith("A") else 1
    cut(at, tuple(v * s for v in n), cap)


def spin(objs, deg, axis="Y", pivot=(0, 0, 0)):
    """Rotate already-built objects about a Roblox axis through `pivot` (degrees)."""
    import mathutils as mu
    ax = {"X": rb(1, 0, 0), "Y": rb(0, 1, 0), "Z": rb(0, 0, 1)}[axis]
    m = mu.Matrix.Translation(rb(*pivot)) @ mu.Matrix.Rotation(math.radians(deg), 4, ax) @ mu.Matrix.Translation(-mu.Vector(rb(*pivot)))
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def cog(center, d, teeth, thick, m, axis="Z", hole=True):
    """A gear (ball_parts.gear rotates its teeth about the world origin; this one turns them in place)."""
    from build_models import box, cyl
    from themes import rot
    cx, cy, cz = center
    cyl(d * 0.86, thick, center, m, axis=axis, verts=max(24, teeth * 2))
    for k in range(teeth):
        a = k * 2 * math.pi / teeth
        c, s = math.cos(a) * d * 0.47, math.sin(a) * d * 0.47
        if axis == "Z":
            rot(box((d * 0.12, d * 0.12, thick), (cx + c, cy + s, cz), m, 0), rz=math.degrees(a))
        elif axis == "Y":
            rot(box((d * 0.12, thick, d * 0.12), (cx + c, cy, cz + s), m, 0), ry=-math.degrees(a))
        else:
            rot(box((thick, d * 0.12, d * 0.12), (cx, cy + c, cz + s), m, 0), rx=math.degrees(a))
    if hole:
        cyl(d * 0.3, thick * 1.4, center, m, axis=axis, verts=12)


def radial(o, a):
    """Turn a box built along Roblox z so it points along angle a (radians) in the XZ plane."""
    from themes import rot
    return rot(o, ry=90 - math.degrees(a))


def built():
    return list(bpy.context.scene.objects)


def kit(only=None):
    import importlib
    for m in ("reveal_props_a", "reveal_props_b", "reveal_props_c"):  # importing registers the builders
        try:
            importlib.import_module(m)
        except ModuleNotFoundError as e:
            if e.name != m:
                raise
    return [(f"Rv_t{t:02d}_{p}", fn) for (t, p), fn in sorted(PROPS.items()) if not only or t in only]
