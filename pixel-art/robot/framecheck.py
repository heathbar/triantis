"""Frame stability: for each animated enemy, the share of pixels that didn't
change between consecutive original frames (after the best whole-sprite
shift: robots bob, so most frames are the last one moved a pixel) but did
change (> 8 per channel) after the photo pass. python3 framecheck.py [root=out]"""
import glob, re, sys
from collections import defaultdict
import numpy as np
from PIL import Image

root = sys.argv[1] if len(sys.argv) > 1 else "out"
groups = defaultdict(list)
for f in sorted(glob.glob("orig/enemies/*.png")):
    m = re.match(r".*/([a-z]+-\d)([a-z])\.png", f)
    if m:
        groups[m.group(1)].append(f)
rows = []
for k, fs in groups.items():
    for a, b in zip(fs, fs[1:]):
        oa, ob = [np.array(Image.open(x).convert("RGBA")).astype(int) for x in (a, b)]
        na, nb = [np.array(Image.open(x.replace("orig", root, 1)).convert("RGBA")).astype(int) for x in (a, b)]
        best = None
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                sb, snb = (np.roll(np.roll(x, dy, 0), dx, 1) for x in (ob, nb))
                same = (oa == sb).all(-1) & (oa[..., 3] > 0)
                if best is None or same.sum() > best[0].sum():
                    best = (same, snb)
        same, nb = best
        if same.sum() == 0:
            continue
        frac = (np.abs(na[..., :3] - nb[..., :3]).max(-1)[same] > 8).mean()
        rows.append((frac, k, a[-6:-4], b[-6:-4], int(same.sum())))
for r in sorted(rows, reverse=True)[:12]:
    print("%-12s %s->%s  %5.1f%% of %d unmoved px" % (r[1], r[2], r[3], 100 * r[0], r[4]))
print("median %.1f%%" % (100 * np.median([r[0] for r in rows])))
