"""Brand audit contact sheets: the Creator Store thumbnail of the model each car really installs, labelled with
the car id, its game name and the asset id, ~20 cars per sheet - to look for real brand logos / badges by eye.
  python3 tools/car_sheet.py                      # docs/car_audit/sheet_NN.png (installed model per car)
  python3 tools/car_sheet.py --backups            # docs/car_audit/backups_NN.png (every candidate, installed first)
  python3 tools/car_sheet.py --only id,id         # just these cars
The installed id comes from tools/model_audit.luau on the built place (CarHunters.rbxl: the same install code the
server runs); without lune / the place it falls back to the first candidate. Thumbnails show the ORIGINAL asset:
plate and decal logos that CarStoreTool.StripBrand removes are still visible here, baked-in texture logos are not removed.
Thumbnails are cached in build/store_cars/thumbs (shared with tools/pick_store_cars.py).
"""
import argparse, os, re, shutil, subprocess, sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pick_store_cars as psc  # noqa: E402 - thumbnail download, fonts, Candidates parser

ROOT = psc.ROOT
OUT = os.path.join(ROOT, "docs", "car_audit")
THUMBS = os.path.join(ROOT, "build", "store_cars", "thumbs")
PLACE = os.path.join(ROOT, "CarHunters.rbxl")
TILE, LABEL, COLS, PER = 240, 46, 5, 20


def names():
    src = open(psc.CONFIG, encoding="utf-8").read()
    return dict(re.findall(r'id = "([a-z0-9_]+)", name = "([^"]+)", rarity', src))


def installed():
    """car id -> installed store asset id, from model_audit on the built place (None when it cannot run)."""
    lune = shutil.which("lune") or os.path.expanduser("~/.cargo/bin/lune")
    if not (os.path.exists(lune) and os.path.exists(PLACE)):
        return None
    r = subprocess.run([lune, "run", os.path.join(ROOT, "tools", "model_audit.luau"), PLACE], capture_output=True, text=True)
    return {m[0]: int(m[1]) for m in re.findall(r"^\[audit\] \w+\s+(\w+)\s+asset (\d+)", r.stdout, re.M)}


def tile(cid, game_name, aid, mark=None):
    im = Image.new("RGB", (TILE, TILE + LABEL), (255, 255, 255))
    p = os.path.join(THUMBS, f"{aid}.png")
    blank = True
    if os.path.exists(p):
        t = Image.open(p).convert("RGBA")
        bg = Image.new("RGBA", t.size, (235, 238, 242, 255))
        bg.alpha_composite(t)
        im.paste(bg.convert("RGB").resize((TILE, TILE)), (0, 0))
        blank = t.getchannel("A").getextrema()[1] == 0
    dr = ImageDraw.Draw(im)
    if blank:
        dr.text((60, TILE // 2), "(no thumbnail)", fill=(150, 0, 0), font=psc.font(14))
    dr.text((3, TILE + 2), cid, fill=(0, 0, 150), font=psc.font(15))
    dr.text((3, TILE + 22), f"{game_name}  {aid}", fill=(40, 40, 40), font=psc.font(12))
    if mark:
        dr.rectangle([0, 0, TILE - 1, 20], fill=(200, 20, 30))
        dr.text((4, 2), mark, fill=(255, 255, 255), font=psc.font(13))
    dr.rectangle([0, 0, TILE - 1, TILE + LABEL - 1], outline=(170, 170, 170), width=1)
    return im


def sheets(entries, prefix, cols=COLS, per=PER):
    os.makedirs(OUT, exist_ok=True)
    for old in os.listdir(OUT):
        if re.fullmatch(rf"{prefix}_\d+\.png", old):
            os.remove(os.path.join(OUT, old))
    paths = []
    for k in range(0, len(entries), per):
        chunk = entries[k : k + per]
        rows = (len(chunk) + cols - 1) // cols
        im = Image.new("RGB", (cols * (TILE + 4), rows * (TILE + LABEL + 4)), (200, 200, 200))
        for j, e in enumerate(chunk):
            im.paste(tile(*e), ((j % cols) * (TILE + 4), (j // cols) * (TILE + LABEL + 4)))
        p = os.path.join(OUT, f"{prefix}_{k // per + 1:02d}.png")
        im.save(p)
        paths.append(p)
        print("wrote", p)
    return paths


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="", help="comma separated car ids")
    ap.add_argument("--backups", action="store_true", help="every candidate of each car (backups_NN.png)")
    a = ap.parse_args()
    cand, game = psc.current(), names()
    cars = [cid for cid, _ in psc.cars()]
    only = set(filter(None, a.only.split(",")))
    if only:
        cars = [c for c in cars if c in only]
    inst = installed()
    if inst is None:
        print("! lune or CarHunters.rbxl missing: using the first candidate of each car")
        inst = {}
    pick = {c: inst.get(c) or (cand.get(c) or [0])[0] for c in cars}
    psc.thumbs(sorted({i for c in cars for i in (cand.get(c, []) if a.backups else [pick[c]])}), THUMBS)
    if a.backups:  # one car per row: its candidates in Candidates order
        entries = []
        for c in cars:
            ids = (cand.get(c, []) + [0, 0, 0])[:3]
            entries += [(c, game.get(c, "?"), i, "INSTALLED" if i == pick[c] else f"candidate {n + 1}") for n, i in enumerate(ids)]
        sheets(entries, "backups", cols=3, per=18)
    else:
        sheets([(c, game.get(c, "?"), pick[c], None) for c in cars], "sheet")


if __name__ == "__main__":
    sys.exit(main())
