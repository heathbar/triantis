"""Siege's build plate (scripts/siege/siege_plate.gd): a square granite slab
set flush in the ground, with a crystal inlay round its rim, seen from above
and lit by the acts' one sun at the top left.

  build-plate-1.png          at rest: the inlay is dull
  build-plate-lit-1.png      a player is in reach: it glows in the Crystal's blue
  build-plate-level-1..3.png with a defense on it: it glows in the level's
                             colour. Below the plate, the same light alone:
                             the game draws it again over the defense's
                             shadow, which would put it out

The slab is what a defense collides with (32 px), and the defenses are drawn
FIT px wide (defense_common.py) so the inlay shows round them. The canvas is
SIZE, for the gap round the slab and its shadow. Plain stone, no act's grade:
the same plate is used in all four acts. Needs numpy and Pillow.

    python3 pixel-art/siege/build_plate.py [output folder]
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "siege")
SIZE = 38
SLAB = 32
OFF = (SIZE - SLAB) // 2
STONE = np.array([[30, 32, 40], [50, 53, 63], [74, 78, 89], [101, 105, 115], [134, 138, 144], [176, 178, 178]], float)
DULL = (78, 134, 162)
BLUE = (122, 222, 255)
# As pale as the blue: a light's middle washes out, and its colour shows in
# what it spills on the stone.
LEVELS = [(122, 246, 152), (255, 204, 104), (255, 106, 90)]
rng = np.random.default_rng(12)


def ramp(t):
    """STONE at t (0..1)."""
    x = np.clip(t, 0, 1) * (len(STONE) - 1)
    i = np.minimum(x.astype(int), len(STONE) - 2)
    f = (x - i)[..., None]
    return STONE[i] * (1 - f) + STONE[i + 1] * f


def noise(n, cells):
    """Smooth noise, n x n, about -1..1."""
    g = rng.uniform(-1, 1, (cells + 1, cells + 1))
    p = np.linspace(0, cells, n, endpoint=False)
    i = p.astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    a = g[np.ix_(i, i)] * (1 - f) + g[np.ix_(i, i + 1)] * f
    b = g[np.ix_(i + 1, i)] * (1 - f) + g[np.ix_(i + 1, i + 1)] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def inlay():
    """Where the slab's inlay is, and how far each pixel is from it."""
    y, x = np.mgrid[0:SLAB, 0:SLAB]
    edge = np.minimum(np.minimum(x, y), np.minimum(SLAB - 1 - x, SLAB - 1 - y))
    corner = np.minimum(x, SLAB - 1 - x) + np.minimum(y, SLAB - 1 - y)
    mid = np.minimum(np.abs(x - 15.5), np.abs(y - 15.5))
    outer = ((edge == 1) & (corner >= 4)) | ((edge == 2) & (corner == 4))
    inner = ((edge == 2) & (corner >= 5)) | ((edge == 3) & (corner == 6))
    groove = (outer | inner) & (mid > 3)
    ys, xs = np.nonzero(groove)
    away = np.hypot(y[..., None] - ys, x[..., None] - xs).min(-1)
    return outer & groove, groove, away


def light(color):
    """The lit inlay alone."""
    outer, groove, away = inlay()
    color = np.array(color, float)
    core = np.where(outer[..., None], color + 40, color * 0.8)
    out = np.zeros((SIZE, SIZE, 4))
    s = slice(OFF, OFF + SLAB)
    out[s, s, :3] = np.where(groove[..., None], core, color)
    out[s, s, 3] = np.where(groove, 1.0, np.clip(1 - away / 4.0, 0, 1) * 0.3) * 255
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8), "RGBA")


