"""CUE HUNTERS prize balls v3: 4 detailed designs per table, 75 tables -> 300 meshes Ball_t01_d1 ... Ball_t75_d4.

Every ball is a glossy billiard ball (diameter 1, origin = centre) dressed in its world's style (16 themes from the
table names, the same keywords as tools/hall.py). The 4 designs of a table are 4 motifs of that world; the further
the table, the richer the ball:
    tier 0 (tables 1-15)  clean            tier 1 (16-35)  + gilt bands and gems
    tier 2 (36-55)        + crown points    tier 3 (56-75)  + halo, orbit ring, glowing core
Palette slots (recoloured per variant at runtime): Body, Band, Spot, Trim, Accent, Glow (Glow -> Neon).

    python3 blender/build_models.py balls            meshes -> blender/export + src/shared/Meshes
    python3 blender/balls.py sheet out.png [t0 t1]   contact sheet render (approval)
    python3 blender/balls.py variants out.png t d    one ball in all 8 variants"""
import math, os, re, sys
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_models import box, cyl, sphere, torus, lathe, mat
from plaza import text3d

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KITS = [(("new year",), "NewYear"), (("apple", "orchard", "acorn", "maple", "grove", "blossom"), "Orchard"),
        (("candy", "waffle", "macaron", "sugar", "ribbon"), "Candy"),
        (("coral", "pearl", "seahorse", "jellyfish", "reef", "lagoon", "nautilus", "tidal"), "Reef"),
        (("saguaro", "joshua", "agave", "mesa", "dunes", "sandstone", "sun arch"), "Desert"),
        (("frost", "ice", "glacier", "polar", "aurora"), "Ice"), (("ember", "obsidian", "magma", "firebird", "solar", "forge"), "Fire"),
        (("bamboo", "koi", "tea", "bonsai", "jade", "lantern", "pagoda"), "Zen"),
        (("crater", "meteor", "comet", "lunar", "orbital", "saturn", "nebula", "galaxy", "saucer", "eclipse", "astral"), "Space"),
        (("brass", "pendulum", "copper", "chronometer", "clock", "windmill"), "Clock"),
        (("lotus", "waterlily", "dragonfly", "bloom", "rain"), "Garden"), (("pixel", "joystick", "hologram", "synthwave", "prism"), "Pixel"),
        (("cloud", "storm", "thunder", "tempest", "kites", "sail"), "Sky"),
        (("royal", "sapphire", "ruby", "opal", "crown", "gallery", "bastion"), "Royal"),
        (("canal", "wharf", "beacon", "loft", "harbour"), "Harbour")]
MOTIFS = {
    "Orchard": ["Apple", "Acorn", "Cherry", "Blossom"], "Candy": ["Wrapper", "Swirl", "Sprinkle", "Cream"],
    "Reef": ["Shell", "Coral", "Pearl", "Starfish"], "Desert": ["Cactus", "Sun", "Dune", "Agave"],
    "Ice": ["Crystal", "Snowcap", "Icicle", "Frost"], "Fire": ["Flame", "Magma", "Ember", "Horn"],
    "Zen": ["Lantern", "Bamboo", "Koi", "Bonsai"], "Space": ["Ringed", "Moons", "Star", "Crater"],
    "Clock": ["Gear", "Hands", "Rivet", "Pendulum"], "Garden": ["Lotus", "Dragonfly", "Lily", "Raindrop"],
    "Pixel": ["Voxel", "Crown", "Grid", "Joystick"], "Sky": ["Cloud", "Bolt", "Wings", "Kite"],
    "Royal": ["Crown", "Jewel", "Laurel", "Orb"], "Harbour": ["Wheel", "Rope", "Anchor", "Beacon"],
    "Club": ["Classic", "Chalk", "Rack", "Cues"], "NewYear": ["Gift", "Snowflake", "Star", "Bauble"],
}


def tables():
    """[(table name, ball colour)] — the colour is the table's rarity colour (C.Rarities, one per table)."""
    src = open(os.path.join(ROOT, "studio", "src", "Config.luau"), encoding="utf-8").read()
    i = src.index("C.Tables = {")
    names = re.findall(r'\{ *"([^"]+)", *Color3\.fromHex', src[i:src.index("\n}", i)])
    rar = [tuple(int(v) for v in m) for m in re.findall(r'\{ "[A-Za-z ]+", rgb\((\d+), (\d+), (\d+)\), "[^"]*" \}', src)]
    return list(zip(names, rar))


def theme_of(name):
    n = name.lower()
    for keys, th in KITS:
        if any(k in n for k in keys):
            return th
    return "Club"


def P(rgb, metal=0.0, rough=0.25):
    return rgb, metal, rough


