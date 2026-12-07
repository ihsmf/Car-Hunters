"""Cue shop icons: every cue of the shop (the part models of the CinemaCueModels ModuleScript in the Studio place)
rebuilt in Blender and rendered once on a transparent background, so the shop cards show an image instead of a live
ViewportFrame with dozens of parts (phones lagged on that).
    python3 blender/cue_icons.py [n ...]   -> blender/export/icons/Cue<NN>_raw.png  (then tools/icon_outline.py)"""
import bpy, math, os, re, sys
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(HERE, "export", "icons")
os.makedirs(OUT, exist_ok=True)
NUM = r"(?<![A-Za-z\d.])(-?\d+\.?\d*(?:e-?\d+)?)"


def load():
    x = open(os.path.join(ROOT, "studio", "CueHunters.rbxlx"), encoding="utf-8").read()
    i = x.index('<string name="Name">CinemaCueModels</string>')
    s = x.index("<![CDATA[", x.index('<ProtectedString name="Source">', i)) + 9
    src = x[s:x.index("]]>", s)]
    cues, cur = [], None
    for line in src.splitlines():
        line = line.strip()
        if line == "{":
            cur = []
        elif line.startswith("{") and "Color3" in line:
            nums = [float(v) for v in re.findall(NUM, re.sub(r'fromHex\("[0-9a-fA-F]+"\)', "", line))]
            col = re.search(r'fromHex\("([0-9a-fA-F]{6})"\)', line).group(1)
            shape, finish = int(nums[0]), int(nums[1])
            off, size, cf = nums[2:5], nums[5:8], nums[8:20]
            cur.append((shape, finish, tuple(int(col[k:k + 2], 16) for k in (0, 2, 4)), off, size, cf))
        elif line.startswith("}") and cur is not None:
            cues.append(cur)
            cur = None
    return cues


RB = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox (x, y, z) -> Blender (x, -z, y)
MATS = {}


def mat(rgb, finish):
    key = (rgb, finish)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = tuple((v / 255) ** 2.2 for v in rgb) + (1,)
    b.inputs["Base Color"].default_value = c
    b.inputs["Metallic"].default_value = 0.85 if finish == 1 else 0.0
    b.inputs["Roughness"].default_value = 0.28 if finish == 1 else 0.38
    if finish == 2:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = 3.0
    MATS[key] = m
    return m


def build(rows):
    for shape, finish, rgb, off, size, cf in rows:
        sx, sy, sz = size
        if shape == 0:
            d = min(size)
            bpy.ops.mesh.primitive_uv_sphere_add(radius=d / 2, segments=20, ring_count=12)
        elif shape == 1:
            bpy.ops.mesh.primitive_cube_add(size=1)
            bpy.context.object.scale = (sx, sy, sz)
        else:  # Roblox cylinder: axis along the part's X
            bpy.ops.mesh.primitive_cylinder_add(radius=min(sy, sz) / 2, depth=sx, vertices=24, rotation=(0, math.pi / 2, 0))
        o = bpy.context.object
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        r = cf[3:]
        part = Matrix(((r[0], r[1], r[2], off[0]), (r[3], r[4], r[5], off[1]), (r[6], r[7], r[8], off[2]), (0, 0, 0, 1)))
        # the Blender primitive is built in Blender axes; express it in Roblox axes first, then map back
        o.matrix_world = RB @ part @ RB.inverted()
        o.data.materials.append(mat(rgb, finish))
        for p in o.data.polygons:
            p.use_smooth = shape != 1


def render(n, rows):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    build(rows)
    sc = bpy.context.scene
    # the shop's preview camera: from Roblox (11, 0, 13) at the origin, rolled 42 degrees -> a diagonal cue
    eye = RB @ Vector((11, 0, 13))
    look = (Vector((0, 0, 0)) - eye).normalized()
    rot = look.to_track_quat("-Z", "Z").to_matrix().to_4x4()
    world = [o.matrix_world @ v.co for o in sc.objects if o.type == "MESH" for v in o.data.vertices]
    tip, butt = max(world, key=lambda p: p.z), min(world, key=lambda p: p.z)  # Roblox +Y = Blender +Z = the tip
    d = rot.inverted().to_3x3() @ (tip - butt)
    roll = math.atan2(d.y, d.x) - math.radians(38)  # tip to the upper right, 38 degrees: fills the wide card
    rot = rot @ Matrix.Rotation(roll, 4, "Z")
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    inv = rot.inverted()
    pts = [inv @ p for p in world]
    xs, ys, zs = [p.x for p in pts], [p.y for p in pts], [p.z for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    W, H = 512, 410
    span = max((max(xs) - min(xs)) / W, (max(ys) - min(ys)) / H) * W * 1.06
    cam.data.ortho_scale = span
    cam.matrix_world = rot @ Matrix.Translation(Vector((cx, cy, max(zs) + 20)))
    cam.data.clip_end = 200
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.92, 0.9, 1.0, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    for loc, e, col in (((6, -9, 8), 700, (1, 0.95, 0.88)), ((-8, -3, 2), 300, (0.75, 0.82, 1)), ((2, 8, 6), 500, (1, 0.85, 0.6))):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size, l.data.color = e, 6, col
        l.location = loc
        l.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.join(OUT, "Cue%02d_raw.png" % n)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    cues = load()
    only = {int(a) for a in sys.argv[1:] if a.isdigit()}
    print("cues", len(cues), [len(c) for c in cues])
    for i, rows in enumerate(cues, 1):
        if not only or i in only:
            render(i, rows)
            print("icon Cue%02d" % i, flush=True)
