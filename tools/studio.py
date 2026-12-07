"""Round-trip scripts of the Studio place (studio/CueHunters.rbxlx), which is the game's source of truth.
    python3 tools/studio.py extract   -> studio/src/<Name>.luau for the scripts listed in EDITED
    python3 tools/studio.py pack      -> writes studio/src back into the place, adds/updates the Blender meshes in
                                         MESHES under ReplicatedStorage.Shared.Meshes, checks the XML and builds
                                         studio/CueHunters-Studio-Full.zip (same layout as the original upload)"""
import html, os, re, sys, zipfile
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STUDIO = os.path.join(ROOT, "studio")
PLACE = os.path.join(STUDIO, "CueHunters.rbxlx")
SRC = os.path.join(STUDIO, "src")
MESH_DIR = os.path.join(ROOT, "src", "shared", "Meshes")
EDITED = ["Config", "UI", "Throw", "HeavenlyBreak", "MeshBuilder", "Visuals", "Main", "Training", "Map", "RewardShowcase", "StrikeFX", "ShotPose", "CueFx", "Art", "BallArt", "Loading", "Rig"]
MESHES = ["FinaleComputer", "FinaleCity", "FinaleNature", "FinaleGod", "FinalePlanet", "FinaleRobloxPlanet", "HallWall", "HallCeiling", "DecoLantern", "DecoCrystal", "DecoGift",
          "DecoTree", "DecoSnowman", "DecoCandyCane", "DecoMushroom", "DecoCactus", "DecoShell", "DecoGear", "DecoPlanet",
          "DecoPalm", "DecoTorch", "DecoTrophy", "DecoLotus", "DecoGarland"]
sys.path.insert(0, os.path.join(ROOT, "tools"))
import landscape  # noqa: E402
MESHES += [f[2] for f in landscape.FAMILIES]
THEME_PARTS = ("Wall", "Backdrop", "Ceiling", "Hero", "Mid", "Rail", "Hang")  # blender/themes.py kits
MESHES += sorted(f[:-5] for f in os.listdir(MESH_DIR) if f.endswith(".luau") and f.startswith(THEME_PARTS + ("Plaza", "Club", "AuraRing", "MapEnd", "Ceil_", "Zone_")) and f[:-5] not in MESHES)
NEW = {"CameraDirector": ("LocalScript", "UI"), "RevealScenes": ("ModuleScript", "HeavenlyBreak"), "ShotAura": ("ModuleScript", "StrikeFX"),
       # ball-drop scenes per table: shared beats + the 74 scenes (next to RevealScenes)
       "RevealKit": ("ModuleScript", "RevealScenes"), "RevealTables1": ("ModuleScript", "RevealScenes"),
       "RevealTables2": ("ModuleScript", "RevealScenes"), "RevealTables3": ("ModuleScript", "RevealScenes")}  # scripts we add: class, inserted next to this existing script


def item_re(name):  # one script Item by its (unique) Name; group 2 = the Source payload
    return re.compile(r'(<Item class="(?:Script|LocalScript|ModuleScript)" referent="[^"]*">\s*<Properties>'
                      r'(?:(?!</Properties>).)*?<string name="Name">' + re.escape(name) +
                      r'</string>(?:(?!</Properties>).)*?<ProtectedString name="Source">)(.*?)(</ProtectedString>)', re.S)


def decode(payload):
    return payload[9:-3] if payload.startswith("<![CDATA[") else html.unescape(payload)


def encode(src):
    assert "]]>" not in src, "a script contains ]]>"
    return "<![CDATA[" + src + "]]>"


def extract():
    x = open(PLACE, encoding="utf-8").read()
    os.makedirs(SRC, exist_ok=True)
    for n in EDITED + [k for k in NEW if item_re(k).search(x)]:
        ms = list(item_re(n).finditer(x))
        assert len(ms) == 1, f"{n}: {len(ms)} matches"
        open(os.path.join(SRC, n + ".luau"), "w", encoding="utf-8").write(decode(ms[0].group(2)))
        print("extracted", n)


def item_end(x, start):  # index just after the </Item> that closes the <Item at `start`
    depth, i = 0, start
    while True:
        a, b = x.find("<Item ", i), x.find("</Item>", i)
        if a != -1 and a < b:
            depth, i = depth + 1, a + 6
        else:
            depth, i = depth - 1, b + 7
            if depth == 0:
                return i


def inject_hall(x):
    """World.TableHall (tools/hall.py): replaced on every pack."""
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import hall
    old = x.find('<Item class="Folder" referent="RBXHall0">')
    if old != -1:
        x = x[:old] + x[item_end(x, old):]
    world = re.search(r'<Item class="Folder" referent="[^"]*"><Properties><string name="Name">World</string></Properties>', x)
    assert world, "World folder not found"
    return x[:world.end()] + hall.build_xml(x) + x[world.end():]