THEME_COLS = {  # (Band, Accent, Glow) per world: contrasting colours so the ornaments read at a glance
    "Orchard": ((255, 255, 245), (60, 150, 50), (230, 40, 50)), "Candy": ((255, 255, 255), (255, 90, 170), (120, 230, 255)),
    "Reef": ((255, 240, 225), (255, 110, 90), (90, 230, 230)), "Desert": ((255, 236, 190), (60, 140, 70), (255, 170, 40)),
    "Ice": ((240, 252, 255), (120, 200, 255), (170, 240, 255)), "Fire": ((40, 26, 26), (60, 30, 30), (255, 120, 20)),
    "Zen": ((255, 245, 225), (190, 40, 40), (255, 190, 80)), "Space": ((235, 235, 255), (90, 70, 170), (160, 230, 255)),
    "Clock": ((245, 230, 200), (110, 70, 40), (255, 210, 120)), "Garden": ((255, 230, 245), (60, 170, 90), (130, 220, 255)),
    "Pixel": ((30, 20, 50), (255, 60, 200), (60, 255, 230)), "Sky": ((255, 255, 255), (120, 170, 255), (255, 240, 90)),
    "Royal": ((255, 245, 230), (130, 20, 60), (90, 160, 255)), "Harbour": ((245, 235, 215), (120, 80, 45), (255, 220, 110)),
    "Club": ((255, 255, 250), (30, 110, 60), (255, 255, 255)), "NewYear": ((255, 255, 255), (210, 30, 50), (255, 215, 80)),
}
THEME = ["Club"]


def palette(col):
    """Body = the table's rarity colour, Band/Accent/Glow from the world, Spot ivory, Trim gold."""
    band, accent, glow = THEME_COLS[THEME[0]]
    return {"Body": col, "Band": band, "Spot": (252, 250, 242), "Trim": (255, 196, 60), "Accent": accent, "Glow": glow,
            "Ink": (28, 22, 38), "Green": (70, 185, 70), "Blue": (60, 140, 255), "Pink": (255, 110, 190)}


def mats_v4(col, over):
    pal = palette(col)
    pal.update(over)
    return {k: mat(TAG[0] + k, v, 0.85 if k == "Trim" else 0.0, 0.18 if k in ("Body", "Band", "Glow") else 0.3) for k, v in pal.items()}


TAG = [""]  # sheet renders give every ball its own materials (the exported meshes need the plain slot names)


def mats(col):
    pal = palette(col)
    return {k: mat(TAG[0] + k, v, 0.85 if k == "Trim" else 0.0, 0.2 if k in ("Body", "Band") else 0.3) for k, v in pal.items()}


# ---------- small shape helpers (unit ball, Roblox axes: y up, front = -Z for the number disc) ----------
def on_sphere(theta, phi, r=0.5):
    """Point on a sphere: theta = azimuth around y, phi = elevation (-pi/2..pi/2)."""
    return (math.cos(phi) * math.cos(theta) * r, math.sin(phi) * r, math.cos(phi) * math.sin(theta) * r)


def spike(at, direction, length, base, m, verts=6):
    """Cone from `at` pointing along `direction` (unit)."""
    import mathutils
    from build_models import rb
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=base, radius2=0, depth=length)
    o = bpy.context.object
    d = mathutils.Vector(rb(*direction)).normalized()
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat("Z", "Y")
    o.location = mathutils.Vector(rb(*at)) + d * (length / 2)
    o.data.materials.append(m)
    return o


def leaf(at, direction, length, width, m):
    o = spike(at, direction, length, width, m, 4)
    o.scale = (1, 0.25, 1)
    return o


def ring(d, t, y, m, tilt=0.0, axis="Y"):
    o = torus(d, t, (0, y, 0), m, axis)
    if tilt:
        o.rotation_euler[0] += tilt
    return o


# ---------- the 16 worlds x 4 motifs ----------
def orchard(M, k):
    if k == 0:  # apple: stem + leaf + dimple
        cyl(0.05, 0.22, (0, 0.58, 0), M["Accent"], verts=8)
        leaf((0.03, 0.62, 0), (0.8, 0.5, 0), 0.32, 0.09, M["Band"])
    elif k == 1:  # acorn cap with a knob and cross-hatch rim
        lathe([(0.52, 0.18), (0.53, 0.26), (0.46, 0.4), (0.3, 0.5), (0.1, 0.55), (0.0, 0.56)], (0, 0, 0), M["Accent"], 32)
        ring(1.04, 0.05, 0.2, M["Accent"])
        cyl(0.06, 0.16, (0, 0.62, 0), M["Accent"], verts=8)
    elif k == 2:  # cherries hanging around the equator
        for a in range(6):
            th = a * math.pi / 3
            x, z = math.cos(th) * 0.52, math.sin(th) * 0.52
            sphere(0.16, (x, -0.05, z), M["Glow"], 12, 8)
            cyl(0.02, 0.2, (x * 0.96, 0.08, z * 0.96), M["Accent"], verts=6)
    else:  # blossom: 5-petal flowers on the band
        for a in range(5):
            th = a * 2 * math.pi / 5
            c = on_sphere(th, 0.0, 0.5)
            for p in range(5):
                ph = p * 2 * math.pi / 5
                sphere(0.1, (c[0] * 1.04 + math.cos(ph) * 0.05, math.sin(ph) * 0.05, c[2] * 1.04), M["Band"], 8, 6, (1, 1, 0.5))
            sphere(0.05, (c[0] * 1.08, 0, c[2] * 1.08), M["Trim"], 8, 6)


