"""Seagrass round a prop's foot, so it stands on the sea floor instead of
ending in a cut edge: flat ribbons, dark at the root and light at the tip,
swaying right with the current like the ones drawn on the ground (ground.py).
Their colours are the ground's own seagrass, a little lighter (they stand up
out of it), so they need no grade or water veil of their own.

Used on the pictures whose bottom edge is a straight cut (PICTURES), and for
the tufts the game grows along walls (tufts_hd.py). build.py runs main()
after harmonize.py, on its finished pictures.

python3 seagrass.py  -> PICTURES in out/environment, in place
                        (once: a second time adds more)
"""
import math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
# Dark to light.
RAMP = ["#0b2136", "#0d324c", "#114861", "#195f78", "#287d92", "#4aa0a8"]
KELP = ["#0c2430", "#12353a", "#1c4c42", "#2f6a4a", "#4d8a56", "#7aa96a"]   # (a greener weed)


def _rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def colour(t, ramp=RAMP):
    """Colour at t (0 dark .. 1 light) along `ramp`."""
    f = np.clip(t, 0, 1) * (len(ramp) - 1)
    i = int(min(np.floor(f), len(ramp) - 2))
    return _rgb(ramp[i]) * (1 - (f - i)) + _rgb(ramp[i + 1]) * (f - i)


def put(img, x, y, col):
    h, w = img.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        img[y, x, :3] = np.clip(np.round(col), 0, 255)
        img[y, x, 3] = 255


def blade(img, x0, y0, tall, sway, light=0.0, wide=True, ramp=RAMP):
    """One ribbon from its root (x0, y0) up `tall` px, its tip `sway` px to
    the side; 2 px wide for most of its length, the px on the right (away
    from the sun) in shade. `light` shifts its colours (0..1)."""
    for k in range(int(tall) + 1):
        t = k / max(tall, 1)
        x = int(round(x0 + sway * math.sin(t * 1.5)))
        y = y0 - k
        put(img, x, y, colour(0.12 + 0.68 * t + light, ramp))
        if wide and t < 0.62:
            put(img, x + 1, y, colour(0.02 + 0.45 * t + light, ramp))


def tuft(img, x, y, rng, blades=(3, 5), tall=(3, 8), spread=2.0, sway=(0.2, 3.2), light=0.0, ramp=RAMP):
    """A few blades fanning out from round (x, y), the tallest in the middle
    and the back ones drawn first."""
    n = int(rng.integers(blades[0], blades[1] + 1))
    for b in rng.permutation(n):
        side = (b / max(n - 1, 1) - 0.5) * 2 if n > 1 else 0.0
        h = rng.uniform(tall[0], tall[1]) * (1 - 0.4 * abs(side))
        blade(img, x + int(round(side * spread)), y - int(rng.integers(0, 2)), max(round(h), 2),
              side * 1.8 + rng.uniform(*sway), light - 0.06 * side + rng.uniform(-0.16, 0.12), h >= 5, ramp)


def round_foot(img, seed, gap=(2, 7), tall=(3, 8), sides=0.85):
    """img: (H, W, 4) uint8 RGBA, the prop's opaque pixels (alpha 255) its
    body. Returns a copy with tufts of seagrass along its foot, `gap` px of
    bare edge between them, wherever that is lower than `sides` of the way
    down the prop."""
    rng = np.random.default_rng(seed)
    out = img.copy()
    body = img[..., 3] == 255
    H, W = body.shape
    cols = np.nonzero(body.any(0))[0]
    rows = np.nonzero(body.any(1))[0]
    line = rows.min() + (rows.max() - rows.min()) * sides
    roots = []
    x = int(cols.min() + rng.integers(1, 4))
    while x <= cols.max():
        low = np.nonzero(body[:, x])[0].max() if body[:, x].any() else -1
        if low >= line:
            roots.append((min(low + int(rng.integers(0, 2)), H - 1), x, rng.uniform(1.0, 2.6)))
        x += 4 + int(rng.integers(gap[0], gap[1] + 1))
    for y, x, spread in sorted(roots):
        big = spread > 1.8
        tuft(out, x, y, rng, blades=(4, 6) if big else (2, 4), tall=tall if big else (tall[0], tall[1] - 2), spread=spread)
    return out


# picture -> round_foot settings: the ones with a straight cut bottom.
PICTURES = {
    "block-2d.png": {"seed": 31},
    "block-3a.png": {"seed": 32, "tall": (3, 6)},
    "block-3c.png": {"seed": 33, "tall": (3, 7)},
}


def main():
    for name, settings in PICTURES.items():
        path = os.path.join(OUT, name)
        img = np.array(Image.open(path).convert("RGBA"))
        Image.fromarray(round_foot(img, **settings), "RGBA").save(path)
    print("seagrass on", ", ".join(PICTURES))


if __name__ == "__main__":
    main()
