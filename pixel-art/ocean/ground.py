"""The ocean act's ground (background-1.png): photo-real pixel art.

A 2560x1440 texture that tiles seamlessly (the level repeats it, world
aligned), seen straight down at 1 texel = 1 world pixel. Built as a height
field plus an albedo (colour) map, lit from the top left with cast shadows
and ambient occlusion, seen through deep water (caustic light, red light
absorbed, blue haze), then put through the act's grade (grade.py).

Keeps the mood of the user's original ground: deep blue water, lighter
blue patches where the light comes through, streaks of rippling light.
Here that water has a sea floor under it.

Layers, big to small:
  sand        the sea floor: pale and dark sand, silt, big soft dunes
  ripples     chunky sand ripples (wavy crests, sharp on one side) that
              fade out in the rubble and the seagrass
  rubble      patches of rounded stones and broken coral, half buried
  seagrass    tufts of flat blades leaning with the current, in patches
  shells      the odd shell, pebble, starfish and sea-urchin test
  water       caustics (the bright net of light the surface throws), light
              patches, red absorbed with depth, blue scattered light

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

WA, TE, SA, KE, CO, GO, VI, ST, WO = (RAMPS[k] for k in
                                      ("water", "teal", "sand", "kelp", "coral", "gold", "violet", "stone", "wood"))
LIGHT = np.array([-0.55, -0.6, 0.58])  # image x right, y down, z up: from the top left
LIGHT = LIGHT / np.linalg.norm(LIGHT)
F = np.float32


def rgb(h):
    return np.array(hex_rgb(h), F)


def mix(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


class Ground:
    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.rng = np.random.default_rng(seed)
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

    def worley(self, cell, wx=None, wy=None):
        """Nearest and second-nearest feature point per pixel on a jittered
        grid of `cell` px (cells wrap, so it tiles). wx/wy: optional
        (wrapping) offsets to the lookup position, for warped cells."""
        nx, ny = self.w // cell, self.h // cell
        assert nx * cell == self.w and ny * cell == self.h, "cell must divide the size to tile"
        jx, jy = self.rng.random((ny, nx)).astype(F), self.rng.random((ny, nx)).astype(F)
        px = self.x if wx is None else self.x + wx
        py = self.y if wy is None else self.y + wy
        cx = np.floor(px / cell).astype(np.int32)
        cy = np.floor(py / cell).astype(np.int32)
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
                dx, dy = fx - px, fy - py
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

    def stamp(self, ys, xs, pattern, cols, base_h, shine=0.0, jit=None):
        """Writes `pattern` [(dy, dx, colour index, height)] at every point;
        `cols` (k, n, 3) gives each point its own colours."""
        jit = (0.9 + 0.2 * self.rng.random((len(xs), 1))).astype(F) if jit is None else jit
        for dy, dx, ci, hh in pattern:
            yy, xx = (ys + dy) % self.h, (xs + dx) % self.w
            c = cols[ci]
            self.albedo[yy, xx] = c * jit
            self.height[yy, xx] = base_h[ys, xs] + hh
            self.shine[yy, xx] = shine

    # --- layers -----------------------------------------------------------

    def sand(self):
        big = self.fbm([160, 70])
        mid = self.fbm([24, 9])
        grain = self.rng.standard_normal((self.h, self.w)).astype(F)
        t = np.clip(0.55 + 0.22 * big + 0.14 * mid, 0, 1)[..., None]
        base = mix(SA[1], SA[2], 0.2) * (1 - t) + mix(SA[2], SA[3], 0.45) * t
        silt = self.mask(self.fbm([80, 25]), 0.9, 0.8)[..., None]          # fine grey-green silt
        base = base * (1 - 0.45 * silt) + mix(SA[1], KE[0], 0.35) * 0.45 * silt
        dark = self.mask(self.fbm([60, 18]), 1.25, 0.6)[..., None]         # dark, weedy sand
        base = base * (1 - 0.4 * dark) + mix(SA[0], KE[0], 0.4) * 0.4 * dark
        # Sand grains: fine speckle, a few dark mineral grains, a few bright.
        speck = self.rng.random((self.h, self.w))
        base = base * (1 + 0.05 * self.noise(1.0)[..., None] + 0.06 * grain[..., None])
        base[speck < 0.012] *= 0.72
        base[speck > 0.992] = base[speck > 0.992] * 0.6 + rgb(ST[3]) * 0.4
        self.albedo[:] = base
        self.height += 3.0 * big + 0.7 * mid + 0.18 * grain
        self.big = big

    def ripples(self):
        """Chunky sand ripples. Wave vectors are whole numbers of waves
        across the texture, so the crests wrap; a slow warp bends them."""
        warp = 7.0 * self.fbm([90, 40]) + 1.2 * self.noise(14)
        sets = []
        for kx, ky in ((150, 30), (120, -52), (40, 92)):
            phase = 2 * np.pi * (kx * self.x / self.w + ky * self.y / self.h) + warp
            s = (phase / (2 * np.pi)) % 1.0
            # Sharp crest, long gentle back slope (current from one side).
            prof = np.where(s < 0.7, s / 0.7, (1 - s) / 0.3)
            sets.append(prof ** 1.4)
        pick = self.fbm([140, 60])
        pick2 = self.fbm([140, 60])
        wa = np.clip(0.5 + pick, 0, 1)
        wb = np.clip(0.5 - pick, 0, 1) * np.clip(0.6 + pick2, 0, 1)
        wc = np.clip(1 - wa - wb, 0, 1)
        prof = (sets[0] * wa + sets[1] * wb + sets[2] * wc) / (wa + wb + wc + 1e-6)
        amp = np.clip(0.75 + 0.45 * self.fbm([70, 25]), 0.15, 1.1)
        self.ripple_amp = amp
        self.ripple = prof
        self.height += 2.4 * amp * prof
        # Troughs collect darker silt and bits; crests are cleaner, paler.
        tint = (prof - 0.5)[..., None] * amp[..., None]
        self.albedo *= 1 + 0.16 * tint
        trough = np.clip((0.22 - prof) / 0.22, 0, 1) * amp
        self.albedo = self.albedo * (1 - 0.25 * trough[..., None]) + mix(SA[0], KE[0], 0.3) * 0.25 * trough[..., None]

    def rubble(self):
        """Patches of rounded stones and broken coral, half sunk in sand."""
        area = self.mask(self.fbm([75, 26]) + 0.2 * self.noise(6), 1.25, 0.45)
        self.rubble_area = area
        for cell, amount, hscale in ((16, 0.7, 3.6), (10, 1.0, 2.8), (5, 0.8, 1.5)):
            dx, dy, d, idx, _ = self.worley(cell)
            r_cell = cell * (0.32 + 0.22 * self.rng.random(idx.max() + 1).astype(F))
            r = r_cell[idx]
            keep_cell = self.rng.random(idx.max() + 1).astype(F)
            dens = area * amount
            on = (d < r) & (keep_cell[idx] < dens)
            dome = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
            kind = self.rng.random(idx.max() + 1).astype(F)[idx]
            tone = self.rng.random(idx.max() + 1).astype(F)[idx][..., None]
            # Warm greys: deep water turns anything grey a strong blue.
            stone = mix(ST[0], SA[0], 0.45) * (1 - tone) + mix(ST[2], SA[2], 0.45) * tone
            lilac = mix(VI[0], SA[1], 0.5) * (1 - tone) + mix(VI[1], SA[2], 0.6) * tone
            coral = mix(SA[2], SA[3], 0.5) * (1 - tone) + mix(SA[3], ST[3], 0.4) * tone  # bleached coral bits
            col = np.where((kind < 0.55)[..., None], stone, np.where((kind < 0.75)[..., None], lilac, coral))
            # Algae film on the tops of some stones.
            algae = self.mask(self.noise(2.5), 0.9, 0.8)[..., None] * (kind < 0.75)[..., None]
            col = col * (1 - 0.45 * algae) + mix(KE[0], KE[1], 0.5) * 0.45 * algae
            pit = 1 + 0.08 * self.noise(0.8)[..., None]
            col = col * pit
            sink = 0.35 + 0.65 * dome
            hh = self.height + hscale * sink
            put = on & (hh > self.height)
            self.albedo[put] = col[put]
            self.height[put] = hh[put]
            self.shine[put] = 0.15 * (kind[put] < 0.55)
        # The sand round the stones is darker (scoured, shaded).
        near = ndimage.gaussian_filter((self.height - ndimage.gaussian_filter(self.height, 3, mode="wrap")).clip(0, None), 2, mode="wrap")
        self.albedo *= (1 - np.clip(0.04 * near, 0, 0.12))[..., None]

    def seagrass(self):
        """Flat, ribbon-like blades from a root, leaning with the current,
        in patches (avoiding the rubble), plus the odd lone tuft."""
        patch = self.mask(self.fbm([55, 18]) + 0.25 * self.noise(5), 1.1, 0.5) * (1 - self.rubble_area)
        patch = np.maximum(patch, 0.04 * (1 - self.rubble_area))
        self.grass_area = patch
        # The dark bed under the blades.
        bed = np.clip(patch * 1.4, 0, 1)[..., None] * (0.5 + 0.5 * self.rng.random((self.h, self.w, 1)))
        self.albedo = self.albedo * (1 - 0.55 * bed) + mix(KE[0], SA[0], 0.35) * 0.55 * bed
        roots_y, roots_x = self.points(patch, 0.02)
        n = len(roots_y)
        current = 0.35 + 0.35 * self.fbm([200, 80])           # radians: lean right, a little down
        tall = np.clip(0.5 + 0.35 * self.fbm([60, 20]), 0, 1)
        print("    seagrass tufts", n)
        base_h = self.height.copy()
        # Each tuft: 3-6 blades fanning round the current direction.
        segs = []
        for k in range(6):
            keep = self.rng.random(n) < (1.0 if k < 3 else 0.5)
            ys, xs = roots_y[keep], roots_x[keep]
            m = len(ys)
            ang = current[ys, xs] + self.rng.normal(0, 0.45, m).astype(F)
            length = (6 + 9 * tall[ys, xs] + 5 * self.rng.random(m)).astype(F)
            hue = self.rng.random(m).astype(F)
            segs.append((ys, xs, ang, length, hue))
        # Draw blade samples lowest first so tips lie over other blades.
        samples = []
        for ys, xs, ang, length, hue in segs:
            steps = int(length.max()) + 1
            for s in range(steps):
                t = s / np.maximum(length, 1)
                ok = t <= 1
                bend = ang + 0.25 * t * t           # curls with the current
                px = xs + np.cos(bend) * s
                py = ys + np.sin(bend) * s
                samples.append((py[ok], px[ok], t[ok], hue[ok], ys[ok], xs[ok]))
        samples.sort(key=lambda q: q[2].mean() if len(q[2]) else 0)
        for py, px, t, hue, ys, xs in samples:
            iy = np.round(py).astype(np.int64) % self.h
            ix = np.round(px).astype(np.int64) % self.w
            col = mix(KE[0], KE[1], 0.5)[None] * (1 - hue[:, None]) + mix(KE[1], KE[2], 0.6)[None] * hue[:, None]
            col = col * (0.85 + 0.5 * t[:, None])                     # dark at the root, light tip
            dry = (hue > 0.85)[:, None]
            col = np.where(dry, mix(SA[1], KE[1], 0.4)[None] * (0.8 + 0.4 * t[:, None]), col)
            hh = base_h[ys, xs] + 1.5 + 2.5 * t
            # Flat ribbons: 2 px wide across the blade (the second px a shade darker).
            for ox, oy, k in ((0, 0, 1.0), (1, 0, 0.82)):
                jy, jx = (iy + oy) % self.h, (ix + ox) % self.w
                put = hh >= self.height[jy, jx] - 0.5
                self.albedo[jy[put], jx[put]] = col[put] * k
                self.height[jy[put], jx[put]] = hh[put]
                self.shine[jy[put], jx[put]] = 0.25

    def shells(self):
        """The odd shell, pale pebble, starfish or sea-urchin test."""
        open_sand = (1 - self.rubble_area) * (1 - np.clip(self.grass_area * 2, 0, 1))
        base_h = self.height.copy()
        n_pix = self.w * self.h
        # Small pale shells and pebbles (2-3 px).
        ys, xs = self.points(open_sand, 1 / 900)
        m = len(ys)
        pale = np.stack([mix(SA[3], ST[3], 0.5), mix(SA[2], CO[3], 0.3), mix(ST[2], ST[3], 0.4)])
        cols = pale[self.rng.integers(0, 3, m)]
        cols2 = cols * 0.72
        jit = (0.9 + 0.2 * self.rng.random((m, 1))).astype(F)
        for dy, dx, which, hh in ((0, 0, 0, 1.4), (0, 1, 0, 1.2), (1, 0, 1, 0.9), (1, 1, 1, 0.7)):
            yy, xx = (ys + dy) % self.h, (xs + dx) % self.w
            c = cols if which == 0 else cols2
            self.albedo[yy, xx] = c * jit
            self.height[yy, xx] = base_h[ys, xs] + hh
            self.shine[yy, xx] = 0.35
        # Cockle shells: a 4x3 fan with ribs.
        ys, xs = self.points(open_sand, 1 / 9000)
        m = len(ys)
        shell = [(0, 1, 1, 1.0), (0, 2, 0, 1.0), (1, 0, 1, 1.2), (1, 1, 0, 1.6), (1, 2, 1, 1.6), (1, 3, 0, 1.2),
                 (2, 0, 2, 1.0), (2, 1, 1, 1.4), (2, 2, 0, 1.4), (2, 3, 2, 1.0)]
        tints = np.stack([mix(SA[3], CO[3], 0.25), mix(ST[3], SA[3], 0.3), mix(SA[3], VI[2], 0.3)])
        ci = self.rng.integers(0, 3, m)
        cols = np.stack([tints[ci], tints[ci] * 0.82, tints[ci] * 0.66])
        self.stamp(ys, xs, shell, cols, base_h, shine=0.5)
        # Starfish: five short arms, orange or brick red.
        ys, xs = self.points(open_sand, 1 / 60000)
        m = len(ys)
        print("    starfish", m)
        star = [(0, 0, 0, 1.8), (-1, 0, 0, 1.5), (-2, 0, 1, 1.1), (-3, 0, 2, 0.6),
                (0, 1, 0, 1.5), (-1, 2, 1, 1.1), (-1, 3, 2, 0.6),
                (0, -1, 0, 1.5), (-1, -2, 1, 1.1), (-1, -3, 2, 0.6),
                (1, 1, 0, 1.5), (2, 1, 1, 1.1), (3, 2, 2, 0.6),
                (1, -1, 0, 1.5), (2, -1, 1, 1.1), (3, -2, 2, 0.6)]
        base = np.stack([mix(CO[2], GO[1], 0.3), mix(CO[1], CO[2], 0.5), mix(GO[0], CO[2], 0.5)])[self.rng.integers(0, 3, m)]
        cols = np.stack([base * 1.05, base * 0.9, base * 0.75])
        self.stamp(ys, xs, star, cols, base_h, shine=0.2)
        # Sea-urchin tests: a pale violet-grey dome, dotted.
        ys, xs = self.points(open_sand, 1 / 80000)
        dome = [(dy, dx, 0 if (dx + dy) % 2 else 1, 1.6 - 0.25 * (abs(dx) + abs(dy)))
                for dy in (-1, 0, 1) for dx in (-1, 0, 1)] + [(-2, 0, 1, 0.8), (2, 0, 2, 0.8), (0, -2, 1, 0.8), (0, 2, 2, 0.8)]
        m = len(ys)
        base = np.broadcast_to(mix(VI[2], ST[3], 0.45), (m, 3))
        cols = np.stack([base, base * 0.82, base * 0.7])
        self.stamp(ys, xs, dome, cols, base_h, shine=0.3)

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
            shadow = np.minimum(shadow, np.clip(1 - block * 0.8 * (1 - k / 16), 0, 1))
        shadow = ndimage.gaussian_filter(shadow, 0.6, mode="wrap")   # water softens shadows
        ao = np.clip(1 + 0.11 * (h - ndimage.gaussian_filter(h, 2.5, mode="wrap")), 0.55, 1.15)
        ao *= np.clip(1 + 0.04 * (h - ndimage.gaussian_filter(h, 10, mode="wrap")), 0.75, 1.1)
        spec = self.shine * np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 24 * 70
        self.diffuse = diff * shadow
        return self.albedo * (0.5 * ao + 0.62 * diff * shadow)[..., None] + spec[..., None]

    def caustics(self):
        """The bright net the surface's waves focus on the floor: warped
        cell edges at two scales; brighter where the light patches are."""
        out = np.zeros((self.h, self.w), F)
        for cell, width, weight, warp in ((40, 4.5, 1.0, 12), (32, 3.0, 0.6, 9)):
            wx, wy = warp * self.fbm([30, 12]), warp * self.fbm([30, 12])
            _, _, d1, _, d2 = self.worley(cell, wx, wy)
            edge = np.clip(1 - (d2 - d1) / width, 0, 1) ** 2
            out += weight * edge
        # Broken up: the net is strong in places and fades in others.
        out *= np.clip(0.55 + 0.45 * self.fbm([45, 15]), 0, 1)
        return ndimage.gaussian_filter(out, 0.6, mode="wrap")

    def water(self, lit):
        """The floor seen through deep water: red light absorbed most,
        blue scattered light added, lighter where the sun comes through
        (the original's soft light patches), the caustic net on top."""
        patches = np.clip(0.5 + 0.38 * self.fbm([150, 60]), 0, 1)             # light shafts
        depth = np.clip(0.5 - 0.3 * self.fbm([220, 90]), 0, 1)                # deeper, darker water
        c = self.caustics()
        self.caustic = c
        light = 0.83 + 0.42 * patches - 0.22 * depth
        light = light + c * (0.6 + 0.6 * patches) * (0.55 + 0.45 * self.diffuse)
        col = lit * light[..., None]
        atten = np.array([0.2, 0.52, 1.08], F)                                # red goes first
        trans = (0.66 - 0.14 * depth)[..., None]
        haze = mix(WA[0], WA[1], 0.6) * (1 - patches[..., None]) + mix(WA[1], WA[2], 0.5) * patches[..., None]
        return col * atten * trans + haze * (1 - trans) * (0.95 + 0.25 * c[..., None])

    def saturate(self, img):
        """Deep water is a strong, clean blue (the user's original ground
        is OKLab chroma ~0.13): more chroma, a touch more contrast, before
        the grade's soft knee calms it."""
        from grade import to_oklab, from_oklab
        lab = to_oklab(img.reshape(-1, 3).astype(np.float64))
        L = lab[:, 0]
        lab[:, 0] = L.mean() + (L - L.mean()) * 1.12
        C = np.hypot(lab[:, 1], lab[:, 2]) * 1.38
        h = np.arctan2(lab[:, 2], lab[:, 1]) + np.radians(5)      # a touch less violet
        lab[:, 1], lab[:, 2] = C * np.cos(h), C * np.sin(h)
        return from_oklab(lab).reshape(img.shape)

    def build(self):
        steps = [self.sand, self.ripples, self.rubble, self.seagrass, self.shells]
        for step in steps:
            t0 = time.time()
            step()
            print("  %-16s %.1fs" % (step.__name__, time.time() - t0))
        t0 = time.time()
        img = self.saturate(self.water(self.light()))
        print("  %-16s %.1fs" % ("light+water", time.time() - t0))
        return np.clip(np.round(grade(img)), 0, 255).astype(np.uint8)


def main():
    w, h, seed = 2560, 1440, 7
    for arg in sys.argv[1:]:
        if arg.startswith("--size="):
            w, h = (int(v) for v in arg[7:].split("x"))
        if arg.startswith("--seed="):
            seed = int(arg[7:])
    t0 = time.time()
    img = Ground(w, h, seed).build()
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    Image.fromarray(img).save(os.path.join(OUT, "background-1.png"), optimize=True)
    vy, vx = min(300, h - 360), min(600, w - 640)
    Image.fromarray(img[vy:vy + 360, vx:vx + 640]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_view.png"))
    zy, zx = min(500, h - 180), min(1400, w - 320)
    Image.fromarray(img[zy:zy + 180, zx:zx + 320]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_zoom.png"))
    tiled = np.tile(img, (2, 2, 1))
    Image.fromarray(tiled).resize((1280, 720), Image.LANCZOS).save(os.path.join(PREV, "ground_tiled.png"))
    print("ground %dx%d in %.0fs, %d colours, mean %s" % (w, h, time.time() - t0,
                                                         len(np.unique(img.reshape(-1, 3), axis=0)),
                                                         img.reshape(-1, 3).mean(0).round()))


if __name__ == "__main__":
    main()
