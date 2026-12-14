"""The meadow act's lane walls: a thick hedgerow seen from above.

wall-1a..e.png (64x16, the walls the level builds round and between the
lanes; braid_block.gd tiles them along the wall, one random pick per tile,
and turns them for walls running up and down). Blocks inside the strips keep
the granite (block-1a..f), so the lanes' edges read apart from the
obstacles in them.

The hedge is built from leaf clumps: each a lit dome of small leaves, packed
over a rounded mass (dark and woody where it meets the ground on both
sides), with deep shade in the gaps between clumps. Chunky, lit clumps like
the grass the user picked (ground.py v1), but darker than the grass, so the
walls stand off the floor.

Seams: one shared hedge (hawthorn) is drawn as well as each tile's own, and
every tile takes the shared hedge's clumps that touch its two ends, cut
along the clumps' outlines (where the shade between clumps already is). So
any tile sits next to any other with no seam, and only those few clumps
repeat. The rest of each tile is its own:
  a  hawthorn in may blossom              d  an oak crown rising from the hedge
  b  holly, red berries                   e  gorse in yellow flower
  c  bramble and dog rose

Built like the other meadow pieces (misc_hd.py): a height field and a colour
map, lit from the top left, then put through the act's grade.

python3 walls_hd.py -> out/environment/wall-1a..e.png, previews/hd_walls.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, hex_rgb
from misc_hd import lin, noise, render, save, PREV

G, SG, SU, RO = (RAMPS[k] for k in ("grass", "sage", "sun", "rose"))
W, H = 64, 16
SHARED_SEED = 700
# The shared clumps a tile takes: those centred within SEAM_REACH of an end,
# and any that cover the end columns.
SEAM_REACH = 4.5
# The rounded mass across the hedge (top edge to bottom edge).
PROFILE = np.array([0.2, 1.3, 2.1, 2.6, 2.9, 3.0, 3.05, 3.05, 3.0, 2.9, 2.7, 2.4, 2.0, 1.4, 0.8, 0.0])
# Leaf colours: a few greens per kind, picked per clump.
LEAF = {
    "hawthorn": [G[1], "#3f6a30", "#466e2c", "#3a6232"],
    "holly": ["#2a4a24", "#30522a", "#284626"],
    "bramble": ["#3c5a2a", G[1], "#4a4a2a"],
    "oak": ["#3f6428", G[1], "#567a2c"],
    "gorse": ["#3a5a30", "#405a2c", "#47622e"],
    # The shared ends: hawthorn's middle greens only (they repeat every
    # 64px, so nothing in them may stand out).
    "ends": ["#3f6a30", "#3a6232"],
}
DEEP = "#1d2a1a"


def jittered(rng):
    """Clump centres and radii in a jittered, staggered grid along the tile."""
    pts = []
    step, rows, radii = TUNE["step"], TUNE["rows"], TUNE["radii"]
    for k, ry in enumerate(rows):
        x = (k % 2) * step / 2 + rng.uniform(-0.6, 0.6)
        while x < W - step * 0.5:
            pts.append([x + rng.uniform(-0.8, 0.8), ry + rng.uniform(-0.7, 0.7), rng.uniform(*radii)])
            x += step * rng.uniform(0.85, 1.15)
    return pts


def clumps_height(pts, lift):
    """Max over the clumps' domes (wrapping); also which clump wins each pixel."""
    y, x = np.mgrid[0:H, 0:W].astype(float)
    best = np.full((H, W), -9.0)
    who = np.full((H, W), -1)
    for i, (cx, cy, r) in enumerate(pts):
        for off in (-W, 0, W):
            d = np.hypot(x - cx - off, (y - cy) * 1.1) / r
            dome = PROFILE[int(np.clip(round(cy), 0, H - 1))] * TUNE["mass"] + lift[i] + \
                TUNE["dome"] * r * np.clip(1 - d * d, 0, 1) ** TUNE["shape"]
            win = (d < 1) & (dome > best)
            best[win] = dome[win]
            who[win] = i
    return best, who


