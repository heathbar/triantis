"""Contact sheets: python3 sheet.py out.png scale root1 [root2 ...] -- glob..."""
import glob, os, sys
from PIL import Image
def sheet(groups, out, scale=4, W=1800, bg=(98, 70, 44, 255)):
    rows = []
    for files in groups:
        ims = [Image.open(f).convert("RGBA") for f in files]
        rows.append(ims)
    x = y = 4; rowh = 0; pos = []
    for ims in rows:
        x = 4
        for im in ims:
            w, h = im.size[0] * scale, im.size[1] * scale
            if x + w > W: x = 4; y += rowh + 6; rowh = 0
            pos.append((im, x, y)); x += w + 6; rowh = max(rowh, h)
        y += rowh + 14; rowh = 0
    s = Image.new("RGBA", (W, y), bg)
    for im, x, yy in pos:
        s.alpha_composite(im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST), (x, yy))
    s.save(out)
if __name__ == "__main__":
    out, scale = sys.argv[1], int(sys.argv[2])
    i = sys.argv.index("--")
    roots, pats = sys.argv[3:i], sys.argv[i + 1:]
    groups = [[f for p in pats for f in sorted(glob.glob(os.path.join(r, p)))] for r in roots]
    sheet(groups, out, scale)
