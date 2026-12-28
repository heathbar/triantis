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

wall-edge-1a..e.png (64x11) is each tile's upper half again for where the
hedge meets open ground on the side the sun comes from: no dark woody base
there, but the clumps' own outline, lit, with sprays reaching up to 3px past
the tile and clear between them, so the hedge doesn't end in a ruled line.
Its lower rows are the tile's own, so the two join up.

python3 walls_hd.py -> out/environment/wall-1a..e.png, wall-edge-1a..e.png,
                       previews/hd_walls.png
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
# The open edge (wall-edge): rows above the tile, rows down to where it joins
# the plain tile (nothing above changes a row that far down), and the rows
# that are solid even between clumps.
OVER, JOIN, SOLID = 3, 8, 3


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


def clumps_height(pts, lift, over=0):
    """Max over the clumps' domes (wrapping); also which clump wins each pixel.
    `over`: this many more rows above the tile."""
    y, x = np.mgrid[-over:H, 0:W].astype(float)
    best = np.full(y.shape, -9.0)
    who = np.full(y.shape, -1)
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


def hedge(rng, pts, species, lift, tones=(0.85, 1.12), over=0, sprays=()):
    """A hedge's height field and colour map from its clumps. `over`: the
    open edge's version (wall-edge), this many rows taller, with no woody
    base along the top. Its noise is the tile's own, carried on upward.
    `sprays`: more clumps for it, [(x, y, radius), species, lift]."""
    def field(a):
        return np.pad(a, ((over, 0), (0, 0)), mode="wrap")

    y, x = np.mgrid[-over:H, 0:W].astype(float)
    count = len(pts)
    pts = list(pts) + [s[0] for s in sprays]
    species = list(species) + [s[1] for s in sprays]
    lift = list(lift) + [s[2] for s in sprays]
    height, who = clumps_height(pts, lift, over)
    if over:
        height = np.maximum(height, -0.5)  # (open ground, not a pit)
    # Small leaves (1-2px) over every clump, and the sprays they grow in.
    height = height + TUNE["leaf"] * field(noise(rng, (H, W), TUNE["leaf_sigma"])) + \
        TUNE["spray"] * field(noise(rng, (H, W), 1.0))
    height = height + TUNE["white"] * field(rng.standard_normal((H, W)))
    ctone = np.append(rng.uniform(*tones, count), [1.05] * len(sprays))
    cpick = np.append(rng.integers(0, 99, count), range(len(sprays))).astype(int)
    albedo = np.zeros(who.shape + (3,))
    for i in range(len(pts)):
        m = who == i
        if m.any():
            ramp = LEAF[species[i]]
            albedo[m] = lin(ramp[cpick[i] % len(ramp)]) * ctone[i]
    albedo *= field(0.8 + 0.15 * rng.random((H, W)) + 0.1 * noise(rng, (H, W), 0.6))[..., None]
    # The gaps between clumps (a pixel lower than its neighbours) in deep shade.
    rim = height - np.maximum.reduce([np.roll(height, s, a) for s in (-1, 1) for a in (0, 1)])
    gap = np.clip(-rim - 0.45, 0, 1)
    albedo = albedo * (1 - 0.65 * gap[..., None]) + lin(DEEP) * 0.65 * gap[..., None]
    # Hollows (below the local average) fall into shade inside the hedge.
    cav = np.clip(-(height - ndimage.gaussian_filter(height, 1.2, mode="wrap")) * TUNE["cavity"], 0, 0.8)
    albedo = albedo * (1 - cav[..., None]) + lin(DEEP) * cav[..., None]
    # Down at the ground on both sides: the hedge's dark woody base.
    near = H - 1 - y if over else np.minimum(y, H - 1 - y)
    base = np.clip(1 - near / 2.2, 0, 1) * field(np.clip(0.5 + 0.5 * noise(rng, (H, W), 0.7), 0, 1))
    albedo = albedo * (1 - 0.55 * base[..., None]) + lin(DEEP) * 0.55 * base[..., None]
    albedo[-1] *= 0.6
    return height, albedo, who


def lit(height, albedo, species, who):
    gloss = np.array([0.12 if k == "holly" else 0.0 for k in species])[np.maximum(who, 0)]
    return render(height, albedo, wrap=True, bump=TUNE["bump"], exposure=1.0, shadow_len=4, ambient=0.2, shine=gloss)


def again(rng):
    """A second generator that will draw what `rng` is about to."""
    twin = np.random.default_rng()
    twin.bit_generator.state = rng.bit_generator.state
    return twin


def sprays(rng, species):
    """Small clumps along the open edge, some reaching past the tile's top."""
    out, x = [], rng.uniform(0, 4)
    while x < W:
        out.append([(x, rng.uniform(-0.4, 1.8), rng.uniform(2.0, 3.0)), species, rng.uniform(0.0, 0.4)])
        x += rng.uniform(3.5, 9.0)
    return out


