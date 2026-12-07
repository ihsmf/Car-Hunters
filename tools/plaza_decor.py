"""Player-base plaza decor (blender/plaza.py models): replaces the block-built cue shop kiosks, adds gym corners,
leaves the gym and its dumbbell untouched, turns the flat "BILLIARD CLUB" / bay number / bullet lettering into 3D Blender signs. Idempotent; used by studio.py pack.
Old parts are hidden (Transparency 1, SurfaceGuis disabled), colliders stay solid."""
import math, re
import xml.etree.ElementTree as ET
import hall, studio

KEEP = {"Collider", "Zone", "FenceCollider"}


def nm(i):
    for c in i.find("Properties"):
        if c.get("name") == "Name":
            return c.text
    return ""


def prop(i, k):
    for c in i.find("Properties"):
        if c.get("name") == k:
            return c
    return None


def pos(i):
    cf = prop(i, "CFrame")
    return [float(cf.find(k).text) for k in "XYZ"]


def hide(item):
    for d in item.iter("Item"):
        if d.get("class") in ("Part", "MeshPart", "WedgePart", "UnionOperation") and nm(d) not in KEEP:
            t = prop(d, "Transparency")
            if t is None:
                t = ET.SubElement(d.find("Properties"), "float", {"name": "Transparency"})
            t.text = "1"
        if d.get("class") in ("SurfaceGui", "BillboardGui", "Decal"):
            e = prop(d, "Enabled")
            if d.get("class") == "Decal":
                tt = prop(d, "Transparency") or ET.SubElement(d.find("Properties"), "float", {"name": "Transparency"})
                tt.text = "1"
            else:
                if e is None:
                    e = ET.SubElement(d.find("Properties"), "bool", {"name": "Enabled"})
                e.text = "false"


def child(parent, name):
    return next((c for c in parent.findall("Item") if nm(c) == name), None)


OLD_LAMPS = {"Enamel shade", "Lamp glass", "Fixture rod", "Fixture crossbar"}
CLUB_HIDE = {"Walkway rug border", "Walkway rug field", "Rug selvedge", "Woven diamond", "Diamond field"}


def club_layout():
    """club v2 (blender/club.py): [(mesh, (x, y, z), yaw, scale)] — yaw turns the model's +X towards a direction."""
    yaw = lambda dx, dz: math.atan2(-dz, dx)
    L = []
    for x in (-85, -51, -17, 17, 51, 85):  # coffered ceiling under the old beams (y 29.3)
        for z in (-11, 15, 41, 67):
            L.append(("ClubCoffer", (x, 29.3, z), 0.0, 1.0))
    for x in (-48, 0, 48):
        L.append(("ClubChandelier", (x, 27.3, 48), 0.0, 1.0))
    L.append(("ClubMarble", (0, 0.03, 48), 0.0, 1.0))
    for x in (-40, 40):
        L.append(("ClubStatue", (x, 0.03, 48), yaw(0, -1), 1.0))
    for side in (-1, 1):
        for z in (40, 58, 74):  # neon columns on the side walls
            L.append(("ClubColumn", (side * 100.6, 0, z), yaw(-side, 0), 1.0))
        for x in (24, 60, 94):  # and on the front wall either side of the entrance
            L.append(("ClubColumn", (side * x, 0, 79.4), yaw(0, -1), 1.0))
    for xb in (-73.1, -24.4, 24.4, 73.1):  # every base: rug under the table, billiard lamp over it, light arch at the gate
        L.append(("ClubBaseRug", (xb, 0.47, 5.0), 0.0, 1.0))
        L.append(("ClubPendant", (xb, 29.3, 0.0), 0.0, 1.0))
    return L


