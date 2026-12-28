"""Grass growing round a prop's foot, so it sits in the meadow instead of on
top of it: tufts along the bottom edge and up the sides (in front of the
prop, overlapping its lower edge), and a few sprigs in the dark gaps
between stones. Blades are 1 px lines, dark at the root and light at the
tip, in colours sampled from the meadow ground (background-1.png), so they
need no grade of their own.

Made for block-2b (the user's boulder pile, asked 2026-12-25: it looked
like a sticker with no grass in front of it) and since used, thinner, on the
other pictures that ended in a cut edge: the dead trees (2c, 2e), the
sunflowers (2d) and the sandstone (3a). The boulders and the sunflowers were
finished by hand after that and are in tuned/, grass and all; build.py runs
main() for the rest, after harmonize.py. It can also be run on any file:

python3 grass_tufts.py                    -> PICTURES in out/environment, in place
                                             (once: a second time adds more)
python3 grass_tufts.py SRC.png DST.png    -> SRC with grass, saved as DST
"""
import os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")

# The ground's grass, dark to light (luminance percentiles 5..99 of its
# green pixels).
GRASS = ["#243719", "#344d23", "#45652f", "#5a803d", "#76a553", "#9ccf6f", "#aee47c"]
FLOWERS = ["#f6dc7c", "#ebe7cf"]


def _rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


RAMP = np.array([_rgb(h) for h in GRASS])


def _ramp(t):
    """Colour at t (0 dark .. 1 light) along the grass ramp."""
    f = np.clip(t, 0, 1) * (len(RAMP) - 1)
    i = int(min(np.floor(f), len(RAMP) - 2))
    return RAMP[i] * (1 - (f - i)) + RAMP[i + 1] * (f - i)


def _blade(img, bx, by, h, lean, light, rng):
    """A 1 px blade from its root (bx, by) up h px, bending by `lean` px per
    px toward the tip; `light` shifts its whole ramp (0..1)."""
    H, W = img.shape[:2]
    pts = []
    for k in range(h + 1):
        t = k / max(h, 1)
        x = int(round(bx + lean * h * t ** 1.6))
        y = by - k
        if 0 <= x < W and 0 <= y < H and (not pts or pts[-1] != (x, y)):
            pts.append((x, y))
    for j, (x, y) in enumerate(pts):
        t = j / max(len(pts) - 1, 1)
        c = _ramp(0.22 + 0.58 * t + light)
        img[y, x, :3] = np.clip(c, 0, 255)
        img[y, x, 3] = 255
    return pts[-1] if pts else None


def _clump(img, bx, by, rng, light=0.0):
    """The tuft's leafy root: a few mid-dark pixels round its base."""
    H, W = img.shape[:2]
    for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (-1, -1), (1, -1), (-2, 0), (2, 0)):
        x, y = bx + dx, by + dy
        if 0 <= x < W and 0 <= y < H and rng.uniform() < (0.95 if abs(dx) < 2 else 0.45):
            img[y, x, :3] = np.clip(_ramp(0.2 + 0.18 * (-dy) + light + rng.uniform(-0.08, 0.1)), 0, 255)
            img[y, x, 3] = 255


def _tuft(img, bx, by, rng, blades=(2, 5), height=(3, 6), lean_bias=0.0, light=0.0, clump=True):
    tip = None
    if clump:
        _clump(img, bx, by, rng, light)
    n = rng.integers(blades[0], blades[1] + 1)
    for b in range(n):
        h = int(rng.integers(height[0], height[1] + 1))
        lean = rng.uniform(-0.55, 0.55) + lean_bias
        tip = _blade(img, bx + int(rng.integers(-1, 2)), by - int(rng.integers(0, 2)), h, lean,
                     light + rng.uniform(-0.12, 0.18), rng)
    return tip