def shared_hedge():
    """The hedge every tile's ends come from, and the mask of its clumps
    that touch a tile end (cut along their outlines). Then the same two for
    the open edge, and that one's outline."""
    rng = np.random.default_rng(SHARED_SEED)
    pts = jittered(rng)
    species = ["ends"] * len(pts)
    lift = rng.uniform(-0.1, 0.1, len(pts))
    out = []
    for over in (0, OVER):
        extra = sprays(np.random.default_rng(SHARED_SEED + 1), "ends") if over else []
        height, albedo, who = hedge(again(rng), pts, species, lift, (0.95, 1.02), over, extra)
        img = lit(height, albedo, species + ["ends"] * len(extra), who)
        near = [i for i, (cx, cy, r) in enumerate(pts + [s[0] for s in extra])
                if min(cx, W - cx) < SEAM_REACH or min(cx, W - cx) < r + 1.0]
        mask = np.isin(who, near)
        mask[:, :2] = True
        mask[:, -2:] = True
        out += [img, mask]
    return out + [who >= 0]


def tile(letter, seed, shared, mask, edge_shared, edge_mask, edge_line):
    rng = np.random.default_rng(seed)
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
    twin = again(rng)
    height, albedo, who = hedge(rng, pts, species, lift)
    extra = sprays(np.random.default_rng(seed + 50), kind)
    e_height, e_albedo, e_who = hedge(twin, pts, species, lift, over=OVER, sprays=extra)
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
                for a, hh, at in ((albedo, height, fy), (e_albedo, e_height, fy + OVER)):
                    a[at:at + size, fx:fx + size] = lin(col)
                    hh[at:at + size, fx:fx + size] += h_add
                    a[at + size, fx] *= 0.55

    if letter == "a":
        dots("hawthorn", (2, 5), ["#eee8d4", "#f4efe0", "#e6d8d0"], share=0.8)
    elif letter == "b":
        dots("holly", (1, 3), [RO[1], "#d8402e", RO[0]], h_add=0.3, share=0.7)
    elif letter == "c":
        dots("bramble", (0, 1), ["#e8a0b0", "#f0c0c8", "#d87c96"], size=2)
        dots("bramble", (0, 2), ["#2a1a30", "#4a2236"], share=0.6)           # blackberries
    elif letter == "e":
        dots("gorse", (3, 6), [SU[1], SU[2], SU[1]], share=0.85)
    out = joined(lit(height, albedo, species, who), shared, mask)
    # The open edge: the same, down to JOIN, and clear where no clump reaches.
    edge = joined(lit(e_height, e_albedo, species + [kind] * len(extra), e_who), edge_shared, edge_mask)
    leafy = np.where(edge_mask, edge_line, e_who >= 0)
    leafy[OVER + SOLID:] = True
    # Leaves, not discs: the outline a little ragged (the same for every tile).
    ragged = np.random.default_rng(SHARED_SEED + 2).random(leafy.shape)
    above = np.vstack([np.zeros((1, W), bool), leafy[:-1]])
    leafy &= ~(leafy & ~above & (ragged < 0.28))
    edge[..., 3] = np.where(leafy, 255, 0)
    edge = edge[:OVER + JOIN]
    step = np.abs(edge[-2:, :, :3].astype(int) - out[JOIN - 2:JOIN, :, :3]).max()
    assert step <= 4, "the open edge doesn't meet its tile"
    save(edge, "wall-edge-1" + letter)
    return save(out, "wall-1" + letter), edge


def joined(own, shared, mask):
    """A tile's own hedge with the shared one's clumps at its ends."""
    out = np.where(mask[..., None], shared, own)
    # A touch of shade along the cut, on the tile's own side (the shared
    # clumps sit over its edge).
    cut = ~mask & (np.roll(mask, 1, 1) | np.roll(mask, -1, 1) | np.roll(mask, 1, 0))
    out[cut, :3] = (out[cut, :3] * 0.82).astype(np.uint8)
    return out


def main():
    shared = shared_hedge()
    both = [tile(l, 710 + i, *shared) for i, l in enumerate("abcde")]
    walls, edges = [b[0] for b in both], [b[1] for b in both]
    # A strip of them on grass green: closed edges, then with the open edge.
    sc = 4
    big = np.zeros(((H * 2 + OVER * 3) * sc, W * 6 * sc, 4), np.uint8)
    big[..., :3] = hex_rgb(G[2])
    big[..., 3] = 255
    for row, order in enumerate(((0, 1, 2, 3, 4, 0), (3, 1, 4, 0, 2, 1))):
        strip = np.concatenate([walls[i] for i in order], 1)
        at = OVER + row * (H + OVER)
        part = np.repeat(np.repeat(strip, sc, 0), sc, 1)
        big[at * sc:(at + H) * sc] = part
        if row == 1:
            top = np.concatenate([edges[i] for i in order], 1)
            top = np.repeat(np.repeat(top, sc, 0), sc, 1)
            where = big[(at - OVER) * sc:(at + JOIN) * sc]
            where[:] = np.where(top[..., 3:] > 0, top, np.array([*hex_rgb(G[2]), 255], np.uint8))
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_walls.png"))
    # The seam check: every tile's two end columns come from the shared hedge.
    for made in (walls, edges):
        for t in made[1:]:
            assert (t[:, :2] == made[0][:, :2]).all() and (t[:, -2:] == made[0][:, -2:]).all(), "tile ends differ"
    print("drew wall-1a..e, wall-edge-1a..e (shared ends: %d%% of a tile)" % round(100 * shared[1].mean()))


if __name__ == "__main__":
    main()
