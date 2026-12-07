"""Skyboxes for the ball-drop scenes: each style is a procedural world shader (gradient, clouds near the horizon,
stars, aurora, nebula, sun glow) rendered as six cube faces.
    python3 blender/skyboxes.py [style ...]  -> blender/export/sky/<Style>_<Face>.png  (Bk Dn Ft Lf Rt Up)
The zenith is kept clean (clouds only near the horizon), so the Up face reads the same in any rotation."""
import bpy, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "export", "sky")
os.makedirs(OUT, exist_ok=True)
RES = 1024


def c(rgb, k=1.0):
    return tuple(((v / 255) ** 2.2) * k for v in rgb) + (1,)


# zenith, mid, horizon, below; clouds (colour, amount 0..1); stars 0..1; sun (elevation deg, colour, strength);
# aurora / nebula colours or None
STYLES = {
    "Day": dict(z=(40, 105, 215), m=(90, 160, 240), h=(190, 225, 255), b=(150, 190, 220), cloud=((255, 255, 255), 0.55), stars=0, sun=(35, (255, 245, 220), 2.0)),
    "Golden": dict(z=(70, 120, 210), m=(160, 170, 210), h=(255, 210, 150), b=(200, 160, 110), cloud=((255, 230, 190), 0.45), stars=0, sun=(10, (255, 200, 120), 4.0)),
    "Sunset": dict(z=(30, 30, 90), m=(200, 80, 120), h=(255, 170, 80), b=(120, 60, 60), cloud=((255, 140, 150), 0.6), stars=0.15, sun=(3, (255, 150, 70), 6.0)),
    "Dawn": dict(z=(70, 100, 190), m=(200, 150, 200), h=(255, 200, 190), b=(170, 140, 150), cloud=((255, 210, 220), 0.5), stars=0, sun=(6, (255, 220, 190), 3.0)),
    "Dusk": dict(z=(15, 18, 60), m=(80, 50, 130), h=(240, 120, 120), b=(60, 40, 70), cloud=((150, 90, 150), 0.4), stars=0.5, sun=None),
    "Night": dict(z=(4, 6, 22), m=(12, 22, 60), h=(40, 60, 110), b=(15, 20, 35), cloud=((50, 60, 90), 0.25), stars=1.0, sun=(25, (220, 230, 255), 1.2)),
    "Aurora": dict(z=(3, 8, 25), m=(8, 30, 50), h=(30, 70, 90), b=(10, 20, 30), cloud=None, stars=1.0, sun=None, aurora=((60, 255, 170), (170, 90, 255))),
    "Nebula": dict(z=(6, 3, 22), m=(20, 10, 45), h=(40, 20, 70), b=(10, 5, 25), cloud=None, stars=1.4, sun=None, nebula=((255, 70, 200), (60, 200, 255))),
    "Storm": dict(z=(35, 40, 55), m=(70, 75, 95), h=(120, 125, 140), b=(50, 55, 65), cloud=((90, 95, 115), 0.95), stars=0, sun=None),
    "Candy": dict(z=(255, 150, 200), m=(255, 200, 230), h=(190, 245, 230), b=(230, 200, 230), cloud=((255, 255, 255), 0.6), stars=0, sun=(30, (255, 250, 220), 1.5)),
    "Synth": dict(z=(15, 3, 40), m=(110, 20, 120), h=(255, 90, 120), b=(30, 5, 50), cloud=None, stars=0.8, sun=(4, (255, 200, 80), 5.0)),
    "Ember": dict(z=(15, 4, 6), m=(70, 15, 15), h=(220, 80, 30), b=(40, 10, 10), cloud=((90, 30, 25), 0.7), stars=0.2, sun=None),
    "Arctic": dict(z=(90, 150, 225), m=(160, 205, 245), h=(235, 248, 255), b=(200, 225, 240), cloud=((255, 255, 255), 0.35), stars=0, sun=(18, (255, 255, 240), 2.0)),
    "Underwater": dict(z=(90, 200, 230), m=(30, 120, 170), h=(10, 60, 100), b=(5, 25, 50), cloud=None, stars=0, sun=None, caustics=True),
    "Desert": dict(z=(60, 120, 205), m=(140, 180, 225), h=(255, 225, 180), b=(220, 180, 130), cloud=((255, 245, 230), 0.25), stars=0, sun=(28, (255, 240, 200), 2.5)),
    "Royal": dict(z=(25, 15, 60), m=(110, 50, 110), h=(255, 180, 110), b=(70, 40, 60), cloud=((220, 140, 160), 0.45), stars=0.35, sun=(2, (255, 190, 120), 4.0)),
}


