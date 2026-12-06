"""The meadow act's ground (background-1.png): photo-real pixel art.

A 2560x1440 texture that tiles seamlessly (the level repeats it, world
aligned), seen straight down at 1 texel = 1 world pixel. Built as a height
field plus an albedo (colour) map, lit from the top left with cast shadows
and ambient occlusion, then put through the act's grade (grade.py).

Keeps the mood of the user's original ground: a lush summer meadow, mostly
grass, with soft-edged blotches of bare dirt and the odd small flower.

Layers, big to small:
  soil        the dirt under everything: loam, drier sandy tan, damp dark
  coverage    where grass grows; low spots are the bare dirt blotches, with
              a thinning, tufty band at their edges
  dirt        pebbles, cracks, a few twigs and dry leaves in the bare dirt
  thatch      the dark mat of old stems and shade between the blades
  blades      hundreds of thousands of short blades, loosely combed by a
              slow wind field, lush and dry stretches, light tips. Mostly
              sparse (bright tufts with soil showing between them), dense
              only in small patches and the islands of grass in the dirt
  tussocks    taller, darker clumps whose blades fan out from a centre
  clover      patches of three-lobed leaves in a cooler green
  flowers     daisies, buttercups, clover heads, the odd poppy, in clusters

Every noise and every scatter wraps at the texture's edges.

python3 ground.py [--size WxH] [--seed N] -> out/environment/background-1.png,
                                            previews/ground_*.png
"""
import math, os, sys, time
import numpy as np
from PIL import Image
from scipy import ndimage

from grade import grade
from palette import RAMPS, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")

G, SG, E, ST, BK, SU, SK, RO, VI = (RAMPS[k] for k in
                                    ("grass", "sage", "earth", "stone", "bark", "sun", "sky", "rose", "violet"))
LIGHT = np.array([-0.55, -0.6, 0.58])  # image x right, y down, z up: from the top left
LIGHT = LIGHT / np.linalg.norm(LIGHT)
F = np.float32


def rgb(h):
    return np.array(hex_rgb(h), F)


