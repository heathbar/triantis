"""The ocean act's lane walls: a packed coral reef seen from above.

wall-1a..e.png (64x16, the walls the level builds round and between the
lanes; braid_block.gd tiles them along the wall, one random pick per tile,
and turns them for walls running up and down). Blocks inside the strips keep
the cobbles (block-1a..f), so the lanes' edges read apart from the
obstacles in them; the fence (an old net strung between
timber piles: fences_hd.py) stays the light, open thing, the reef the solid one.

The reef: dark reef rock (coralline pink crusts, turf algae) piled into a
rounded ridge, packed with coral colonies, each a lit dome with its own
surface: brain coral (meandering grooves), boulder coral (polyp pits), table
coral (a flat, high plate with fine radial lines), staghorn (thick short
branches, pale tips), sponges (a rim round a dark hole), anemones (a ring of
tentacles round the mouth), a giant clam (wavy mantle between two shells).
Lit from the top left, put under the water's veil (water.py: the reef rises
toward the light, so a lighter veil than the floor's) and the act's grade.
Its rock and the gaps in it are navy, not black: deep water, like the
shadows on the floor.

Seams: one shared reef (rock and boulder coral) is drawn as well as each
tile's own, and every tile takes the shared reef's colonies that touch its
two ends, cut along their outlines (where the rock's shade already is). So
any tile sits next to any other with no seam, and only those colonies
repeat. The middle of each tile is its own:
  a  a big brain coral among boulders     d  a giant clam and tube sponges
  b  anemones, pink and green             e  a staghorn thicket, violet tips
  c  a table coral over staghorn

wall-edge-1a..e.png (64x11) is each tile's upper half again for where the
reef meets open ground on the side the sun comes from: no dark rock along
its top, but the corals' own outline, lit, with small ones reaching up to
3px past the tile and clear between them, so the reef doesn't end in a ruled
line. Its lower rows are the tile's own, so the two join up.

python3 walls_hd.py -> out/environment/wall-1a..e.png, wall-edge-1a..e.png,
                       previews/hd_walls.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
from misc_hd import noise, save, PREV, LIGHT
from water import veil

KE, TE, SA, GO, CO, VI, WA = (RAMPS[k] for k in ("kelp", "teal", "sand", "gold", "coral", "violet", "water"))
W, H = 64, 16
SHARED_SEED = 900
SEAM_REACH = 5.0
VEIL = 0.36
# The rock ridge across the wall (top edge to bottom edge).
PROFILE = np.array([0.0, 0.9, 1.5, 1.9, 2.1, 2.2, 2.25, 2.25, 2.2, 2.1, 2.0, 1.8, 1.5, 1.1, 0.6, 0.0])
ROCK = "#38425a"
DEEP = "#14264a"
# The open edge (wall-edge): rows above the tile, rows down to where it joins
# the plain tile (nothing above changes a row that far down), and the rows
# that are solid even between corals.
OVER, JOIN, SOLID = 3, 8, 3


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def render(height, albedo, bump=1.6, ambient=0.24, exposure=1.1, shadow_len=4, shine=None):
    """misc_hd.render (top-left light, wrapping), with the water's veil
    between the light and the grade."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    n = np.stack([-gx * bump, -gy * bump, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones_like(height)
    lx, ly, _ = LIGHT
    for k in range(1, shadow_len + 1):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = np.roll(np.roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.4, 0.3, 1))
    ao = np.clip(1 + 0.4 * (height - ndimage.gaussian_filter(height, 1.5, mode="wrap")), 0.45, 1.15)
    light = ambient * ao + 0.95 * diff * shadow
    col = albedo * light[..., None] * exposure
    if shine is not None:
        spec = np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 20 * shine
        col = col + spec[..., None] * 0.6
    rgb = veil(linear_to_srgb(col).reshape(-1, 3), VEIL)
    rgb = grade(rgb, chroma_knee=0.16).reshape(height.shape + (3,))
    img = np.zeros(height.shape + (4,), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255
    return img


def placed(rng, step=7.4, rows=(3.4, 8.0, 12.6), radii=(3.8, 5.4)):
    """Colony centres and radii in a jittered, staggered grid along the tile.
    (Smaller ones, closer together, looked like confetti from any distance.)"""
    pts = []
    for k, ry in enumerate(rows):
        x = (k % 2) * step / 2 + rng.uniform(-0.8, 0.8)
        while x < W - step * 0.5:
            pts.append([x + rng.uniform(-1.0, 1.0), ry + rng.uniform(-0.8, 0.8), rng.uniform(*radii)])
            x += step * rng.uniform(0.8, 1.2)
    return pts


class Reef:
    """A reef's height field and colour map, colony by colony (wrapping).
    `over`: the open edge's version (wall-edge), this many rows taller, with
    no rock along the top. Its noise is the tile's own, carried on upward, and
    drawn in the same order, so a second Reef made from the same random
    numbers is the same reef."""

    def __init__(self, rng, over=0):
        self.rng, self.over = rng, over
        self.y, self.x = np.mgrid[-over:H, 0:W].astype(float)
        self.shape = self.y.shape
        # The rock: a rough rounded ridge, coralline crusts and turf.
        ridge = np.concatenate([np.full(over, -0.5), np.maximum(PROFILE, 1.2 if over else 0.0)])
        ridge[-4:] = PROFILE[-4:]
        self.height = ridge[:, None] + 0.35 * self.noise(0.8) + 0.2 * self.noise(2.0)
        self.albedo = np.broadcast_to(lin(ROCK), self.shape + (3,)).copy()
        self.albedo *= (0.8 + 0.3 * self.random())[..., None]
        crust = self.noise(1.0) > 0.9
        self.albedo[crust] = lin("#b8708a") * (0.8 + 0.3 * self.random()[crust])[:, None]
        turf = self.noise(0.9) > 1.0
        self.albedo[turf] = lin(KE[0]) * 1.1
        self.who = np.full(self.shape, -1)
        self.spots = []        # each colony's x and radius
        self.shine = np.zeros(self.shape)

    def field(self, a):
        """A tile's worth of anything, with the rows above it."""
        return np.pad(a, ((self.over, 0), (0, 0)), mode="wrap")

    def noise(self, sigma):
        return self.field(noise(self.rng, (H, W), sigma))

    def random(self):
        return self.field(self.rng.random((H, W)))

    def colony(self, kind, cx, cy, r, lift=0.0, aspect=1.0):
        """Adds colony `kind` where its dome stands above what's there;
        returns its mask and the pixels' offsets (dx, dy) / r and angle."""
        i = len(self.spots)
        self.spots.append((cx, r))
        best = np.zeros(self.shape, bool)
        dxs, dys = np.zeros(self.shape), np.zeros(self.shape)
        for off in (-W, 0, W):
            dx, dy = (self.x - cx - off) / r, (self.y - cy) / (r * aspect)
            d = np.hypot(dx, dy)
            top = PROFILE[int(np.clip(round(cy), 0, H - 1))] * 0.5 + lift + 0.8 * r * np.clip(1 - d * d, 0, 1) ** 0.5
            win = (d < 1) & (top > self.height)
            self.height[win] = top[win]
            best |= win
            dxs[win], dys[win] = dx[win], dy[win]
        self.who[best] = i
        return best, dxs, dys, np.hypot(dxs, dys), np.arctan2(dys, dxs)

    def paint(self, m, col, var=0.12):
        self.albedo[m] = lin(col) * (1 - var + 2 * var * self.random()[m])[:, None]

    def brain(self, cx, cy, r, col, lift=0.0):
        m, dx, dy, d, a = self.colony("brain", cx, cy, r, lift)
        warp = self.noise(1.4) * 2.2 + self.noise(0.8) * 0.6
        groove = np.abs(np.sin((dx * r * 0.8 + dy * r * 0.5 + warp) * math.pi / 3.0)) < 0.38
        self.paint(m, col)
        g = m & groove
        self.albedo[g] *= 0.5
        self.height[g] -= 0.45
        rim = m & (d > 0.85)
        self.albedo[rim] *= 0.75

    def boulder(self, cx, cy, r, col, lift=0.0):
        m, dx, dy, d, a = self.colony("boulder", cx, cy, r, lift)
        self.paint(m, col, 0.12)
        lump = self.noise(0.9)
        self.height[m] += 0.3 * lump[m]
        self.albedo[m] *= (1 + 0.12 * lump[m])[:, None]
        speck = self.random()
        self.albedo[m & (speck < 0.16)] *= 0.65
        self.albedo[m & (speck > 0.9)] *= 1.25
        self.albedo[m & (d > 0.85)] *= 0.75

    def table(self, cx, cy, r, col, rim_col, lift=1.4):
        m, dx, dy, d, a = self.colony("table", cx, cy, r, lift, aspect=0.85)
        self.height[m] = self.height[m] * 0.3 + (PROFILE.max() + lift + 1.6) * 0.7
        self.paint(m, col, 0.08)
        # Radial ridges out from the centre, growth rings, a pale growing rim.
        ridge = m & (np.sin(a * 18 + 2.5 * d) > 0.45)
        self.albedo[ridge] *= 0.7
        self.height[ridge] -= 0.15
        rings = m & (np.abs(np.mod(d * 3.2, 1.0) - 0.5) < 0.09)
        self.albedo[rings] *= 0.78
        edge = m & (d > 0.8)
        self.albedo[edge] = lin(rim_col) * (0.9 + 0.2 * self.random()[edge])[:, None]
        self.albedo[m & (d < 0.15)] *= 1.15

    def staghorn(self, cx, cy, r, col, tip, count=11):
        # Thick short branches seen end-on: little domes, pale tips.
        for k in range(count):
            a, rr = self.rng.uniform(0, 2 * math.pi), r * math.sqrt(self.rng.uniform(0, 1))
            bx, by = cx + rr * math.cos(a), cy + rr * math.sin(a) * 0.8
            m, dx, dy, d, _ = self.colony("staghorn", bx, by, self.rng.uniform(1.2, 1.8), lift=0.8 + self.rng.uniform(0, 0.8))
            self.paint(m, col, 0.1)
            self.albedo[m & (d < 0.45)] = lin(tip) * 1.0

    def sponge(self, cx, cy, r, col):
        m, dx, dy, d, a = self.colony("sponge", cx, cy, r, lift=0.9)
        self.paint(m, col, 0.1)
        hole = m & (d < 0.38)
        self.albedo[hole] = lin(DEEP) * 1.4
        self.height[hole] -= 1.4
        pores = m & ~hole & (self.random() < 0.15)
        self.albedo[pores] *= 0.7

    def anemone(self, cx, cy, r, col, tip, disc):
        m, dx, dy, d, a = self.colony("anemone", cx, cy, r, lift=0.4)
        tent = np.cos(a * 11 + d * 4.0) > 0.0
        self.paint(m, col, 0.1)
        self.albedo[m & ~tent] *= 0.6
        self.height[m & tent] += 0.3
        self.albedo[m & tent & (d > 0.6)] = lin(tip)
        mouth = m & (d < 0.32)
        self.albedo[mouth] = lin(disc)
        self.height[mouth] -= 0.4
        self.albedo[m & (d < 0.12)] = lin(DEEP) * 1.5
        self.shine[m] = 0.25

    def clam(self, cx, cy, r, mantle, spot):
        m, dx, dy, d, a = self.colony("clam", cx, cy, r, lift=0.6, aspect=0.6)
        self.paint(m, "#d8ccb0", 0.06)                         # the shells' lips
        wave = 0.18 * np.sin(dx * r * 2.2)
        inner = m & (np.abs(dy - wave) < 0.55) & (d < 0.92)
        self.paint(inner, mantle, 0.08)
        spots = inner & (self.random() < 0.18)
        self.albedo[spots] = lin(spot)
        gape = inner & (np.abs(dy - wave) < 0.12)
        self.albedo[gape] = lin(DEEP) * 1.4
        self.height[inner] -= 0.3
        ribs = m & ~inner & (np.sin(dx * r * 2.6) > 0.5)
        self.albedo[ribs] *= 0.8
        self.shine[inner] = 0.35

    def done(self):
        # Gaps between colonies (lower than a neighbour) and the rock's
        # hollows in deep shade.
        h = self.height
        rim = h - np.maximum.reduce([np.roll(h, s, a) for s in (-1, 1) for a in (0, 1)])
        gap = np.clip(-rim - 0.5, 0, 1) * 0.7
        cav = np.clip(-(h - ndimage.gaussian_filter(h, 1.2, mode="wrap")) * 0.8, 0, 0.6)
        dark = np.maximum(gap, cav)[..., None]
        self.albedo = self.albedo * (1 - dark) + lin(DEEP) * dark
        if not self.over:
            self.albedo[0] *= 0.7
        self.albedo[-1] *= 0.55
        return render(self.height, self.albedo, shine=self.shine)


# The reef's mix of colonies (colour choices per kind), for the bed of every tile.
BOULDER = ("#8a7a3e", "#6e8a44", "#9a6a44", "#7a7a52", "#5e7a5a")
BRAIN = ("#d0a850", "#a8b058", "#c89060")
SPONGE = (CO[2], VI[1], GO[1], "#c8508a", CO[1])
ENCRUST = ("#8e5080", "#b87088", "#6e5a90")


def small_ones(reef, rng, plain=False):
    """The open edge's own: small corals along it, some reaching past the
    tile's top. `plain`: only the quiet kinds (the shared ends repeat every
    64px, so nothing in them may stand out)."""
    x = rng.uniform(0, 4)
    while x < W:
        cy, r, lift = rng.uniform(-0.4, 1.6), rng.uniform(1.8, 2.8), rng.uniform(0.0, 0.4)
        roll = 0.0 if plain else rng.random()
        if roll < 0.5:
            reef.boulder(x, cy, r, BOULDER[int(rng.integers(len(BOULDER)))], lift)
        elif roll < 0.65:
            reef.sponge(x, cy, min(r, 2.3), SPONGE[int(rng.integers(len(SPONGE)))])
        elif roll < 0.85:
            reef.staghorn(x, cy + 1, 2.4, "#c09868", "#f0dcb8", count=4)
        else:
            m, *_ = reef.colony("encrust", x, cy, r, lift)
            reef.paint(m, ENCRUST[int(rng.integers(len(ENCRUST)))], 0.15)
        x += rng.uniform(3.5, 9.0)


def shared_reef():
    """The reef every tile's ends come from, and the mask of its colonies
    that touch a tile end (cut along their outlines). Then the same two for
    the open edge, and that one's outline."""
    out = []
    for over in (0, OVER):
        rng = np.random.default_rng(SHARED_SEED)
        reef = Reef(rng, over)
        pts = placed(rng)
        for k, (cx, cy, r) in enumerate(pts):
            if k % 3 == 1:
                reef.brain(cx, cy, r, BRAIN[k % 2], lift=rng.uniform(-0.1, 0.1))
            else:
                reef.boulder(cx, cy, r, BOULDER[k % len(BOULDER)], lift=rng.uniform(-0.1, 0.1))
        if over:
            small_ones(reef, np.random.default_rng(SHARED_SEED + 1), plain=True)
        near = [i for i, (cx, r) in enumerate(reef.spots) if min(cx % W, W - cx % W) < max(SEAM_REACH, r + 1.0)]
        mask = np.isin(reef.who, near)
        mask[:, :2] = True
        mask[:, -2:] = True
        out += [reef.done(), mask]
    return out + [reef.who >= 0]


def bed(reef, rng, skip=None):
    """Colonies packed along the tile: mostly boulder and brain coral, some
    sponges, a few purple or pink encrusting patches; none inside `skip`
    (x0, x1): the centrepiece's room."""
    for cx, cy, r in placed(rng):
        if skip and skip[0] < cx < skip[1]:
            continue
        roll = rng.random()
        if roll < 0.45:
            reef.boulder(cx, cy, r, BOULDER[int(rng.integers(len(BOULDER)))], lift=rng.uniform(-0.2, 0.3))
        elif roll < 0.7:
            reef.brain(cx, cy, r, BRAIN[int(rng.integers(len(BRAIN)))], lift=rng.uniform(-0.1, 0.3))
        elif roll < 0.88:
            reef.sponge(cx, cy, rng.uniform(2.2, 2.9), SPONGE[int(rng.integers(len(SPONGE)))])
        else:
            m, *_ = reef.colony("encrust", cx, cy, r * 0.9, lift=-0.4)
            reef.paint(m, ENCRUST[int(rng.integers(len(ENCRUST)))], 0.15)


def grown(letter, seed, over=0):
    """Tile `letter`'s reef, or its open edge's (`over`)."""
    rng = np.random.default_rng(seed)
    reef = Reef(rng, over)
    mx = 32 + rng.uniform(-4, 4)
    room = {"a": 9, "b": 12, "c": 12, "d": 9, "e": 13}[letter]
    bed(reef, rng, (mx - room, mx + room))
    if letter == "a":
        reef.brain(mx - 2, 7.6, 7.4, "#d0a850", lift=0.6)
        reef.brain(mx + 9, 9.5, 4.0, "#a8b058", lift=0.3)
    elif letter == "b":
        reef.anemone(mx - 6, 7.0, 5.4, "#c0508a", "#f6b0d4", "#f0c878")
        reef.anemone(mx + 6, 8.8, 5.0, "#3a9a7a", "#c8f8b0", "#e090b0")
        reef.anemone(mx + 0.5, 2.8, 2.8, "#c0508a", "#f6b0d4", "#f0c878")
    elif letter == "c":
        reef.staghorn(mx - 7, 9, 5, "#c09868", "#f0dcb8", count=10)
        reef.staghorn(mx + 8, 6, 4.5, "#c09868", "#f0dcb8", count=9)
        reef.table(mx, 7.6, 7.2, "#8a8a5a", "#e8e0c0")
    elif letter == "d":
        reef.clam(mx, 8.0, 7.0, "#2a8ac0", "#a8e8f8")
        reef.sponge(mx - 10, 4.8, 2.6, CO[2])
        reef.sponge(mx + 10, 11, 2.6, VI[1])
    else:
        reef.staghorn(mx - 6, 7.5, 6.5, "#a89070", VI[2], count=15)
        reef.staghorn(mx + 7, 8.5, 6.0, "#a89070", "#f0b0d0", count=14)
    if over:
        small_ones(reef, np.random.default_rng(seed + 50))
    return reef


def joined(own, shared, mask):
    """A tile's own reef with the shared one's colonies at its ends."""
    out = np.where(mask[..., None], shared, own)
    # A touch of shade along the cut, on the tile's own side.
    cut = ~mask & (np.roll(mask, 1, 1) | np.roll(mask, -1, 1) | np.roll(mask, 1, 0))
    out[cut, :3] = (out[cut, :3] * 0.82).astype(np.uint8)
    return out


def tile(letter, seed, shared, mask, edge_shared, edge_mask, edge_line):
    out = joined(grown(letter, seed).done(), shared, mask)
    # The open edge: the same, down to JOIN, and clear where no coral reaches.
    reef = grown(letter, seed, OVER)
    edge = joined(reef.done(), edge_shared, edge_mask)
    coral = np.where(edge_mask, edge_line, reef.who >= 0)
    coral[OVER + SOLID:] = True
    edge[..., 3] = np.where(coral, 255, 0)
    edge = edge[:OVER + JOIN]
    step = np.abs(edge[-1, :, :3].astype(int) - out[JOIN - 1, :, :3]).max()
    assert step <= 4, "the open edge doesn't meet its tile"
    save(edge, "wall-edge-1" + letter)
    return save(out, "wall-1" + letter), edge


def main():
    shared = shared_reef()
    both = [tile(l, 910 + i, *shared) for i, l in enumerate("abcde")]
    walls, edges = [b[0] for b in both], [b[1] for b in both]
    # A strip of them on the sea floor's blue: closed edges, then with the
    # open edge.
    sc = 4
    big = np.zeros(((H * 2 + OVER * 3) * sc, W * 6 * sc, 4), np.uint8)
    big[..., :3] = hex_rgb(WA[1])
    big[..., 3] = 255
    for row, order in enumerate(((0, 1, 2, 3, 4, 0), (3, 1, 4, 0, 2, 1))):
        strip = np.concatenate([walls[i] for i in order], 1)
        at = OVER + row * (H + OVER)
        big[at * sc:(at + H) * sc] = np.repeat(np.repeat(strip, sc, 0), sc, 1)
        if row == 1:
            top = np.concatenate([edges[i] for i in order], 1)
            top = np.repeat(np.repeat(top, sc, 0), sc, 1)
            where = big[(at - OVER) * sc:(at + JOIN) * sc]
            where[:] = np.where(top[..., 3:] > 0, top, np.array([*hex_rgb(WA[1]), 255], np.uint8))
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_walls.png"))
    # The seam check: every tile's two end columns come from the shared reef.
    for made in (walls, edges):
        for t in made[1:]:
            assert (t[:, :2] == made[0][:, :2]).all() and (t[:, -2:] == made[0][:, -2:]).all(), "tile ends differ"
    print("drew wall-1a..e, wall-edge-1a..e (shared ends: %d%% of a tile)" % round(100 * shared[1].mean()))


if __name__ == "__main__":
    main()
