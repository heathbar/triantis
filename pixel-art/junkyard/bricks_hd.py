"""Photo-real wall bricks for the junkyard act: block-1a..f, 24x24, tiling.

Every tile has the same layout (4 courses of 6px: 5px brick + 1px mortar;
bricks 12px long, alternate courses offset 6px), so any tile sits next to
any other on the 24px world grid. Built like the ground (ground.py): a
height field (bevelled bricks standing proud of recessed mortar, clay grain,
pits, chipped corners) and a colour map (fired-clay reds and browns, mottled,
iron spots, grit in the mortar), lit from the top left with shadows cast
into the joints and ambient occlusion, all wrapping at the tile's edges,
then put through the act's grade (grade.py). No outline: the game lights
their sunny edges, shades their fronts and casts their shadow on the ground
(braid_block.gd).

python3 bricks_hd.py -> out/environment/block-1?.png, previews/hd_bricks.png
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
E, S, RU, O = RAMPS["earth"], RAMPS["steel"], RAMPS["rust"], RAMPS["olive"]
T = 24
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)

# Fired clay: (colour, weight). Mostly deep red-browns, some dark and burnt.
CLAY = [("#7c3c27", 5), ("#6c3424", 5), ("#84452b", 3), ("#5e3828", 3), ("#4a2c24", 2), ("#8e5232", 1),
        ("#5a2f2a", 2)]
MORTAR = "#6e655b"
DARKER = 0.8804   # the user's own: they darkened the finished tiles by this much (2026-12-25)


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def wrap_noise(rng, sigma):
    n = ndimage.gaussian_filter(rng.standard_normal((T, T)), sigma, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def layout():
    """brick id per pixel (-1 = mortar), each brick's (x0, y0), and each
    pixel's distance in from its brick's nearest edge (0 = edge pixel)."""
    ident = np.full((T, T), -1)
    inset = np.zeros((T, T))
    bricks = []
    for course in range(4):
        off = 0 if course % 2 == 0 else 6
        for i in range(2):
            x0, y0 = (off + i * 12) % T, course * 6
            k = len(bricks)
            bricks.append((x0, y0))
            for dy in range(5):
                for dx in range(11):
                    ident[y0 + dy, (x0 + dx) % T] = k
                    inset[y0 + dy, (x0 + dx) % T] = min(dx, 10 - dx, dy, 4 - dy)
    return ident, inset, bricks


def tile(letter, seed, feature=None):
    rng = np.random.default_rng(seed)
    ident, inset, bricks = layout()
    is_brick = ident >= 0
    weights = np.array([w for _, w in CLAY], float)
    clay = [CLAY[i][0] for i in rng.choice(len(CLAY), len(bricks), p=weights / weights.sum())]

    # --- height: bricks proud of the mortar, rounded edges, grain, pits, chips.
    height = np.where(is_brick, 1.0 - 0.35 * (inset == 0) - 0.08 * (inset == 1), -0.2)
    height += 0.18 * wrap_noise(rng, 0.8) * is_brick + 0.1 * wrap_noise(rng, 2.0)
    pits = (rng.random((T, T)) < 0.05) & is_brick & (inset > 0)
    height[pits] -= 0.45
    chips = np.zeros((T, T), bool)
    for x0, y0 in bricks:
        if rng.random() < 0.45:
            cx = (x0 + rng.choice([0, 1, 9, 10])) % T
            cy = y0 + rng.choice([0, 4])
            for dx, dy in [(0, 0), (1, 0), (0, 1)][: rng.integers(1, 4)]:
                chips[(cy + dy) % T, (cx + dx) % T] = True
    height[chips & is_brick] = -0.05
    mortar_grit = (rng.random((T, T)) < 0.25) & ~is_brick
    height[mortar_grit] += 0.12

    # --- colour: each brick its own fired clay, mottled; grit in the mortar.
    albedo = np.zeros((T, T, 3))
    mottle = wrap_noise(rng, 1.2)
    fine = rng.standard_normal((T, T))
    for k, (x0, y0) in enumerate(bricks):
        sel = ident == k
        albedo[sel] = lin(clay[k]) * (0.85 + 0.3 * rng.random())
    albedo *= (1 + 0.13 * mottle + 0.06 * fine)[..., None]
    iron = (rng.random((T, T)) < 0.06) & is_brick
    albedo[iron] *= 0.55                                   # dark iron spots
    flecks = (rng.random((T, T)) < 0.012) & is_brick
    albedo[flecks] = albedo[flecks] * 0.5 + lin(E[4]) * 0.5  # light grog flecks
    mortar = lin(MORTAR) * (0.75 + 0.35 * rng.random((T, T)))[..., None]
    albedo = np.where(is_brick[..., None], albedo, mortar)
    albedo[chips & is_brick] = lin("#9a6a4a") * 0.8         # fresh clay inside a chip
    # Years of dirt: darker toward the bottom of each course (grime runs down).
    grime = np.zeros((T, T))
    for x0, y0 in bricks:
        for dy in range(5):
            for dx in range(11):
                grime[y0 + dy, (x0 + dx) % T] = dy / 4.0
    albedo *= (1 - 0.12 * grime)[..., None]

    # --- tile features.
    if feature == "soot":
        sootmap = np.clip(1.2 - (np.arange(T)[None, :] + np.arange(T)[:, None]) / 22.0 + 0.3 * wrap_noise(rng, 2.0), 0, 1)
        albedo *= (1 - 0.6 * sootmap)[..., None]
    elif feature == "efflorescence":
        # White salt bloom seeping out under a joint.
        bloom = np.clip(wrap_noise(rng, 1.5) * 0.8 + 0.2, 0, 1) * (np.abs(np.arange(T)[:, None] - 13.5) < 3.5)
        bloom *= np.clip(1 - np.abs(np.arange(T)[None, :] - 9) / 7.0, 0, 1)
        bloom *= 0.45
        albedo = albedo * (1 - bloom[..., None]) + lin(S[3]) * bloom[..., None]
    elif feature == "crack":
        path = [(13, 7), (14, 8), (14, 9), (15, 10), (15, 11), (16, 13), (16, 14), (17, 15), (17, 16)]
        for x, y in path:
            height[y % T, x % T] -= 0.6
            albedo[y % T, x % T] *= 0.35
    elif feature == "weed":
        moss = np.zeros((T, T), bool)
        for x, y in [(15, 11), (16, 11), (17, 11), (18, 11), (19, 11), (16, 10), (17, 10), (18, 10), (5, 23), (6, 23),
                     (7, 23), (6, 22)]:
            moss[y, x] = True
        for x, y in [(16, 9), (15, 8), (18, 9), (19, 8), (17, 9), (17, 8), (14, 7), (20, 7), (17, 7)]:
            moss[y, x] = True
        albedo[moss] = (lin(O[1]) * 0.6 + lin(O[2]) * 0.4) * (0.8 + 0.4 * rng.random((moss.sum(), 1)))
        height[moss] += 0.5
    elif feature == "rust":
        # A rust stain running down from an old iron fixing.
        run = np.zeros((T, T))
        for y in range(5, 18):
            for x in range(2, 7):
                run[y, x] = max(0, 1 - abs(x - 4 - 0.15 * (y - 5)) / 1.8) * (1 - (y - 5) / 14)
        run *= np.clip(0.6 + 0.4 * wrap_noise(rng, 1.0), 0, 1)
        albedo = albedo * (1 - 0.6 * run[..., None]) + lin(RU[1]) * 0.6 * run[..., None]
        albedo[6, 4] = lin(S[1]) * 0.6
        height[6, 4] += 0.5

    # --- light: normals, cast shadows into the joints, occlusion.
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    n = np.stack([-gx * 2.4, -gy * 2.4, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones((T, T))
    lx, ly, lz = LIGHT
    for k in (1, 2, 3):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = np.roll(np.roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.6, 0.3, 1))
    ao = np.clip(1 + 0.45 * (height - ndimage.gaussian_filter(height, 1.5, mode="wrap")), 0.45, 1.15)
    light = 0.22 * ao + 0.95 * diff * shadow
    rgb = linear_to_srgb(albedo * light[..., None] * 1.08)
    rgb = grade(rgb.reshape(-1, 3)).reshape(T, T, 3)
    img = np.zeros((T, T, 4), np.uint8)
    img[..., :3] = np.round(np.clip(np.round(rgb), 0, 255) * DARKER)
    img[..., 3] = 255
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, "block-1%s.png" % letter))
    return img


def main():
    tiles = [tile(l, s, f) for l, s, f in [("a", 21, None), ("b", 22, "crack"), ("c", 23, "soot"),
                                           ("d", 24, "efflorescence"), ("e", 25, "weed"), ("f", 26, "rust")]]
    rng = np.random.default_rng(3)
    wall = np.zeros((T * 4, T * 8, 4), np.uint8)
    for cy in range(4):
        for cx in range(8):
            wall[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T] = tiles[rng.integers(len(tiles))]
    pixr.save(np.repeat(np.repeat(wall, 5, 0), 5, 1), os.path.join(PREV, "hd_bricks.png"))
    print("drew bricks")


if __name__ == "__main__":
    main()
