"""What has gathered along the foot of the junkyard's walls
(scripts/braid/braid_block.gd), so they stand on the ground instead of ending
in a cut edge: weeds nobody pulls, and rubble nobody clears.

  tuft-1.png  192x12: twelve pieces side by side, 16x12 each, every one rooted
              at the middle of its bottom row. The first ten are the common
              ones: dry grass, green weeds, fallen bricks, lumps of concrete,
              banked-up dirt, and two with nothing at all (it's a yard, not a
              garden). The last two are picked less often: dandelions, and a
              thistle.

python3 tufts_hd.py -> out/environment/tuft-1.png, previews/hd_tufts.png
"""
import os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import tufts_common
from tufts_common import H, W, blank, lump, mix, put, put_shade
from palette import RAMPS, hex_rgb

E, S, Y, O, P = (RAMPS[k] for k in ("earth", "steel", "mustard", "olive", "plum"))
STRAW = ["#3a2a1c", "#75593a", "#97794e", "#b0976a", "#c9b486"]
GREEN = ["#222a1a", O[0], "#4c5a2e", O[1], "#7f8c4a"]
DIRT = [E[0], E[1], E[2], E[3]]
CONCRETE = [S[0], S[1], S[2], S[3]]
CLAY = (["#3c1c16", "#6c3424", "#8e4a2e", "#b8764e"], ["#34201c", "#5e3828", "#7c4a34", "#a4704e"])


def clump(img, blades, ramp, rng, x=W / 2):
    """Grass, its blades one by one: (root, height, how far its tip leans),
    from `x`. Dark where they come out of the ground together, light at their
    tips; a height with half a px (7.5) has a seed head."""
    for root, tall, lean in blades:
        tint = 1 + 0.12 * rng.standard_normal()
        for s in range(int(tall)):
            t = s / max(int(tall) - 1, 1)
            put(img, x + root + lean * t ** 1.6, H - 1 - s, mix(ramp, 0.08 + 0.87 * t ** 0.8, (tint, tint, tint)))
        if tall % 1:
            for s, dx in ((0, 1), (1, 0), (2, 0)):
                put(img, x + root + lean + dx, H - 1 - int(tall) - s + 1, mix(ramp, 0.45 + 0.2 * s))


def brick(img, x0, foot, w, ramp, rng, top=2, front=2):
    """A fallen brick: its sunlit top, its shaded front."""
    for x in range(w):
        for y in range(top + front):
            on_top = y >= front
            light = (0.78 if on_top else 0.34) - 0.16 * x / w + 0.07 * rng.standard_normal()
            shift = (1 if on_top and y == front + top - 1 else 0)      # (its top leans away)
            put(img, x0 + x + shift, foot - y, mix(ramp, np.clip(light, 0, 1)))
    for k in range(2):
        put_shade(img, x0 + w + k, foot, 0.42 - 0.16 * k)


def thistle(img, x, tall):
    for s in range(tall):
        put(img, x, H - 1 - s, mix(GREEN, 0.3 + 0.4 * s / tall))
        if s in (2, 5):                           # (its spiny leaves)
            for d in (-2, -1, 1, 2):
                put(img, x + d, H - s - abs(d), mix(GREEN, 0.75 if d < 0 else 0.45))
    for dx, dy, c in ((0, 1, O[2]), (-1, 1, O[2]), (1, 1, O[1]), (0, 0, P[1]), (-1, 0, P[1]), (1, 0, P[0]),
                      (0, -1, P[2]), (-1, -1, P[2]), (1, -1, P[1])):
        put(img, x + dx, H - 1 - tall + dy, hex_rgb(c))


def dandelion(img, x, tall, rng):
    for s in range(tall):
        put(img, x, H - 1 - s, mix(GREEN, 0.35 + 0.3 * s / tall))
    for dx, dy, c in ((0, 0, Y[1]), (-1, 0, Y[1]), (1, 0, Y[0]), (0, -1, Y[1]), (0, 1, Y[0])):
        put(img, x + dx, H - 1 - tall + dy, hex_rgb(c))


TALL = [(-3, 5, -3), (-2, 7.5, -2), (-1, 9, -1), (0, 6, 1), (1, 9.5, 2), (2, 7, 3), (3, 4, 3)]
LOW = [(-6, 3, -1), (-4, 5, -2), (-3, 3, 0), (-1, 5, -1), (0, 7.5, 1), (2, 4, 1), (4, 6, 1), (5, 3, 2)]
WEED = [(-3, 4, -3), (-2, 6, -2), (-1, 4, -1), (0, 7, 0), (1, 5, 2), (2, 6, 3), (3, 3, 3)]
CREEPING = [(-6, 2, -1), (-4, 3, -2), (-2, 4, -1), (0, 3, -1), (1, 4, 1), (3, 3, 2), (5, 2, 1)]


def piece(k):
    rng = np.random.default_rng(740 + k)
    img = blank()
    if k == 0:
        clump(img, TALL, STRAW, rng)
    elif k == 1:
        clump(img, LOW, STRAW, rng)
    elif k == 2:
        clump(img, [(-4, 6.5, -2), (4, 7, 2)], STRAW, rng)
        clump(img, WEED, GREEN, rng)
    elif k == 3:                                  # dirt banked up against it
        lump(img, 8, 13, 4, DIRT, rng, 0.2)
        lump(img, 5.5, 3, 2, CONCRETE, rng)
        clump(img, [(3, 4, 1), (4, 5.5, 2)], STRAW, rng)
    elif k == 4:
        brick(img, 2, H - 1, 7, CLAY[0], rng)
        lump(img, 12, 4, 2, CLAY[1], rng)
    elif k == 5:
        clump(img, [(-1, 7.5, -1), (1, 6, 1)], STRAW, rng)
        lump(img, 5.5, 6, 4, CONCRETE, rng)
        lump(img, 11, 4, 3, [S[1], S[2], S[3], S[4]], rng)
    elif k == 6:
        clump(img, CREEPING, GREEN, rng)
        lump(img, 4, 3, 2, DIRT, rng)
    elif k == 7:
        clump(img, TALL[1:5], STRAW, rng, 6)
        brick(img, 8, H - 1, 6, CLAY[1], rng)
    elif k == 10:
        clump(img, CREEPING, GREEN, rng)
        dandelion(img, 5, 6, rng)
        dandelion(img, 10, 8, rng)
    elif k == 11:
        clump(img, CREEPING[1:6], GREEN, rng)
        thistle(img, 8, 8)
    return img                                    # (8 and 9: nothing there)


def main():
    tufts_common.save([piece(k) for k in range(12)], HERE)


if __name__ == "__main__":
    main()
