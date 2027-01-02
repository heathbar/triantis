"""So the walls stand in the grass instead of ending in a cut edge. The last
two carry a flower and are picked less often by game/braid/braid_block.gd.
Colours are sampled from the ground, so they need no grade of their own.

python3 tufts_hd.py
"""
import os
import numpy as np
from PIL import Image

import grass_tufts as gt

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
W, H, COUNT = 16, 12, 10
FLOWERS = {8: "#f3ecd2", 9: "#f0cf62"}


def tuft(k):
    rng = np.random.default_rng(900 + k)
    img = np.zeros((H, W, 4), np.uint8)
    x, y = W // 2, H - 1
    tall = k % 3 == 0
    gt._clump(img, x, y, rng, -0.04)
    tips = []
    n = int(rng.integers(4, 7)) if tall else int(rng.integers(6, 9))
    for b in range(n):
        h = int(rng.integers(5, 10)) if tall else int(rng.integers(3, 7))
        side = (b / max(n - 1, 1) - 0.5) * 2
        root = x + int(round(side * (2.2 if tall else 3.4)))
        lean = side * (0.35 if tall else 0.6) + rng.uniform(-0.2, 0.2)
        tip = gt._blade(img, root, y - int(rng.integers(0, 2)), h, lean, -0.06 * side + rng.uniform(-0.1, 0.1), rng)
        if tip:
            tips.append(tip)
    if k in FLOWERS:
        for fx, fy in sorted(tips, key=lambda t: t[1])[:2]:
            img[fy, fx, :3] = gt._rgb(FLOWERS[k])
            img[fy, fx, 3] = 255
    return img


def main():
    sheet = np.concatenate([tuft(k) for k in range(COUNT)], 1)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, "tuft-1.png"))
    os.makedirs(PREV, exist_ok=True)
    ground = Image.open(os.path.join(HERE, "..", "..", "assets", "meadow", "environment", "background-1.png"))
    back = ground.convert("RGBA").crop((300, 200, 300 + sheet.shape[1] + 8, 200 + H + 10))
    back.alpha_composite(Image.fromarray(sheet, "RGBA"), (4, 5))
    back.resize((back.width * 8, back.height * 8), Image.NEAREST).save(os.path.join(PREV, "hd_tufts.png"))
    print("drew tuft-1")


if __name__ == "__main__":
    main()