def candy(M, k):
    if k == 0:  # wrapper twists on both sides
        for s in (-1, 1):
            spike((s * 0.45, 0, 0), (-s, 0, 0), -0.34, 0.2, M["Band"], 10)
            lathe([(0.0, 0), (0.18, 0.06), (0.26, 0.16), (0.0, 0.16)], (s * 0.62, 0, 0), M["Band"], 12)
    elif k == 1:  # spiral swirl stripes
        for a in range(8):
            o = ring(1.02, 0.07, 0, M["Band"] if a % 2 else M["Spot"])
            o.rotation_euler = (0.3, a * math.pi / 8, 0)
    elif k == 2:  # sprinkles
        for a in range(40):
            th, ph = a * 2.399963, math.asin(-1 + 2 * (a + 0.5) / 40)
            c = on_sphere(th, ph, 0.51)
            o = cyl(0.04, 0.1, c, [M["Band"], M["Glow"], M["Spot"], M["Trim"]][a % 4], verts=6)
            o.rotation_euler = (a, a * 2, 0)
    else:  # whipped cream swirl on top + cherry
        for i, (d, y) in enumerate(((0.8, 0.46), (0.62, 0.55), (0.42, 0.63), (0.22, 0.7))):
            torus(d, 0.16 - i * 0.02, (0, y, 0), M["Spot"])
        sphere(0.16, (0, 0.8, 0), M["Glow"], 12, 8)


def reef(M, k):
    if k == 0:  # nautilus ribs + spikes
        for a in range(10):
            o = ring(1.03, 0.04, 0, M["Band"])
            o.rotation_euler = (math.pi / 2, 0, a * math.pi / 10)
        for a in range(6):
            spike(on_sphere(a * math.pi / 3, 0.3), on_sphere(a * math.pi / 3, 0.3, 1), 0.2, 0.05, M["Accent"])
    elif k == 1:  # coral branches on top
        for a in range(5):
            th = a * 2 * math.pi / 5
            base = on_sphere(th, 0.9)
            for j in range(3):
                spike((base[0] * (1 + j * 0.25), base[1] + j * 0.08, base[2] * (1 + j * 0.25)), (math.cos(th) * 0.4, 1, math.sin(th) * 0.4), 0.22, 0.05, M["Glow"])
    elif k == 2:  # pearl necklace equator + pearl on top
        for a in range(18):
            th = a * 2 * math.pi / 18
            sphere(0.1, (math.cos(th) * 0.52, 0, math.sin(th) * 0.52), M["Spot"], 10, 6)
        sphere(0.18, (0, 0.55, 0), M["Spot"], 14, 8)
    else:  # starfish hugging the top
        for a in range(5):
            th = a * 2 * math.pi / 5
            o = spike(on_sphere(th, 1.1, 0.5), on_sphere(th, 0.2, 1), 0.36, 0.09, M["Glow"], 5)


def desert(M, k):
    if k == 0:  # cactus ribs + spines
        for a in range(8):
            o = ring(1.04, 0.05, 0, M["Band"])
            o.rotation_euler = (math.pi / 2, 0, a * math.pi / 8)
        for a in range(24):
            th, ph = a * 2.399963, math.asin(-0.8 + 1.6 * (a + 0.5) / 24)
            spike(on_sphere(th, ph, 0.5), on_sphere(th, ph, 1), 0.1, 0.015, M["Spot"], 4)
    elif k == 1:  # sun rays crown
        for a in range(12):
            th = a * math.pi / 6
            spike(on_sphere(th, 0.15, 0.5), on_sphere(th, 0.15, 1), 0.22, 0.07, M["Glow"], 4)
    elif k == 2:  # dune wave bands
        for y, d in ((-0.2, 0.98), (0.0, 1.02), (0.2, 0.98)):
            o = ring(d, 0.06, y, M["Band"])
            o.rotation_euler[2] = y
    else:  # agave leaves cup
        for a in range(8):
            th = a * math.pi / 4
            leaf(on_sphere(th, -0.6, 0.45), on_sphere(th, 0.6, 1), 0.5, 0.12, M["Accent"])


