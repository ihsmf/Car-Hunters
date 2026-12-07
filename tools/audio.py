"""Upload game audio (blender/export/audio/<Name>.mp3, generated with ElevenLabs) as Roblox Audio assets;
ids -> tools/audio.json. Usage: python3 tools/audio.py <creatorUserId> [--all]"""
import glob, json, os, sys, time, uuid
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshassets
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "blender", "export", "audio")
J = os.path.join(ROOT, "tools", "audio.json")


def upload(name, blob, creator):
    b = uuid.uuid4().hex
    req = json.dumps({"assetType": "Audio", "displayName": ("CUE HUNTERS " + name)[:50], "description": "CUE HUNTERS audio",
                      "creationContext": {"creator": {"userId": str(creator)}}})
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n{req}\r\n"
            f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{name}.mp3\"\r\n"
            f"Content-Type: audio/mpeg\r\n\r\n").encode() + blob + f"\r\n--{b}--\r\n".encode()
    op = json.loads(meshassets.call(meshassets.API + "/assets/v1/assets", body, {"Content-Type": f"multipart/form-data; boundary={b}"}, "POST"))
    for _ in range(90):
        if op.get("done"):
            break
        time.sleep(2)
        op = json.loads(meshassets.call(meshassets.API + "/assets/v1/" + op["path"]))
    if "response" not in op:
        raise RuntimeError(f"{name}: {op}")
    return op["response"]["assetId"]


out = json.load(open(J)) if os.path.exists(J) else {}
for f in sorted(glob.glob(os.path.join(D, "*.mp3"))):
    name = os.path.basename(f)[:-4]
    if name in out and "--all" not in sys.argv:
        continue
    out[name] = upload(name, open(f, "rb").read(), sys.argv[1])
    print(name, out[name], flush=True)
    json.dump(out, open(J, "w"), indent=1)