def slim(x):
    """Every Shared.Meshes module whose mesh is uploaded (ReplicatedStorage.MeshAssets) becomes a stub: MeshBuilder
    clones the uploaded MeshParts, so ~30 MB of vertex data no longer replicates to each joining player. The full data
    stays in src/shared/Meshes (tools/meshdata.py reads it from there)."""
    import bake, meshdata
    ready = bake.load()
    m = re.search(r'<Item class="Folder" referent="[^"]*"><Properties><string name="Name">Meshes</string></Properties>', x)
    a, b = m.start(), item_end(x, m.start())
    seg = x[a:b]
    count = [0, 0]

    def stub(mm):
        n = mm.group(2)
        if n not in ready or not os.path.exists(os.path.join(MESH_DIR, n + ".luau")):
            return mm.group(0)
        count[0] += 1
        count[1] += len(mm.group(3))
        return mm.group(1) + encode(f"{meshdata.SLIM}: uploaded, ReplicatedStorage.MeshAssets.{n} (data: src/shared/Meshes/{n}.luau)\nreturn false\n") + mm.group(4)
    seg = re.sub(r'(<Item class="ModuleScript" referent="[^"]*"><Properties><string name="Name">(\w+)</string><ProtectedString name="Source">)(.*?)(</ProtectedString>)',
                 stub, seg, flags=re.S)
    print(f"slim: {count[0]} mesh modules stubbed, {count[1] / 1e6:.1f} MB less to replicate")
    return x[:a] + seg + x[b:]


def pack():
    x = open(PLACE, encoding="utf-8").read()
    for n in EDITED:
        src = open(os.path.join(SRC, n + ".luau"), encoding="utf-8").read()
        x, k = item_re(n).subn(lambda m: m.group(1) + encode(src) + m.group(3), x)
        assert k == 1, f"{n}: replaced {k} times"
    folder = re.search(r'<Item class="Folder" referent="[^"]*"><Properties><string name="Name">Meshes</string></Properties>', x)
    assert folder, "Shared.Meshes folder not found"
    for n, (cls, sibling) in NEW.items():
        src = open(os.path.join(SRC, n + ".luau"), encoding="utf-8").read()
        x, k = item_re(n).subn(lambda m: m.group(1) + encode(src) + m.group(3), x)
        if k == 0:  # first pack: insert the new script right before its sibling, i.e. into the same folder
            sib = item_re(sibling).search(x)
            assert sib, f"{sibling} not found"
            new = (f'<Item class="{cls}" referent="RBXDirector{n}"><Properties><string name="Name">{n}</string>'
                   f'<ProtectedString name="Source">{encode(src)}</ProtectedString></Properties></Item>')
            x = x[:sib.start()] + new + x[sib.start():]
        else:
            assert k == 1, f"{n}: {k} copies"
    for n in MESHES:
        src = open(os.path.join(MESH_DIR, n + ".luau"), encoding="utf-8").read()
        x, k = item_re(n).subn(lambda m: m.group(1) + encode(src) + m.group(3), x)
        if k == 0:  # first pack: insert a new ModuleScript into the Meshes folder
            new = (f'<Item class="ModuleScript" referent="RBXFinale{n}"><Properties><string name="Name">{n}</string>'
                   f'<ProtectedString name="Source">{encode(src)}</ProtectedString></Properties></Item>')
            folder = re.search(r'<Item class="Folder" referent="[^"]*"><Properties><string name="Name">Meshes</string></Properties>', x)
            x = x[:folder.end()] + new + x[folder.end():]
        else:
            assert k == 1, f"{n}: {k} copies"
    x = x.replace("BILLIARD HUNTERS", "CUE HUNTERS").replace("Billiard Hunters", "Cue Hunters")  # the game is CUE HUNTERS
    x = inject_hall(x)
    x = landscape.apply(x)
    import plaza_decor
    x = plaza_decor.apply(x)  # player-base decor (blender/plaza.py)
    import graphics
    x = graphics.apply(x)  # Future lighting, shadows, bloom, grade (tools/graphics.py)
    import bake
    x = bake.apply(x)  # uploaded meshes -> real MeshParts
    import zfight
    x = zfight.apply(x)  # coplanar overlapping faces flicker: lift the smaller one off
    x = slim(x)  # mesh data that is uploaded never ships to clients
    ET.fromstring(x)  # the place must still be valid XML
    open(PLACE, "w", encoding="utf-8").write(x)
    out = os.path.join(STUDIO, "CueHunters-Studio-Full.zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(PLACE, "CueHunters.rbxlx")
        for f in sorted(os.listdir(os.path.join(STUDIO, "Audio"))):
            z.write(os.path.join(STUDIO, "Audio", f), "Audio/" + f)
        z.write(os.path.join(STUDIO, "README.txt"), "README.txt")
    print("packed", len(EDITED) + len(NEW), "scripts,", len(MESHES), "meshes ->", os.path.relpath(out, ROOT), f"{os.path.getsize(out) / 1e6:.1f} MB")


if __name__ == "__main__":
    {"extract": extract, "pack": pack}[sys.argv[1]]()