def plate(color, lit=True):
    global rng
    rng = np.random.default_rng(12)  # The same stone every time.
    color = np.array(color, float)
    n = SLAB
    y, x = np.mgrid[0:n, 0:n]
    edge = np.minimum(np.minimum(x, y), np.minimum(n - 1 - x, n - 1 - y))
    corner = np.minimum(x, n - 1 - x) + np.minimum(y, n - 1 - y)  # Cut corners.
    inside = corner >= 3
    # Height: a bevelled rim, a groove, a slightly dished middle.
    h = np.minimum(edge, 2) * 0.9
    outer, groove, away = inlay()
    h = np.where(groove, h - 1.0, h)
    h = h + 0.35 * noise(n, 5) + 0.25 * noise(n, 11) + 0.18 * rng.uniform(-1, 1, (n, n))
    # Chips and two hairline cracks.
    for cx, cy, r in [(4, 27, 1.6), (27, 9, 1.2), (22, 30, 1.4)]:
        h -= 0.9 * np.clip(1 - np.hypot(x - cx, y - cy) / r, 0, 1)
    crack = np.zeros((n, n))
    for (px, py), steps in [((9, 8), [(1, 1), (1, 0), (1, 1), (0, 1), (1, 1)]),
                            ((23, 23), [(-1, 0), (-1, -1), (0, -1), (-1, 0)])]:
        for dx, dy in steps:
            crack[py, px] = 1
            px, py = px + dx, py + dy
    gy, gx = np.gradient(np.pad(h, 1, mode="constant"))
    gx, gy = gx[1:-1, 1:-1], gy[1:-1, 1:-1]
    light = 0.47 + 0.24 * (gx + gy) + 0.05 * noise(n, 4) + 0.045 * rng.uniform(-1, 1, (n, n))
    light -= 0.16 * crack
    rgb = ramp(light)
    shine = np.where(outer, 1.0, 0.72) + 0.1 * rng.uniform(-1, 1, (n, n))
    glass = color * shine[..., None]
    if lit:
        glass = glass + np.where(outer, 40, 0)[..., None]
        rgb = rgb + (np.clip(1 - away / 7.0, 0, 1) ** 1.3)[..., None] * color * 0.42
    rgb = np.where(groove[..., None], glass, rgb)
    # Four studs.
    for cx, cy in [(6, 6), (n - 7, 6), (6, n - 7), (n - 7, n - 7)]:
        rgb[cy, cx] = STONE[5]
        rgb[cy + 1, cx + 1] = STONE[0]
        rgb[cy, cx + 1] = rgb[cy + 1, cx] = STONE[3]
    out = np.zeros((SIZE, SIZE, 4))
    # The dark gap it sits in, then a soft shadow down and right.
    for grow, alpha, shift in [(2, 0.16, 1), (1, 0.3, 1), (1, 0.62, 0)]:
        for yy in range(SIZE):
            for xx in range(SIZE):
                u, v = xx - OFF - shift, yy - OFF - shift
                c = min(u, n - 1 - u) + min(v, n - 1 - v)
                if min(u, v, n - 1 - u, n - 1 - v) >= -grow and c >= 3 - 2 * grow:
                    out[yy, xx, 3] = max(out[yy, xx, 3], alpha)
    out[..., :3] = (14, 15, 20)
    s = slice(OFF, OFF + n)
    out[s, s, :3] = np.where(inside[..., None], rgb, out[s, s, :3])
    out[s, s, 3] = np.where(inside, 1.0, out[s, s, 3])
    out[..., 3] *= 255
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8), "RGBA")


os.makedirs(OUT, exist_ok=True)
plate(DULL, lit=False).save(os.path.join(OUT, "build-plate-1.png"))
plate(BLUE).save(os.path.join(OUT, "build-plate-lit-1.png"))
for level, color in enumerate(LEVELS, 1):
    sheet = Image.new("RGBA", (SIZE, SIZE * 2))
    sheet.paste(plate(color), (0, 0))
    sheet.paste(light(color), (0, SIZE))
    sheet.save(os.path.join(OUT, f"build-plate-level-{level}.png"))
