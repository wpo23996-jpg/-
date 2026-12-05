# Level 1 as a tile board: draws the floor picture and prints the level entry (lane, blocks, build spots) from one grid.
import sys
from PIL import Image, ImageDraw, ImageFilter
COLS, ROWS, W, H = 16, 11, 1672, 941
CW = W / COLS; CH = 82.4; OY = (H - ROWS * CH) / 2
PATH = [(0, 3), (3, 3), (3, 6), (7, 6), (7, 2), (11, 2), (11, 8), (15, 8)]
BLOCKS = {"planter": [(0, 5), (1, 5), (0, 6), (1, 6), (0, 7), (4, 8), (5, 8), (6, 8), (4, 9), (5, 9), (6, 9), (13, 5), (14, 5), (15, 5), (14, 6), (15, 6)],
          "crate": [(5, 3), (5, 4), (6, 4), (9, 4), (9, 5), (10, 5), (13, 2), (14, 2), (14, 3)],
          "counter": [(8, 8), (9, 8), (9, 9)]}
SPOTS = [(4, 5), (6, 3), (8, 3), (10, 3), (10, 7), (12, 7), (2, 4), (5, 7)]
CANNON = (13, 9)
def centre(c, r): return (c + 0.5) * CW, OY + (r + 0.5) * CH
cells = set()
for (a, b) in zip(PATH, PATH[1:]):
    (c0, r0), (c1, r1) = a, b
    for c in range(min(c0, c1), max(c0, c1) + 1):
        for r in range(min(r0, r1), max(r0, r1) + 1): cells.add((c, r))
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
# Floor after the approved target picture: saturated purple with a soft checker, and a golden trail with round corners and a dark edge.
SQ = CW / CH
im = Image.new("RGB", (W, int(H * SQ)), (104, 52, 160)); d = ImageDraw.Draw(im)
for r in range(-1, ROWS + 1):
    for c in range(COLS):
        a = (c + r) % 2 == 0
        d.rectangle([c * CW, (OY + r * CH) * SQ, (c + 1) * CW, (OY + (r + 1) * CH) * SQ], fill=(124, 64, 182) if a else (110, 54, 166))
big = im.resize((im.size[0] * 2, im.size[1] * 2)); d = ImageDraw.Draw(big)
P2 = [(x * 2, y * SQ * 2) for (x, y) in pts]
for wd, col in ((CW * 0.92 * 2 + 20, (40, 18, 52)), (CW * 0.92 * 2, (226, 150, 38)), (CW * 0.92 * 2 - 14, (250, 190, 60))):
    d.line(P2, fill=col, width=int(wd), joint="curve")
    for (x, y) in P2[1:-1]:
        d.ellipse([x - wd / 2, y - wd / 2, x + wd / 2, y + wd / 2], fill=col)
im = big.resize((W, H), Image.LANCZOS)
im.save(sys.argv[1])
props = ['["prop_oven.glb", 160, 62, 1.40]', '["prop_pot.glb", 445, 50, 0.95]', '["prop_stove.glb", 790, 62, 1.60]', '["prop_pot.glb", 1062, 55, 1.00]', '["prop_grinder.glb", 1300, 66, 1.10]', '["prop_freezer.glb", 1560, 72, 1.20]']
for k, lst in BLOCKS.items():
    for (c, r) in lst:
        x, y = centre(c, r); props.append('["prop_%s.glb", %d, %d, 1.6, 0.45]' % (k, round(x), round(y)))
y_in = centre(*PATH[0])[1]; y_out = centre(*PATH[-1])[1]
props.append('["prop_mousehole.glb", -62, %d, 2.3, 0.45, 90.0]' % round(y_in))
out = []
out.append('\t{"map": "map_g1.png", "tint": Color(1.0, 0.95, 0.9), "air": "dust", "persp": 24.0, "unit": 1.75, "comic": true, "wall": [%d, %d, %d, %d], "fx": [["steam", 445, 5, 0], ["steam", 1062, 10, 0], ["steam", 725, 0, 0], ["glow", 160, 170, 230], ["glow", 790, 170, 250]], "hp": 2.0, "road": 1.2, "cannon": %s,' % (y_in - 62, y_in + 62, y_out - 62, y_out + 62, v2(centre(*CANNON))))
out.append('\t\t"props": [' + ", ".join(props) + '],')
out.append('\t\t"lanes": [[' + ", ".join(v2(p) for p in pts) + ']],')
out.append('\t\t"blocks": [Rect2(0, 0, 1672, %d)],' % round(OY + CH))
out.append('\t\t"demo": [' + ", ".join(v2(centre(*p)) for p in SPOTS) + ']},')
open(sys.argv[2], "w").write("\n".join(out))
