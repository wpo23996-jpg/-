#!/usr/bin/env python3
"""Download CC0 scanned assets from Poly Haven into assets/dl/ (not committed).

Picks a sky, two ground materials (dry site soil, fresh dark soil) and a few
props. Every step is best-effort: the game falls back to plain colours when a
file is missing. Writes assets/dl/manifest.json and a human-readable log.
"""
import json, os, sys, urllib.request

API = "https://api.polyhaven.com"
UA = {"User-Agent": "DozerSim-preview/0.1"}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "dl")
LOG = []


def log(*a):
    s = " ".join(str(x) for x in a)
    LOG.append(s)
    print(s, flush=True)


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def download(url, dest):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300) as r, open(dest, "wb") as f:
        while True:
            b = r.read(1 << 16)
            if not b:
                break
            f.write(b)
    return os.path.getsize(dest)


def words(meta, aid):
    w = [aid.lower(), str(meta.get("name", "")).lower()]
    w += [str(x).lower() for x in meta.get("categories", [])]
    w += [str(x).lower() for x in meta.get("tags", [])]
    return " ".join(w)


def pick(assets, preferred, must_any, avoid=()):
    for p in preferred:
        if p in assets:
            return p
    best = None
    for aid, meta in sorted(assets.items(), key=lambda kv: -int(kv[1].get("download_count", 0) or 0)):
        w = words(meta, aid)
        if any(m in w for m in must_any) and not any(a in w for a in avoid):
            best = aid
            break
    return best


def find_map(files, names):
    for k, v in files.items():
        if k.lower() in names:
            return v
    return None


def res_url(entry, fmts, sizes):
    for s in sizes:
        if s in entry:
            for f in fmts:
                if f in entry[s]:
                    return entry[s][f]["url"]
    return None


