"""Geometry helpers for the spawn before/after renders.
All public helpers take ROBLOX coordinates (x right, y up, z towards the run start) and Roblox yaw
(CFrame.Angles(0, yaw, 0)); they convert to Blender (X = x, Y = -z, Z = y), which keeps handedness,
so Roblox yaw == Blender rotation about Z."""
import math
import bpy
import bmesh
from mathutils import Vector, Quaternion

COLL = None
FONT = None


def coll():
    return bpy.context.scene.collection


def B(x, y, z):
    return (x, -z, y)


# ---------------------------------------------------------------- materials
MATS = {}


def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def col(rgb):
    return (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1.0)


def mat(rgb, rough=0.55, metal=0.0, emit=0.0, alpha=1.0, kind=None, name=None):
    key = (tuple(rgb), rough, metal, emit, alpha, kind)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(name or f"m{len(MATS)}")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    c = col(rgb)
    bsdf.inputs["Base Color"].default_value = c
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = c
        bsdf.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    if kind in ("grass", "stone", "asphalt", "brick"):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        if kind == "brick":
            br = nt.nodes.new("ShaderNodeTexBrick")
            br.inputs["Color1"].default_value = c
            br.inputs["Color2"].default_value = tuple(v * 0.8 for v in c[:3]) + (1,)
            br.inputs["Mortar"].default_value = col((200, 196, 188))
            br.inputs["Scale"].default_value = 0.35
            br.inputs["Mortar Size"].default_value = 0.04
            nt.links.new(tc.outputs["Object"], br.inputs["Vector"])
            nt.links.new(br.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            nz = nt.nodes.new("ShaderNodeTexNoise")
            nz.inputs["Scale"].default_value = {"grass": 0.05, "stone": 0.08, "asphalt": 0.6}[kind]
            nz.inputs["Detail"].default_value = 4
            ramp = nt.nodes.new("ShaderNodeValToRGB")
            amp = {"grass": 0.12, "stone": 0.05, "asphalt": 0.08}[kind]
            ramp.color_ramp.elements[0].color = tuple(v * (1 - amp) for v in c[:3]) + (1,)
            ramp.color_ramp.elements[1].color = tuple(min(1, v * (1 + amp)) for v in c[:3]) + (1,)
            nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
            nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
            nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    m.diffuse_color = c
    MATS[key] = m
    return m


# ---------------------------------------------------------------- raw mesh objects (no bpy.ops -> fast)
def mesh_obj(verts, faces, m, name="o", smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    coll().objects.link(ob)
    return ob


def bevel(ob, w=0.15, seg=2):
    md = ob.modifiers.new("bv", "BEVEL")
    md.width = w
    md.segments = seg
    md.limit_method = "ANGLE"
    return ob


def _box_mesh(sx, sy, sz):
    """Blender-axis box centred at 0"""
    x, y, z = sx / 2, sy / 2, sz / 2
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return v, f


def box(c, s, m, yaw=0.0, bev=0.0, name="box", tilt=None):
    """Roblox centre c, Roblox size s = (sx, sy (up), sz)"""
    v, f = _box_mesh(s[0], s[2], s[1])
    ob = mesh_obj(v, f, m, name)
    ob.location = B(*c)
    ob.rotation_euler = (0, 0, yaw)
    if tilt is not None:  # (rx, ry, rz) in Blender axes, applied before yaw (XYZ euler)
        ob.rotation_euler = (tilt[0], tilt[1], yaw + tilt[2])
    if bev:
        bevel(ob, bev)
    return ob


def box_minmax(x0, x1, y0, y1, z0, z1, m, **kw):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), m, **kw)


def _cyl_mesh(r, h, n, r2=None):
    r2 = r if r2 is None else r2
    v = []
    for k in range(n):
        a = 2 * math.pi * k / n
        v.append((r * math.cos(a), r * math.sin(a), -h / 2))
    for k in range(n):
        a = 2 * math.pi * k / n
        v.append((r2 * math.cos(a), r2 * math.sin(a), h / 2))
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for k in range(n):
        j = (k + 1) % n
        f.append((k, j, n + j, n + k))
    return v, f


def cyl(c, r, h, m, n=32, r2=None, name="cyl", smooth=True):
    """upright cylinder (along Roblox y), centre c"""
    v, f = _cyl_mesh(r, h, n, r2)
    ob = mesh_obj(v, f, m, name)
    ob.location = B(*c)
    if smooth:
        for p in ob.data.polygons[2:]:
            p.use_smooth = True
    return ob


def disc(x, z, r, top, thick, m, n=96):
    return cyl((x, top - thick / 2, z), r, thick, m, n=n)


