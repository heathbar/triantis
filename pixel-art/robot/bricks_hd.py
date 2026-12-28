"""The robot act's walls, photo-real.

block-1a..f.png (24x24, mixed per 24px cell, the cells starting at each wall's
own corner): the user's dark grid tile (a black square with a frame and faint
specks) as the louvred steel lids of low machine housings: a bevelled gunmetal
frame round each tile (so any mix of letters lines up), and slats leaning over
one another, lit along their upper edge, dark in the gaps between them. They
stand on the floor, so they're darker than it but never black (over a black
void, as they were till 2026-12-26, they read as holes in it).
All but one run their slats the same way, so a wall of them reads as one
machine (a mix of directions looked like a patchwork):
  a  plain                         d  a small plate with a status LED
  b  a rib down the middle         e  diamond tread hatch, bolted
  c  plain, dusty                  f  rusty, one slat bent
block-front-1.png (24x9): the front of the housings, below the lid, in shade:
the game draws it along the walls' open bottom edges (braid_block.gd).

wall-1a..e.png (64x16, the lane walls; tiled along the wall, one pick per
tile, turned 90 degrees for walls running up and down): the user's steel
beams at photo-real detail: a lit top bevel, a brushed gunmetal body with
grime, a shaded lower bevel, a plate seam at each tile's ends, and each
variant's own detail from the user's art (a: small plate and seam, b: plain
with bolts, c: rusty inset hatch, d: slot and bolts, e: vent bracket).

python3 bricks_hd.py -> out/environment/block-1a..f.png, block-front-1.png,
                        wall-1a..e.png, previews/hd_bricks.png
"""
import os
import numpy as np

import pixr
from grade import grade, linear_to_srgb
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, noise, render, save, brushed, PREV

C, S, RU, O, CY, RD = (RAMPS[k] for k in ("concrete", "steel", "rust", "olive", "cyan", "red"))


GUNMETAL = lin(S[1]) * 0.75 + lin(C[1]) * 0.25
GAP = lin(INK) * 0.5 + lin(S[0]) * 0.35


def lid(letter, seed):
    rng = np.random.default_rng(seed)
    n = 24
    y, x = np.mgrid[0:n, 0:n].astype(float)
    edge = np.minimum(np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y))
    frame = edge < 2
    inner = ~frame
    height = np.full((n, n), 1.2)
    albedo = np.broadcast_to(GUNMETAL, (n, n, 3)) * brushed(rng, (n, n), (2.0, 2.0), 0.07)[..., None]
    if letter != "e":
        # The slats, 3 px each and 1 px apart: the far edge high, the near one
        # tucked under the next.
        row = np.mod(y - 2, 4)
        gap = inner & (row == 0)
        slat = inner & ~gap
        height[slat] = (1.35 - 0.35 * (row - 1) + 0.05 * noise(rng, (n, n), (0.4, 3.0)))[slat]
        albedo[slat] *= (1.12 - 0.2 * (row - 1))[slat][..., None]
        height[gap] = -0.6
        albedo[gap] = GAP
        if letter == "b":
            rib = inner & ((x == 11) | (x == 12))
            height[rib] = 1.5
            albedo[rib] = GUNMETAL * np.where(x == 11, 1.1, 0.85)[rib][..., None]
        if letter == "f":
            bent = slat & (y >= 11) & (y <= 13) & (x > 8) & (x < 17)
            height[bent] -= 0.8
            albedo[bent] *= 0.6
    else:
        # A solid hatch: diamond tread plate, a lifting slot, 4 bolts.
        height[inner] = 1.0
        dia = inner & (np.mod(x + y, 4) == 0) & (np.mod(x - y, 4) == 0)
        height[dia] += 0.35
        albedo[inner] *= 0.85
        albedo[dia] *= 1.25
        slot = inner & (y == 11) & (x >= 9) & (x <= 14)
        albedo[slot] = lin(INK) * 0.7
        height[slot] = 0.2
        for bx, by in ((4, 4), (19, 4), (4, 19), (19, 19)):
            albedo[by, bx] = lin(S[2]) * 0.9
            height[by, bx] = 1.5
        seam = inner & (edge == 2)
        albedo[seam] = lin(INK)
        height[seam] = 0.4
    # A dark joint at the very edge of the frame, and its bolts.
    joint = edge < 1
    albedo[joint] *= 0.6
    height[joint] = 0.7
    for bx, by in ((1, 1), (22, 1), (1, 22), (22, 22)):
        albedo[by, bx] = lin(S[2]) * 0.9
        height[by, bx] = 1.7
    if letter == "d":
        plate = (x >= 14) & (x <= 19) & (y >= 4) & (y <= 8)
        height[plate] = 1.6
        albedo[plate] = lin(S[0]) * 0.9
        albedo[6, 16] = lin(CY[2]) * 1.05
        albedo[6, 17] = lin(CY[1]) * 0.9
    if letter == "f":
        rust = noise(rng, (n, n), 1.4) > 0.8
        albedo[rust] = albedo[rust] * 0.55 + lin(RU[1]) * 0.35
    # Dust on it (more on c), and grime toward the bottom.
    dust = np.clip(noise(rng, (n, n), 3.0) * 0.5 + 0.2, 0, 1) * (0.3 if letter == "c" else 0.14)
    albedo = albedo * (1 - dust[..., None]) + lin(C[2]) * 0.6 * dust[..., None]
    g = np.clip(noise(rng, (n, n), 1.5) * 0.5 + (y / n - 0.5), 0, 1) * 0.25
    albedo = albedo * (1 - g[..., None]) + lin(O[0]) * g[..., None]
    return save(render(height, albedo, wrap=True, shine=0.3, exposure=1.0, shadow_len=2, ambient=0.24), "block-1" + letter)


