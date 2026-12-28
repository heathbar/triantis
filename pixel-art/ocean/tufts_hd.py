"""What grows along the foot of the ocean's walls and reef
(scripts/braid/braid_block.gd), so they stand on the sea floor instead of
ending in a cut edge.

  tuft-1.png  160x12: ten pieces side by side, 16x12 each, every one rooted at
              the middle of its bottom row. The first eight are the common
              ones: seagrass (seagrass.py), two of them a greener weed. The
              last two are picked less often: a sprig of red coral, and a
              pink anemone, each with a blade or two.

python3 tufts_hd.py -> out/environment/tuft-1.png, previews/hd_tufts.png
"""
import math, os
import numpy as np
from PIL import Image

import seagrass as sg
from grade import grade
from palette import RAMPS, hex_rgb
from water import veil

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
W, H, COUNT = 16, 12, 10
KELP = (2, 5)              # which of the first eight are the greener weed
CO, VI, GO = (RAMPS[k] for k in ("coral", "violet", "gold"))


def wet(hexcol, light=1.0, water=0.35):
    """A colour under the act's water and grade."""
    rgb = np.array([hex_rgb(hexcol)], float) * light
    return grade(veil(rgb, water))[0]


def weeds(img, rng, k):
    # Tall and thin, or low and spreading, turn about.
    ramp = sg.KELP if k in KELP else sg.RAMP
    if k % 2 == 0:
        sg.tuft(img, W // 2 - 1, H - 1, rng, blades=(3, 5), tall=(6, 10), spread=1.6, ramp=ramp)
    else:
        sg.tuft(img, W // 2 - 1, H - 1, rng, blades=(5, 7), tall=(3, 7), spread=3.6, ramp=ramp)


def coral_sprig(img, rng):
    """A small branching coral."""
    def branch(x, y, ang, length, left):
        for s in range(length):
            x += math.cos(ang)
            y += math.sin(ang)
            t = s / max(length - 1, 1)
            sg.put(img, int(round(x)), int(round(y)), wet(CO[2] if left else CO[1], 0.8 + 0.45 * t, 0.22))
        return x, y
    x, y = W // 2, H
    x, y = branch(x, y, -math.pi / 2, 3, True)
    for ang, length in ((-2.35, 5), (-1.55, 6), (-0.8, 5)):
        ex, ey = branch(x, y, ang, length, ang < -1.5)
        if length > 5:
            branch(ex, ey + 2, ang - 0.9, 3, True)
            branch(ex, ey + 2, ang + 0.9, 3, False)


def anemone(img, rng):
    """A squat pink anemone, its tentacles spread, their tips pale."""
    x0, y0 = W // 2, H - 1
    for py, half in ((0, 2), (1, 3), (2, 3)):
        for px in range(-half, half + 1):
            sg.put(img, x0 + px, y0 - py, wet("#a04478", 0.62 + 0.14 * py - 0.07 * px, 0.2))
    for side, tall in ((-4, 2), (-2, 4), (0, 5), (2, 4), (4, 2)):
        for s in range(tall):
            x = x0 + int(round(side * (0.75 + 0.35 * s / 4)))
            sg.put(img, x, y0 - 2 - s, wet("#f2a6cc" if s == tall - 1 else "#c8568e", 1.05 - 0.05 * side, 0.2))


def piece(k):
    rng = np.random.default_rng(950 + k)
    img = np.zeros((H, W, 4), np.uint8)
    if k == 8:
        sg.tuft(img, W // 2 + 3, H - 1, rng, blades=(2, 2), tall=(4, 6), spread=1.0)
        coral_sprig(img, rng)
    elif k == 9:
        sg.tuft(img, W // 2 - 4, H - 1, rng, blades=(2, 2), tall=(5, 7), spread=0.8)
        anemone(img, rng)
    else:
        weeds(img, rng, k)
    return img


def main():
    sheet = np.concatenate([piece(k) for k in range(COUNT)], 1)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, "tuft-1.png"))
    os.makedirs(PREV, exist_ok=True)
    ground = Image.open(os.path.join(HERE, "..", "..", "assets", "ocean", "environment", "background-1.png"))
    back = ground.convert("RGBA").crop((300, 200, 300 + sheet.shape[1] + 8, 200 + H + 10))
    back.alpha_composite(Image.fromarray(sheet, "RGBA"), (4, 5))
    back.resize((back.width * 8, back.height * 8), Image.NEAREST).save(os.path.join(PREV, "hd_tufts.png"))
    print("drew tuft-1")


if __name__ == "__main__":
    main()