def annulus(x, z, r0, r1, top, thick, m, n=128, a0=0.0, a1=2 * math.pi, name="ring"):
    """flat ring (or ring sector a0..a1, Roblox angle from +x towards +z) top at `top`"""
    full = abs(a1 - a0 - 2 * math.pi) < 1e-6
    cnt = n if full else n + 1
    v = []
    for zz in (top - thick, top):
        for r in (r0, r1):
            for k in range(cnt):
                a = a0 + (a1 - a0) * k / n
                px, pz = x + r * math.cos(a), z + r * math.sin(a)
                v.append(B(px, zz, pz))
    def I(layer, ring, k):
        return (layer * 2 + ring) * cnt + k
    f = []
    rng = range(n) if full else range(n)
    for k in rng:
        j = (k + 1) % cnt
        f.append((I(1, 0, k), I(1, 1, k), I(1, 1, j), I(1, 0, j)))  # top
        f.append((I(0, 0, j), I(0, 1, j), I(0, 1, k), I(0, 0, k)))  # bottom
        f.append((I(0, 1, k), I(0, 1, j), I(1, 1, j), I(1, 1, k)))  # outer
        f.append((I(0, 0, j), I(0, 0, k), I(1, 0, k), I(1, 0, j)))  # inner
    if not full:
        for k in (0, cnt - 1):
            f.append((I(0, 0, k), I(0, 1, k), I(1, 1, k), I(1, 0, k)))
    ob = mesh_obj(v, f, m, name)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def slab(pts_xz, y0, y1, m, name="slab"):
    """convex/concave simple polygon (Roblox x, z) extruded y0..y1"""
    n = len(pts_xz)
    v = [B(x, y0, z) for x, z in pts_xz] + [B(x, y1, z) for x, z in pts_xz]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))
    ob = mesh_obj(v, f, m, name)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def sphere(c, r, m, seg=12, name="sph", scale=(1, 1, 1)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(4, seg // 2), radius=r)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    coll().objects.link(ob)
    ob.location = B(*c)
    ob.scale = scale
    return ob


def ico(c, r, m, sub=1, name="ico", scale=(1, 1, 1)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    coll().objects.link(ob)
    ob.location = B(*c)
    ob.scale = scale
    return ob


def beam(a, b, r, m, n=8):
    """cylinder between two Roblox points"""
    A, Bb = Vector(B(*a)), Vector(B(*b))
    d = Bb - A
    v, f = _cyl_mesh(r, d.length, n)
    ob = mesh_obj(v, f, m, "beam")
    ob.location = (A + Bb) / 2
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return ob


def text(s, c, size, m, yaw_face=None, flat=False, flat_rot=0.0, extrude=0.05, align="CENTER", bold=0.0, name="txt"):
    """yaw_face: Roblox direction (dx, dz) the readable face looks at (upright text).
    flat: text lies on the ground, flat_rot = Blender rotation about Z (0 = reads with up = Roblox -z)."""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = s
    cu.size = size
    cu.extrude = extrude
    cu.align_x = align
    cu.align_y = "CENTER"
    cu.offset = bold
    global FONT
    if FONT is None:
        FONT = bpy.data.fonts.load("/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf")
    cu.font = FONT
    ob = bpy.data.objects.new(name, cu)
    ob.data.materials.append(m)
    coll().objects.link(ob)
    ob.location = B(*c)
    if flat:
        ob.rotation_euler = (0, 0, flat_rot)
    else:
        dx, dz = yaw_face
        ob.rotation_euler = (math.pi / 2, 0, math.atan2(dx, dz))
    return ob


class Frame:
    """a local Roblox frame: CFrame.new(cx, cy, cz) * CFrame.Angles(0, yaw, 0)"""

    def __init__(self, cx, cy, cz, yaw):
        self.c = (cx, cy, cz)
        self.yaw = yaw

    def p(self, lx, ly, lz):
        cy, sy = math.cos(self.yaw), math.sin(self.yaw)
        return (self.c[0] + lx * cy + lz * sy, self.c[1] + ly, self.c[2] - lx * sy + lz * cy)

    def d(self, lx, lz):
        cy, sy = math.cos(self.yaw), math.sin(self.yaw)
        return (lx * cy + lz * sy, -lx * sy + lz * cy)

    def box(self, lc, s, m, yaw=0.0, **kw):
        return box(self.p(*lc), s, m, yaw=self.yaw + yaw, **kw)

    def bmm(self, x0, x1, y0, y1, z0, z1, m, **kw):
        return self.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), m, **kw)

    def cyl(self, lc, r, h, m, **kw):
        return cyl(self.p(*lc), r, h, m, **kw)

    def text(self, s, lc, size, m, face_local, **kw):
        return text(s, self.p(*lc), size, m, yaw_face=self.d(*face_local), **kw)

    def beam(self, a, b, r, m, n=8):
        return beam(self.p(*a), self.p(*b), r, m, n)