def ice(M, k):
    if k == 0:  # crystal shards bursting out
        for a in range(9):
            th, ph = a * 2.399963, math.asin(-0.6 + 1.6 * (a + 0.5) / 9)
            spike(on_sphere(th, ph, 0.45), on_sphere(th, ph, 1), 0.38, 0.09, M["Glow"], 6)
    elif k == 1:  # snow cap
        lathe([(0.51, 0.22), (0.5, 0.3), (0.42, 0.42), (0.28, 0.5), (0.0, 0.54)], (0, 0, 0), M["Spot"], 32)
        for a in range(8):
            sphere(0.12, on_sphere(a * math.pi / 4, 0.45, 0.5), M["Spot"], 8, 6)
    elif k == 2:  # icicles under the equator
        for a in range(14):
            th = a * 2 * math.pi / 14
            spike(on_sphere(th, -0.25, 0.49), (0, -1, 0), 0.2 + (a % 3) * 0.08, 0.04, M["Glow"], 6)
    else:  # frost rings + snowflake studs
        for t in (-0.5, 0.5):
            o = ring(1.03, 0.04, 0, M["Band"])
            o.rotation_euler = (t, 0, 0)
        for a in range(6):
            sphere(0.08, on_sphere(a * math.pi / 3, 0, 0.53), M["Spot"], 6, 4)


def fire(M, k):
    if k == 0:  # flame spikes on top
        for a in range(9):
            th = a * 2 * math.pi / 9
            spike(on_sphere(th, 0.7, 0.45), (math.cos(th) * 0.3, 1, math.sin(th) * 0.3), 0.3 + (a % 3) * 0.12, 0.08, M["Glow"], 6)
    elif k == 1:  # magma cracks: glowing veins
        for a in range(6):
            o = ring(1.01, 0.035, 0, M["Glow"])
            o.rotation_euler = (a * 0.6, a * 1.1, a * 0.4)
    elif k == 2:  # ember orbs orbiting
        o = ring(1.4, 0.02, 0, M["Accent"])
        o.rotation_euler[0] = 0.4
        for a in range(6):
            th = a * math.pi / 3
            sphere(0.12, (math.cos(th) * 0.7, math.sin(th) * 0.27, math.sin(th) * 0.64), M["Glow"], 10, 6)
    else:  # demon horns
        for s in (-1, 1):
            spike((s * 0.28, 0.38, 0), (s * 0.6, 1, 0), 0.4, 0.09, M["Accent"], 10)


def zen(M, k):
    if k == 0:  # paper lantern ribs + cap and tassel
        for y in (-0.35, -0.2, 0, 0.2, 0.35):
            ring(2 * math.sqrt(max(0.01, 0.25 - y * y)) + 0.03, 0.025, y, M["Accent"])
        cyl(0.4, 0.08, (0, 0.5, 0), M["Accent"], verts=16)
        cyl(0.4, 0.08, (0, -0.5, 0), M["Accent"], verts=16)
        cyl(0.04, 0.3, (0, -0.68, 0), M["Glow"], verts=6)
    elif k == 1:  # bamboo joints
        for y in (-0.3, 0, 0.3):
            ring(2 * math.sqrt(0.25 - y * y) + 0.04, 0.05, y, M["Band"])
        leaf((0.1, 0.48, 0), (0.6, 0.8, 0), 0.35, 0.08, M["Accent"])
    elif k == 2:  # koi fins and tail
        leaf((0, 0, 0.45), (0, 0, 1), 0.36, 0.14, M["Glow"])
        for s in (-1, 1):
            leaf((s * 0.45, -0.1, 0), (s, -0.3, 0), 0.25, 0.1, M["Glow"])
        leaf((0, 0.45, 0.1), (0, 1, 0.4), 0.26, 0.08, M["Glow"])
    else:  # bonsai tree crown on top
        cyl(0.07, 0.25, (0, 0.6, 0), M["Accent"], verts=8)
        for a in range(4):
            sphere(0.2, (math.cos(a * 1.57) * 0.14, 0.78, math.sin(a * 1.57) * 0.14), M["Band"], 10, 6)


def space(M, k):
    if k == 0:  # saturn ring
        o = ring(1.6, 0.04, 0, M["Band"])
        o.scale = (1, 1, 0.25)
        o.rotation_euler[0] = 0.35
        o2 = ring(1.42, 0.03, 0, M["Glow"])
        o2.rotation_euler[0] = 0.35
    elif k == 1:  # two moons
        for a, d in ((0.4, 0.22), (2.6, 0.15)):
            sphere(d, (math.cos(a) * 0.72, 0.25, math.sin(a) * 0.72), M["Spot"], 12, 8)
        o = ring(1.44, 0.015, 0.0, M["Glow"])
        o.rotation_euler[0] = 0.4
    elif k == 2:  # star spikes
        for a in range(8):
            th = a * math.pi / 4
            spike(on_sphere(th, 0, 0.45), on_sphere(th, 0, 1), 0.3, 0.06, M["Glow"], 4)
    else:  # craters
        for a in range(10):
            th, ph = a * 2.399963, math.asin(-0.8 + 1.6 * (a + 0.5) / 10)
            o = torus(0.16 + (a % 3) * 0.05, 0.03, on_sphere(th, ph, 0.5), M["Accent"])
            import mathutils
            from build_models import rb
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = mathutils.Vector(rb(*on_sphere(th, ph, 1))).to_track_quat("Z", "Y")


