"""Upload the reveal-scene skyboxes (blender/export/sky/<Style>_<Face>.png, blender/skyboxes.py) as Roblox images;
ids -> tools/skyboxes.json {style: {face: id}}. Usage: python3 tools/skyboxes.py <creatorUserId> [--all]"""
import json, os, sys, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshassets
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "blender", "export", "sky")
J = os.path.join(ROOT, "tools", "skyboxes.json")
meshassets.CREATOR[0] = sys.argv[1]
out = json.load(open(J)) if os.path.exists(J) else {}
for f in sorted(glob.glob(os.path.join(D, "*_*.png"))):
    style, face = os.path.basename(f)[:-4].split("_")
    if out.get(style, {}).get(face) and "--all" not in sys.argv:
        continue
    out.setdefault(style, {})[face] = meshassets.upload_image("CH_Sky_" + style + face, open(f, "rb").read())
    print(style, face, out[style][face], flush=True)
    json.dump(out, open(J, "w"), indent=1)
