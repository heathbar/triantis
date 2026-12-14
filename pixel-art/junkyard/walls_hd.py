"""The junkyard act's lane walls: scavenged corrugated steel sheets.

wall-1a..e.png (64x16, the walls the level builds round and between the
lanes; braid_block.gd tiles them along the wall, one random pick per tile,
and turns them for walls running up and down). Blocks inside the strips keep
the red brick (block-1a..f), so the lanes' edges read apart from the
obstacles in them.

Each tile is one sheet laid along the wall: 4px corrugations running across
it (the shop roof's pitch), its left edge lapped over the sheet before it
(a raised lip with a row of screws), screwed down along two rails, dirt in
the troughs and soft dark cut edges (no outline). Every sheet has the same
corrugation and lap, so any one sits next to any other:
  a  galvanised zinc, spangle and white rust     d  barn red, faded and chipped
  b  rusted through, two holes                    e  cream, rust runs, a dent
  c  faded blue, paint peeling to bare metal

Built like the other junkyard pieces (misc_hd.py): a height field and a
colour map, lit from the top left, then put through the act's grade.

python3 walls_hd.py -> out/environment/wall-1a..e.png, previews/hd_walls.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, noise, render, save, PREV

E, S, RU, RD, Y, O, B = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue"))
W, H = 64, 16
PITCH = 4          # corrugation pitch (the shop roof's)
LAP = 3            # the lip lapped over the sheet before
RAILS = (3, 12)    # rows of screws (the rails underneath)
# Across the sheet: soft dark cut edges, a slight crown so the top edge
# catches the light and the bottom one falls into shade.
PROFILE = np.array([0.0, 0.8, 1.2, 1.4, 1.5, 1.55, 1.6, 1.6, 1.6, 1.6, 1.55, 1.5, 1.4, 1.2, 0.8, 0.0])


def sheet(letter, seed):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    corr = np.sin((x + 0.5) * 2 * math.pi / PITCH)          # +1 crests, -1 troughs
    crest = corr > 0.5
    trough = corr < -0.5
    height = PROFILE[:, None] + 0.55 * corr
    lap = x < LAP
    height[lap] += 0.4
    height += 0.05 * noise(rng, (H, W), (0.6, 2.0))

    # Paint / metal.
    mott = noise(rng, (H, W), (2.0, 5.0))
    if letter == "a":
        base = lin("#8b8986")
        # Spangle: blocky zinc crystals, a few shades.
        cells = ndimage.zoom(rng.random((H // 2 + 1, W // 3 + 1)), (2, 3), order=0)[:H, :W]
        albedo = base * (0.9 + 0.18 * cells)[..., None] * (1 + 0.05 * mott)[..., None]
        white = (noise(rng, (H, W), 1.2) > 1.1) & ~lap
        albedo[white] = albedo[white] * 0.4 + lin(S[4]) * 0.55
    elif letter == "b":
        r = np.clip(0.5 + 0.35 * noise(rng, (H, W), (1.5, 3.0)), 0, 1)
        albedo = (lin(RU[0]) * (1 - r)[..., None] + lin(RU[1]) * r[..., None]) * 0.95
        scale = (noise(rng, (H, W), 0.7) > 0.8)
        albedo[scale] = lin(E[1]) * 0.8
        albedo[crest] = albedo[crest] * 0.75 + lin(RU[2]) * 0.3
    elif letter == "c":
        albedo = np.broadcast_to(lin(B[1]) * 0.85 + lin(B[2]) * 0.2, (H, W, 3)).copy()
        albedo *= (1 + 0.07 * mott)[..., None]
        albedo[crest] = albedo[crest] * 0.85 + lin(B[2]) * 0.25      # sun-faded crests
    elif letter == "d":
        albedo = np.broadcast_to(lin(RD[0]) * 0.75 + lin(RD[1]) * 0.3, (H, W, 3)).copy()
        albedo *= (1 + 0.08 * mott)[..., None]
        albedo[crest] = albedo[crest] * 0.8 + lin("#b8746a") * 0.25  # chalky fade
    else:
        albedo = np.broadcast_to(lin(Y[0]) * 0.35 + lin(E[4]) * 0.6, (H, W, 3)).copy()
        albedo *= (1 + 0.06 * mott)[..., None]

    # Paint worn back to metal: blotches, more along the cut edges and the lap.
    if letter in "cde":
        edge = np.clip(1.5 - np.minimum(y, H - 1 - y), 0, 1.5)
        wear = noise(rng, (H, W), (1.2, 2.5)) + 0.5 * edge + 0.6 * lap - (1.3 if letter == "e" else 1.0)
        bare = wear > 0
        metal = lin("#7f7c78") * (0.9 + 0.1 * rng.random((H, W)))[..., None]
        rusty = noise(rng, (H, W), 0.9) > 0.2
        albedo[bare] = np.where(rusty[bare][:, None], lin(RU[1]) * 0.8, metal[bare])
        chip = (wear > -0.12) & ~bare
        albedo[chip] *= 0.8
        height[bare] -= 0.08

    # Rust runs from the screws down the troughs, and rust blooms.
    run = np.zeros((H, W))
    screws = [(LAP // 2 + 0.0, ry) for ry in RAILS]
    screws += [(sx, ry) for ry in RAILS for sx in range(LAP + 6, W, PITCH * 2)]
    for sx, sy in screws:
        sx, sy = int(sx), int(sy)
        if rng.random() < (0.85 if letter in "be" else 0.35):
            tx = sx + (1 if corr[sy, min(sx + 1, W - 1)] < corr[sy, sx] else -1)
            tx = min(max(tx, 0), W - 1)
            for k in range(1, int(rng.integers(3, 8))):
                yy = sy + k
                if yy < H - 1:
                    run[yy, tx] = max(run[yy, tx], 1 - k / 8)
    bloom = np.clip(noise(rng, (H, W), 1.6) - (0.6 if letter in "be" else 1.4), 0, 1)
    rust = np.clip(ndimage.gaussian_filter(run, 0.4) * 1.6 + bloom, 0, 1)
    rust_col = lin(RU[0]) * 0.6 + lin(RU[1]) * 0.35
    albedo = albedo * (1 - 0.7 * rust[..., None]) + rust_col * 0.7 * rust[..., None]

    if letter == "b":
        # Rusted through: two ragged holes (dark: the ground under the wall).
        for hx, hy, r in ((rng.integers(14, 24), rng.integers(5, 10), 1.6), (rng.integers(40, 52), rng.integers(6, 10), 1.2)):
            d = np.hypot((x - hx) * 0.8, y - hy) + 0.5 * rng.random((H, W))
            hole = d < r
            rim = (d < r + 1.2) & ~hole
            albedo[rim] = lin(RU[0]) * 0.55
            albedo[hole] = lin(INK) * 0.8
            height[hole] -= 1.0
    if letter == "e":
        # A dent: the corrugations pushed flat in a soft hollow.
        dx, dy = rng.integers(36, 46), rng.integers(6, 9)
        d = np.clip(1 - np.hypot((x - dx) / 6.0, (y - dy) / 3.5), 0, 1) ** 1.5
        height -= d * (0.9 + 0.45 * corr)
        albedo *= (1 - 0.12 * d)[..., None]

    # Dirt in the troughs and along the lower edge; grime up the lap.
    dirt = trough * 0.22 + np.clip((y - 10) / 5, 0, 1) * 0.3 + np.clip(noise(rng, (H, W), 1.5) * 0.15, 0, 0.3)
    albedo = albedo * (1 - dirt[..., None]) + lin(E[1]) * 0.35 * dirt[..., None]
    shade = lap & (x == LAP - 1)
    albedo[shade] *= 0.7
    # The lap's screws, then the rails' (on every other crest), with a dark washer.
    for sx, sy in screws:
        sx, sy = int(sx), int(sy)
        height[sy, sx] += 0.6
        albedo[sy, sx] = lin(S[3]) * 0.8
        if sy + 1 < H:
            albedo[sy + 1, sx] *= 0.6
    # Soft dark cut edges (no outline).
    albedo[0] *= 0.55
    albedo[H - 1] *= 0.45
    albedo *= (1 + 0.05 * rng.standard_normal((H, W)))[..., None]
    shine = np.where(letter == "a", 0.5, 0.3) if letter != "b" else 0.12
    return save(render(height, albedo, wrap=True, bump=1.6, shine=shine, exposure=1.05, ambient=0.24),
                "wall-1" + letter)


def main():
    walls = [sheet(l, 500 + i) for i, l in enumerate("abcde")]
    sc = 4
    row = np.concatenate(walls + [walls[0]], 1)
    big = np.zeros((H * sc * 2 + 12, row.shape[1] * sc + 8, 4), np.uint8)
    big[..., :3] = hex_rgb(E[2])
    big[..., 3] = 255
    big[4:4 + H * sc, 4:4 + row.shape[1] * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    order = [walls[i] for i in (3, 1, 4, 0, 2, 1)]
    row2 = np.concatenate(order, 1)
    big[8 + H * sc:8 + 2 * H * sc, 4:4 + row2.shape[1] * sc] = np.repeat(np.repeat(row2, sc, 0), sc, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_walls.png"))
    print("drew wall-1a..e")


if __name__ == "__main__":
    main()