def world(style):
    S = STYLES[style]
    w = bpy.data.worlds.new(style)
    w.use_nodes = True
    nt = w.node_tree
    N, L = nt.nodes, nt.links
    N.clear()
    out = N.new("ShaderNodeOutputWorld")
    bg = N.new("ShaderNodeBackground")
    L.new(bg.outputs[0], out.inputs[0])
    tc = N.new("ShaderNodeTexCoord")
    dirv = tc.outputs["Generated"]  # for the world: the view direction
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(dirv, sep.inputs[0])

    def math_node(op, a, b=None, v1=None):
        m = N.new("ShaderNodeMath")
        m.operation = op
        if isinstance(a, float) or isinstance(a, int):
            m.inputs[0].default_value = a
        else:
            L.new(a, m.inputs[0])
        if b is not None:
            if isinstance(b, (float, int)):
                m.inputs[1].default_value = b
            else:
                L.new(b, m.inputs[1])
        return m.outputs[0]

    def mix(col_a, col_b, fac):
        m = N.new("ShaderNodeMix")
        m.data_type = "RGBA"
        L.new(fac, m.inputs["Factor"])
        if isinstance(col_a, tuple):
            m.inputs["A"].default_value = col_a
        else:
            L.new(col_a, m.inputs["A"])
        if isinstance(col_b, tuple):
            m.inputs["B"].default_value = col_b
        else:
            L.new(col_b, m.inputs["B"])
        return m.outputs["Result"]

    zc = sep.outputs["Z"]
    # vertical gradient: below / horizon / mid / zenith
    ramp = N.new("ShaderNodeValToRGB")
    L.new(math_node("ADD", math_node("MULTIPLY", zc, 0.5), 0.5), ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.42, c(S["b"])
    e[1].position, e[1].color = 1.0, c(S["z"])
    e.new(0.5).color = c(S["h"])
    e.new(0.62).color = c(S["m"])
    col = ramp.outputs[0]
    up = math_node("MAXIMUM", zc, 0.0)

    if S.get("nebula"):
        n1 = N.new("ShaderNodeTexNoise")
        n1.inputs["Scale"].default_value, n1.inputs["Detail"].default_value, n1.inputs["Roughness"].default_value = 1.6, 10, 0.62
        L.new(dirv, n1.inputs["Vector"])
        r = N.new("ShaderNodeValToRGB")
        L.new(n1.outputs["Fac"], r.inputs[0])
        r.color_ramp.elements[0].position, r.color_ramp.elements[0].color = 0.44, (0, 0, 0, 1)
        r.color_ramp.elements[1].position, r.color_ramp.elements[1].color = 0.8, c(S["nebula"][0], 1.2)
        r.color_ramp.elements.new(0.6).color = c(S["nebula"][1], 0.35)
        add = N.new("ShaderNodeMix")
        add.data_type, add.blend_type = "RGBA", "ADD"
        add.inputs["Factor"].default_value = 1
        L.new(col, add.inputs["A"])
        L.new(r.outputs[0], add.inputs["B"])
        col = add.outputs["Result"]
    if S.get("aurora"):
        wv = N.new("ShaderNodeTexWave")
        wv.wave_type, wv.bands_direction = "BANDS", "X"
        wv.inputs["Scale"].default_value, wv.inputs["Distortion"].default_value = 0.7, 3.5
        wv.inputs["Detail"].default_value = 2
        L.new(dirv, wv.inputs["Vector"])
        r = N.new("ShaderNodeValToRGB")
        L.new(wv.outputs["Fac"], r.inputs[0])
        r.color_ramp.elements[0].position, r.color_ramp.elements[0].color = 0.62, (0, 0, 0, 1)
        r.color_ramp.elements[1].position, r.color_ramp.elements[1].color = 1.0, c(S["aurora"][1], 0.7)
        r.color_ramp.elements.new(0.82).color = c(S["aurora"][0], 1.1)
        band = math_node("MULTIPLY", math_node("SUBTRACT", 1.0, math_node("ABSOLUTE", math_node("MULTIPLY", math_node("SUBTRACT", zc, 0.32), 4.0))), 0.8)
        band = math_node("MAXIMUM", band, 0.0)
        tint = N.new("ShaderNodeMix")
        tint.data_type = "RGBA"
        tint.inputs["A"].default_value = (0, 0, 0, 1)
        L.new(band, tint.inputs["Factor"])
        L.new(r.outputs[0], tint.inputs["B"])
        add = N.new("ShaderNodeMix")
        add.data_type, add.blend_type = "RGBA", "ADD"
        add.inputs["Factor"].default_value = 1
        L.new(col, add.inputs["A"])
        L.new(tint.outputs["Result"], add.inputs["B"])
        col = add.outputs["Result"]
    if S.get("stars"):
        vo = N.new("ShaderNodeTexVoronoi")
        vo.feature = "F1"
        vo.inputs["Scale"].default_value = 140
        L.new(dirv, vo.inputs["Vector"])
        st = math_node("LESS_THAN", vo.outputs["Distance"], 0.045)
        tw = N.new("ShaderNodeTexNoise")
        tw.inputs["Scale"].default_value = 30
        L.new(dirv, tw.inputs["Vector"])
        st = math_node("MULTIPLY", st, math_node("MULTIPLY", tw.outputs["Fac"], 3.0 * S["stars"]))
        st = math_node("MULTIPLY", st, math_node("MINIMUM", math_node("MULTIPLY", up, 4.0), 1.0))
        add = N.new("ShaderNodeMix")
        add.data_type, add.blend_type = "RGBA", "ADD"
        L.new(st, add.inputs["Factor"])
        L.new(col, add.inputs["A"])
        add.inputs["B"].default_value = (1, 1, 1, 1)
        col = add.outputs["Result"]
    if S.get("cloud"):
        ccol, amount = S["cloud"]
        sc = N.new("ShaderNodeMapping")
        sc.inputs["Scale"].default_value = (2.2, 2.2, 7.0)  # flat, streaky clouds
        L.new(dirv, sc.inputs["Vector"])
        nz = N.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value, nz.inputs["Roughness"].default_value = 2.6, 10, 0.6
        L.new(sc.outputs[0], nz.inputs["Vector"])
        r = N.new("ShaderNodeValToRGB")
        L.new(nz.outputs["Fac"], r.inputs[0])
        r.color_ramp.elements[0].position = 0.62 - 0.22 * amount
        r.color_ramp.elements[1].position = 0.78 - 0.1 * amount
        mask = math_node("MULTIPLY", r.outputs[0], math_node("MINIMUM", math_node("MULTIPLY", math_node("SUBTRACT", 1.0, math_node("MINIMUM", math_node("MULTIPLY", up, 1.8), 1.0)), 1.6), 1.0))
        mask = math_node("MULTIPLY", mask, math_node("MINIMUM", math_node("MULTIPLY", up, 14.0), 1.0))
        col = mix(col, c(ccol), mask)
    if S.get("sun"):
        el, scol, strength = S["sun"]
        sv = (0.0, -math.cos(math.radians(el)), math.sin(math.radians(el)))  # toward Blender -Y = Roblox +Z
        dot = N.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        L.new(dirv, dot.inputs[0])
        dot.inputs[1].default_value = sv
        glow = math_node("POWER", math_node("MAXIMUM", dot.outputs["Value"], 0.0), 24.0)
        disc = math_node("GREATER_THAN", dot.outputs["Value"], 0.9993)
        g = math_node("ADD", math_node("MULTIPLY", glow, 0.6 * strength / 2), math_node("MULTIPLY", disc, strength))
        add = N.new("ShaderNodeMix")
        add.data_type, add.blend_type = "RGBA", "ADD"
        L.new(math_node("MINIMUM", g, 4.0), add.inputs["Factor"])
        L.new(col, add.inputs["A"])
        add.inputs["B"].default_value = c(scol)
        col = add.outputs["Result"]
    if S.get("caustics"):
        vo = N.new("ShaderNodeTexVoronoi")
        vo.feature = "DISTANCE_TO_EDGE"
        vo.inputs["Scale"].default_value = 9
        L.new(dirv, vo.inputs["Vector"])
        cs = math_node("MULTIPLY", math_node("LESS_THAN", vo.outputs["Distance"], 0.025), math_node("MAXIMUM", math_node("MULTIPLY", zc, 0.3), 0.0))
        add = N.new("ShaderNodeMix")
        add.data_type, add.blend_type = "RGBA", "ADD"
        L.new(cs, add.inputs["Factor"])
        L.new(col, add.inputs["A"])
        add.inputs["B"].default_value = c((180, 255, 255))
        col = add.outputs["Result"]
    L.new(col, bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.0
    return w


# Roblox faces: Ft looks along -Z, Bk +Z, Lf -X, Rt +X, Up +Y, Dn -Y (Roblox axes; Blender: x, -z, y)
FACES = {"Ft": (math.pi / 2, 0, 0), "Bk": (math.pi / 2, 0, math.pi), "Lf": (math.pi / 2, 0, math.pi / 2),
         "Rt": (math.pi / 2, 0, -math.pi / 2), "Up": (math.pi, 0, 0), "Dn": (0, 0, 0)}


def render(style):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.world = world(style)
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.angle = math.pi / 2
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 8
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = RES
    sc.view_settings.view_transform = "Standard"
    for face, r in FACES.items():
        cam.rotation_euler = r
        sc.render.filepath = os.path.join(OUT, f"{style}_{face}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for s in (sys.argv[1:] or STYLES):
        render(s)
        print("sky", s, flush=True)