def apply(x):
    old = x.find('<Item class="Folder" referent="RBXPlaza0">')
    if old != -1:
        x = x[:old] + x[studio.item_end(x, old):]
    ws = x.find('<Item class="Workspace"')
    we = studio.item_end(x, ws)
    tree = ET.fromstring(x[ws:we])
    world = next(i for i in tree.iter("Item") if nm(i) == "World")
    hall.ref = iter(range(10 ** 7))
    deco = hall.I("Folder", "PlazaDecor")

    def place(mesh, at, yaw, scale=1.0):
        pv = hall.part(deco, (0.2, 0.2, 0.2), hall.cf(at[0], at[1], at[2], yaw), (255, 255, 255), transparency=1, name="MeshPivot")
        hall.tag(pv, mesh, scale if scale != 1 else None)

    def yaw_to(dx, dz):  # yaw so the model's +X points along (dx, dz)
        return math.atan2(-dz, dx)

    for b in [c for c in world.findall("Item") if re.fullmatch(r"Base\d", nm(c) or "")]:
        kiosk, pad, table, gym, shop = (child(b, n) for n in ("Kiosk", "ShopPad", "PoolTable", "Gym", "CueShop"))
        counter = next(i for i in kiosk.iter("Item") if nm(i) == "Countertop")
        cp = pos(counter)
        pc = pos(next(i for i in pad.iter("Item") if nm(i) == "Zone"))
        d = (pc[0] - cp[0], pc[2] - cp[2])
        L = math.hypot(*d)
        f = (d[0] / L, d[1] / L)
        place("PlazaCueShop", (cp[0] - f[0] * 1.6, 0.25, cp[2] - f[1] * 1.6), yaw_to(*f))
        # the sign's lettering: a SurfaceGui (UI.luau) on this invisible face, on the Right (+X = customer) side
        sx0, sz0 = cp[0] - f[0] * 1.6 - f[0] * 0.6, cp[2] - f[1] * 1.6 - f[1] * 0.6
        hall.part(deco, (0.05, 2.2, 11.2), hall.cf(sx0, 0.25 + 12.3, sz0, yaw_to(*f)), (255, 255, 255), transparency=1, name="ShopSignFace")
        # table capacity sign left of the table, facing the walkway; CapFace<n> carries the client's SurfaceGui
        felt = next(i for i in table.iter("Item") if nm(i) == "Felt")
        tp = pos(felt)
        sx, sz = tp[0] - 10.5, 8.0
        place("PlazaCapSign", (sx, 0.45, sz), yaw_to(0, 1))
        hall.part(deco, (7.2, 4.4, 0.1), hall.cf(sx, 6.45, sz + 0.5), (20, 100, 70), transparency=1, name="CapFace" + nm(b)[4:])
        hide(kiosk)
        if shop is not None:
            hide(shop)
    # the end of the long table (75 tables x 80 from z 80 -> z 6080): the sealed star gate with SOON (blender/mapend.py),
    # facing the hall, its steps up to the invisible end wall (z 6084)
    for mesh in ("MapEndGate", "MapEndPortal"):
        place(mesh, (0, 0, 6088), yaw_to(0, -1))
    club = child(world, "EmeraldClub")
    face_plaza = yaw_to(0, 1)  # the back wall faces +Z
    for i in list(club.iter("Item")):
        n, cls = nm(i), i.get("class")
        if cls != "Part":
            continue
        if n == "BILLIARD CLUB":
            p = pos(i)
            place("PlazaClubSign", (p[0], p[1], p[2] + 0.1), face_plaza, 1.0)
            hide(i)
        elif n in ("1", "2", "3", "4"):  # one bay number per base: the winged plaque up high; the small one -> gem
            p = pos(i)
            if p[1] > 15:
                place("PlazaBay" + n, (p[0], p[1], p[2] + 0.05), face_plaza, 1.45)
            else:
                place("PlazaGem", (p[0], p[1], p[2] + 0.05), face_plaza, 0.9)
            hide(i)
        elif n == "•":
            p = pos(i)
            place("PlazaGem", (p[0], p[1], p[2] + 0.05), face_plaza, 0.9)
            hide(i)
    for i in list(club.iter("Item")):  # club v2 lays marble over the walkway rugs
        if i.get("class") == "Part" and nm(i) in CLUB_HIDE:
            hide(i)
    arch = child(world, "PlazaArchitecture")  # the old base lamps: the ClubPendant replaces them (lights stay)
    for i in list(arch.iter("Item")) if arch is not None else []:
        if i.get("class") == "Part" and nm(i) in OLD_LAMPS:
            hide(i)
    for mesh, at, yw, sc in club_layout():
        place(mesh, at, yw, sc)
    for xb in (-73.1, -24.4, 24.4, 73.1):  # the base pendants: a soft warm light under each of the three shades
        for zs in (-6.2, 0.0, 6.2):
            lp = hall.part(deco, (0.3, 0.3, 0.3), hall.cf(xb, 14.2, zs), (255, 230, 170), transparency=1, name="PendantLight")
            hall.I("PointLight", "Light", lp, color=(255, 226, 170), range=13, brightness=0.9)
    for x0 in (-48, 0, 48):  # warm light under each chandelier + slow golden dust motes over the walkway
        lamp = hall.part(deco, (0.4, 0.4, 0.4), hall.cf(x0, 21.5, 48), (255, 220, 160), transparency=1, name="ChandelierLight")
        hall.I("PointLight", "Light", lamp, color=(255, 214, 160), range=46, brightness=1.1)
        dust = hall.part(deco, (60, 1, 30), hall.cf(x0, 24, 48), (255, 255, 255), transparency=1, name="DustMotes")
        hall.I("ParticleEmitter", "Dust", dust, preset="dust")
    new = hall.xml(deco).replace("RBXHall", "RBXPlazaD").replace('referent="RBXPlazaD0"', 'referent="RBXPlaza0"', 1)
    body = ET.tostring(tree, encoding="unicode")
    x = x[:ws] + body + x[we:]
    w = re.search(r'<Item class="Folder" referent="[^"]*"><Properties><string name="Name">World</string></Properties>', x)
    return x[:w.end()] + new + x[w.end():]
