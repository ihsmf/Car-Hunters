"""Find and fix z-fighting (flicker / stripes) between parts in Workspace.

Two visible box faces flicker when they lie in the same plane, face the same way and overlap. For every visible block
Part (and flat MeshPart, smallest side < 0.5 stud) the 6 box faces are bucketed by (normal, plane offset); faces in a
bucket are tested pairwise for rectangle overlap. The fix lifts the smaller face's part along that face's normal by
LIFT studs (a decoration on a floor/wall moves off it), or hides an exact duplicate.

    python3 tools/zfight.py            report only
Used by studio.py pack: zfight.apply(xml) -> xml (idempotent: once lifted, the faces no longer coincide)."""
import math, re, sys
import xml.etree.ElementTree as ET
from collections import defaultdict

import studio

LIFT = 0.04
SKIP_NAMES = {"Collider", "FenceCollider", "RailCollider", "PocketCollider", "Zone", "MeshPivot"}


def prop(i, k):
    for c in i.find("Properties"):
        if c.get("name") == k:
            return c
    return None


def faces(i):
    """[(normal, d, centre, axisU, axisV, halfU, halfV, area)] of a box part, or [] if it is not a visible box."""
    cls = i.get("class")
    if cls not in ("Part", "MeshPart", "WedgePart", "TrussPart"):
        return []
    nm = prop(i, "Name")
    if nm is not None and nm.text in SKIP_NAMES:
        return []
    t = prop(i, "Transparency")
    if t is not None and float(t.text) >= 0.99:
        return []
    cf, sz = prop(i, "CFrame"), prop(i, "size")
    if cf is None or sz is None:
        return []
    if cls == "Part":
        sh = prop(i, "shape")
        if sh is not None and int(sh.text) != 1:
            return []
    s = [float(sz.find(k).text) for k in "XYZ"]
    if cls == "MeshPart" and min(s) >= 0.5:
        return []
    if cls == "WedgePart":
        return []
    p = [float(cf.find(k).text) for k in "XYZ"]
    R = [[float(cf.find(f"R{r}{c}").text) for c in range(3)] for r in range(3)]
    axes = [(R[0][c], R[1][c], R[2][c]) for c in range(3)]
    out = []
    for a in range(3):
        for sg in (-1, 1):
            n = tuple(sg * v for v in axes[a])
            c = tuple(p[k] + n[k] * s[a] / 2 for k in range(3))
            u, v = [b for b in range(3) if b != a]
            out.append((n, sum(n[k] * c[k] for k in range(3)), c, axes[u], axes[v], s[u] / 2, s[v] / 2, s[u] * s[v]))
    return out


def overlap(f, g):
    """Overlap area of two coplanar rectangles (approximated in f's frame by their projected extents)."""
    n, _, c1, u1, v1, hu1, hv1, _ = f
    _, _, c2, u2, v2, hu2, hv2, _ = g
    d = [c2[k] - c1[k] for k in range(3)]
    dot = lambda a, b: a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
    # g's half extent along f's u / v axes
    eu = abs(dot(u2, u1)) * hu2 + abs(dot(v2, u1)) * hv2
    ev = abs(dot(u2, v1)) * hu2 + abs(dot(v2, v1)) * hv2
    ou = min(hu1, dot(d, u1) + eu) - max(-hu1, dot(d, u1) - eu)
    ov = min(hv1, dot(d, v1) + ev) - max(-hv1, dot(d, v1) - ev)
    return max(0, ou) * max(0, ov)


def scan(tree):
    items = [i for i in tree.iter("Item")]
    buckets = defaultdict(list)
    for idx, i in enumerate(items):
        for f in faces(i):
            n = f[0]
            key = (round(n[0], 2), round(n[1], 2), round(n[2], 2), round(f[1] / 0.02))
            buckets[key].append((idx, f))
    pairs = []
    for key, lst in buckets.items():
        if len(lst) < 2 or len(lst) > 400:
            continue
        for a in range(len(lst)):
            for b in range(a + 1, len(lst)):
                (ia, fa), (ib, fb) = lst[a], lst[b]
                if ia == ib:
                    continue
                if abs(fa[1] - fb[1]) > 0.012:
                    continue
                ov = overlap(fa, fb)
                if ov > 0.05:
                    pairs.append((ia, fa, ib, fb, ov))
    return items, pairs


def lift(i, n, amount):
    cf = prop(i, "CFrame")
    for k, ax in zip("XYZ", n):
        e = cf.find(k)
        e.text = repr(float(e.text) + ax * amount)


def apply(x, report=False):
    ws = x.find('<Item class="Workspace"')
    we = studio.item_end(x, ws)
    tree = ET.fromstring(x[ws:we])
    total_fixed, total_hidden, first = 0, 0, None
    for rnd, amount in enumerate((LIFT, 0.03, 0.05, 0.07, 0.025, 0.09, 0.035, 0.11)):  # repeat until nothing coincides
        items, pairs = scan(tree)
        if first is None:
            first = len(pairs)
            if report:
                _report(items, pairs)
        if not pairs:
            break
        f, h = _fix(items, pairs, amount)
        total_fixed += f
        total_hidden += h
    items, pairs = scan(tree)
    print(f"zfight: {first} coplanar overlaps -> {len(pairs)} left, {total_fixed} parts moved, {total_hidden} duplicates hidden")
    return x[:ws] + ET.tostring(tree, encoding="unicode") + x[we:]


def _fix(items, pairs, amount):
    moved, hidden = set(), 0
    for ia, fa, ib, fb, ov in pairs:
        # the smaller face is the decoration: move its part along the shared normal (off the bigger surface)
        small, f = (ia, fa) if fa[7] <= fb[7] else (ib, fb)
        if small in moved:
            continue
        if abs(fa[7] - fb[7]) < 1e-3 and ov >= fa[7] * 0.98:  # exact duplicate face: hide the copy
            t = prop(items[small], "Transparency")
            if t is None:
                t = ET.SubElement(items[small].find("Properties"), "float", {"name": "Transparency"})
            t.text = "1"
            hidden += 1
        else:
            lift(items[small], f[0], amount)
        moved.add(small)
    return len(moved), hidden


def _report(items, pairs):
    if True:
        names = defaultdict(int)
        for ia, fa, ib, fb, ov in pairs:
            na, nb = prop(items[ia], "Name"), prop(items[ib], "Name")
            names[(na.text if na is not None else "?", nb.text if nb is not None else "?")] += 1
        for (a, b), k in sorted(names.items(), key=lambda kv: -kv[1])[:40]:
            print(f"{k:5d}  {a}  |  {b}")


if __name__ == "__main__":
    apply(open(studio.PLACE, encoding="utf-8").read(), report=True)