# Tuning: clumps' spacing, rows and radii; dome height (x radius) and
# shape exponent; how much the rounded mass (PROFILE) adds; leaf bumps
# (smooth `leaf`, per-pixel `white`, `spray` at 1px); shade in the hollows;
# lighting bump. Many small, overlapping clumps only showed their flat tops
# (a mushy band): fewer, bigger, rounder ones read as bushes.
TUNE = dict(step=6.5, rows=(3.4, 8.0, 12.6), radii=(3.8, 5.1), dome=1.0, shape=0.45, mass=0.3,
            leaf=0.1, leaf_sigma=0.5, white=0.15, spray=0.05, cavity=1.2, bump=1.7)


def hedge(rng, pts, species, lift, tones=(0.85, 1.12)):
    """A hedge's height field and colour map from its clumps."""
    y, x = np.mgrid[0:H, 0:W].astype(float)
    height, who = clumps_height(pts, lift)
    # Small leaves (1-2px) over every clump, and the sprays they grow in.
    height = height + TUNE["leaf"] * noise(rng, (H, W), TUNE["leaf_sigma"]) + TUNE["spray"] * noise(rng, (H, W), 1.0)
    height = height + TUNE["white"] * rng.standard_normal((H, W))
    ctone = rng.uniform(*tones, len(pts))
    cpick = rng.integers(0, 99, len(pts))
    albedo = np.zeros((H, W, 3))
    for i in range(len(pts)):
        m = who == i
        if m.any():
            ramp = LEAF[species[i]]
            albedo[m] = lin(ramp[cpick[i] % len(ramp)]) * ctone[i]
    albedo *= (0.8 + 0.15 * rng.random((H, W)) + 0.1 * noise(rng, (H, W), 0.6))[..., None]
    # The gaps between clumps (a pixel lower than its neighbours) in deep shade.
    rim = height - np.maximum.reduce([np.roll(height, s, a) for s in (-1, 1) for a in (0, 1)])
    gap = np.clip(-rim - 0.45, 0, 1)
    albedo = albedo * (1 - 0.65 * gap[..., None]) + lin(DEEP) * 0.65 * gap[..., None]
    # Hollows (below the local average) fall into shade inside the hedge.
    cav = np.clip(-(height - ndimage.gaussian_filter(height, 1.2, mode="wrap")) * TUNE["cavity"], 0, 0.8)
    albedo = albedo * (1 - cav[..., None]) + lin(DEEP) * cav[..., None]
    # Down at the ground on both sides: the hedge's dark woody base.
    base = np.clip(1 - np.minimum(y, H - 1 - y) / 2.2, 0, 1) * np.clip(0.5 + 0.5 * noise(rng, (H, W), 0.7), 0, 1)
    albedo = albedo * (1 - 0.55 * base[..., None]) + lin(DEEP) * 0.55 * base[..., None]
    albedo[H - 1] *= 0.6
    return height, albedo, who


def lit(height, albedo, species, who):
    gloss = np.array([0.12 if k == "holly" else 0.0 for k in species])[np.maximum(who, 0)]
    return render(height, albedo, wrap=True, bump=TUNE["bump"], exposure=1.0, shadow_len=4, ambient=0.2, shine=gloss)


def shared_hedge():
    """The hedge every tile's ends come from, and the mask of its clumps
    that touch a tile end (cut along their outlines)."""
    rng = np.random.default_rng(SHARED_SEED)
    pts = jittered(rng)
    species = ["ends"] * len(pts)
    lift = rng.uniform(-0.1, 0.1, len(pts))
    height, albedo, who = hedge(rng, pts, species, lift, tones=(0.95, 1.02))
    img = lit(height, albedo, species, who)
    near = [i for i, (cx, cy, r) in enumerate(pts)
            if min(cx, W - cx) < SEAM_REACH or min(cx, W - cx) < r + 1.0]
    mask = np.isin(who, near)
    mask[:, :2] = True
    mask[:, -2:] = True
    return img, mask