def clock(M, k):
    if k == 0:  # gear ring
        o = ring(1.1, 0.06, 0, M["Trim"])
        o.rotation_euler[0] = math.pi / 2
        for a in range(16):
            th = a * math.pi / 8
            box((0.07, 0.08, 0.08), (math.cos(th) * 0.59, math.sin(th) * 0.59, 0), M["Trim"], 0.01)
    elif k == 1:  # clock face with hands
        cyl(0.62, 0.04, (0, 0, -0.5), M["Spot"], axis="Z", verts=32)
        box((0.03, 0.22, 0.02), (0, 0.1, -0.53), M["Accent"], 0)
        o = box((0.03, 0.16, 0.02), (0.06, 0.04, -0.53), M["Accent"], 0)
        o.rotation_euler[1] = 1.0
        for a in range(12):
            sphere(0.035, (math.cos(a * math.pi / 6) * 0.26, math.sin(a * math.pi / 6) * 0.26, -0.53), M["Trim"], 6, 4)
    elif k == 2:  # riveted bands
        for t in (0, math.pi / 2):
            o = ring(1.03, 0.05, 0, M["Trim"])
            o.rotation_euler = (math.pi / 2, t, 0)
        for a in range(16):
            sphere(0.04, on_sphere(a * math.pi / 8, 0, 0.53), M["Trim"], 6, 4)
    else:  # pendulum hanging below
        cyl(0.03, 0.5, (0, -0.65, 0), M["Trim"], verts=6)
        cyl(0.24, 0.05, (0, -0.95, 0), M["Trim"], axis="Z", verts=20)


def garden(M, k):
    if k == 0:  # lotus petals cradle
        for a in range(10):
            th = a * math.pi / 5
            leaf(on_sphere(th, -0.6, 0.45), on_sphere(th, 0.7, 1), 0.5, 0.14, M["Band"])
    elif k == 1:  # dragonfly wings
        for s in (-1, 1):
            for y in (0.1, -0.05):
                o = sphere(0.5, (s * 0.5, y, 0.1), M["Glow"], 12, 6, (1, 0.05, 0.3))
    elif k == 2:  # lily pad below + bud on top
        cyl(1.4, 0.05, (0, -0.42, 0), M["Accent"], verts=32)
        spike((0, 0.45, 0), (0, 1, 0), 0.2, 0.1, M["Band"], 8)
    else:  # raindrops
        for a in range(12):
            th, ph = a * 2.399963, math.asin(-0.7 + 1.4 * (a + 0.5) / 12)
            sphere(0.09, on_sphere(th, ph, 0.53), M["Glow"], 8, 6, (1, 1.4, 1))


def pixel(M, k):
    if k == 0:  # voxel shell
        for a in range(30):
            th, ph = a * 2.399963, math.asin(-1 + 2 * (a + 0.5) / 30)
            box((0.12, 0.12, 0.12), on_sphere(th, ph, 0.5), [M["Glow"], M["Band"], M["Accent"]][a % 3], 0)
    elif k == 1:  # pixel crown
        for a in range(8):
            th = a * math.pi / 4
            box((0.12, 0.2 + (a % 2) * 0.1, 0.12), (math.cos(th) * 0.32, 0.55, math.sin(th) * 0.32), M["Glow"], 0)
    elif k == 2:  # neon grid
        for t in range(4):
            o = ring(1.02, 0.025, 0, M["Glow"])
            o.rotation_euler = (math.pi / 2, t * math.pi / 4, 0)
        for y in (-0.25, 0.25):
            ring(2 * math.sqrt(0.25 - y * y) + 0.02, 0.025, y, M["Glow"])
    else:  # joystick on top
        cyl(0.06, 0.3, (0, 0.62, 0), M["Accent"], verts=8)
        sphere(0.18, (0, 0.8, 0), M["Glow"], 12, 8)


def sky(M, k):
    if k == 0:  # cloud puffs around the waist
        for a in range(8):
            th = a * math.pi / 4
            sphere(0.26, (math.cos(th) * 0.5, -0.12 + (a % 2) * 0.06, math.sin(th) * 0.5), M["Spot"], 10, 6)
    elif k == 1:  # lightning bolt across the front
        for i, (x, y) in enumerate(((-0.05, 0.4), (0.08, 0.15), (-0.06, -0.05), (0.07, -0.3))):
            o = box((0.06, 0.22, 0.05), (x, y, -0.5), M["Glow"], 0)
            o.rotation_euler[1] = 0.5 if i % 2 else -0.5
    elif k == 2:  # feather wings
        for s in (-1, 1):
            for j in range(4):
                leaf((s * 0.45, 0.1 + j * 0.03, 0.05), (s, 0.5 - j * 0.25, 0), 0.45 - j * 0.06, 0.1, M["Spot"])
    else:  # kite tail with bows
        for j in range(5):
            sphere(0.08, (math.sin(j) * 0.1, -0.55 - j * 0.14, 0), M["Glow"] if j % 2 else M["Band"], 8, 6, (1.6, 0.6, 0.6))


