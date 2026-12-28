"""What has gathered along the foot of the robot act's walls
(scripts/braid/braid_block.gd), so they stand on the floor instead of ending
in a cut edge: what a works sweeps into its corners.

  tuft-1.png  192x12: twelve pieces side by side, 16x12 each, every one rooted
              at the middle of its bottom row. The first ten are the common
              ones: grit, chips of concrete, stray bolts, and five with nothing
              at all (it's swept now and then). The last two are picked less
              often: a cog, and a spanner somebody left.

All of it low and lying loose: the same pictures go up the sides of walls,
where a cable or a hose stuck straight out of them.

python3 tufts_hd.py -> out/environment/tuft-1.png, previews/hd_tufts.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import tufts_common
from tufts_common import H, blank, lump, mix, put, put_shade
from palette import INK, RAMPS

C, S, O = (RAMPS[k] for k in ("concrete", "steel", "olive"))
GRIT = [O[0], "#4c4a40", C[1], "#6e6c66"]
CHIP = [C[0], C[1], C[2], C[3]]
IRON = [INK, S[0], S[1], S[2], S[3]]
STEEL = [INK, S[0], S[1], S[2]]


def bolt(img, x, light=0.8):
    put(img, x, H - 1, mix(IRON, 0.35))
    put(img, x, H - 2, mix(IRON, light))
    put(img, x + 1, H - 1, mix(IRON, 0.2))
    put_shade(img, x + 2, H - 1, 0.35)


def cog(img, x0):
    """A little cog lying flat."""
    for y in range(4):
        for x in range(7):
            u, v = (x - 3) / 3.4, (y - 1.5) / 1.9
            r = math.hypot(u, v)
            teeth = 1.0 if (x + y) % 2 else 0.86
            if 0.3 < r < teeth:
                put(img, x0 + x, H - 4 + y, mix(STEEL, 0.75 - 0.35 * v - 0.2 * u))
    put_shade(img, x0 + 7, H - 1, 0.35)
    put_shade(img, x0 + 7, H - 2, 0.25)


def spanner(img):
    """A spanner leaning on the wall."""
    for k in range(7):
        x, y = 6 + k * 0.6, H - 1 - k
        put(img, x, y, mix(IRON, 0.85 - 0.02 * k))
        put(img, x + 1, y, mix(IRON, 0.45))
    for dx, dy, light in ((-1, 8, 0.8), (-1, 9, 0.9), (2, 8, 0.45), (2, 9, 0.5), (0, 7, 0.8), (1, 7, 0.5)):
        put(img, 10 + dx, H - dy, mix(IRON, light))
    for k in range(3):
        put_shade(img, 8 + k, H - 1, 0.4 - 0.1 * k)


def piece(k):
    rng = np.random.default_rng(910 + k)
    img = blank()
    if k == 0:                                    # grit banked up against it
        lump(img, 7.5, 13, 3, GRIT, rng, 0.25)
        lump(img, 12, 3, 2, CHIP, rng)
    elif k == 1:                                  # chips of concrete
        lump(img, 4, 5, 3, CHIP, rng)
        lump(img, 9.5, 4, 2, CHIP, rng)
        lump(img, 13, 3, 1, GRIT, rng)
    elif k == 2:
        lump(img, 10, 7, 2, GRIT, rng, 0.25)
        bolt(img, 4)
        bolt(img, 8, 0.65)
    elif k == 3:
        lump(img, 6, 9, 2, GRIT, rng, 0.3)
        lump(img, 11.5, 5, 3, CHIP, rng)
    elif k == 4:
        lump(img, 8, 11, 2, GRIT, rng, 0.3)
        bolt(img, 11, 0.7)
    elif k == 10:
        lump(img, 11.5, 5, 2, GRIT, rng, 0.25)
        cog(img, 3)
    elif k == 11:
        spanner(img)
        lump(img, 3.5, 5, 2, GRIT, rng, 0.25)
    return img                                    # (5 to 9: nothing there)


def main():
    tufts_common.save([piece(k) for k in range(12)], HERE)


if __name__ == "__main__":
    main()