def tile(letter, seed, shared, mask):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    pts = jittered(rng)
    kind = {"a": "hawthorn", "b": "holly", "c": "bramble", "d": "hawthorn", "e": "gorse"}[letter]
    species = [kind if abs(cx - 32) < 14 or rng.random() < 0.35 else "hawthorn" for cx, cy, r in pts]
    lift = list(rng.uniform(-0.3, 0.4, len(pts)))
    if letter == "d":
        # An oak crown: big lobes round a centre, standing well above the hedge.
        ocx, ocy = 32 + rng.uniform(-3, 3), 7.5
        keep = [i for i, p in enumerate(pts) if math.hypot(p[0] - ocx, (p[1] - ocy) * 1.4) > 8]
        pts, species, lift = [pts[i] for i in keep], [species[i] for i in keep], [lift[i] for i in keep]
        for k in range(9):
            a = k / 9 * 2 * math.pi + rng.uniform(-0.2, 0.2)
            pts.append([ocx + 6.2 * math.cos(a), ocy + 4.6 * math.sin(a), rng.uniform(3.0, 3.8)])
            species.append("oak")
            lift.append(1.6 + rng.uniform(0, 0.4))
        for k in range(4):
            a = k / 4 * 2 * math.pi + 0.5
            pts.append([ocx + 2.8 * math.cos(a), ocy + 2.2 * math.sin(a), rng.uniform(3.2, 4.0)])
            species.append("oak")
            lift.append(2.3 + rng.uniform(0, 0.3))
    height, albedo, who = hedge(rng, pts, species, lift)
    # Keep features off the shared ends (and a pixel clear of them).
    clear = ~(mask | np.roll(mask, 1, 1) | np.roll(mask, -1, 1))

    def dots(want, per, colours, h_add=0.35, size=1, share=1.0):
        """Flowers or berries in little clusters on the lit (upper left) side
        of the clumps of kind `want`, each with a dark pixel under it."""
        for i, (cx, cy, r) in enumerate(pts):
            if species[i] != want or rng.random() > share:
                continue
            for _ in range(int(rng.integers(per[0], per[1] + 1))):
                fx = int(round(cx - r * 0.3 + rng.normal(0, r * 0.32)))
                fy = int(round(cy - r * 0.3 + rng.normal(0, r * 0.28)))
                if not (1 <= fy < H - 2 and 0 <= fx < W - size) or who[fy, fx] != i or not clear[fy, fx]:
                    continue
                col = colours[int(rng.integers(len(colours)))]
                albedo[fy:fy + size, fx:fx + size] = lin(col)
                height[fy:fy + size, fx:fx + size] += h_add
                albedo[fy + size, fx] *= 0.55

    if letter == "a":
        dots("hawthorn", (2, 5), ["#eee8d4", "#f4efe0", "#e6d8d0"], share=0.8)
    elif letter == "b":
        dots("holly", (1, 3), [RO[1], "#d8402e", RO[0]], h_add=0.3, share=0.7)
    elif letter == "c":
        dots("bramble", (0, 1), ["#e8a0b0", "#f0c0c8", "#d87c96"], size=2)
        dots("bramble", (0, 2), ["#2a1a30", "#4a2236"], share=0.6)           # blackberries
    elif letter == "e":
        dots("gorse", (3, 6), [SU[1], SU[2], SU[1]], share=0.85)
    own = lit(height, albedo, species, who)
    out = np.where(mask[..., None], shared, own)
    # A touch of shade along the cut, on the tile's own side (the shared
    # clumps sit over its edge).
    cut = ~mask & (np.roll(mask, 1, 1) | np.roll(mask, -1, 1) | np.roll(mask, 1, 0))
    out[cut, :3] = (out[cut, :3] * 0.82).astype(np.uint8)
    return save(out, "wall-1" + letter)


def main():
    shared, mask = shared_hedge()
    walls = [tile(l, 710 + i, shared, mask) for i, l in enumerate("abcde")]
    sc = 4
    row = np.concatenate(walls + [walls[0]], 1)
    big = np.zeros((H * sc * 2 + 12, row.shape[1] * sc + 8, 4), np.uint8)
    big[..., :3] = hex_rgb(G[2])
    big[..., 3] = 255
    big[4:4 + H * sc, 4:4 + row.shape[1] * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    row2 = np.concatenate([walls[i] for i in (3, 1, 4, 0, 2, 1)], 1)
    big[8 + H * sc:8 + 2 * H * sc, 4:4 + row2.shape[1] * sc] = np.repeat(np.repeat(row2, sc, 0), sc, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_walls.png"))
    # The seam check: every tile's two end columns come from the shared hedge.
    for t in walls[1:]:
        assert (t[:, :2] == walls[0][:, :2]).all() and (t[:, -2:] == walls[0][:, -2:]).all(), "tile ends differ"
    print("drew wall-1a..e (shared ends: %d%% of a tile)" % round(100 * mask.mean()))


if __name__ == "__main__":
    main()