def royal(M, k):
    if k == 0:  # crown
        lathe([(0.32, 0.38), (0.34, 0.5), (0.0, 0.5)], (0, 0, 0), M["Trim"], 24)
        for a in range(6):
            th = a * math.pi / 3
            spike((math.cos(th) * 0.3, 0.5, math.sin(th) * 0.3), (0, 1, 0), 0.2, 0.06, M["Trim"], 4)
            sphere(0.07, (math.cos(th) * 0.3, 0.72, math.sin(th) * 0.3), M["Glow"], 8, 6)
    elif k == 1:  # jewel band
        ring(1.04, 0.06, 0, M["Trim"])
        for a in range(8):
            sphere(0.11, on_sphere(a * math.pi / 4, 0, 0.55), M["Glow"], 6, 4)
    elif k == 2:  # laurel wreath
        for a in range(18):
            th = a * 2 * math.pi / 18
            leaf(on_sphere(th, 0.1, 0.5), (math.cos(th + 1.2), 0.3, math.sin(th + 1.2)), 0.2, 0.06, M["Trim"])
    else:  # royal orb cross
        ring(1.03, 0.05, 0, M["Trim"])
        o = ring(1.03, 0.05, 0, M["Trim"])
        o.rotation_euler[0] = math.pi / 2
        cyl(0.06, 0.3, (0, 0.65, 0), M["Trim"], verts=8)
        box((0.22, 0.06, 0.06), (0, 0.7, 0), M["Trim"], 0.01)


def harbour(M, k):
    if k == 0:  # ship wheel spokes
        o = ring(1.24, 0.05, 0, M["Accent"])
        o.rotation_euler[0] = math.pi / 2
        for a in range(8):
            th = a * math.pi / 4
            cyl(0.04, 0.28, (math.cos(th) * 0.7, math.sin(th) * 0.7, 0), M["Accent"], verts=6).rotation_euler[1] = th
    elif k == 1:  # rope bands
        for y in (-0.22, 0.22):
            ring(2 * math.sqrt(0.25 - y * y) + 0.05, 0.07, y, M["Band"])
    elif k == 2:  # anchor on the front
        cyl(0.05, 0.5, (0, 0, -0.52), M["Trim"], verts=8)
        torus(0.38, 0.04, (0, -0.2, -0.52), M["Trim"], "X")
        torus(0.12, 0.03, (0, 0.28, -0.52), M["Trim"], "X")
    else:  # beacon light on top
        cyl(0.2, 0.2, (0, 0.55, 0), M["Spot"], verts=12)
        sphere(0.18, (0, 0.72, 0), M["Glow"], 12, 8)
        cyl(0.26, 0.05, (0, 0.82, 0), M["Accent"], verts=12)


def club(M, k):
    if k == 0:  # classic stripe ball
        o = cyl(1.02, 0.42, (0, 0, 0), M["Band"], verts=48)
    elif k == 1:  # chalk cube cap
        box((0.3, 0.2, 0.3), (0, 0.55, 0), M["Glow"], 0.02)
    elif k == 2:  # triangle rack frame
        for a in range(3):
            o = box((0.9, 0.06, 0.06), (math.cos(a * 2.094) * 0.26, 0, math.sin(a * 2.094) * 0.26), M["Accent"], 0.01)
            o.rotation_euler[2] = -(a * 2.094 + math.pi / 2)
    else:  # crossed cues behind
        for s in (-1, 1):
            o = cyl(0.05, 1.5, (0, 0, 0.5), M["Accent"], d2=0.03, verts=8)
            o.rotation_euler[1] = s * 0.6


def newyear(M, k):
    if k == 0:  # gift ribbon + bow
        for t in (0, math.pi / 2):
            o = ring(1.03, 0.06, 0, M["Glow"])
            o.rotation_euler = (math.pi / 2, t, 0)
        for s in (-1, 1):
            torus(0.24, 0.06, (s * 0.1, 0.56, 0), M["Glow"], "X")
    elif k == 1:  # snowflake studs
        for a in range(6):
            for r in (0.1, 0.2):
                sphere(0.05, (math.cos(a * math.pi / 3) * r, math.sin(a * math.pi / 3) * r, -0.52), M["Spot"], 6, 4)
    elif k == 2:  # star topper
        for a in range(5):
            th = a * 2 * math.pi / 5
            spike((0, 0.68, 0), (math.cos(th), math.sin(th), 0), 0.18, 0.06, M["Trim"], 4)
        cyl(0.05, 0.16, (0, 0.55, 0), M["Trim"], verts=8)
    else:  # bauble cap with hook
        cyl(0.2, 0.12, (0, 0.52, 0), M["Trim"], verts=16)
        torus(0.14, 0.03, (0, 0.66, 0), M["Trim"], "X")


