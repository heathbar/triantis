"""The charger's warning strip: the lane it shows while winding up
(scripts/enemyai/charger.gd). Shared by every act, so not graded.

  charger_chevron.png   a glowing red arrow head pointing right (+x):
                        pale-hot core, red body, deep red fringe fading
                        out; several scroll down the lane

    python3 pixel-art/charger-lane/charger_lane.py

Writes into assets/misc/, zoomed previews into previews/.
"""
import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "misc")
PREV = os.path.join(HERE, "previews")


def _hex(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)


CORE = _hex("#fff0e4")
HOT = _hex("#ff8a6a")
BODY = _hex("#f03a26")
FRINGE = _hex("#a01010")


def chevron():
    w, h = 12, 17
    img = np.zeros((h, w, 4), np.uint8)
    tip = (8.5, h / 2)
    arms = [(2.5, 1.8), (2.5, h - 1.8)]

    def seg_dist(px, py, a, b):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
        return math.hypot(px - ax - t * dx, py - ay - t * dy)

    for y in range(h):
        for x in range(w):
            acc = np.zeros(4)
            for sy in range(4):
                for sx in range(4):
                    px, py = x + (sx + 0.5) / 4, y + (sy + 0.5) / 4
                    d = min(seg_dist(px, py, tip, a) for a in arms)
                    if d < 0.7:
                        c, a = CORE, 1.0
                    elif d < 1.3:
                        c, a = HOT, 1.0
                    elif d < 1.9:
                        c, a = BODY, 1.0
                    elif d < 3.4:
                        k = 1 - (d - 1.9) / 1.5
                        c, a = FRINGE, 0.85 * k * k
                    else:
                        continue
                    acc[:3] += c * a
                    acc[3] += a
            if acc[3] <= 0:
                continue
            a = acc[3] / 16.0
            img[y, x, :3] = np.clip(np.round(acc[:3] / acc[3]), 0, 255)
            img[y, x, 3] = int(round(min(1.0, a) * 255))
    return img


def save(img, name, zoom=10):
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    pic = Image.fromarray(img, "RGBA")
    pic.save(os.path.join(OUT, name + ".png"))
    bg = Image.new("RGBA", (pic.width + 4, pic.height + 4), (88, 84, 76, 255))
    bg.alpha_composite(pic, (2, 2))
    bg.resize((bg.width * zoom, bg.height * zoom), Image.NEAREST).save(os.path.join(PREV, name + ".png"))


if __name__ == "__main__":
    save(chevron(), "charger_chevron")
    print("wrote charger_chevron.png")
