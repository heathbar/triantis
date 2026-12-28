"""The junkyard act's lane walls: scavenged corrugated steel sheets.

wall-1a..g.png (64x16, the walls the level builds round and between the
lanes; braid_block.gd tiles them along the wall, one random pick per tile,
and turns them for walls running up and down). Blocks inside the strips keep
the red brick (block-1a..f), so the lanes' edges read apart from the
obstacles in them.

Each tile is one sheet laid along the wall: 4px corrugations running across
it (the shop roof's pitch), its left edge lapped over the sheet before it
(a raised lip with a row of screws), screwed down along two rails, dirt in
the troughs and soft dark cut edges (no outline). Every sheet has the same
corrugation and lap, so any one sits next to any other:
  a  galvanised zinc, spangle and white rust     e  cream, rust runs, a dent
  b  rusted through, two holes                    f  zinc, rusted up from the ground
  c  faded blue, paint peeling to bare metal      g  brown oxide primer, chalky
  d  barn red, faded and chipped

What's left of the paint is sun-bleached, and the yard's own dust lies over
every sheet (DUST), thickest at the foot: they were the brightest colours on
screen, a striped ribbon round every scene (2026-12-26).

wall-edge-1a..g.png (64x11): the same sheets' upper rows, for where they meet
open ground, starting OVER px above the wall: each sheet stands as high as
it was put up, its corrugations a wave along the cut edge, with the odd bite
rusted out of it or corner bent down.

Built like the other junkyard pieces (misc_hd.py): a height field and a
colour map, lit from the top left, then put through the act's grade.

python3 walls_hd.py -> out/environment/wall-1?.png, wall-edge-1?.png,
                       previews/hd_walls.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, noise, render, save, PREV

E, S, RU, RD, Y, O, B = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue"))
W, H = 64, 16
OVER, JOIN = 3, 8  # the edge art: px over the wall and into it (EDGE_OVER, EDGE_JOIN in braid_block.gd)
PITCH = 4          # corrugation pitch (the shop roof's)
LAP = 3            # the lip lapped over the sheet before
RAILS = (3, 12)    # rows of screws (the rails underneath)
DUST = 0.3         # how much of a sheet's colour the yard's dust hides
# Across the sheet: soft dark cut edges, a slight crown so the top edge
# catches the light and the bottom one falls into shade.
PROFILE = np.array([0.0, 0.8, 1.2, 1.4, 1.5, 1.55, 1.6, 1.6, 1.6, 1.6, 1.55, 1.5, 1.4, 1.2, 0.8, 0.0])
# How high each sheet stands over the wall's own edge (px; less than 0: short
# of it) at its left and right ends.
STANDS = {"a": (1.0, 1.0), "b": (0.0, 1.0), "c": (2.0, 0.6), "d": (1.4, 1.4), "e": (-0.6, 1.0), "f": (0.0, 0.0),
          "g": (2.0, 2.0)}


def top_edge(letter, rng, corr):
    """Where each column of the sheet starts, in px down from OVER above the
    wall: 0 is as high as the edge art goes."""
    x = np.arange(W)
    left, right = STANDS[letter]
    up = left + (right - left) * x / (W - 1)
    if letter == "b":                                              # rusted away in bites
        for at, wide, deep in ((9, 4, 3.0), (33, 6, 4.0), (50, 3, 2.5)):
            up -= np.clip(1 - np.abs(x - at) / wide, 0, 1) ** 0.6 * deep
    if letter == "f":
        up -= np.clip(1 - np.abs(x - 46) / 5, 0, 1) ** 0.6 * 2.5
    if letter == "d":                                              # a corner bent down
        up -= np.clip((x - 54) / 9, 0, 1) ** 1.3 * 3.0
    if letter == "g":
        up -= np.clip((8 - x) / 8, 0, 1) ** 1.3 * 2.5
    up = np.floor(up + 0.5) + (corr[0] > 0)                        # (crests stand proud of troughs)
    return np.clip(OVER - up, 0, OVER + JOIN - 3).astype(int)


def sheet(letter, seed):
    """[the whole sheet, its open edge]"""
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
    if letter in "af":
        base = lin("#8b8986") * (1.0 if letter == "a" else 0.86)
        # Spangle: blocky zinc crystals, a few shades.
        cells = ndimage.zoom(rng.random((H // 2 + 1, W // 3 + 1)), (2, 3), order=0)[:H, :W]
        albedo = base * (0.9 + 0.18 * cells)[..., None] * (1 + 0.05 * mott)[..., None]
        white = (noise(rng, (H, W), 1.2) > 1.1) & ~lap
        albedo[white] = albedo[white] * 0.55 + lin(S[4]) * 0.35
    elif letter == "b":
        r = np.clip(0.5 + 0.35 * noise(rng, (H, W), (1.5, 3.0)), 0, 1)
        albedo = (lin(RU[0]) * (1 - r)[..., None] + lin(RU[1]) * r[..., None]) * 0.95
        scale = (noise(rng, (H, W), 0.7) > 0.8)
        albedo[scale] = lin(E[1]) * 0.8
        albedo[crest] = albedo[crest] * 0.75 + lin(RU[2]) * 0.2
    elif letter == "c":
        albedo = np.broadcast_to(lin(B[1]) * 0.85 + lin(B[2]) * 0.2, (H, W, 3)).copy()
        albedo *= (1 + 0.07 * mott)[..., None]
        albedo[crest] = albedo[crest] * 0.85 + lin(B[2]) * 0.25      # sun-faded crests
    elif letter == "d":
        albedo = np.broadcast_to(lin(RD[0]) * 0.6 + lin("#7a4438") * 0.4, (H, W, 3)).copy()
        albedo *= (1 + 0.08 * mott)[..., None]
        albedo[crest] = albedo[crest] * 0.8 + lin("#a8786a") * 0.22  # chalky fade
    elif letter == "g":
        albedo = np.broadcast_to(lin(RU[0]) * 0.55 + lin(E[1]) * 0.4, (H, W, 3)).copy()
        albedo *= (1 + 0.09 * mott)[..., None]
        albedo[crest] = albedo[crest] * 0.8 + lin(E[4]) * 0.14
    else:
        albedo = np.broadcast_to(lin(Y[0]) * 0.2 + lin(E[4]) * 0.62, (H, W, 3)).copy()
        albedo *= (1 + 0.06 * mott)[..., None]

    # Paint worn back to metal: blotches, more along the cut edges and the lap.
    if letter in "cdeg":
        edge = np.clip(1.5 - np.minimum(y, H - 1 - y), 0, 1.5)
        wear = noise(rng, (H, W), (1.2, 2.5)) + 0.5 * edge + 0.6 * lap - {"c": 0.7, "d": 0.8, "e": 1.1, "g": 1.4}[letter]
        bare = wear > 0
        metal = lin("#7f7c78") * (0.9 + 0.1 * rng.random((H, W)))[..., None]
        rusty = noise(rng, (H, W), 0.9) > 0.0
        albedo[bare] = np.where(rusty[bare][:, None], lin(RU[0]) * 0.6 + lin(RU[1]) * 0.35, metal[bare])
        chip = (wear > -0.12) & ~bare
        albedo[chip] *= 0.8
        height[bare] -= 0.08

    # Rust runs from the screws down the troughs, and rust blooms.
    run = np.zeros((H, W))
    screws = [(LAP // 2 + 0.0, ry) for ry in RAILS]
    screws += [(sx, ry) for ry in RAILS for sx in range(LAP + 6, W, PITCH * 2)]
    for sx, sy in screws:
        sx, sy = int(sx), int(sy)
        if rng.random() < (0.85 if letter in "bef" else 0.5):
            tx = sx + (1 if corr[sy, min(sx + 1, W - 1)] < corr[sy, sx] else -1)
            tx = min(max(tx, 0), W - 1)
            for k in range(1, int(rng.integers(3, 8))):
                yy = sy + k
                if yy < H - 1:
                    run[yy, tx] = max(run[yy, tx], 1 - k / 8)
    bloom = np.clip(noise(rng, (H, W), 1.6) - (0.6 if letter in "be" else 1.1), 0, 1)
    if letter == "f":   # rust climbing up from the wet ground
        bloom = np.maximum(bloom, np.clip((y - 6 + 1.6 * noise(rng, (H, W), (1.0, 2.0))) / 5, 0, 1))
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

    # The yard's dust over the whole sheet; dirt in the troughs and splashed
    # up from the ground.
    dust = DUST * (0.8 + 0.4 * np.clip(0.5 + 0.5 * noise(rng, (H, W), (2.0, 4.0)), 0, 1))
    albedo = albedo * (1 - dust[..., None]) + (lin(E[2]) * 0.75 + lin(E[3]) * 0.3) * dust[..., None]
    dirt = trough * 0.22 + np.clip((y - 9) / 6, 0, 1) * 0.42 + np.clip(noise(rng, (H, W), 1.5) * 0.15, 0, 0.3)
    dirt = np.clip(dirt, 0, 0.75)
    albedo = albedo * (1 - dirt[..., None]) + lin(E[1]) * 0.42 * dirt[..., None]
    shade = lap & (x == LAP - 1)
    albedo[shade] *= 0.7
    # The lap's screws, then the rails' (on every other crest), with a dark washer.
    for sx, sy in screws:
        sx, sy = int(sx), int(sy)
        height[sy, sx] += 0.6
        albedo[sy, sx] = lin(S[3]) * 0.6
        if sy + 1 < H:
            albedo[sy + 1, sx] *= 0.6
    albedo *= (1 + 0.05 * rng.standard_normal((H, W)))[..., None]
    shine = {"a": 0.4, "b": 0.1, "f": 0.25}.get(letter, 0.2)
    lit = dict(wrap=True, bump=1.6, shine=shine, exposure=1.05, ambient=0.24)

    # Where something stands against it: soft dark cut edges (no outline).
    whole = albedo.copy()
    whole[0] *= 0.55
    whole[H - 1] *= 0.45
    full = save(render(height, whole, **lit), "wall-1" + letter)

    # In the open: every column from where its own cut edge is, which
    # catches the sun; the sheet's top rows carry on up to it.
    top = top_edge(letter, rng, corr)
    rows = np.arange(OVER + H)[:, None]
    from_top = rows - top[None, :]
    src = np.clip(rows - OVER, 0, H - 1).repeat(W, 1)
    cols = np.arange(W)[None, :].repeat(OVER + H, 0)
    tall = height[np.maximum(src, 4), cols] - 0.2 * (from_top == 0)
    colour = albedo[src, cols]
    whole_h = np.where(rows - OVER > 4, height[src, cols], tall)
    whole_h = np.where(from_top < 0, -1.0, whole_h)
    bright = lin(RU[2]) * 0.5 + lin(E[4]) * 0.2 if letter in "bg" else lin(S[3]) * 0.6 + lin(E[4]) * 0.25
    for part, sun in ((corr[0] > 0, 0.75), (corr[0] <= 0, 0.35)):
        cut = (from_top == 0) & part[None, :]
        colour[cut] = colour[cut] * (1 - sun) + bright * sun * (0.8 + 0.3 * rng.random((cut.sum(), 1)))
    alpha = np.where(from_top >= 0, 255, 0).astype(np.uint8)
    edge = render(whole_h, colour, alpha=alpha, **lit)[:OVER + JOIN]
    return full, save(edge, "wall-edge-1" + letter)


def as_drawn(tiles):
    """The sheets side by side as the game draws them, each with its open edge."""
    out = np.zeros((OVER + H, W * len(tiles), 4), np.uint8)
    for i, (full, edge) in enumerate(tiles):
        out[OVER + JOIN:, i * W:(i + 1) * W] = full[JOIN:]
        out[:OVER + JOIN, i * W:(i + 1) * W] = edge
    return out


def main():
    walls = [sheet(l, 500 + i) for i, l in enumerate("abcdefg")]
    sc, gap = 4, 6
    order = [walls[i] for i in (3, 1, 4, 0, 6, 2, 5)]
    big = np.zeros(((OVER + H + gap) * sc * 2, W * 7 * sc, 4), np.uint8)
    big[..., :3] = hex_rgb(E[2])
    big[..., 3] = 255
    for i, line in enumerate((as_drawn(walls), as_drawn(order))):
        line = np.repeat(np.repeat(line, sc, 0), sc, 1)
        at = big[(gap // 2 + i * (OVER + H + gap)) * sc:][:line.shape[0]]
        seen = line[..., 3] > 0
        at[seen] = line[seen]
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_walls.png"))
    print("drew wall-1a..g and their open edges")


if __name__ == "__main__":
    main()
