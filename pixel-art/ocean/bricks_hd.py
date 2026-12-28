"""Photo-real wall cobbles for the ocean act: block-1a..f, 24x24, tiling.

Keeps the user's design (their four block-1 tiles): loose, rounded
blue-grey cobbles packed close, every tile the same layout with
its own tones. Here the layout is one wrapping set of 13 cobbles (shared by
every letter, so any tile sits next to any other on the 24px world grid);
each letter differs in its stones' tones and its sea wear.

Built like the ground (ground.py): a height field (rounded, water-worn
cobbles standing proud of deep joints, pitted, grained) and a colour map
(wet basalt and blue-grey granite, darker toward each stone's foot), lit
from the top left with shadows cast into the joints, ambient occlusion and
a wet specular sheen, all wrapping at the tile's edges, then put under the
water's veil (water.py) and through the act's grade. Ocean wear on top:
green algae film, barnacles, pink coralline crust, a tube worm, a
periwinkle, silt in the joints. No outline: in a photo-real act the walls
cast a soft shadow on the floor (braid_block.gd).

The walls stand on a strongly blue sea floor, a little lighter than it, so
they need the water's blue in them and joints full of sand, not black ones
(2026-12-26: dark grey, they looked cut out of another picture).

python3 bricks_hd.py -> out/environment/block-1?.png, previews/hd_bricks.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
from water import veil

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
KE, SA, ST, CO, VI, TE = (RAMPS[k] for k in ("kelp", "sand", "stone", "coral", "violet", "teal"))
T = 24
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)

# Wet stone: (colour, weight). Blue-grey basalt and granite, the odd
# darker or lilac-tinted cobble (the user's tiles mix these).
STONE = [("#4e5868", 5), ("#5a6474", 4), ("#444c5a", 4), ("#66707e", 2), ("#55546a", 2), ("#3c4452", 2)]
JOINT = "#5c5a50"          # sand, washed in between them
VEIL = 0.35                # how much water is over them (the ground: 1)
EXPOSURE = 2.1
N_COBBLES = 13
LAYOUT_SEED = 7


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def wrap_noise(rng, sigma):
    n = ndimage.gaussian_filter(rng.standard_normal((T, T)), sigma, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def layout():
    """Cobble id per pixel (-1 = joint) and a 0..1 dome (1 at the middle of
    a cobble, 0 at its edge), from 13 relaxed points on the wrapping tile."""
    rng = np.random.default_rng(LAYOUT_SEED)
    pts = rng.random((N_COBBLES, 2)) * T
    yy, xx = np.mgrid[0:T, 0:T] + 0.5
    for _ in range(6):                      # Lloyd relaxation: even, cobble-like cells
        d = np.stack([np.hypot((xx - px + T / 2) % T - T / 2, (yy - py + T / 2) % T - T / 2) for px, py in pts])
        own = d.argmin(0)
        for k in range(N_COBBLES):
            sel = own == k
            ang_x = np.angle(np.exp(2j * np.pi * xx[sel] / T).mean()) / (2 * np.pi) * T % T
            ang_y = np.angle(np.exp(2j * np.pi * yy[sel] / T).mean()) / (2 * np.pi) * T % T
            pts[k] = (ang_x, ang_y)
    # Stretch each cell a little (cobbles are oval, not round).
    stretch = rng.uniform(0.8, 1.25, N_COBBLES)
    d = np.stack([np.hypot(((xx - px + T / 2) % T - T / 2) * s, (yy - py + T / 2) % T - T / 2)
                  for (px, py), s in zip(pts, stretch)])
    order = np.sort(d, 0)
    own = d.argmin(0)
    gap = order[1] - order[0]               # 0 on the border between two cobbles
    ident = np.where(gap > 1.1, own, -1)
    # Dome: distance in from the joint, smoothed, normalised per cobble.
    inside = ndimage.distance_transform_edt(np.tile(ident >= 0, (3, 3)))[T:2 * T, T:2 * T]
    dome = np.zeros((T, T))
    for k in range(N_COBBLES):
        sel = ident == k
        if sel.any():
            dome[sel] = inside[sel] / inside[sel].max()
    return ident, dome


def tile(letter, seed, feature=None):
    rng = np.random.default_rng(seed)
    ident, dome = layout()
    is_stone = ident >= 0
    weights = np.array([w for _, w in STONE], float)
    tones = [STONE[i][0] for i in rng.choice(len(STONE), N_COBBLES, p=weights / weights.sum())]

    # --- height: water-worn domes, grain, pits.
    rounded = np.sqrt(np.clip(dome, 0, 1))
    height = np.where(is_stone, 0.4 + 1.5 * rounded, -0.6)
    height += 0.12 * wrap_noise(rng, 0.7) * is_stone + 0.06 * wrap_noise(rng, 2.0)
    pits = (rng.random((T, T)) < 0.05) & is_stone & (dome > 0.3)
    height[pits] -= 0.3

    # --- colour: each cobble its own stone, mottled and flecked.
    albedo = np.zeros((T, T, 3))
    mottle = wrap_noise(rng, 1.2)
    fine = rng.standard_normal((T, T))
    for k in range(N_COBBLES):
        albedo[ident == k] = lin(tones[k]) * (0.85 + 0.3 * rng.random())
    albedo *= (1 + 0.14 * mottle + 0.07 * fine)[..., None]
    pale = (rng.random((T, T)) < 0.012) & is_stone
    albedo[pale] = albedo[pale] * 0.7 + lin(ST[2]) * 0.3                   # quartz flecks
    dark = (rng.random((T, T)) < 0.07) & is_stone
    albedo[dark] *= 0.72
    joint = lin(JOINT) * (0.7 + 0.5 * rng.random((T, T)))[..., None]
    silt = (~is_stone) & (wrap_noise(rng, 1.0) > 0.6)
    joint[silt] = lin(SA[0]) * 0.55 * (0.8 + 0.4 * rng.random((silt.sum(), 1)))   # silt settled in the joints
    albedo = np.where(is_stone[..., None], albedo, joint)
    # Each cobble darker at its foot (wet, shaded).
    yy = np.mgrid[0:T, 0:T][0]
    foot = np.zeros((T, T))
    for k in range(N_COBBLES):
        sel = ident == k
        if sel.any():
            ys = yy[sel]
            foot[sel] = np.clip((ys - ys.mean()) / (ys.max() - ys.mean() + 1e-6), 0, 1)
    albedo *= (1 - 0.2 * foot)[..., None]
    shine = np.where(is_stone, 0.8, 0.2)

    # --- ocean wear.
    def film(mask, col, amount, lift=0.15):
        n = mask.sum()
        c = col * (0.75 + 0.5 * rng.random((n, 1)))
        albedo[mask] = albedo[mask] * (1 - amount) + c * amount
        height[mask] += lift * rng.random(n)

    def spots(count, size, colour_fn, h, where):
        cand = np.argwhere(where)
        for i in rng.choice(len(cand), min(count, len(cand)), replace=False):
            cy, cx = cand[i]
            for dy in range(size):
                for dx in range(size):
                    y, x = (cy + dy) % T, (cx + dx) % T
                    edge = dy in (0, size - 1) or dx in (0, size - 1)
                    albedo[y, x] = colour_fn(edge)
                    height[y, x] = height[cy, cx] + (h * 0.6 if edge else h)
                    shine[y, x] = 0.3

    algae_joint = (~is_stone) & (wrap_noise(rng, 1.1) > 0.8)
    if feature == "algae":
        top = is_stone & (dome > 0.25) & (wrap_noise(rng, 1.4) > -0.1)
        film(top, lin(KE[1]) * 0.6 + lin(TE[0]) * 0.4, 0.55)
        film(algae_joint | ((~is_stone) & (rng.random((T, T)) < 0.4)), lin(KE[0]) * 0.7 + lin(KE[1]) * 0.3, 0.8, 0.5)
        shine[top] = 0.4
    elif feature == "barnacles":
        film(algae_joint, lin(KE[0]), 0.6, 0.4)
        # Barnacles: grey-white cones (3x3, the middle a dark opening).
        cand = np.argwhere(is_stone & (dome > 0.35))
        for i in rng.choice(len(cand), 4, replace=False):
            cy, cx = cand[i]
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    y, x = (cy + dy) % T, (cx + dx) % T
                    if dy == dx == 0:
                        albedo[y, x] = lin("#3a3c40")
                        height[y, x] += 0.3
                    elif abs(dy) + abs(dx) == 1 or rng.random() < 0.5:
                        albedo[y, x] = lin("#8a887e") * (0.7 + 0.3 * rng.random())
                        height[y, x] += 0.7
                    shine[y, x] = 0.3
    elif feature == "coralline":
        crust = is_stone & (wrap_noise(rng, 1.3) > 0.75) & (rng.random((T, T)) < 0.85)
        film(crust, (lin(CO[3]) * 0.5 + lin(VI[2]) * 0.5) * 0.7, 0.45, 0.2)
        film(algae_joint, lin(KE[0]), 0.6, 0.4)
        shine[crust] = 0.15
    elif feature == "worm":
        # A tube worm's pale, coiled tube across two cobbles.
        path = [(5, 9), (6, 9), (7, 10), (8, 10), (9, 11), (10, 11), (11, 11), (12, 12), (12, 13), (11, 14)]
        for x, y in path:
            albedo[y, x] = lin(SA[1]) * (0.5 + 0.15 * rng.random())
            height[y, x] = max(height[y, x], 1.6) + 0.25
            shine[y, x] = 0.5
        film(algae_joint, lin(KE[0]), 0.5, 0.3)
    elif feature == "snail":
        # A periwinkle in a joint, and silt along the bottom of the stones.
        for (dy, dx), c in {(0, 0): "#5c4a3e", (0, 1): "#7a6250", (1, 0): "#4a3a30", (1, 1): "#6a5444",
                            (-1, 1): "#3a2e28"}.items():
            y, x = (14 + dy) % T, (16 + dx) % T
            albedo[y, x] = lin(c)
            height[y, x] = 1.5
            shine[y, x] = 0.9
        film(is_stone & (foot > 0.6) & (rng.random((T, T)) < 0.6), lin(SA[1]), 0.35, 0.0)
    else:
        film(algae_joint & (rng.random((T, T)) < 0.6), lin(KE[0]), 0.6, 0.3)

    # --- light: normals, cast shadows into the joints, occlusion, wet sheen.
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    n = np.stack([-gx * 2.2, -gy * 2.2, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones((T, T))
    lx, ly, lz = LIGHT
    for k in (1, 2, 3):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = np.roll(np.roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.6, 0.3, 1))
    ao = np.clip(1 + 0.4 * (height - ndimage.gaussian_filter(height, 1.5, mode="wrap")), 0.45, 1.15)
    half = LIGHT + np.array([0, 0, 1.0])
    half /= np.linalg.norm(half)
    spec = shine * np.clip((n * half).sum(-1), 0, 1) ** 30 * 0.35 * shadow
    light = 0.22 * ao + 0.9 * diff * shadow
    rgb = linear_to_srgb(albedo * light[..., None] * EXPOSURE + spec[..., None] * lin(TE[2]))
    rgb = grade(veil(rgb.reshape(-1, 3), VEIL)).reshape(T, T, 3)
    img = np.zeros((T, T, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, "block-1%s.png" % letter))
    return img


TILES = [("a", 31, None), ("b", 32, "algae"), ("c", 33, "barnacles"), ("d", 34, "coralline"), ("e", 35, "worm"),
         ("f", 36, "snail")]


def main():
    tiles = [tile(l, s, f) for l, s, f in TILES]
    rng = np.random.default_rng(3)
    wall = np.zeros((T * 4, T * 8, 4), np.uint8)
    for cy in range(4):
        for cx in range(8):
            wall[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T] = tiles[rng.integers(len(tiles))]
    os.makedirs(PREV, exist_ok=True)
    pixr.save(np.repeat(np.repeat(wall, 5, 0), 5, 1), os.path.join(PREV, "hd_bricks.png"))
    big = np.concatenate([np.pad(t, ((0, 0), (0, 2), (0, 0))) for t in tiles], 1)
    pixr.save(np.repeat(np.repeat(big, 10, 0), 10, 1), os.path.join(PREV, "hd_bricks_tiles.png"))
    print("drew cobbles")


if __name__ == "__main__":
    main()