def front(seed=320):
    """The housings' front: the lid's lip catching the light, the gap under it,
    a panel in shade with a rivet each side of its joint, and its foot."""
    rng = np.random.default_rng(seed)
    h, w = 9, 24
    y, x = np.mgrid[0:h, 0:w].astype(float)
    shade = np.array([1.5, 0.3, 0.5, 0.56, 0.54, 0.5, 0.46, 0.34, 0.2])[:, None]
    albedo = GUNMETAL * (shade * brushed(rng, (h, w), (1.5, 1.0), 0.06))[..., None]
    joint = (x == 0) & (y > 1)
    albedo[joint] *= 0.45
    for bx in (3, 20):
        albedo[3, bx] = GUNMETAL * 1.0
        albedo[4, bx] *= 0.6
    g = np.clip((y - 4) / 5 + 0.3 * noise(rng, (h, w), (0.8, 2.0)), 0, 1) * 0.3
    albedo = albedo * (1 - g[..., None]) + lin(O[0]) * 0.5 * g[..., None]
    rgb = grade(linear_to_srgb(albedo * 0.72).reshape(-1, 3)).reshape(h, w, 3)
    img = np.full((h, w, 4), 255, np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    return save(img, "block-front-1")


def wall(letter, seed):
    rng = np.random.default_rng(seed)
    h, w = 16, 64
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Profile across the wall: dark edge, lit top bevel, body, shaded lower
    # bevel, dark edge.
    prof = np.array([0.0, 1.2, 1.9, 2.2, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.2, 1.8, 1.1, 0.0])
    height = np.repeat(prof[:, None], w, 1) + 0.06 * noise(rng, (h, w), (1.0, 3.0))
    body = lin(S[1]) * 0.6 + lin(C[1]) * 0.4
    albedo = body * brushed(rng, (h, w), (0.3, 7.0), 0.04)[..., None]
    albedo = np.broadcast_to(albedo, (h, w, 3)).copy()
    # Slow mottling, grime pooling toward the lower edge, drips down the face.
    mott = noise(rng, (h, w), (3.0, 10.0))
    albedo *= (1 + 0.08 * mott)[..., None]
    grime = np.clip((y - 9) / 6, 0, 1) * np.clip(0.6 + 0.5 * noise(rng, (h, w), (1.0, 4.0)), 0, 1)
    albedo = albedo * (1 - 0.35 * grime[..., None]) + lin(O[0]) * 0.35 * grime[..., None]
    albedo[0] = lin(S[0]) * 0.6
    albedo[15] = lin(S[0]) * 0.45
    # Plate seam at the tile's ends (so tiles join plate to plate).
    seam = (x == 0)
    albedo[seam & (y > 0) & (y < 15)] = lin(INK) * 1.2
    height[seam] -= 0.6

    def rect(x0, y0, x1, y1, col, h_add, bevel=True):
        m = (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1)
        albedo[m] = col * brushed(rng, (h, w), (0.3, 3.0), 0.05)[m][..., None] if np.ndim(col) == 1 else col[m]
        height[m] += h_add
        if bevel:
            rim = m & ((x == x0) | (x == x1) | (y == y0) | (y == y1))
            albedo[rim] *= 0.75
        return m

    def bolt(bx, by):
        height[by, bx] += 0.7
        albedo[by, bx] = lin(S[3]) * 0.7

    def vseam(sx, y0, y1):
        m = (x == sx) & (y >= y0) & (y <= y1)
        albedo[m] = lin(INK) * 1.3
        height[m] -= 0.5

    if letter == "a":
        rect(30, 10, 50, 13, lin(RU[0]) * 0.8 + lin(S[0]) * 0.4, 0.5)
        vseam(46, 1, 6)
        height[3, 46:58] -= 0.4
        albedo[3, 46:58] *= 0.7
        bolt(31, 11), bolt(49, 11)
    elif letter == "b":
        vseam(32, 1, 4)
        bolt(6, 4), bolt(6, 11), bolt(58, 4), bolt(58, 11)
    elif letter == "c":
        m = rect(38, 6, 58, 13, lin(RU[0]) * 0.7 + lin(O[1]) * 0.35, -0.5)
        rust = m & (noise(rng, (h, w), 1.0) > 0.4)
        albedo[rust] = albedo[rust] * 0.6 + lin(RU[1]) * 0.35
        bolt(39, 7), bolt(57, 7), bolt(39, 12), bolt(57, 12)
    elif letter == "d":
        slot = (x >= 30) & (x <= 46) & (y == 2)
        albedo[slot] = lin(INK) * 0.9
        height[slot] -= 0.8
        vseam(7, 1, 14)
        bolt(4, 4), bolt(4, 11), bolt(10, 4), bolt(10, 11)
    elif letter == "e":
        vseam(30, 1, 14)
        vseam(33, 1, 14)
        vent = (x >= 31) & (x <= 32) & (y >= 4) & (y <= 11)
        albedo[vent & (np.mod(y, 2) == 0)] = lin(INK) * 1.0
        rect(8, 11, 12, 13, lin(S[2]) * 0.65, 0.4)
        bolt(28, 3), bolt(35, 12)
    # Rust weeping from a bolt or two.
    for by, bx in zip(*np.nonzero((height > 2.6) & (rng.random((h, w)) < 0.5))):
        for k in range(1, int(rng.integers(2, 5))):
            if by + k < 15:
                albedo[by + k, bx] = albedo[by + k, bx] * 0.65 + lin(RU[1]) * 0.3
    shine = 0.3
    return save(render(height, albedo, wrap=True, shine=shine, exposure=1.0, ambient=0.24), "wall-1" + letter)


def main():
    lids = [lid(l, 300 + i) for i, l in enumerate("abcdef")]
    skirt = front()
    walls = [wall(l, 400 + i) for i, l in enumerate("abcde")]
    # Preview: the lids in a 3x2 block mixed with their front, and the walls in
    # a row, 4x.
    sc = 4
    big = np.zeros((48 * sc + 16 + 16 * sc * 3 + 24, 64 * 3 * sc + 8, 4), np.uint8)
    big[..., :3] = hex_rgb(C[1])
    big[..., 3] = 255
    mix = np.concatenate([np.concatenate(lids[:3], 1), np.concatenate(lids[3:], 1)], 0)
    mix[-skirt.shape[0]:] = np.concatenate([skirt] * 3, 1)
    big[4:4 + 48 * sc, 4:4 + 72 * sc] = np.repeat(np.repeat(mix, sc, 0), sc, 1)
    row = np.concatenate(walls[:3], 1)
    y0 = 48 * sc + 12
    big[y0:y0 + 16 * sc, 4:4 + 192 * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    row = np.concatenate(walls[3:] + [walls[0]], 1)
    y0 += 16 * sc + 6
    big[y0:y0 + 16 * sc, 4:4 + 192 * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_bricks.png"))
    print("drew block-1a..f, block-front-1, wall-1a..e")


if __name__ == "__main__":
    main()
