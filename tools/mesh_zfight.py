"""Find z-fighting INSIDE mesh modules: coplanar, overlapping triangles of different palette slots (they flicker in
game because they are one mesh; tools/zfight.py only separates whole parts).
    python3 tools/mesh_zfight.py [prefix ...]   -> per mesh: overlapping area in stud^2 per slot pair"""
import os, sys, math
from collections import defaultdict
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshdata
from shapely.geometry import Polygon

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "src", "shared", "Meshes")


def scan(src, eps_d=0.004, min_area=0.01):
    m = meshdata.parse(src)
    if not m:
        return {}
    v, t, c = m["verts"], m["tris"], m["colors"]
    P = lambda i: (v[3 * (i - 1)], v[3 * (i - 1) + 1], v[3 * (i - 1) + 2])
    planes = defaultdict(list)
    for f in range(len(c)):
        a, b, cc = P(t[3 * f]), P(t[3 * f + 1]), P(t[3 * f + 2])
        u = [b[k] - a[k] for k in range(3)]
        w = [cc[k] - a[k] for k in range(3)]
        n = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
        L = math.sqrt(sum(x * x for x in n))
        if L < 1e-9:
            continue
        n = tuple(x / L for x in n)
        # tools/meshassets.py uploads every mesh double-sided, so faces looking opposite ways fight too: one plane key
        for x in n:
            if abs(x) > 1e-6:
                if x < 0:
                    n = tuple(-y for y in n)
                break
        d = sum(n[k] * a[k] for k in range(3))
        key = (round(n[0], 2), round(n[1], 2), round(n[2], 2), round(d / eps_d))
        planes[key].append((f, a, b, cc, n))
    hits = defaultdict(float)
    for key, fs in planes.items():
        slots = {c[f] for f, *_ in fs}
        if len(slots) < 2:
            continue
        n = fs[0][4]
        ax = (1, 0, 0) if abs(n[0]) < 0.9 else (0, 1, 0)
        e1 = (n[1] * ax[2] - n[2] * ax[1], n[2] * ax[0] - n[0] * ax[2], n[0] * ax[1] - n[1] * ax[0])
        L = math.sqrt(sum(x * x for x in e1)); e1 = tuple(x / L for x in e1)
        e2 = (n[1] * e1[2] - n[2] * e1[1], n[2] * e1[0] - n[0] * e1[2], n[0] * e1[1] - n[1] * e1[0])
        proj = lambda p: (sum(p[k] * e1[k] for k in range(3)), sum(p[k] * e2[k] for k in range(3)))
        by = defaultdict(list)
        for f, a, b, cc, _ in fs:
            poly = Polygon([proj(a), proj(b), proj(cc)])
            if poly.is_valid and poly.area > 1e-6:
                by[c[f]].append(poly)
        ks = sorted(by)
        for i in range(len(ks)):
            for j in range(i + 1, len(ks)):
                for pa in by[ks[i]]:
                    for pb in by[ks[j]]:
                        if pa.bounds[0] > pb.bounds[2] or pb.bounds[0] > pa.bounds[2] or pa.bounds[1] > pb.bounds[3] or pb.bounds[1] > pa.bounds[3]:
                            continue
                        ar = pa.intersection(pb).area
                        if ar > 1e-4:
                            hits[(m["palette"][ks[i] - 1][0], m["palette"][ks[j] - 1][0])] += ar
    return {k: a for k, a in hits.items() if a >= min_area}


if __name__ == "__main__":
    pre = tuple(sys.argv[1:]) or ("Plaza", "Club")
    total = 0
    for f in sorted(os.listdir(D)):
        if f.endswith(".luau") and f.startswith(pre):
            h = scan(open(os.path.join(D, f), encoding="utf-8").read())
            if h:
                total += 1
                print(f[:-5], {f"{a}/{b}": round(x, 2) for (a, b), x in h.items()})
    print("meshes with internal z-fighting:", total)