def add_grass(img, seed=7, crevices=10, flowers=3, density=1.0, sides=0.45):
    """img: (H, W, 4) uint8 RGBA, the prop's opaque pixels (alpha 255) its
    body. Returns a copy with grass round its foot and in its gaps.
    density: how thick, 1 = as round the boulders. sides: grass grows up the
    sides from this far down the prop (0 the top, 1 only at the foot)."""
    rng = np.random.default_rng(seed)
    out = img.copy()
    body = img[..., 3] == 255
    H, W = body.shape
    cols = np.nonzero(body.any(0))[0]
    rows = np.nonzero(body.any(1))[0]
    top, bottom = rows.min(), rows.max()
    tufts = []   # (base y, base x, kind)
    # Along the bottom edge, in clumps with gaps between them.
    x = cols.min() + int(rng.integers(0, 3))
    while x <= cols.max():
        stands = body[:, x].any() and np.nonzero(body[:, x])[0].max() >= top + (bottom - top) * sides
        if stands and rng.uniform() < 0.85 * density:
            by = np.nonzero(body[:, x])[0].max() + int(rng.integers(0, 3))
            tufts.append((min(by, H - 1), x, "front"))
            x += int(rng.integers(2, 4))
        else:
            x += int(rng.integers(2, 5))
    # Up the lower sides.
    lower = [y for y in range(int(top + (bottom - top) * sides), bottom + 1)]
    for side in (-1, 1):
        for y in lower[::2]:
            xs = np.nonzero(body[y])[0]
            if len(xs) and rng.uniform() < 0.7 * density:
                edge = xs.min() if side < 0 else xs.max()
                tufts.append((y + 1, int(np.clip(edge - side * 0, 0, W - 1)), "left" if side < 0 else "right"))
    # Sprigs in the dark gaps between stones (lower two thirds).
    lum = img[..., :3].astype(float) @ np.array([0.299, 0.587, 0.114])
    inner = body.copy()
    inner[1:] &= body[:-1]; inner[:-1] &= body[1:]; inner[:, 1:] &= body[:, :-1]; inner[:, :-1] &= body[:, 1:]
    dark = inner & (lum < np.percentile(lum[body], 12))
    dark[: int(top + (bottom - top) * 0.3)] = False
    cand = np.argwhere(dark)
    rng.shuffle(cand)
    picked = []
    for y, x in cand:
        if len(picked) >= crevices:
            break
        if all(abs(y - py) + abs(x - px) > 7 for py, px in picked):
            picked.append((y, x))
            tufts.append((int(y), int(x), "crevice"))
    # Back to front, so nearer tufts cover farther ones.
    tips = []
    for by, bx, kind in sorted(tufts):
        if kind == "front":
            tip = _tuft(out, bx, by, rng, blades=(3, 6), height=(2, 6))
        elif kind == "crevice":
            tip = _tuft(out, bx, by, rng, blades=(2, 3), height=(2, 3), light=0.05, clump=False)
        else:
            tip = _tuft(out, bx, by, rng, blades=(2, 4), height=(2, 5), lean_bias=0.35 if kind == "right" else -0.35)
        if tip and kind != "crevice":
            tips.append(tip)
    # A few flowers on tuft tips.
    for i in rng.choice(len(tips), size=min(flowers, len(tips)), replace=False):
        x, y = tips[i]
        out[y, x, :3] = _rgb(FLOWERS[i % len(FLOWERS)])
        out[y, x, 3] = 255
    return out


def apply(src, dst, **kw):
    img = np.array(Image.open(src).convert("RGBA"))
    Image.fromarray(add_grass(img, **kw), "RGBA").save(dst)
    print("grass on", os.path.relpath(dst, HERE) if dst.startswith(HERE) else dst)


# picture -> add_grass settings. (tuned/ has block-2b, done with the defaults,
# and block-2d: seed 22, crevices 0, flowers 1, density 0.75, sides 0.9.)
PICTURES = {
    "block-2c.png": {"seed": 21, "crevices": 0, "flowers": 1, "density": 0.7, "sides": 0.8},
    "block-2e.png": {"seed": 23, "crevices": 0, "flowers": 1, "density": 0.7, "sides": 0.8},
    "block-3a.png": {"seed": 24, "crevices": 0, "flowers": 1, "density": 0.7, "sides": 0.7},
}


def main():
    for name, settings in PICTURES.items():
        path = os.path.join(OUT, name)
        apply(path, path, **settings)


if __name__ == "__main__":
    if len(sys.argv) == 3:
        apply(sys.argv[1], sys.argv[2])
    else:
        main()
