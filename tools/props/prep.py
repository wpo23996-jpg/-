import sys, glob, os
sys.path.insert(0, "/home/claude/work")
import numpy as np
from PIL import Image
import glb
names = {"double_stove": "stove", "soup_pot": "pot", "stone_oven": "oven", "meat_grinder": "grinder", "roast_chicken": "chicken", "freezer_door": "freezer", "iced_fish_crate": "fishcrate"}
os.makedirs("out", exist_ok=True); sheet = []
for f in sorted(glob.glob("/home/claude/meshy/*/*/*.glb")):
    key = [k for k in names if k in f][0]; nm = names[key]
    pos, uv, idx, img, j = glb.load(f)
    print(nm, "nodes", [{k: v for k, v in n.items() if k in ("matrix", "scale", "rotation", "translation")} for n in j["nodes"]], "ext", j.get("extensionsUsed"), img.size, flush=True)
    cells = 64
    for _ in range(8):
        p2, u2, i2 = glb.decimate(pos, uv, idx, cells)
        if len(i2) > 16000: cells = int(cells * 0.88)
        elif len(i2) < 11000: cells = int(cells * 1.1)
        else: break
    im2 = img.resize((1024, 1024), Image.LANCZOS)
    glb.save("out/prop_%s.glb" % nm, p2, u2, i2, im2, nm)
    print("  ", len(idx), "->", len(i2), "tris", len(p2), "verts", os.path.getsize("out/prop_%s.glb" % nm) // 1024, "KB", flush=True)
    a = glb.render(pos, uv, idx, img); b = glb.render(p2, u2, i2, im2)
    row = Image.new("RGB", (840, 420)); row.paste(a, (0, 0)); row.paste(b, (420, 0)); row.save("out/cmp_%s.jpg" % nm, quality=88)
