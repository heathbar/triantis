"""Photo-real wall stones for the meadow act: block-1a..f, 24x24, tiling.

Keeps the user's layout (their grey stone tiles): 1px mortar joints on the
tile's top row and left column, one tall stone (7x15) on the left, two
squares (7x7) beside it over one long stone (15x7), and three squares along
the bottom. Every tile has the same joints, so any tile sits next to any
other on the 24px world grid.

Built like the ground (ground.py): a height field (dressed stones with
bevelled edges standing proud of the joints, granite grain, pits, chipped
arrises) and a colour map (granite with feldspar and mica flecks, darker damp
toward the bottom of each stone), lit from the top left with shadows cast
into the joints and ambient occlusion, all wrapping at the tile's edges, then
put through the act's grade. Meadow wear on top: moss in the joints, lichen
rosettes, damp stains, a crack, ivy. No outline: the game gives each wall a
lit side, a shaded front, a shadow and grass at its foot (braid_block.gd).

Composition pass (2026-12-26): the granite is the warm grey of the pebbles
lying in the ground (it was a cool blue-grey that nothing else in the meadow
has), and the joints are packed with earth and moss instead of near-black, so
the walls no longer read as a dark grid drawn over the grass.

python3 bricks_hd.py -> out/environment/block-1?.png, previews/hd_bricks.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
G, SG, E, ST, SU = (RAMPS[k] for k in ("grass", "sage", "earth", "stone", "sun"))
T = 24
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)

# Granite: (colour, weight). Warm greys, like the ground's own pebbles, with
# a few greyer and darker stones among them.
GRANITE = [("#8f897c", 5), ("#837e73", 5), ("#97937f", 3), ("#7c7a75", 3), ("#a19b8a", 2), ("#8a7f6d", 2),
           ("#7b7c76", 2)]
# Earth packed into the joints.
MORTAR = "#6d5f45"
# The user's layout: (x0, y0, w, h) of each stone, inside 1px joints.
STONES = [(1, 1, 7, 15), (9, 1, 7, 7), (17, 1, 7, 7), (9, 9, 15, 7), (1, 17, 7, 7), (9, 17, 7, 7), (17, 17, 7, 7)]


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def wrap_noise(rng, sigma):
    n = ndimage.gaussian_filter(rng.standard_normal((T, T)), sigma, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def layout():
    """stone id per pixel (-1 = joint) and each pixel's distance in from its
    stone's nearest edge (0 = edge pixel)."""
    ident = np.full((T, T), -1)
    inset = np.zeros((T, T))
    for k, (x0, y0, w, h) in enumerate(STONES):
        for dy in range(h):
            for dx in range(w):
                ident[y0 + dy, x0 + dx] = k
                inset[y0 + dy, x0 + dx] = min(dx, w - 1 - dx, dy, h - 1 - dy)
    return ident, inset