def fetch_ground(assets, slot, preferred, must_any, avoid):
    aid = pick(assets, preferred, must_any, avoid)
    if not aid:
        log("ground", slot, ": nothing suitable found")
        return None
    files = get_json(API + "/files/" + aid)
    got = []
    for label, names in (("diff", ("diffuse", "diff", "albedo", "col")), ("nor", ("nor_gl",)), ("rough", ("rough", "roughness"))):
        entry = find_map(files, names)
        url = res_url(entry, ("jpg",), ("2k", "1k", "4k")) if entry else None
        if url:
            n = download(url, os.path.join(OUT, "ground_%s_%s.jpg" % (slot, label)))
            got.append("%s(%dKB)" % (label, n // 1024))
    log("ground", slot, "=", aid, "maps:", ", ".join(got), "| available keys:", ",".join(files.keys()))
    return aid


def fetch_sky(assets):
    # A sky that still has its real landscape, so the horizon shows hills and trees.
    preferred = ["kloofendal_48d_partly_cloudy", "kloofendal_43d_clear", "syferfontein_1d_clear", "kloofendal_38d_partly_cloudy", "kloofendal_48d_partly_cloudy_puresky"]
    aid = pick(assets, preferred, ("field", "meadow", "rural"), ("puresky", "night", "indoor", "studio", "sunset", "sunrise", "snow", "urban", "overcast"))
    if not aid:
        log("sky: nothing suitable found")
        return None
    files = get_json(API + "/files/" + aid)
    entry = files.get("hdri")
    url = res_url(entry, ("hdr",), ("4k", "2k")) if entry else None
    if not url:
        log("sky", aid, ": no hdr url, keys:", ",".join(files.keys()))
        return None
    dest = os.path.join(OUT, "sky.hdr")
    n = download(url, dest)
    log("sky =", aid, "(%d MB)" % (n >> 20))
    return aid


def sun_direction(path):
    """Brightest point of the panorama as a world direction (Godot: u=0.5 faces -Z)."""
    import math
    import cv2
    img = cv2.imread(path, cv2.IMREAD_ANYDEPTH | cv2.IMREAD_COLOR)
    small = cv2.resize(img, (512, 256), interpolation=cv2.INTER_AREA)
    lum = small.sum(axis=2)
    lum = cv2.GaussianBlur(lum, (0, 0), 2.0)
    _, mx, _, loc = cv2.minMaxLoc(lum)
    u = (loc[0] + 0.5) / 512.0
    v = (loc[1] + 0.5) / 256.0
    el = (0.5 - v) * math.pi
    az = (u - 0.5) * 2.0 * math.pi
    d = [math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)]
    log("sun: u=%.3f v=%.3f elevation=%.1f deg peak=%.0f" % (u, v, math.degrees(el), mx))
    return d


def fetch_model(aid, kind, manifest):
    files = get_json(API + "/files/" + aid)
    entry = files.get("gltf")
    if not entry:
        log("model", aid, ": no gltf, keys:", ",".join(files.keys()))
        return
    node = None
    for s in ("1k", "2k"):
        if s in entry and "gltf" in entry[s]:
            node = entry[s]["gltf"]
            break
    if not node:
        log("model", aid, ": no 1k/2k gltf")
        return
    base = os.path.join(OUT, "models", aid)
    name = os.path.basename(node["url"].split("?")[0])
    total = download(node["url"], os.path.join(base, name))
    for rel, inc in (node.get("include") or {}).items():
        total += download(inc["url"], os.path.join(base, rel))
    manifest["models"].append({"id": aid, "kind": kind, "path": "res://assets/dl/models/%s/%s" % (aid, name)})
    log("model", kind, "=", aid, "(%d MB)" % (total >> 20))


def main():
    os.makedirs(OUT, exist_ok=True)
    manifest = {"models": []}
    try:
        tex = get_json(API + "/assets?t=textures")
        log("textures listed:", len(tex))
        manifest["ground_a"] = fetch_ground(
            tex, "a",
            ["dry_ground_01", "dirt_aerial_02", "aerial_ground_rock", "sandy_gravel_02", "dirt", "dry_mud_field_001", "gravelly_sand", "rocky_trail_02"],
            ("dirt", "soil", "gravel"), ("brick", "wall", "tile", "wood", "snow", "leaves", "grass", "moss", "plaster", "concrete", "roof"))
        manifest["ground_b"] = fetch_ground(
            tex, "b",
            ["brown_mud_03", "brown_mud_02", "brown_mud", "mud_forest", "wet_mud", "red_mud_stones", "brown_mud_dry"],
            ("mud",), ("brick", "wall", "tile", "wood", "snow", "leaves", "plaster", "cracked"))
        manifest["ground_c"] = fetch_ground(
            tex, "c",
            ["aerial_grass_rock", "grass_path_2", "leafy_grass", "forrest_ground_01", "brown_mud_leaves_01"],
            ("grass",), ("brick", "wall", "tile", "wood", "snow", "plaster", "roof", "artificial", "fabric"))
    except Exception as e:  # noqa
        log("textures failed:", repr(e))
    try:
        hd = get_json(API + "/assets?t=hdris")
        log("hdris listed:", len(hd))
        manifest["sky"] = fetch_sky(hd)
        try:
            manifest["sun_dir"] = sun_direction(os.path.join(OUT, "sky.hdr"))
        except Exception as e:  # noqa
            log("sun direction failed:", repr(e))
    except Exception as e:  # noqa
        log("sky failed:", repr(e))
    try:
        mods = get_json(API + "/assets?t=models")
        log("models listed:", len(mods))
        vehicles = [a for a, m in mods.items() if any(k in words(m, a) for k in ("bulldozer", "excavator", "tractor", "digger", "vehicle", "truck", "machinery"))]
        log("vehicle-like models on Poly Haven:", ", ".join(sorted(vehicles)) or "none")
        manifest["vehicle_like"] = sorted(vehicles)
        plants = sorted(a for a, m in mods.items() if any(k in words(m, a) for k in ("tree", "shrub", "bush", "grass", "plant")))
        log("plant-like models:", ", ".join(plants))
        wanted = (("rock", ("boulder",), 2, ("moss", "wall", "cliff")),
                  ("tree", ("tree",), 3, ("stump", "trunk", "branch", "bark", "log", "dead", "christmas", "root", "potted", "pot", "street", "bonsai", "palm")),
                  ("shrub", ("shrub", "bush"), 2, ("potted", "pot", "rose", "flower")),
                  ("grass", ("grass",), 2, ("mower", "potted", "pot")),
                  ("fence", ("chainlink", "fence"), 1, ("gate",)),
                  ("clutter", ("barrel", "oil drum"), 1, ("wine", "wood")),
                  ("clutter", ("pallet", "crate"), 1, ()),
                  ("clutter", ("traffic cone", "traffic_cone", "road cone", "concrete barrier", "jersey"), 2, ()))
        for kind, keys, limit, avoid in wanted:
            n = 0
            for aid, meta in sorted(mods.items(), key=lambda kv: -int(kv[1].get("download_count", 0) or 0)):
                w = words(meta, aid)
                if any(k in w for k in keys) and not any(a in w for a in avoid):
                    try:
                        fetch_model(aid, kind, manifest)
                        n += 1
                    except Exception as e:  # noqa
                        log("model", aid, "failed:", repr(e))
                    if n >= limit:
                        break
    except Exception as e:  # noqa
        log("models failed:", repr(e))
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    with open(os.path.join(OUT, "fetch_log.txt"), "w") as f:
        f.write("\n".join(LOG) + "\n")


if __name__ == "__main__":
    main()
    sys.exit(0)
