# Level 1 as a tile board: draws the floor picture and prints the level entry (lane, blocks, build spots) from one grid.
import sys
from PIL import Image, ImageDraw, ImageFilter
COLS, ROWS, W, H = 16, 11, 1672, 941
CW = W / COLS; CH = 82.4; OY = (H - ROWS * CH) / 2
PATH = [(0, 3), (3, 3), (3, 6), (7, 6), (7, 2), (11, 2), (11, 8), (15, 8)]
BLOCKS = {"planter": [(0, 5), (1, 5), (5, 8), (6, 8), (7, 8), (13, 5), (14, 5), (2, 9)],
          "crate": [(0, 8), (1, 8), (0, 9), (9, 4), (9, 5), (13, 1)],
          "counter": [(5, 3), (5, 4), (13, 3), (14, 3), (9, 9), (10, 9)],
          "sacks": [(15, 6), (2, 1)]}
SPOTS = [(4, 5), (6, 3), (8, 3), (10, 3), (10, 7), (12, 7), (2, 4), (5, 7)]
CANNON = (13, 9)
def centre(c, r): return (c + 0.5) * CW, OY + (r + 0.5) * CH
cells = set()
for (a, b) in zip(PATH, PATH[1:]):
    (c0, r0), (c1, r1) = a, b
    for c in range(min(c0, c1), max(c0, c1) + 1):
        for r in range(min(r0, r1), max(r0, r1) + 1): cells.add((c, r))
S = 2
im = Image.new("RGB", (W * S, H * S), (150, 70, 60)); d = ImageDraw.Draw(im)
def tile(c, r, base, lip, low):
    x0, y0 = c * CW * S, (OY + r * CH) * S; x1, y1 = x0 + CW * S, y0 + CH * S; g = 3 * S
    d.rounded_rectangle([x0 + g, y0 + g, x1 - g, y1 - g], 12 * S, fill=low)
    d.rounded_rectangle([x0 + g, y0 + g, x1 - g - 3 * S, y1 - g - 4 * S], 12 * S, fill=lip)
    d.rounded_rectangle([x0 + g + 3 * S, y0 + g + 3 * S, x1 - g - 3 * S, y1 - g - 4 * S], 10 * S, fill=base)
# floor: two close warm tones; the trail: terracotta tiles with a dark rim
d.rectangle([0, 0, W * S, H * S], fill=(196, 128, 86))
for r in range(-1, ROWS + 1):
    for c in range(COLS):
        if (c, r) in cells: continue
        a = (c + r) % 2 == 0
        tile(c, r, (243, 200, 146) if a else (238, 190, 134), (250, 216, 170) if a else (246, 207, 158), (214, 160, 108))
for (c, r) in cells:
    x0, y0 = c * CW * S, (OY + r * CH) * S
    d.rectangle([x0 - 3 * S, y0 - 3 * S, x0 + CW * S + 3 * S, y0 + CH * S + 3 * S], fill=(104, 52, 44))
for (c, r) in cells:
    x0, y0 = c * CW * S, (OY + r * CH) * S
    d.rectangle([x0, y0, x0 + CW * S, y0 + CH * S], fill=(150, 78, 60))
for (c, r) in cells:
    a = (c + r) % 2 == 0
    tile(c, r, (206, 112, 80) if a else (198, 104, 74), (222, 134, 100) if a else (214, 126, 94), (160, 80, 60))
im = im.resize((W, H), Image.LANCZOS)
# soft shade toward the edges
v = Image.new("L", (W, H), 0); vd = ImageDraw.Draw(v); vd.rectangle([70, 50, W - 70, H - 50], fill=255); v = v.filter(ImageFilter.GaussianBlur(70))
dark = Image.new("RGB", (W, H), (120, 52, 60)); im = Image.composite(im, Image.blend(im, dark, 0.45), v)
im.save(sys.argv[1])
# lane through the cell centres with rounded corners
pts = [(-10.0, centre(*PATH[0])[1])] + [centre(*p) for p in PATH] + [(W + 10.0, centre(*PATH[-1])[1])]
def chaikin(p, cut):
    o = [p[0]]
    for i in range(1, len(p) - 1):
        a, b, c = p[i - 1], p[i], p[i + 1]
        def toward(u, w, dist):
            dx, dy = w[0] - u[0], w[1] - u[1]; L = max((dx * dx + dy * dy) ** 0.5, 1e-6); t = min(dist / L, 0.5)
            return (u[0] + dx * t, u[1] + dy * t)
        o.append(toward(b, a, cut)); o.append(toward(b, c, cut))
    o.append(p[-1]); return o
pts = chaikin(chaikin(pts, 34), 12)
v2 = lambda p: "Vector2(%d, %d)" % (round(p[0]), round(p[1]))
props = ['["prop_oven.glb", 160, 62, 1.40]', '["prop_pot.glb", 445, 50, 0.95]', '["prop_stove.glb", 790, 62, 1.60]', '["prop_pot.glb", 1062, 55, 1.00]', '["prop_grinder.glb", 1300, 66, 1.10]', '["prop_freezer.glb", 1560, 72, 1.20]']
for k, lst in BLOCKS.items():
    for (c, r) in lst:
        x, y = centre(c, r); props.append('["prop_%s.glb", %d, %d, 1.6, 0.45]' % (k, round(x), round(y)))
y_in = centre(*PATH[0])[1]; y_out = centre(*PATH[-1])[1]
props.append('["prop_mousehole.glb", -62, %d, 2.3, 0.45, 90.0]' % round(y_in))
out = []
out.append('\t{"map": "map_g1.png", "tint": Color(1.0, 0.95, 0.9), "air": "dust", "persp": 24.0, "unit": 1.5, "clean": true, "wall": [%d, %d, %d, %d], "fx": [["steam", 445, 5, 0], ["steam", 1062, 10, 0], ["steam", 725, 0, 0], ["glow", 160, 170, 230], ["glow", 790, 170, 250]], "hp": 2.0, "road": 1.2, "cannon": %s,' % (y_in - 62, y_in + 62, y_out - 62, y_out + 62, v2(centre(*CANNON))))
out.append('\t\t"props": [' + ", ".join(props) + '],')
out.append('\t\t"lanes": [[' + ", ".join(v2(p) for p in pts) + ']],')
out.append('\t\t"blocks": [Rect2(0, 0, 1672, %d)],' % round(OY + CH))
out.append('\t\t"demo": [' + ", ".join(v2(centre(*p)) for p in SPOTS) + ']},')
open(sys.argv[2], "w").write("\n".join(out))