def mix(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


class Ground:
    def __init__(self, w, h, seed, thin=1.0):
        self.w, self.h = w, h
        self.rng = np.random.default_rng(seed)
        # The sparse stretches use their own random stream, so thin=0 gives
        # exactly the first (unthinned) meadow the user saw.
        self.rng_thin = np.random.default_rng(seed + 1000)
        self.thin = thin
        self.y, self.x = np.mgrid[0:h, 0:w].astype(F)
        self.height = np.zeros((h, w), F)
        self.albedo = np.zeros((h, w, 3), F)
        self.shine = np.zeros((h, w), F)

    # --- tiling noise (as in the junkyard's ground.py) --------------------

    def noise(self, sigma):
        n = ndimage.gaussian_filter(self.rng.standard_normal((self.h, self.w)).astype(F), sigma, mode="wrap")
        return (n - n.mean()) / (n.std() + 1e-9)

    def fbm(self, sigmas, weights=None):
        weights = weights or [0.5 ** i for i in range(len(sigmas))]
        total = sum(wt * self.noise(s) for s, wt in zip(sigmas, weights))
        return total / math.sqrt(sum(wt * wt for wt in weights))

    def mask(self, field, threshold, soft):
        return np.clip((field - threshold) / soft + 0.5, 0, 1)

    def worley(self, cell):
        nx, ny = self.w // cell, self.h // cell
        jx, jy = self.rng.random((ny, nx)).astype(F), self.rng.random((ny, nx)).astype(F)
        cx = (self.x // cell).astype(np.int32)
        cy = (self.y // cell).astype(np.int32)
        best = np.full((self.h, self.w), 1e9, F)
        second = np.full((self.h, self.w), 1e9, F)
        bdx = np.zeros((self.h, self.w), F)
        bdy = np.zeros((self.h, self.w), F)
        bidx = np.zeros((self.h, self.w), np.int32)
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                ux, uy = cx + di, cy + dj
                ix, iy = ux % nx, uy % ny
                fx = (ux + jx[iy, ix]) * cell
                fy = (uy + jy[iy, ix]) * cell
                dx, dy = fx - self.x, fy - self.y
                d = np.sqrt(dx * dx + dy * dy)
                closer = d < best
                second = np.where(closer, best, np.minimum(second, d))
                best = np.where(closer, d, best)
                bdx = np.where(closer, dx, bdx)
                bdy = np.where(closer, dy, bdy)
                bidx = np.where(closer, iy * nx + ix, bidx)
        return bdx, bdy, best, bidx, second

    def points(self, density_map, p):
        """Random scatter points (ys, xs) with chance p * density_map per pixel."""
        return np.nonzero(self.rng.random((self.h, self.w)) < p * density_map)

    def stamp(self, ys, xs, pattern, cols, heights, shine=0.0):
        """Writes `pattern` [(dy, dx, colour index, height)] at every point."""
        for dy, dx, ci, hh in pattern:
            yy, xx = (ys + dy) % self.h, (xs + dx) % self.w
            jitter = (0.9 + 0.2 * self.rng.random((len(xx), 1))).astype(F)
            self.albedo[yy, xx] = cols[ci] * jitter
            self.height[yy, xx] = heights[yy, xx] + hh
            self.shine[yy, xx] = shine

    # --- layers -----------------------------------------------------------

    def soil(self):
        big = self.fbm([150, 60])
        mid = self.fbm([20, 7])
        grain = self.rng.standard_normal((self.h, self.w)).astype(F)
        t = np.clip(0.5 + 0.25 * big + 0.15 * mid, 0, 1)[..., None]
        base = mix(E[1], E[2], 0) * (1 - t) + mix(E[2], E[3], 0.35) * t
        dry = self.mask(self.fbm([90, 30]), 0.6, 0.9)[..., None]          # sandy, sun-baked
        base = base * (1 - 0.45 * dry) + mix(E[3], E[4], 0.25) * 0.45 * dry
        damp = self.mask(self.fbm([70, 20]), 1.2, 0.6)[..., None]         # dark, damp loam
        base = base * (1 - 0.5 * damp) + rgb(E[0]) * 0.5 * damp
        base = base * (1 + 0.05 * self.noise(1.2)[..., None] + 0.07 * grain[..., None])
        self.albedo[:] = base
        self.height += 1.6 * big + 0.8 * mid + 0.25 * grain
        self.ground_h = self.height.copy()
        self.big = big

    def coverage(self):
        """1 = full grass, 0 = bare dirt. The dirt blotches are big and soft
        like the original's (about a fifth of the ground), with ragged edges."""
        field = self.fbm([95, 40, 14]) + 0.25 * self.noise(5) + 0.12 * self.noise(2)
        self.cover = np.clip((field + 0.95) / 0.75, 0, 1).astype(F)
        # Thin patches inside the grass too (worn, dry spots).
        thin = self.mask(self.fbm([40, 12]), 1.5, 0.5)
        self.cover *= 1 - 0.55 * thin
        # Lots of little grass islands in the dirt (keeps the bare patches a
        # meadow's, not the junkyard's): 3-15 px clumps, densest near the
        # grass, thinning toward the middle of a blotch.
        rng, self.rng = self.rng, self.rng_thin
        islet = self.mask(self.noise(3.5) + 0.45 * self.noise(1.4) + 0.5 * self.noise(12), 0.85, 0.35)
        near = np.clip(self.cover * 2.0 + 0.45, 0, 1)
        # Islands in the dirt stay solid clumps (thatch() keeps them dense).
        self.islets = islet * near * np.clip((0.6 - self.cover) / 0.3, 0, 1)
        self.cover = np.maximum(self.cover, (islet * near).astype(F))
        self.rng = rng
        self.bare = (self.cover < 0.15).astype(F)
        print("    bare dirt %.0f%%" % (100 * (self.cover < 0.3).mean()))

    def thatch(self):
        """The dark mat under the blades: old stems, shade, a little moss.
        In the sparse stretches (self.sparse) it thins too, so the soil
        shows between the clumps."""
        c = self.cover[..., None]
        rng, self.rng = self.rng, self.rng_thin
        # Sparse grass is the meadow's main look (the user's pick): bright
        # tufts on soil that shows between them. Dense grass only in small
        # patches (`dense`, ~15%) and in the islands of grass in the dirt.
        dense = self.mask(self.fbm([38, 13]) + 0.3 * self.noise(4), 1.15, 0.5)
        level = np.clip(0.95 + 0.12 * self.fbm([22, 8]), 0.8, 1.0)      # how sparse, varying
        grassy = np.clip((self.cover - 0.35) / 0.3, 0, 1)
        keep_islets = 1 - np.clip(self.islets * 1.6, 0, 1)
        self.sparse = (self.thin * (1 - dense) * level * grassy * keep_islets).astype(F)
        gaps = 0.85 * self.sparse[..., None] * (0.6 + 0.6 * self.rng.random((self.h, self.w, 1)))
        self.rng = rng
        tone = np.clip(0.5 + 0.3 * self.noise(10) + 0.2 * self.rng.standard_normal((self.h, self.w)), 0, 1)[..., None]
        mat = mix(G[0], E[1], 0.35) * (1 - tone) + mix(G[1], E[2], 0.3) * tone
        # Where cover is partial or the grass sparse, the soil shows between the stems.
        a = (np.clip(c * 1.3, 0, 1) * (1 - np.clip(gaps, 0, 1))).astype(F)
        self.albedo = self.albedo * (1 - a) + mat * a
        self.height += 0.8 * self.cover * (1 - 0.4 * self.sparse)

    def blades(self):
        """Short blades as 1px strokes from a root toward a combed direction.
        Samples are drawn lowest first, so taller blade tips cover others.
        The sparse stretches get fewer, shorter blades."""
        lush_field = np.clip(0.68 + 0.3 * self.fbm([120, 35]) + 0.08 * self.noise(6), 0, 1)
        self.lush = lush_field
        tall_field = np.clip(0.5 + 0.35 * self.fbm([70, 20]), 0, 1)
        wind = -1.05 + 0.55 * self.fbm([160, 60])          # radians: blades lean up-right, slowly swirling
        ys, xs = self.points(self.cover ** 1.3 * (1 - 0.74 * self.sparse), 0.55 - 0.05 * self.thin)
        n = len(ys)
        ang = wind[ys, xs] + self.rng.normal(0, 0.5, n).astype(F)
        length = (1.5 + 3.5 * tall_field[ys, xs] + self.rng.random(n) * 2.2).astype(F)
        length *= (0.45 + 0.55 * self.cover[ys, xs])          # shorter where grass is thin
        length *= (1 - 0.3 * self.sparse[ys, xs])
        lush = lush_field[ys, xs]
        pick = self.rng.random(n).astype(F)
        # Blade colour: lush green <-> dry, straw-tinted; each a little different.
        lush_cols = np.stack([rgb(G[2]), rgb(G[3]), mix(G[3], G[4], 0.35), mix(G[2], SG[1], 0.2)])
        dry_cols = np.stack([mix(G[3], SU[0], 0.45), mix(G[4], E[3], 0.4), mix(G[2], E[3], 0.4), mix(G[3], SU[1], 0.3)])
        k = self.rng.integers(0, 4, n)
        dry_t = np.clip((0.5 - lush) * 2.0 + (pick - 0.5) * 0.3, 0, 0.8)[:, None]
        col = lush_cols[k] * (1 - dry_t) + dry_cols[k] * dry_t
        col *= (0.88 + 0.2 * self.rng.random((n, 1))).astype(F)
        base_h = self.height[ys, xs]
        all_y, all_x, all_h, all_c = [], [], [], []
        steps = int(np.ceil(length.max()))
        dx, dy = np.cos(ang), np.sin(ang)
        for s in range(steps):
            on = length > s
            t = s / np.maximum(length[on] - 1, 1)                  # 0 root .. 1 tip
            yy = np.round(ys[on] + dy[on] * s).astype(np.int64) % self.h
            xx = np.round(xs[on] + dx[on] * s).astype(np.int64) % self.w
            all_y.append(yy); all_x.append(xx)
            all_h.append(base_h[on] + 0.9 + 0.75 * s)
            shade = (0.8 + 0.28 * t)[:, None]                       # dark at the root, light tip
            all_c.append(col[on] * shade)
        yy, xx = np.concatenate(all_y), np.concatenate(all_x)
        hh, cc = np.concatenate(all_h).astype(F), np.concatenate(all_c).astype(F)
        order = np.argsort(hh, kind="stable")
        self.albedo[yy[order], xx[order]] = cc[order]
        self.height[yy[order], xx[order]] = hh[order]
        self.shine[yy, xx] = 0.05
        swathe = 1 + 0.07 * self.fbm([110, 40])
        self.albedo *= swathe[..., None]
        print("    %d blades, %d samples, sparse %.0f%%" % (n, len(yy), 100 * (self.sparse > 0.5).mean()))

    def tussocks(self):
        """Taller, darker clumps: blades fan out from a centre point."""
        ys, xs = self.points(np.clip(self.cover - 0.3, 0, 1), 0.00045)
        rows = []
        for y, x in zip(ys, xs):
            m = self.rng.integers(14, 28)
            ang = self.rng.normal(-1.05, 1.2, m)
            L = self.rng.uniform(4, 9, m)
            ox, oy = self.rng.normal(0, 1.2, m), self.rng.normal(0, 1.2, m)
            for a, l, a0, b0 in zip(ang, L, ox, oy):
                rows.append((y + b0, x + a0, a, l))
        if not rows:
            return
        r = np.array(rows, F)
        cols = np.stack([rgb(G[1]), mix(G[1], G[2], 0.5), rgb(G[2]), mix(G[2], SG[1], 0.4)])
        col = cols[self.rng.integers(0, 4, len(r))] * (0.85 + 0.3 * self.rng.random((len(r), 1))).astype(F)
        all_y, all_x, all_h, all_c = [], [], [], []
        for s in range(int(r[:, 3].max()) + 1):
            on = r[:, 3] > s
            t = s / np.maximum(r[on, 3] - 1, 1)
            yy = np.round(r[on, 0] + np.sin(r[on, 2]) * s).astype(np.int64) % self.h
            xx = np.round(r[on, 1] + np.cos(r[on, 2]) * s).astype(np.int64) % self.w
            base = self.ground_h[yy, xx] + 0.8
            all_y.append(yy); all_x.append(xx)
            all_h.append(base + 2.0 + 0.9 * s)
            all_c.append(col[on] * (0.7 + 0.5 * t)[:, None])
        yy, xx = np.concatenate(all_y), np.concatenate(all_x)
        hh, cc = np.concatenate(all_h).astype(F), np.concatenate(all_c).astype(F)
        order = np.argsort(hh, kind="stable")
        keep = hh[order] > self.height[yy[order], xx[order]]
        o = order[keep]
        self.albedo[yy[o], xx[o]] = cc[o]
        self.height[yy[o], xx[o]] = hh[o]
        print("    %d tussocks" % len(ys))

    def clover(self):
        """Patches of three-lobed clover leaves lying on top of the grass."""
        patch = self.mask(self.fbm([30, 10]), 1.6, 0.4) * np.clip(self.cover * 1.5 - 0.3, 0, 1)
        ys, xs = self.points(patch, 0.05)
        n = len(ys)
        rot = self.rng.random(n) * 2 * math.pi
        cols = np.stack([mix(SG[1], G[3], 0.55), mix(SG[2], G[3], 0.6), mix(G[3], G[4], 0.3)])
        col = cols[self.rng.integers(0, 3, n)]
        for lobe in range(3):
            a = rot + lobe * 2 * math.pi / 3
            cy, cx = ys + np.sin(a) * 1.5, xs + np.cos(a) * 1.5
            for oy in (-1, 0, 1):
                for ox in (-1, 0, 1):
                    if oy and ox:
                        continue  # a plus shape: a round-ish 1.3px leaflet
                    yy = np.round(cy + oy).astype(np.int64) % self.h
                    xx = np.round(cx + ox).astype(np.int64) % self.w
                    centre = (oy == 0 and ox == 0)
                    # Leaflets lit on their top-left side, a pale chevron in the middle.
                    shade = 1.25 if centre else (1.05 if (oy < 0 or ox < 0) else 0.8)
                    self.albedo[yy, xx] = col * shade * (0.92 + 0.16 * self.rng.random((n, 1))).astype(F)
                    self.height[yy, xx] = np.maximum(self.height[yy, xx], self.ground_h[yy, xx] + 3.2 + 0.4 * centre)
        print("    %d clover leaves" % n)

    def dirt(self):
        bare = np.clip(1 - self.cover * 1.6, 0, 1)
        # Fine cracks where the dirt is driest.
        _, _, d1, idx, d2 = self.worley(10)
        edge = d2 - d1 + 0.9 * self.noise(1.8)
        crack = np.clip(0.9 - edge, 0, 1) * bare * self.mask(self.noise(40), 0.3, 0.8)
        self.height -= crack * 1.2
        self.albedo *= (1 - 0.35 * crack)[..., None]
        # Pebbles in three sizes, mostly in the bare dirt.
        stone_cols = np.stack([rgb(c) for c in (ST[1], ST[2], ST[2], ST[3], E[3], E[2], "#8a7a68", ST[1])])
        for cell, density, rmin, rmax in ((8, 0.5, 0.7, 1.5), (16, 0.35, 1.3, 2.6), (40, 0.3, 2.2, 4.2)):
            dx, dy, d, idx, _ = self.worley(cell)
            n = idx.max() + 1
            radius = (rmin + self.rng.random(n) * (rmax - rmin)).astype(F)
            ang = self.rng.random(n).astype(F) * math.pi
            aspect = (0.55 + 0.45 * self.rng.random(n)).astype(F)
            col = stone_cols[self.rng.integers(0, len(stone_cols), n)] * 0.7 + rgb(E[2]) * 0.3
            col = col * (0.85 + 0.3 * self.rng.random((n, 1))).astype(F)
            c, s = np.cos(ang)[idx], np.sin(ang)[idx]
            u = dx * c + dy * s
            v = (-dx * s + dy * c) / aspect[idx]
            e = np.sqrt(u * u + v * v) / radius[idx] + 0.1 * self.noise(0.9)
            want = np.clip(bare * 1.2 + 0.06, 0, 1)
            keep = (self.rng.random(n).astype(F)[idx] < density * want)
            inside = keep & (e < 1)
            dome = np.where(inside, np.sqrt(np.clip(1 - e * e, 0, 1)) * radius[idx] * 0.7, 0).astype(F)
            # Pebbles in grass only peek out: the blades stay on top of most of them.
            top = self.ground_h + dome + 0.3
            show = inside & (top > self.height - 0.4 * self.cover)
            self.height = np.where(show, top, self.height)
            peb = col[idx] * (1 + 0.07 * self.rng.standard_normal((self.h, self.w, 1)).astype(F))
            self.albedo = np.where(show[..., None], peb, self.albedo)
            self.shine += np.where(show, 0.08, 0)
        # Twigs and dry leaves.
        ys, xs = self.points(bare + 0.2 * self.cover, 0.00006)
        for y, x in zip(ys, xs):
            a = self.rng.random() * math.pi
            L = self.rng.integers(4, 11)
            col = rgb(BK[self.rng.integers(0, 2)]) * (0.9 + 0.2 * self.rng.random())
            for s in range(L):
                yy, xx = int(round(y + math.sin(a) * s)) % self.h, int(round(x + math.cos(a) * s)) % self.w
                self.albedo[yy, xx] = col * (1.1 if s % 3 else 0.9)
                self.height[yy, xx] = max(self.height[yy, xx], self.ground_h[yy, xx] + 1.6)
        ys, xs = self.points(bare * 0.7 + 0.3 * self.cover, 0.00005)
        leaf = [(0, 0, 0, 1.4), (0, 1, 1, 1.3), (1, 0, 1, 1.2), (1, 1, 2, 1.1), (-1, 0, 0, 1.2)]
        self.stamp(ys, xs, leaf, [mix(E[3], SU[0], 0.4), mix(E[2], SU[0], 0.3), rgb(E[2])], self.ground_h)
        # Tufts of grass sprouting in the bare dirt.
        self.bare_mix = bare

    def flowers(self):
        """Small wildflowers in loose clusters (the original's yellow sparkles)."""
        cluster = self.mask(self.fbm([24, 8]), 1.0, 0.6) * np.clip(self.cover * 1.4 - 0.2, 0, 1)
        h0 = self.height.copy()
        top = ndimage.maximum_filter(h0, 3, mode='wrap') + 0.6  # flowers sit flat on the blade tips
        # Daisies: white petals round a yellow eye.
        ys, xs = self.points(cluster, 0.0022)
        daisy = [(-1, 0, 0, 0.1), (1, 0, 1, 0.0), (0, -1, 0, 0.1), (0, 1, 1, 0.0), (0, 0, 2, 0.2)]
        self.stamp(ys, xs, daisy, [rgb(ST[4]), mix(ST[3], ST[4], 0.5), rgb(SU[1])], top, shine=0.1)
        nd = len(ys)
        # Buttercups: 2x2 glossy yellow.
        ys, xs = self.points(cluster, 0.0026)
        cup = [(0, 0, 0, 0.15), (0, 1, 1, 0.1), (1, 0, 1, 0.05), (1, 1, 2, 0.0)]
        self.stamp(ys, xs, cup, [rgb(SU[2]), rgb(SU[1]), rgb(SU[0])], top, shine=0.6)
        nb = len(ys)
        # Clover heads: violet-pink, over clover-ish spots.
        ys, xs = self.points(cluster * 0.6 + 0.05 * self.cover, 0.00035)
        head = [(0, 0, 0, 0.15), (0, 1, 1, 0.1), (1, 0, 1, 0.05), (-1, 0, 0, 0.1), (1, 1, 2, 0.0)]
        self.stamp(ys, xs, head, [mix(VI[0], ST[4], 0.35), rgb(VI[0]), mix(VI[0], RO[0], 0.4)], top)
        # The odd poppy, rare and loud.
        ys, xs = self.points(cluster, 0.00008)
        poppy = [(-1, 0, 1, 0.1), (1, 0, 0, 0.0), (0, -1, 1, 0.1), (0, 1, 0, 0.0), (0, 0, 2, 0.2),
                 (-1, -1, 0, 0.1), (1, 1, 0, 0.0)]
        self.stamp(ys, xs, poppy, [rgb(RO[1]), mix(RO[1], SU[1], 0.25), rgb(INK_RGB)], top)
        print("    %d daisies, %d buttercups" % (nd, nb))

    # --- lighting ---------------------------------------------------------

    def light(self):
        h = self.height
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
        n = np.stack([-gx, -gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        diff = np.clip((n * LIGHT).sum(-1), 0, 1)
        shadow = np.ones_like(h)
        lx, ly, lz = LIGHT
        flat = math.hypot(lx, ly)
        step_h = lz / flat
        for k in range(1, 12):
            ox, oy = int(round(-lx / flat * k)), int(round(-ly / flat * k))
            other = np.roll(np.roll(h, oy, 0), ox, 1)
            block = other - (h + step_h * math.hypot(ox, oy))
            # Fade with distance so tall tussocks don't throw endless shadows.
            shadow = np.minimum(shadow, np.clip(1 - block * 0.8 * (1 - k / 16), 0, 1))
        shadow = ndimage.gaussian_filter(shadow, 0.5, mode="wrap")
        ao = np.clip(1 + 0.11 * (h - ndimage.gaussian_filter(h, 2.5, mode="wrap")), 0.55, 1.15)
        ao *= np.clip(1 + 0.04 * (h - ndimage.gaussian_filter(h, 10, mode="wrap")), 0.75, 1.1)
        spec = self.shine * np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 24 * 80
        return self.albedo * (0.5 * ao + 0.62 * diff * shadow)[..., None] + spec[..., None]

    def build(self):
        steps = [self.soil, self.coverage, self.thatch, self.dirt, self.blades, self.tussocks,
                 self.clover, self.flowers]
        for step in steps:
            t0 = time.time()
            step()
            print("  %-16s %.1fs" % (step.__name__, time.time() - t0))
        return np.clip(grade(self.light()), 0, 255).astype(np.uint8)


INK_RGB = RAMPS["ink"][0]


def main():
    w, h, seed, thin = 2560, 1440, 11, 1.0
    for arg in sys.argv[1:]:
        if arg.startswith("--size="):
            w, h = (int(v) for v in arg[7:].split("x"))
        if arg.startswith("--seed="):
            seed = int(arg[7:])
        if arg.startswith("--thin="):
            thin = float(arg[7:])
    t0 = time.time()
    img = Ground(w, h, seed, thin).build()
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    Image.fromarray(img).save(os.path.join(OUT, "background-1.png"), optimize=True)
    vy, vx = min(300, h - 360), min(600, w - 640)
    Image.fromarray(img[vy:vy + 360, vx:vx + 640]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_view.png"))
    zy, zx = min(500, h - 180), min(1400, w - 320)
    Image.fromarray(img[zy:zy + 180, zx:zx + 320]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_zoom.png"))
    tiled = np.tile(img, (2, 2, 1))
    Image.fromarray(tiled).resize((1280, 720), Image.LANCZOS).save(os.path.join(PREV, "ground_tiled.png"))
    print("ground %dx%d in %.0fs, %d colours" % (w, h, time.time() - t0,
                                                len(np.unique(img.reshape(-1, 3), axis=0))))


if __name__ == "__main__":
    main()
