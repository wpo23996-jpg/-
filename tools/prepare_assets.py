#!/usr/bin/env python3
"""Turn the downloaded packs into small game-ready sprites under assets/dl/game/:
monster walk/die cycles (every 2nd frame, half size, cropped to a shared box),
tower/projectile/effect images, plus a monster line-up image for review."""
import os, re, shutil, sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DL = os.path.join(ROOT, "assets", "dl")
GAME = os.path.join(DL, "game")
PREV = os.path.join(ROOT, "preview")
PACKS = {"A": "monster-enemy-game-sprites-png_4/PNG", "B": "2d-monster-sprites-png-files/PNG"}
RX = re.compile(r"_(attack|die|hurt|idle|jump|run|walk)_(\d+)\.png$", re.I)


def main():
    os.makedirs(GAME, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    lineup = []
    for tag, rel in PACKS.items():
        for n in range(1, 11):
            d = os.path.join(DL, rel, str(n))
            if not os.path.isdir(d):
                continue
            anims = {}
            for f in sorted(os.listdir(d)):
                m = RX.search(f)
                if m:
                    anims.setdefault(m.group(1).lower(), []).append(os.path.join(d, f))
            walk = anims.get("walk") or anims.get("run") or anims.get("idle") or []
            die = anims.get("die") or []
            chosen = {"walk": walk[::2], "die": die[::2]}
            imgs = {k: [Image.open(p).convert("RGBA") for p in v] for k, v in chosen.items()}
            box = None
            for v in imgs.values():
                for im in v:
                    b = im.getbbox()
                    if b:
                        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
            if box is None:
                continue
            out = os.path.join(GAME, "mon", "%s%d" % (tag, n))
            os.makedirs(out, exist_ok=True)
            for k, v in imgs.items():
                for i, im in enumerate(v):
                    c = im.crop(box)
                    c = c.resize((max(1, c.width // 2), max(1, c.height // 2)), Image.LANCZOS)
                    c.save(os.path.join(out, "%s_%d.png" % (k, i)))
                    if k == "walk" and i == 0:
                        lineup.append(("%s%d" % (tag, n), c, ",".join(sorted(anims.keys()))))
    src = os.path.join(DL, "stone-tower-game-assets", "PNG")
    if os.path.isdir(src):
        os.makedirs(os.path.join(GAME, "tw"), exist_ok=True)
        for f in os.listdir(src):
            if f.lower().endswith(".png"):
                shutil.copy(os.path.join(src, f), os.path.join(GAME, "tw", f))
    for name in os.listdir(DL):
        p = os.path.join(DL, name)
        if os.path.isdir(p) and name != "game":
            shutil.rmtree(p, ignore_errors=True)
    if lineup:
        sheet = Image.new("RGB", (len(lineup) * 190, 250), (70, 110, 70))
        dr = ImageDraw.Draw(sheet)
        for i, (name, im, an) in enumerate(lineup):
            t = im.copy()
            t.thumbnail((180, 200))
            sheet.paste(t, (i * 190 + 5 + (180 - t.width) // 2, 210 - t.height), t)
            dr.text((i * 190 + 8, 214), "%s %dx%d" % (name, im.width, im.height), fill=(255, 255, 255))
            dr.text((i * 190 + 8, 230), an[:30], fill=(220, 240, 200))
        sheet.save(os.path.join(PREV, "lineup.jpg"), quality=85)
    print("prepared", len(lineup), "monsters")


if __name__ == "__main__":
    main()
    sys.exit(0)
