import json, struct, io, sys
import numpy as np
from PIL import Image
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def load(path):
    b = open(path, "rb").read()
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    off = 20 + n
    bn = struct.unpack_from("<I", b, off)[0]
    bin_ = memoryview(b)[off + 8: off + 8 + bn]
    def acc(i):
        a = j["accessors"][i]; bv = j["bufferViews"][a["bufferView"]]
        dt = CT[a["componentType"]]; nc = NC[a["type"]]
        st = bv.get("byteStride", 0); o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        if st and st != np.dtype(dt).itemsize * nc:
            raw = np.frombuffer(bin_, np.uint8, st * a["count"], o).reshape(a["count"], st)
            arr = raw[:, :np.dtype(dt).itemsize * nc].copy().view(dt).reshape(a["count"], nc)
        else:
            arr = np.frombuffer(bin_, dt, a["count"] * nc, o).reshape(a["count"], nc)
        if a.get("normalized"):
            arr = arr.astype(np.float32) / np.iinfo(dt).max
        return arr
    P = []; U = []; I = []; base = 0
    for m in j["meshes"]:
        for p in m["primitives"]:
            pos = acc(p["attributes"]["POSITION"]).astype(np.float32)
            uv = acc(p["attributes"]["TEXCOORD_0"]).astype(np.float32)
            idx = acc(p["indices"]).astype(np.int64).reshape(-1, 3) if "indices" in p else np.arange(len(pos)).reshape(-1, 3)
            P.append(pos); U.append(uv); I.append(idx + base); base += len(pos)
    mat = j["materials"][0]
    ti = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    im = j["images"][j["textures"][ti]["source"]]
    bv = j["bufferViews"][im["bufferView"]]
    img = Image.open(io.BytesIO(bytes(bin_[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]))).convert("RGB")
    return np.concatenate(P), np.concatenate(U), np.concatenate(I), img, j

