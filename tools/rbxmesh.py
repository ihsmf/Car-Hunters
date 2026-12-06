"""Roblox mesh (.mesh) reader: versions 1.00-7.00 (v6/v7 Draco COREMESH via DracoPy) -> (verts Nx3, uvs Nx2, faces Mx3).
Also downloads assets through Open Cloud asset delivery (tools/roblox_open_cloud.py request), cached on disk.
Used by tools/headlight_views.py."""
import gzip, io, os, re, struct, sys, urllib.request
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def asset_id(content):
    m = re.search(r"(\d{5,})", content or "")
    return int(m.group(1)) if m else None


def fetch(aid, cache):
    """raw bytes of asset `aid` (gunzipped), cached in `cache`/<aid>; None when it cannot be fetched"""
    os.makedirs(cache, exist_ok=True)
    path = os.path.join(cache, str(aid))
    if os.path.exists(path):
        data = open(path, "rb").read()
        return data or None
    import roblox_open_cloud as oc
    data = b""
    try:
        st, res = oc.request("GET", f"https://apis.roblox.com/asset-delivery-api/v1/assetId/{aid}")
        loc = res.get("location") if st == 200 else None
        if loc:
            data = urllib.request.urlopen(loc, timeout=60).read()
            if data[:2] == b"\x1f\x8b":
                data = gzip.decompress(data)
    except Exception as e:  # noqa: BLE001 - a failed download is just a missing mesh
        print("  ! asset", aid, e)
    open(path, "wb").write(data)
    return data or None


def _v1(text):
    lines = text.split("\n")
    scale = 0.5 if lines[0].strip() == "version 1.00" else 1.0
    nums = [float(x) for x in re.findall(r"-?[\d.]+(?:e-?\d+)?", lines[2])]
    verts, uvs = [], []
    for i in range(0, len(nums) - 8, 9):
        verts.append([nums[i] * scale, nums[i + 1] * scale, nums[i + 2] * scale])
        uvs.append([nums[i + 6], nums[i + 7]])
    n = len(verts) // 3 * 3
    faces = np.arange(n).reshape(-1, 3)
    return np.array(verts[:n], np.float32), np.array(uvs[:n], np.float32), faces


def _verts(buf, off, n, stride):
    raw = np.frombuffer(buf, np.uint8, n * stride, off).reshape(n, stride)
    f = raw[:, :32].copy().view(np.float32).reshape(n, 8)
    return f[:, 0:3], f[:, 6:8]


def _faces(buf, off, n):
    return np.frombuffer(buf, np.uint32, n * 3, off).reshape(n, 3).astype(np.int64)


def parse(data):
    head = data[:13].decode("latin1")
    if head.startswith("version 1."):
        return _v1(data.decode("latin1"))
    nl = data.index(b"\n")
    ver = data[8:nl].decode().strip()
    p = nl + 1
    if ver == "2.00":
        hs, vs, fs, nv, nf = struct.unpack_from("<HBBII", data, p)
        p += hs
        v, uv = _verts(data, p, nv, vs)
        p += nv * vs
        return v, uv, _faces(data, p, nf)
    if ver.startswith("3."):
        hs, vs, fs, ls, nl_, nv, nf = struct.unpack_from("<HBBHHII", data, p)
        p += hs
        v, uv = _verts(data, p, nv, vs)
        p += nv * vs
        f = _faces(data, p, nf)
        p += nf * 12
        if nl_ >= 2:
            lods = struct.unpack_from("<%dI" % nl_, data, p)
            f = f[lods[0]:lods[1]]
        return v, uv, f
    if ver.startswith("4.") or ver.startswith("5."):
        hs, lodt, nv, nf, nl_, nb = struct.unpack_from("<HHIIHH", data, p)
        p += hs
        v, uv = _verts(data, p, nv, 40)
        p += nv * 40
        if nb > 0:
            p += nv * 8
        f = _faces(data, p, nf)
        p += nf * 12
        if nl_ >= 2:
            lods = struct.unpack_from("<%dI" % nl_, data, p)
            f = f[lods[0]:lods[1]]
        return v, uv, f
    if ver.startswith("6.") or ver.startswith("7."):
        v = uv = f = None
        lods = None
        while p + 16 <= len(data):
            ctype = data[p:p + 8]
            cver, csize = struct.unpack_from("<II", data, p + 8)
            body = data[p + 16:p + 16 + csize]
            p += 16 + csize
            if ctype == b"COREMESH":
                if cver == 1:
                    nv = struct.unpack_from("<I", body, 0)[0]
                    v, uv = _verts(body, 4, nv, 40)
                    nf = struct.unpack_from("<I", body, 4 + nv * 40)[0]
                    f = _faces(body, 8 + nv * 40, nf)
                else:
                    import DracoPy
                    m = DracoPy.decode(bytes(body))
                    v = np.asarray(m.points, np.float32).reshape(-1, 3)
                    f = np.asarray(m.faces, np.int64).reshape(-1, 3)
                    t = getattr(m, "tex_coord", None)
                    uv = np.asarray(t, np.float32).reshape(-1, 2) if t is not None and len(t) else np.zeros((len(v), 2), np.float32)
            elif ctype == b"LODS\0\0\0\0" and cver == 1 and len(body) >= 7:
                n = struct.unpack_from("<I", body, 3)[0]
                lods = struct.unpack_from("<%dI" % n, body, 7)
        if f is not None and lods and len(lods) >= 2 and lods[1] > lods[0] and lods[1] <= len(f):
            f = f[lods[0]:lods[1]]
        return v, uv, f
    raise ValueError("unknown mesh version " + ver)


def load_mesh(aid, cache):
    data = fetch(aid, cache)
    if not data:
        return None
    try:
        v, uv, f = parse(data)
    except Exception as e:  # noqa: BLE001
        print("  ! mesh", aid, "parse:", e)
        return None
    if v is None or f is None or len(v) == 0 or len(f) == 0:
        return None
    f = f[(f < len(v)).all(axis=1)]
    return v, uv, f


def load_image(aid, cache):
    """path of a decodable image for texture asset `aid` (PNG/JPG/...), or None"""
    data = fetch(aid, cache)
    if not data:
        return None
    from PIL import Image
    out = os.path.join(cache, f"{aid}.png")
    if os.path.exists(out):
        return out
    try:
        im = Image.open(io.BytesIO(data))
        im.save(out)
        return out
    except Exception:  # noqa: BLE001 - not an image (a Decal/XML wrapper): no texture
        return None
