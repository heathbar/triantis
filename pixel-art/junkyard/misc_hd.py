"""Photo-real junkyard pieces for the shop, the lane doors and the windows.

  door-1.png        28x16   lane door: two rusted, ribbed steel leaves with
                            a faded hazard stripe on the lane side
  roof-1.png        128x328 the shop's roof: corrugated sheets (one a patch
                            in another colour), a ridge cap, bolts, rust runs
  store-mat-1.png   48x96   the checkpoint plate: worn diamond-plate steel
  store-sign-1.png  24x24   the shop signs' board tile: dark riveted panel
  window-1.png      32x32   windows between lanes: chain-link fence (see-
                            through, so it works either way round)

Each is a height field and a colour map, lit from the top left like the
ground (ground.py), then put through the act's grade (grade.py).

python3 misc_hd.py -> out/environment/*.png, previews/hd_misc.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
E, S, RU, RD, Y, O, B = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue"))
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def noise(rng, shape, sigma, wrap=True):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap" if wrap else "reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def render(height, albedo, wrap=True, bump=2.0, ambient=0.22, exposure=1.1, shadow_len=3, shine=None, alpha=None):
    """Light a height field (top-left light), shade albedo (linear), grade."""
    mode = "wrap" if wrap else "nearest"
    roll = (lambda a, s, ax: np.roll(a, s, ax)) if wrap else \
        (lambda a, s, ax: ndimage.shift(a, [s if ax == 0 else 0, s if ax == 1 else 0], order=0, mode="nearest"))
    gx = (roll(height, -1, 1) - roll(height, 1, 1)) / 2
    gy = (roll(height, -1, 0) - roll(height, 1, 0)) / 2
    n = np.stack([-gx * bump, -gy * bump, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones_like(height)
    lx, ly, _ = LIGHT
    for k in range(1, shadow_len + 1):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = roll(roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.4, 0.3, 1))
    ao = np.clip(1 + 0.4 * (height - ndimage.gaussian_filter(height, 1.5, mode=mode)), 0.45, 1.15)
    light = ambient * ao + 0.95 * diff * shadow
    col = albedo * light[..., None] * exposure
    if shine is not None:
        spec = np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 20 * shine
        col = col + spec[..., None] * 0.6
    rgb = grade(linear_to_srgb(col).reshape(-1, 3)).reshape(height.shape + (3,))
    img = np.zeros(height.shape + (4,), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255 if alpha is None else alpha
    return img


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, name + ".png"))
    return img


# ---------------------------------------------------------------------------

def door():
    rng = np.random.default_rng(61)
    h, w = 16, 28
    y, x = np.mgrid[0:h, 0:w].astype(float)
    leaf = np.where(x < 14, 0, 1)
    lx = np.where(leaf == 0, x, x - 14)
    # Vertical ribs on each leaf, a frame rail at the top, the leaves' edges.
    height = 1.0 + 0.45 * (np.mod(lx - 1, 3) < 1.2)
    height[(lx == 0) | (lx == 13)] = 0.6
    height[:2] = 1.8                     # the track the doors hang from
    height[x == 13] = -0.8
    height[x == 14] = -0.8               # the gap between the leaves
    height += 0.12 * noise(rng, (h, w), 0.7, wrap=False)
    steel = lin("#6d6a66") * 0.6 + lin(RU[1]) * 0.15
    albedo = np.broadcast_to(steel, (h, w, 3)).copy()
    rust = np.clip(noise(rng, (h, w), 1.3, wrap=False) * 0.7 + 0.1 + y / h * 0.5, 0, 1)
    albedo = albedo * (1 - 0.65 * rust[..., None]) + lin(RU[0]) * 0.65 * rust[..., None]
    # Faded hazard stripes along the lane side (the bottom edge).
    stripe = (y >= 12) & (y <= 14)
    band = np.mod(x + y, 6) < 3
    albedo[stripe & band] = lin(Y[0]) * 0.7
    albedo[stripe & ~band] = lin(INK) * 1.4
    albedo[:2] = lin(S[1]) * 0.7
    albedo[(x == 13) | (x == 14)] = lin(INK) * 0.5
    albedo *= (1 + 0.08 * rng.standard_normal((h, w)))[..., None]
    # Handles either side of the gap.
    for hx in (11, 16):
        height[6:9, hx] += 0.9
        albedo[6:9, hx] = lin(S[3])
    return save(render(height, albedo, wrap=False, shine=0.3), "door-1")


def roof():
    rng = np.random.default_rng(62)
    h, w = 328, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    mid = h / 2
    # Corrugations run down the slopes (vertical ridges), 4px apart.
    corr = 0.7 * np.sin(x * 2 * math.pi / 4.0)
    height = corr.copy()
    # Sheets: three across, each slightly offset, overlapping at seams.
    seams = [0, 43, 86]
    sheet = np.digitize(x, seams) - 1
    height += sheet * 0.15
    for sx in seams[1:]:
        height[:, sx:sx + 1] += 0.8
    # Rows of sheets down each slope, with an overlap line.
    for ry in (60, 268):
        height[ry:ry + 2] += 0.5
    # Ridge cap along the middle.
    ridge = np.abs(y - mid) < 5
    height[ridge] = 1.6 + 0.9 * np.cos((y[ridge] - mid) / 5 * math.pi / 2)
    height += 0.08 * noise(rng, (h, w), 0.8)
    base = lin("#5f5b55")
    albedo = np.broadcast_to(base, (h, w, 3)).copy()
    albedo *= (0.9 + 0.2 * np.array([0.0, 0.5, 1.0])[sheet])[..., None]
    # One sheet replaced with a faded olive-green patch.
    patch = (x >= 43) & (x < 86) & (y >= 196) & (y < 268)
    albedo[patch] = lin(O[1]) * 0.75 + lin(S[1]) * 0.25
    # Rust: blotches, plus runs from the bolts down each slope.
    blotch = np.clip(noise(rng, (h, w), 7) * 0.6 + noise(rng, (h, w), 2) * 0.4 - 0.35, 0, 1)
    run = np.zeros((h, w))
    bolts = []
    for by in (8, 60, 108, 220, 268, 318):
        for bx in range(5, w, 14):
            bolts.append((by, bx))
            down = 1 if by > mid else -1
            length = rng.integers(6, 22)
            for k in range(length):
                yy = int(by + down * k)
                if 0 <= yy < h:
                    run[yy, bx] = max(run[yy, bx], 1 - k / length)
    run = ndimage.gaussian_filter(run, 0.5)
    rust = np.clip(blotch + run * 1.2, 0, 1)
    rust_col = lin(RU[0]) * 0.55 + lin(E[1]) * 0.25 + lin(RU[1]) * 0.2
    albedo = albedo * (1 - 0.75 * rust[..., None]) + rust_col * 0.75 * rust[..., None]
    albedo[ridge] = lin(S[1]) * 0.85
    for by, bx in bolts:
        height[by, bx] += 0.8
        albedo[by, bx] = lin(S[3])
    # Dirt collects in the corrugation troughs.
    trough = corr < -0.45
    albedo[trough] *= 0.82
    albedo *= (1 + 0.06 * rng.standard_normal((h, w)))[..., None]
    return save(render(height, albedo, wrap=True, bump=1.6, shine=0.35), "roof-1")


def store_mat():
    rng = np.random.default_rng(63)
    h, w = 96, 48
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Diamond plate: raised lugs on a diagonal lattice, alternating direction.
    u, v = np.mod(x, 8), np.mod(y, 8)
    cell = (np.floor(x / 8) + np.floor(y / 8)) % 2
    du = np.where(cell == 0, (u - 4) + (v - 4), (u - 4) - (v - 4))
    dv = np.where(cell == 0, (u - 4) - (v - 4), (u - 4) + (v - 4))
    lug = np.clip(1 - (np.abs(du) / 4.2) ** 2 - (np.abs(dv) / 1.3) ** 2, 0, 1)
    height = 1.2 * lug + 0.08 * noise(rng, (h, w), 0.8)
    edge = (x < 2) | (x >= w - 2) | (y < 2) | (y >= h - 2)
    height[edge] = 0.8
    albedo = np.broadcast_to(lin("#7a766f") * 0.7, (h, w, 3)).copy()
    # Worn bright where boots go (the middle), rusty and dirty at the edges.
    worn = np.exp(-(((x - w / 2) / 14) ** 2 + ((y - h / 2) / 34) ** 2))
    albedo *= (0.85 + 0.35 * worn * lug)[..., None]
    rim = np.clip(1 - np.minimum.reduce([x, w - 1 - x, y, h - 1 - y]) / 9, 0, 1)
    rust = np.clip(rim * 0.8 + noise(rng, (h, w), 3) * 0.35 - 0.2, 0, 1)
    albedo = albedo * (1 - 0.6 * rust[..., None]) + lin(RU[0]) * 0.6 * rust[..., None]
    dirt = np.clip(noise(rng, (h, w), 5) * 0.5 - 0.1, 0, 1) * (1 - lug)
    albedo = albedo * (1 - 0.5 * dirt[..., None]) + lin(E[1]) * 0.5 * dirt[..., None]
    for bx, by in [(3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4), (3, h // 2), (w - 4, h // 2)]:
        height[by, bx] += 1.0
        albedo[by, bx] = lin(S[3])
    albedo *= (1 + 0.06 * rng.standard_normal((h, w)))[..., None]
    return save(render(height, albedo, wrap=False, bump=1.8, shine=0.6), "store-mat-1")


def store_sign():
    rng = np.random.default_rng(64)
    h = w = 24
    y, x = np.mgrid[0:h, 0:w].astype(float)
    height = 0.1 * noise(rng, (h, w), 1.0)
    # Panel seams at the tile's edges (they line up into a grid of panels).
    seam = (x == 0) | (y == 0)
    height[seam] -= 0.6
    albedo = np.broadcast_to(lin("#2c302c"), (h, w, 3)).copy()
    albedo *= (1 + 0.15 * noise(rng, (h, w), 2.0) + 0.06 * rng.standard_normal((h, w)))[..., None]
    scratches = np.zeros((h, w), bool)
    for _ in range(3):
        sx, sy, ln = rng.integers(2, 20), rng.integers(2, 20), rng.integers(3, 7)
        for k in range(ln):
            scratches[(sy + k // 2) % h, (sx + k) % w] = True
    albedo[scratches] = lin(S[1])
    rust = np.clip(noise(rng, (h, w), 2.5) * 0.6 - 0.4, 0, 1)
    albedo = albedo * (1 - 0.6 * rust[..., None]) + lin(RU[0]) * 0.6 * rust[..., None]
    albedo[seam] = lin(INK) * 0.8
    for bx, by in [(2, 2), (21, 2), (2, 21), (21, 21)]:
        height[by, bx] += 1.0
        albedo[by, bx] = lin(S[2])
    return save(render(height, albedo, wrap=True, shine=0.25), "store-sign-1")


def window():
    rng = np.random.default_rng(65)
    h = w = 32
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Chain-link: two sets of diagonal wires, 8px apart, woven (each set rises
    # where it crosses over the other in alternate cells).
    a = np.mod(x + y, 8)
    b = np.mod(x - y, 8)
    wire_a = np.abs(a - 4) > 3.0
    wire_b = np.abs(b - 4) > 3.0
    cell = np.floor((x + y) / 8) + np.floor((x - y) / 8)
    over_a = np.mod(cell, 2) == 0
    height = np.where(wire_a, 1.0 + 0.4 * over_a, 0.0)
    height = np.maximum(height, np.where(wire_b, 1.0 + 0.4 * ~over_a, 0.0))
    solid = wire_a | wire_b
    albedo = np.broadcast_to(lin("#7d7a75"), (h, w, 3)).copy()
    rust = np.clip(noise(rng, (h, w), 2.0) * 0.7 - 0.2, 0, 1)
    albedo = albedo * (1 - 0.7 * rust[..., None]) + (lin(RU[0]) * 0.7 + lin(E[1]) * 0.3) * 0.7 * rust[..., None]
    albedo *= (1 + 0.1 * rng.standard_normal((h, w)))[..., None]
    alpha = np.where(solid, 255, 0).astype(np.uint8)
    img = render(height, albedo, wrap=True, bump=1.4, shine=0.5, alpha=alpha)
    # A soft shadow of the mesh on whatever's under it (see-through dark).
    under = np.roll(np.roll(solid, 1, 0), 1, 1) & ~solid
    img[under, :3] = hex_rgb(INK)
    img[under, 3] = 90
    return save(img, "window-1")


def main():
    imgs = [door(), store_mat(), store_sign(), window(), roof()]
    scale = lambda img: 4 if img.shape[0] <= 32 else 2 if img.shape[0] <= 100 else 1
    sheet = np.zeros((340, 4 + sum(i.shape[1] * scale(i) + 8 for i in imgs), 4), np.uint8)
    sheet[..., :3] = hex_rgb(E[1])
    sheet[..., 3] = 255
    x = 4
    for img in imgs:
        sc = scale(img)
        big = np.repeat(np.repeat(img, sc, 0), sc, 1)
        hh, ww = big.shape[:2]
        a = big[..., 3:4] / 255.0
        sheet[4:4 + hh, x:x + ww, :3] = (big[..., :3] * a + sheet[4:4 + hh, x:x + ww, :3] * (1 - a)).astype(np.uint8)
        x += ww + 8
    pixr.save(sheet, os.path.join(PREV, "hd_misc.png"))
    print("drew door, roof, mat, sign, window")


if __name__ == "__main__":
    main()