WORLD = {"Orchard": orchard, "Candy": candy, "Reef": reef, "Desert": desert, "Ice": ice, "Fire": fire, "Zen": zen,
         "Space": space, "Clock": clock, "Garden": garden, "Pixel": pixel, "Sky": sky, "Royal": royal,
         "Harbour": harbour, "Club": club, "NewYear": newyear}


def tier_extras(M, tier, k):
    if tier >= 1:  # gilt band + gems
        y = -0.32 if k % 2 else 0.32
        ring(2 * math.sqrt(0.25 - y * y) + 0.06, 0.06, y, M["Trim"])
        for a in range(6):
            sphere(0.1, on_sphere(a * math.pi / 3 + 0.4, y * 2.1, 0.52), M["Glow"], 8, 4)
    if tier >= 2:  # small crown points
        for a in range(8):
            th = a * math.pi / 4
            spike(on_sphere(th, 1.0, 0.5), (math.cos(th) * 0.3, 1, math.sin(th) * 0.3), 0.2, 0.05, M["Trim"], 4)
            sphere(0.06, on_sphere(th, 1.0, 0.5), M["Glow"], 6, 4)
    if tier >= 3:  # halo + orbit ring + glowing core
        ring(0.8, 0.05, 0.98, M["Glow"])
        o = ring(1.75, 0.035, 0, M["Trim"])
        o.rotation_euler = (0.45, 0, 0.3)
        for a in (0.3, 2.4, 4.4):
            sphere(0.14, (math.cos(a) * 0.86, math.sin(a) * 0.3, math.sin(a) * 0.82), M["Glow"], 10, 6)


def ball(num, col, theme, k, tier):
    THEME[0] = theme
    M = mats(col)
    sphere(1.0, (0, 0, 0), M["Body"], 48, 24)
    if k % 2 == 1 and not (theme == "Club" and k == 0):  # striped designs: a wide ivory band
        cyl(1.004, 0.22, (0, 0, 0), M["Accent"], verts=48)
        for y in (-0.115, 0.115):
            ring(2 * math.sqrt(0.25 - y * y) + 0.012, 0.025, y, M["Trim"])
    if not (theme == "Clock" and k == 1) and not (theme == "Sky" and k == 1) and not (theme == "Harbour" and k == 2) and not (theme == "NewYear" and k == 1):
        cyl(0.44, 0.05, (0, 0, -0.49), M["Spot"], axis="Z", verts=32)  # number disc on the front, gold rimmed
        o = torus(0.46, 0.03, (0, 0, -0.505), M["Trim"])
        o.rotation_euler = (0, 0, 0)
        o.rotation_mode = "XYZ"
        o.rotation_euler[0] = math.pi / 2
        t = text3d(str(num), (0, 0, -0.515), 0.26 if num < 10 else 0.2, M["Accent"], 0.02, 0.004, facing="Z")
        bpy.ops.object.select_all(action="DESELECT")
        t.select_set(True)
        bpy.context.view_layer.objects.active = t
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.select_all(action="DESELECT")
    WORLD[theme](M, k)
    tier_extras(M, tier, k)


def number_disc(M, num, where):
    """Gold-rimmed ivory disc with the table number; front (-Z), side (-X... front-left) or top."""
    import mathutils
    if where == "none":
        return
    d = {"front": (0, 0, -1), "side": (-0.72, 0, -0.7), "top": (0, 0.72, -0.7)}[where]
    dv = mathutils.Vector(d).normalized()
    c = tuple(dv * 0.49)
    o = cyl(0.42, 0.05, (0, 0, 0), M["Spot"], axis="Z", verts=32)
    o2 = torus(0.44, 0.03, (0, 0, 0), M["Trim"])
    o2.rotation_mode = "XYZ"
    o2.rotation_euler[0] = math.pi / 2
    t = text3d(str(num), (0, 0, -0.03), 0.25 if num < 10 else 0.19, M["Accent"] if "Ink" not in M else M["Ink"], 0.02, 0.004, facing="Z")
    t.data.resolution_u = 2
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    bpy.context.view_layer.objects.active = t
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.select_all(action="DESELECT")
    from build_models import rb
    q = mathutils.Vector(rb(*d)).normalized().to_track_quat("-Y", "Z")
    rot0 = mathutils.Vector(rb(0, 0, -1)).to_track_quat("-Y", "Z")
    R = (q @ rot0.inverted()).to_matrix().to_4x4()
    for ob in (o, o2, bpy.context.view_layer.objects.active):
        bpy.context.view_layer.update()
        ob.matrix_world = mathutils.Matrix.Translation(mathutils.Vector(rb(*c))) @ R @ ob.matrix_world