def save(path, pos, uv, idx, img, name):
    # one mesh, one material, base colour only; normals are rebuilt on import
    fn = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
    # points that share a position (split only for the texture) share one normal, so outlines stay closed
    _, pid = np.unique(np.round(pos, 5), axis=0, return_inverse=True)
    pid = pid.reshape(-1)
    acc_n = np.zeros((pid.max() + 1, 3))
    for k in range(3):
        np.add.at(acc_n, pid[idx[:, k]], fn)
    nor = acc_n[pid].astype(np.float32)
    nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)
    buf = io.BytesIO(); img.save(buf, "JPEG", quality=90); jb = buf.getvalue()
    it = np.uint16 if len(pos) < 65536 else np.uint32
    chunks = [pos.astype(np.float32).tobytes(), nor.astype(np.float32).tobytes(), uv.astype(np.float32).tobytes(), idx.astype(it).tobytes(), jb]
    views = []; o = 0; out = b""
    for c in chunks:
        pad = (-len(out)) % 4; out += b"\0" * pad
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(c)}); out += c
    out += b"\0" * ((-len(out)) % 4)
    views[0]["target"] = views[1]["target"] = views[2]["target"] = 34962; views[3]["target"] = 34963
    j = {"asset": {"version": "2.0", "generator": "kitchen-defense prop prep"}, "scene": 0, "scenes": [{"nodes": [0]}],
         "nodes": [{"mesh": 0, "name": name}],
         "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
         "materials": [{"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 1.0}}],
         "textures": [{"source": 0, "sampler": 0}], "samplers": [{"magFilter": 9729, "minFilter": 9987}],
         "images": [{"bufferView": 4, "mimeType": "image/jpeg"}],
         "accessors": [
             {"bufferView": 0, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": pos.min(0).tolist(), "max": pos.max(0).tolist()},
             {"bufferView": 1, "componentType": 5126, "count": len(pos), "type": "VEC3"},
             {"bufferView": 2, "componentType": 5126, "count": len(pos), "type": "VEC2"},
             {"bufferView": 3, "componentType": 5123 if it == np.uint16 else 5125, "count": idx.size, "type": "SCALAR"}],
         "bufferViews": views, "buffers": [{"byteLength": len(out)}]}
    js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * ((-len(js)) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(out)))
        f.write(struct.pack("<I4s", len(js), b"JSON")); f.write(js)
        f.write(struct.pack("<I4s", len(out), b"BIN\0")); f.write(out)

def decimate(pos, uv, idx, cells, ubn=24):
    # vertex clustering: one point per grid cell, split again where the cell holds more than one texture island
    lo = pos.min(0); span = (pos.max(0) - lo).max()
    g = np.minimum((pos - lo) / span * cells, cells - 1e-3).astype(np.int64)
    cell = (g[:, 0] * 4096 + g[:, 1]) * 4096 + g[:, 2]
    ub = np.floor(np.clip(uv, 0, 0.9999) * ubn).astype(np.int64)
    key = cell * 1048576 + ub[:, 0] * 1024 + ub[:, 1]
    _, inv_c, cnt_c = np.unique(cell, return_inverse=True, return_counts=True)
    cpos = np.zeros((len(cnt_c), 3)); 
    for k in range(3): cpos[:, k] = np.bincount(inv_c, pos[:, k]) / cnt_c
    uk, first, inv, cnt = np.unique(key, return_index=True, return_inverse=True, return_counts=True)
    npos = cpos[inv_c[first]].astype(np.float32)
    nuv = np.stack([np.bincount(inv, uv[:, 0]) / cnt, np.bincount(inv, uv[:, 1]) / cnt], 1).astype(np.float32)
    t = inv[idx]; tc = inv_c[idx]
    keep = (tc[:, 0] != tc[:, 1]) & (tc[:, 1] != tc[:, 2]) & (tc[:, 0] != tc[:, 2])
    t = t[keep]; tc = tc[keep]
    # drop duplicate faces (same three cells), keeping the first
    # keep a face and its mirror twin apart (thin leaves have both), so no side is left open
    r = np.argmin(tc, 1); ar = np.arange(len(tc))
    s = np.stack([tc[ar, r], tc[ar, (r + 1) % 3], tc[ar, (r + 2) % 3]], 1)
    _, fi = np.unique(s[:, 0] * (1 << 42) + s[:, 1] * (1 << 21) + s[:, 2], return_index=True)
    t = t[np.sort(fi)]
    used, t2 = np.unique(t, return_inverse=True)
    return npos[used], nuv[used], t2.reshape(-1, 3)

def render(pos, uv, idx, img, size=420, yaw=0.0):
    # quick software picture from the game's camera pitch, colours straight from the texture, for a look only
    tex = np.asarray(img.resize((1024, 1024)))
    # sample points on faces
    rng = np.random.default_rng(1)
    area = np.linalg.norm(np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]]), axis=1)
    n = 900000
    f = rng.choice(len(idx), n, p=area / area.sum())
    r1 = np.sqrt(rng.random(n)); r2 = rng.random(n)
    w = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1)
    P = (pos[idx[f]] * w[:, :, None]).sum(1); UV = (uv[idx[f]] * w[:, :, None]).sum(1)
    c = tex[np.clip(((UV[:, 1] % 1.0) * 1024).astype(int), 0, 1023), np.clip(((UV[:, 0] % 1.0) * 1024).astype(int), 0, 1023)]
    cy, sy = np.cos(yaw), np.sin(yaw)
    x = P[:, 0] * cy + P[:, 2] * sy; z = -P[:, 0] * sy + P[:, 2] * cy; y = P[:, 1]
    a = np.radians(52); sx = x; sy2 = y * np.cos(a) - z * np.sin(a); depth = y * np.sin(a) + z * np.cos(a)
    sc = size * 0.42; px = (sx * sc + size / 2).astype(int); py = (size / 2 - sy2 * sc).astype(int)
    ok = (px >= 0) & (px < size) & (py >= 0) & (py < size)
    o = np.argsort(depth[ok]); out = np.full((size, size, 3), 235, np.uint8)
    out[py[ok][o], px[ok][o]] = c[ok][o]
    return Image.fromarray(out)