def tile(letter, seed, feature=None):
    rng = np.random.default_rng(seed)
    ident, inset = layout()
    is_stone = ident >= 0
    weights = np.array([w for _, w in GRANITE], float)
    granite = [GRANITE[i][0] for i in rng.choice(len(GRANITE), len(STONES), p=weights / weights.sum())]

    # --- height: dressed stones, a rounded bevel, grain, pits, chipped arrises.
    height = np.where(is_stone, 1.3 - 0.6 * (inset == 0) - 0.15 * (inset == 1), -0.1)
    # Each stone bulges a little (hand-dressed, not sawn).
    for k, (x0, y0, w, h) in enumerate(STONES):
        sel = ident == k
        yy, xx = np.nonzero(sel)
        u, v = (xx - x0 + 0.5) / w - 0.5, (yy - y0 + 0.5) / h - 0.5
        height[yy, xx] += 0.25 * (1 - 4 * (u * u + v * v)) * rng.uniform(0.6, 1.2)
    height += 0.16 * wrap_noise(rng, 0.7) * is_stone + 0.08 * wrap_noise(rng, 2.0)
    pits = (rng.random((T, T)) < 0.04) & is_stone & (inset > 0)
    height[pits] -= 0.4
    chips = np.zeros((T, T), bool)
    for x0, y0, w, h in STONES:
        if rng.random() < 0.5:
            cx = x0 + rng.choice([0, 1, w - 2, w - 1])
            cy = y0 + rng.choice([0, h - 1])
            for dx, dy in [(0, 0), (1, 0), (0, 1)][: rng.integers(1, 4)]:
                chips[min(cy + dy, T - 1), min(cx + dx, T - 1)] = True
    height[chips & is_stone] = 0.0

    # --- colour: each stone its own granite, grained and flecked.
    albedo = np.zeros((T, T, 3))
    mottle = wrap_noise(rng, 1.3)
    fine = rng.standard_normal((T, T))
    for k in range(len(STONES)):
        albedo[ident == k] = lin(granite[k]) * (0.85 + 0.3 * rng.random())
    albedo *= (1 + 0.12 * mottle + 0.06 * fine)[..., None]
    feldspar = (rng.random((T, T)) < 0.03) & is_stone
    albedo[feldspar] = albedo[feldspar] * 0.7 + lin("#b5a596") * 0.3     # pinkish feldspar grains
    dark_grain = (rng.random((T, T)) < 0.06) & is_stone
    albedo[dark_grain] *= 0.75                                           # biotite specks
    mica = (rng.random((T, T)) < 0.006) & is_stone
    albedo[mica] = albedo[mica] * 0.5 + lin(ST[4]) * 0.4
    mortar = lin(MORTAR) * (0.7 + 0.45 * rng.random((T, T)))[..., None]
    albedo = np.where(is_stone[..., None], albedo, mortar)
    albedo[chips & is_stone] = lin("#a4a49c") * 0.85                     # fresh stone in a chip
    # Damp creeping up from the joint below each stone.
    damp = np.zeros((T, T))
    for k, (x0, y0, w, h) in enumerate(STONES):
        for dy in range(h):
            damp[y0 + dy, x0:x0 + w] = max(0.0, (dy - h * 0.55) / (h * 0.45))
    albedo *= (1 - 0.16 * damp)[..., None]
    moss_in_joints = (~is_stone) & (wrap_noise(rng, 1.2) > 0.35)

    # --- tile features (meadow wear).
    def moss(mask, amount=1.0):
        col = (lin(G[1]) * 0.55 + lin(SG[1]) * 0.45) * (0.75 + 0.5 * rng.random((mask.sum(), 1)))
        albedo[mask] = albedo[mask] * (1 - amount) + col * amount
        height[mask] = np.maximum(height[mask], 0.3) + 0.35 * rng.random(mask.sum())

    if feature == "moss":
        moss(moss_in_joints | ((~is_stone) & (rng.random((T, T)) < 0.35)))
        spread = np.zeros((T, T), bool)
        spread[ndimage.binary_dilation(moss_in_joints, iterations=1) & is_stone & (rng.random((T, T)) < 0.45)] = True
        moss(spread, 0.8)
    elif feature == "lichen":
        for _ in range(3):
            cy, cx = rng.integers(0, T, 2)
            r = rng.uniform(1.5, 2.8)
            yy, xx = np.mgrid[0:T, 0:T]
            d = np.hypot((yy - cy + T / 2) % T - T / 2, (xx - cx + T / 2) % T - T / 2)
            m = (d < r + 0.6 * wrap_noise(rng, 0.8)) & is_stone
            col = lin("#98a07a") if rng.random() < 0.6 else lin("#b0a070")
            albedo[m] = albedo[m] * 0.45 + col * 0.55 * (0.85 + 0.3 * rng.random((m.sum(), 1)))
            albedo[m & (d > r - 0.8)] *= 1.12                            # lichen rims a little paler
    elif feature == "damp":
        # A dark damp stain spreading from one corner (the user's tiles had these).
        stain = np.clip(1.25 - np.hypot(np.arange(T)[:, None] - 16, np.arange(T)[None, :] - 6) / 9.0
                        + 0.3 * wrap_noise(rng, 2.0), 0, 1)
        albedo *= (1 - 0.55 * stain)[..., None]
        moss(moss_in_joints & (stain > 0.3), 0.7)
    elif feature == "crack":
        path = [(12, 9), (12, 10), (13, 11), (13, 12), (14, 13), (14, 14), (15, 15)]
        for x, y in path:
            height[y, x] -= 0.7
            albedo[y, x] *= 0.3
        moss(moss_in_joints, 0.6)
    elif feature == "ivy":
        # A sprig of ivy creeping out of a joint: small dark glossy leaves.
        leaves = [(8, 3), (8, 5), (7, 6), (9, 6), (8, 8), (10, 8), (11, 7), (6, 7), (8, 10), (7, 11)]
        for x, y in leaves:
            for dx, dy in ((0, 0), (1, 0), (0, 1)):
                yy, xx = (y + dy) % T, (x + dx) % T
                albedo[yy, xx] = lin(G[1]) * (0.8 + 0.45 * rng.random()) * (1.25 if (dx, dy) == (0, 0) else 1.0)
                height[yy, xx] = 1.7 + 0.3 * rng.random()
        for x, y in [(8, 4), (8, 7), (8, 9)]:
            albedo[y, x] = lin(E[1])                                     # the stem
            height[y, x] = 1.5
    else:
        moss(moss_in_joints & (rng.random((T, T)) < 0.5), 0.6)

    # --- light: normals, cast shadows into the joints, occlusion.
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    n = np.stack([-gx * 3.0, -gy * 3.0, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones((T, T))
    lx, ly, lz = LIGHT
    for k in (1, 2, 3):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = np.roll(np.roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.6, 0.45, 1))
    ao = np.clip(1 + 0.45 * (height - ndimage.gaussian_filter(height, 1.5, mode="wrap")), 0.45, 1.15)
    light = 0.3 * ao + 0.9 * diff * shadow
    rgb = linear_to_srgb(albedo * light[..., None] * 0.9)
    rgb = grade(rgb.reshape(-1, 3)).reshape(T, T, 3)
    img = np.zeros((T, T, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, "block-1%s.png" % letter))
    return img


TILES = [("a", 31, None), ("b", 32, "moss"), ("c", 33, "damp"), ("d", 34, "lichen"), ("e", 35, "crack"),
         ("f", 36, "ivy")]


def main():
    tiles = [tile(l, s, f) for l, s, f in TILES]
    rng = np.random.default_rng(3)
    wall = np.zeros((T * 4, T * 8, 4), np.uint8)
    for cy in range(4):
        for cx in range(8):
            wall[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T] = tiles[rng.integers(len(tiles))]
    os.makedirs(PREV, exist_ok=True)
    pixr.save(np.repeat(np.repeat(wall, 5, 0), 5, 1), os.path.join(PREV, "hd_bricks.png"))
    print("drew stones")


if __name__ == "__main__":
    main()