def ball_v4(num, col, r, tier):
    from ball_surfaces import SURFACES
    M = mats_v4(col, r["colors"])
    SURFACES[r["surface"]](M)
    number_disc(M, num, r["disc"])
    r["build"](M)
    if tier >= 1:  # gilt hint of the far tables
        o = torus(1.03, 0.022, (0, -0.36, 0), M["Trim"])
        o.scale = (0.68, 0.68, 1)
    if tier >= 3:
        torus(0.62, 0.035, (0, 0.8, 0), M["Glow"])


def tier_of(t):
    return 0 if t <= 15 else 1 if t <= 35 else 2 if t <= 55 else 3


def kit():
    from ball_recipes import RECIPES
    out = []
    for t, (name, col) in enumerate(tables(), start=1):
        th = "NewYear" if t == 21 else theme_of(name)
        for k in range(4):
            r = RECIPES.get(t, [None] * 4)[k] if len(RECIPES.get(t, [])) > k else None
            if r:
                out.append((f"Ball_t{t:02d}_d{k + 1}", (lambda t=t, col=col, r=r: ball_v4(t, col, r, tier_of(t)))))
            else:
                out.append((f"Ball_t{t:02d}_d{k + 1}", (lambda t=t, col=col, th=th, k=k: ball(t, col, th, k, tier_of(t)))))
    return out


def names():
    """Lua table of the 4 design names per table (for Config.BallNames)."""
    rows = []
    for t, (name, col) in enumerate(tables(), start=1):
        th = "NewYear" if t == 21 else theme_of(name)
        from ball_recipes import RECIPES
        rec = RECIPES.get(t, [])
        rows.append("{" + ", ".join(f'"{rec[k]["name"] if k < len(rec) else MOTIFS[th][k]}"' for k in range(4)) + "}")
    return "C.BallNames = {\n\t" + ",\n\t".join(rows) + ",\n}\n"


# ---------- approval renders ----------
def _scene(objs_fn, cols, n, cell, out, res):
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for i in range(n):
        before = set(bpy.data.objects)
        objs_fn(i)
        x, z = -(i % cols) * cell, -(i // cols) * cell  # the camera looks from +Y (rotated 180 deg): mirror x
        from mathutils import Matrix, Euler
        R = (Euler((math.radians(-18), 0, 0)).to_matrix() @ Euler((0, 0, math.radians(28))).to_matrix()).to_4x4()  # a 3/4 view
        T = Matrix.Translation((x, 0, z))
        bpy.context.view_layer.update()
        for o in set(bpy.data.objects) - before:
            if o.parent is None:
                o.matrix_world = T @ R @ o.matrix_world
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.1, 0.3, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    rows = (n + cols - 1) // cols
    cx, cz = -(cols - 1) * cell / 2, -(rows - 1) * cell / 2
    for loc, e in (((cx + 8, 30, cz + 20), 16000), ((cx - 20, 25, cz + 5), 7000), ((cx, -30, cz + 10), 6000)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size = e, 30
        l.location = loc
        l.rotation_euler = (Vector((cx, 0, cz)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    W, H = cols * cell, rows * cell  # ortho_scale spans the longer side of the image
    cam.data.ortho_scale = (max(H, W * res[1] / res[0]) if res[1] > res[0] else max(W, H * res[0] / res[1])) * 1.02
    cam.location = (cx, 40, cz)
    cam.rotation_euler = (math.radians(90), 0, math.pi)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if a and a[0] == "sheet":
        all_ = kit()
        if len(a) > 2 and a[2] == "pick":  # one table of every world, spread over the tiers
            seen, picks = set(), []
            tb = tables()
            for t in (1, 3, 4, 36, 55, 74) if "v4" in a else (1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 15, 2, 21, 75, 60, 40, 25):
                th = "NewYear" if t == 21 else theme_of(tb[t - 1][0])
                if th not in seen or t in (40, 60, 75) or "v4" in a:
                    seen.add(th)
                    picks.append(t)
            kits = [all_[(t - 1) * 4 + k] for t in sorted(picks) for k in range(4)]
        else:
            t0, t1 = (int(a[2]), int(a[3])) if len(a) > 3 else (1, 75)
            kits = all_[(t0 - 1) * 4: t1 * 4]

        def one(i):
            TAG[0] = f"b{i}_"
            kits[i][1]()
        cols = 8 if "v4" not in a else 4
        _scene(one, cols, len(kits), 2.3 if "v4" in a else 1.9, a[1], (1600, int(1600 * ((len(kits) + cols - 1) // cols) / cols)))
    elif a and a[0] == "names":
        print(names())
