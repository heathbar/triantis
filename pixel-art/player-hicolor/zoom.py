import sys
from PIL import Image
from shaderport import swap
names = sys.argv[1].split(","); S = int(sys.argv[2]) if len(sys.argv) > 2 else 10
cols = [None, None, (0.2,0.45,1.0), (1.0,0.85,0.15), (0.95,0.95,0.95), (0.95,0.35,0.3)]
tiles = []
for n in names:
    o = Image.open(f"orig/{n}.png").convert("RGBA"); a = Image.open(f"out/{n}.png").convert("RGBA")
    row = [o, a] + [swap(a, c) for c in cols[2:]]
    tiles.append(row)
cw = max(t.width for r in tiles for t in r)*S + 10; ch = max(t.height for r in tiles for t in r)*S + 10
sheet = Image.new("RGBA", (cw*6, ch*len(tiles)), (70,74,84,255))
for ri, r in enumerate(tiles):
    for ci, t in enumerate(r):
        sheet.alpha_composite(t.resize((t.width*S, t.height*S), Image.NEAREST), (ci*cw, ri*ch))
sheet.save("previews/zoom.png")
