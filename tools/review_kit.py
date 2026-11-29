#!/usr/bin/env python3
"""Summarise an unpacked art kit: folder tree with counts, plus contact sheets,
written to preview/ for review."""
import os, re, sys
from PIL import Image, ImageDraw

Image.MAX_IMAGE_PIXELS = None
SRC = sys.argv[1]
PREV = sys.argv[2]
os.makedirs(os.path.join(PREV, "sheets"), exist_ok=True)
lines = []
png_dirs = []
for d, subs, files in os.walk(SRC):
    subs.sort()
    files.sort()
    rel = os.path.relpath(d, SRC)
    exts = {}
    size = 0
    for f in files:
        e = os.path.splitext(f)[1].lower()
        exts[e] = exts.get(e, 0) + 1
        try:
            size += os.path.getsize(os.path.join(d, f))
        except OSError:
            pass
    if files:
        lines.append("%s | %s | %.1f MB | e.g. %s" % (rel, " ".join("%s:%d" % kv for kv in sorted(exts.items())), size / 1e6, files[0]))
    pngs = [f for f in files if f.lower().endswith((".png", ".jpg", ".jpeg"))]
    if pngs and not re.search(r"monster|sprites/PNG/\d|archer|stone-tower|magic-effects", rel):
        png_dirs.append((rel, d, pngs))
with open(os.path.join(PREV, "tree.txt"), "w") as f:
    f.write("\n".join(lines) + "\n")
print("dirs with files:", len(lines), "dirs with images:", len(png_dirs))


def seq_key(name):
    return re.sub(r"\d+", "#", name)


n = 0
for rel, d, pngs in png_dirs:
    if n >= 70:
        break
    # collapse frame sequences: keep the first frame of each numbered run
    seen = {}
    for p in pngs:
        seen.setdefault(seq_key(p), p)
    pick = list(seen.values())
    if len(pick) > 40:
        step = len(pick) / 40.0
        pick = [pick[int(i * step)] for i in range(40)]
    thumbs = []
    for p in pick:
        try:
            with Image.open(os.path.join(d, p)) as im:
                sz = im.size
                t = im.convert("RGBA")
                t.thumbnail((190, 150))
                thumbs.append((p, sz, t))
        except Exception:
            pass
    if not thumbs:
        continue
    cols = 8
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 200, rows * 190 + 26), (58, 66, 74))
    dr = ImageDraw.Draw(sheet)
    dr.text((8, 6), "%s  (%d images, %d shown)" % (rel, len(pngs), len(thumbs)), fill=(255, 230, 150))
    for i, (p, sz, t) in enumerate(thumbs):
        x, y = (i % cols) * 200 + 5, (i // cols) * 190 + 30
        sheet.paste(t, (x + (190 - t.width) // 2, y + (150 - t.height) // 2), t)
        dr.text((x, y + 152), p[:30], fill=(235, 235, 235))
        dr.text((x, y + 166), "%dx%d" % sz, fill=(170, 200, 170))
    sheet.save(os.path.join(PREV, "sheets", "%03d_%s.jpg" % (n, re.sub(r"[^A-Za-z0-9]+", "_", rel)[-60:])), quality=80)
    n += 1
print("sheets:", n)
