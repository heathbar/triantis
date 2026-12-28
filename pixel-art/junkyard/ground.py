"""The junkyard act's ground (background-1.png): photo-real pixel art.

A 2560x1440 texture that tiles seamlessly (the level repeats it, world
aligned), seen straight down at 1 texel = 1 world pixel. Built as a height
field plus an albedo (colour) map, lit from the top left with cast shadows
and ambient occlusion, then put through the act's grade (grade.py).

Layers, big to small:
  soil        packed dirt in mixed tones: loam, rusty clay, grey ash
  sand        lighter sandy patches (the original ground's pale blotches)
  damp        darker damp soil, part of it dried into cracked mud
  concrete    a few broken slabs of an old yard floor, cracked and stained
  clods       raised dirt clods (the original's dark clumps)
  tracks      tyre ruts with tread marks, from the yard's trucks
  stains      rust shadows where scrap sat, old oil
  gravel      stones in three sizes, each with its own colour and shadow
  debris      rust flakes, glass glints, wire, bolts, splinters
  sprouts     the odd green sprig and dry stalk

Every noise and every scatter wraps at the texture's edges.

python3 ground.py [--size WxH] [--seed N] -> out/environment/background-1.png,
                                            previews/ground_*.png
"""
import math, os, sys, time
import numpy as np
from PIL import Image
from scipy import ndimage

from grade import grade
from palette import RAMPS, INK, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")

E, S, RU, RD, Y, O, B, P = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue", "plum"))
LIGHT = np.array([-0.55, -0.6, 0.58])  # image x right, y down, z up: from the top left
LIGHT = LIGHT / np.linalg.norm(LIGHT)
F = np.float32


def rgb(h):
    return np.array(hex_rgb(h), F)


class Ground:
    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.rng = np.random.default_rng(seed)
        self.y, self.x = np.mgrid[0:h, 0:w].astype(F)
        self.height = np.zeros((h, w), F)
        self.albedo = np.zeros((h, w, 3), F)
        self.shine = np.zeros((h, w), F)       # specular strength (glass, metal, wet)

    # --- tiling noise -----------------------------------------------------

    def noise(self, sigma):
        """Smooth noise with features ~sigma px, mean 0, std 1, tiling."""
        n = ndimage.gaussian_filter(self.rng.standard_normal((self.h, self.w)).astype(F), sigma, mode="wrap")
        return (n - n.mean()) / (n.std() + 1e-9)

    def fbm(self, sigmas, weights=None):
        weights = weights or [0.5 ** i for i in range(len(sigmas))]
        total = sum(wt * self.noise(s) for s, wt in zip(sigmas, weights))
        return total / math.sqrt(sum(wt * wt for wt in weights))

    def mask(self, field, threshold, soft):
        return np.clip((field - threshold) / soft + 0.5, 0, 1)

    def worley(self, cell, attrs=0):
        """Tiling Worley noise on a `cell`-px grid (cell must divide w and h).
        Returns (dx, dy to the nearest feature, distance, index of the
        nearest cell, distance to the second nearest)."""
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

    # --- layers -----------------------------------------------------------

    def soil(self):
        big = self.fbm([140, 60])
        mid = self.fbm([22, 8])
        fine = self.noise(1.2)
        grain = self.rng.standard_normal((self.h, self.w)).astype(F)
        loam = np.stack([rgb(E[1]), rgb(E[2]), rgb("#6d4128")])  # brown loam, lighter, rusty clay
        clay = self.mask(self.fbm([180, 50]), 0.9, 0.8)
        ash = self.mask(self.fbm([160, 45]), 1.1, 0.7) * (1 - clay)
        t = np.clip(0.5 + 0.22 * big + 0.12 * mid, 0, 1)[..., None]
        base = loam[0] * (1 - t) + loam[1] * t
        base = base * (1 - clay[..., None] * 0.42) + loam[2] * clay[..., None] * 0.42
        base = base * (1 - ash[..., None] * 0.32) + rgb("#5f5a55") * ash[..., None] * 0.32
        base = base * (1 + 0.05 * fine[..., None] + 0.06 * grain[..., None])
        self.albedo[:] = base
        self.height += 2.2 * big + 0.9 * mid + 0.35 * fine + 0.18 * grain
        self.regions = dict(big=big, mid=mid)

    def sand(self):
        field = self.fbm([110, 40]) + 0.35 * self.regions["mid"] + 0.2 * self.noise(4)
        m = self.mask(field, 0.8, 0.55) * 0.85
        tone = np.clip(0.5 + 0.3 * self.noise(18), 0, 1)[..., None]
        col = rgb(E[2]) * 0.35 + (rgb(E[3]) * (1 - tone) + rgb(E[4]) * tone) * 0.65
        col = col * (1 + 0.07 * self.rng.standard_normal((self.h, self.w, 1)).astype(F))
        self.albedo = self.albedo * (1 - m[..., None]) + col * m[..., None]
        # Sand drifts sit a little higher and smoother.
        self.height += m * 1.2
        self.sand_mask = m

    def damp_and_cracks(self):
        # (Crumbling at its edges and not very dark: a smooth dark shape on the
        # ground reads as the shadow of something that isn't there.)
        field = self.fbm([120, 35]) - 0.2 * self.regions["big"] + 0.42 * self.regions["mid"]
        m = self.mask(field, 1.05, 0.3) * (1 - self.sand_mask)
        self.albedo *= (1 - 0.17 * m)[..., None]
        self.albedo = self.albedo * (1 - 0.14 * m[..., None]) + rgb(E[0]) * 0.14 * m[..., None]
        # Part of the damp ground has dried into cracked mud: plates and gaps.
        dried = m * self.mask(self.noise(60), 0.4, 0.6)
        _, _, d1, idx, d2 = self.worley(16)
        edge = d2 - d1 + 1.1 * self.noise(2.2) + 0.6 * self.noise(6)
        width = np.clip(0.9 + 0.7 * self.noise(10), 0.3, 1.8)
        crack = np.clip((width - edge) / 0.8, 0, 1) * dried
        curl = np.clip(1 - np.abs(edge - width - 1.2) / 1.2, 0, 1) * dried
        plate_tilt = (self.rng.random(idx.max() + 1).astype(F) - 0.5)[idx]
        self.height += dried * (0.6 + 0.5 * plate_tilt) - crack * 1.8 + curl * 0.5
        self.albedo *= (1 - 0.42 * crack + 0.08 * curl)[..., None]
        self.albedo *= (1 + 0.1 * dried * plate_tilt)[..., None]

    def concrete(self):
        field = self.fbm([200, 70]) + 0.45 * self.noise(12) + 0.15 * self.noise(3)
        m = (field > 1.75).astype(F)
        m = ndimage.binary_opening(m > 0.5, iterations=2).astype(F)
        soft = ndimage.gaussian_filter(m, 0.8, mode="wrap")
        tone = 0.5 + 0.25 * self.noise(30) + 0.1 * self.noise(5)
        speck = self.rng.random((self.h, self.w)).astype(F)
        col = (rgb(S[2]) * (1 - tone[..., None]) + rgb(S[3]) * tone[..., None]) * 0.65 + rgb(E[3]) * 0.35
        col = col * (1 + 0.1 * (speck[..., None] - 0.5))
        col[speck > 0.97] = rgb(S[4])          # aggregate
        col[speck < 0.03] = rgb(S[1])
        # Stains on the slab: rust and old oil.
        stain = self.mask(self.noise(14), 1.2, 0.6)
        col = col * (1 - 0.4 * stain[..., None]) + rgb(E[0]) * 0.25 * stain[..., None]
        self.albedo = self.albedo * (1 - soft[..., None]) + col * soft[..., None]
        # Cracks across the slabs, and a chipped, sunken edge.
        _, _, d1, _, d2 = self.worley(80)
        wobble = self.noise(3) * 1.2
        crack = np.clip(1.3 - (d2 - d1 + wobble), 0, 1) * m
        self.height += soft * 2.5 - crack * 2.5
        self.albedo *= (1 - 0.55 * crack)[..., None]
        edge = np.clip(soft * (1 - soft) * 4, 0, 1)
        self.albedo *= (1 - 0.25 * edge)[..., None]
        self.concrete_mask = soft

    def clods(self):
        dx, dy, d, idx, _ = self.worley(40)
        n = idx.max() + 1
        present = self.rng.random(n) < 0.35
        radius = (3 + self.rng.random(n) * 7).astype(F)
        warp = self.noise(2.5) * 1.6
        r = radius[idx]
        inside = present[idx] & (d + warp < r) & (self.concrete_mask < 0.5)
        dome = np.where(inside, np.sqrt(np.clip(1 - ((d + warp) / r) ** 2, 0, 1)) * r * 0.55, 0)
        lumpy = dome * (1 + 0.35 * self.noise(1.5))
        self.height += lumpy
        clod_col = rgb(E[0]) * 0.85 + rgb(E[1]) * 0.15
        a = np.clip(dome / 1.5, 0, 1)[..., None]
        self.albedo = self.albedo * (1 - 0.7 * a) + clod_col * 0.7 * a

    def tracks(self):
        """Pairs of tyre ruts on curving paths that wrap round the texture."""
        paths = [  # (horizontal?, base, amplitude, waves, phase, gauge)
            (True, 0.28 * self.h, 60, 1, 0.3, 26),
            (True, 0.74 * self.h, 90, 2, 2.1, 30),
            (False, 0.36 * self.w, 140, 1, 1.2, 26),
        ]
        rut = np.zeros((self.h, self.w), F)
        berm = np.zeros((self.h, self.w), F)
        tread = np.zeros((self.h, self.w), F)
        fade = 0.6 + 0.4 * np.clip(self.noise(80) * 0.8 + 0.5, 0, 1)
        for horizontal, base, amp, waves, phase, gauge in paths:
            if horizontal:
                along, across, length = self.x, self.y, self.w
            else:
                along, across, length = self.y, self.x, self.h
            centre = base + amp * np.sin(2 * math.pi * waves * along / length + phase)
            slope = amp * 2 * math.pi * waves / length * np.cos(2 * math.pi * waves * along / length + phase)
            span = self.w if not horizontal else self.h
            off = (across - centre + span / 2) % span - span / 2   # wraps across too
            dist = off / np.sqrt(1 + slope * slope)
            for side in (-1, 1):
                d = np.abs(dist - side * gauge / 2)
                r = np.clip(1.4 - d / 3.4, 0, 1)
                rut = np.maximum(rut, r * fade)
                berm = np.maximum(berm, np.clip(1 - np.abs(d - 5.6) / 1.6, 0, 1) * fade)
                # Chevron tread blocks pressed into the rut.
                chev = np.mod(along * 0.5 + np.abs(dist - side * gauge / 2) * 0.7, 2.0) < 0.8
                tread = np.maximum(tread, r * chev * fade)
        keep = 1 - self.concrete_mask
        self.height += (-1.6 * rut + 0.7 * berm - 0.5 * tread) * keep
        self.albedo *= (1 - (0.18 * rut + 0.08 * tread) * keep)[..., None]

    def stains(self):
        # Rust shadows where scrap sat for years: soft blobs.
        rust = self.mask(self.fbm([26, 9]) + 0.5 * self.noise(3), 1.8, 0.5) * (1 - self.sand_mask * 0.5)
        rust = rust * np.clip(0.55 + 0.45 * self.noise(1.2) + 0.3 * self.noise(5), 0, 1)
        rust_col = rgb(RU[0]) * 0.6 + rgb(RU[1]) * 0.4
        self.albedo = self.albedo * (1 - 0.4 * rust[..., None]) + rust_col * 0.4 * rust[..., None]
        self.oil()

    def oil(self):
        """Old oil lying in the dirt. It fills the grain, so it's smoother
        than the soil round it, the sky shines in patches of it, and it has
        thin rainbow bands along its rim. (It used to be plain dark, and read
        as the shadow of something that wasn't there: 2026-12-26.)"""
        field = self.fbm([30, 10])
        oil = self.mask(field, 1.85, 0.35)
        own = np.random.default_rng(1851)      # (its own, so nothing after it moves)
        def ripple(sigma):
            n = ndimage.gaussian_filter(own.standard_normal((self.h, self.w)).astype(F), sigma, mode="wrap")
            return (n - n.mean()) / (n.std() + 1e-9)
        smooth = ndimage.gaussian_filter(self.height, 2.5, mode="wrap")
        self.height = self.height * (1 - 0.75 * oil) + smooth * 0.75 * oil - 0.5 * oil
        self.albedo *= (1 - 0.38 * oil)[..., None]
        # How deep in the slick: 0 at its rim, 1 well inside.
        deep = np.clip((field - 1.85) / 0.9 + 0.1 * ripple(9), 0, 1)
        sky = oil * np.clip(0.2 + 0.17 * ripple((4, 12)), 0.0, 0.6)
        self.albedo = self.albedo * (1 - sky[..., None]) + rgb("#706f74") * 0.85 * sky[..., None]
        for at, wide, colour, strong in ((0.08, 0.05, "#96743c", 0.42), (0.18, 0.05, "#84506a", 0.4),
                                         (0.28, 0.055, "#50628a", 0.36), (0.4, 0.06, "#4c7068", 0.24)):
            band = oil * np.clip(1 - np.abs(deep - at) / wide, 0, 1) * strong * np.clip(0.75 + 0.35 * ripple(6), 0, 1)
            self.albedo = self.albedo * (1 - band[..., None]) + rgb(colour) * band[..., None]
        self.shine += 0.3 * oil

    def gravel(self):
        layers = [  # cell, density, rmin, rmax, height scale
            (8, 0.55, 0.8, 2.0, 0.7),
            (16, 0.4, 1.5, 3.4, 0.65),
            (40, 0.3, 2.5, 5.5, 0.6),
        ]
        stone_cols = np.stack([rgb(c) for c in [S[1], S[2], S[1], S[2], E[2], E[2], E[3], "#8a5a40", "#6f6a66", E[1],
                                               S[3]]])
        density_field = np.clip(0.6 + 0.45 * self.noise(90), 0.15, 1.3) * (1 - 0.6 * self.concrete_mask)
        for cell, density, rmin, rmax, hs in layers:
            dx, dy, d, idx, _ = self.worley(cell)
            n = idx.max() + 1
            present = self.rng.random(n) < density
            radius = (rmin + self.rng.random(n) * (rmax - rmin)).astype(F)
            ang = self.rng.random(n).astype(F) * math.pi
            aspect = (0.55 + 0.45 * self.rng.random(n)).astype(F)
            col = stone_cols[self.rng.integers(0, len(stone_cols), n)] * 0.62 + rgb(E[2]) * 0.38
            col = col * (0.8 + 0.4 * self.rng.random((n, 1))).astype(F)
            c, s = np.cos(ang)[idx], np.sin(ang)[idx]
            u = (dx * c + dy * s)
            v = (-dx * s + dy * c) / aspect[idx]
            e = np.sqrt(u * u + v * v) / radius[idx]
            e = e + 0.12 * self.noise(0.9)
            keep = present[idx] & (density_field > self.rng.random(n).astype(F)[idx])
            inside = keep & (e < 1)
            dome = np.where(inside, np.sqrt(np.clip(1 - e * e, 0, 1)) * radius[idx] * hs, 0).astype(F)
            self.height = self.height + dome + 0.3 * inside
            pebble = col[idx] * (1 + 0.08 * self.rng.standard_normal((self.h, self.w, 1)).astype(F))
            self.albedo = np.where(inside[..., None], pebble, self.albedo)
            self.shine += np.where(inside, 0.06, 0)

    def debris(self):
        r = self.rng.random((self.h, self.w))
        def scatter(p, col, shine=0.0, height=0.3, length=1):
            hits = r < p
            ys, xs = np.nonzero(hits)
            vx = self.rng.integers(-1, 2, len(xs))
            vy = np.where(vx == 0, 1, self.rng.integers(0, 2, len(xs)))
            for k in range(length):
                yy, xx = (ys + vy * k) % self.h, (xs + vx * k) % self.w
                self.albedo[yy, xx] = col * (0.85 + 0.3 * self.rng.random((len(xx), 1))).astype(F)
                self.height[yy, xx] += height
                self.shine[yy, xx] = shine
            return hits
        scatter(0.0014, rgb(RU[0]) * 0.6 + rgb(RU[1]) * 0.4, 0.0, 0.2)  # rust flakes
        r = self.rng.random((self.h, self.w))
        scatter(0.0004, rgb(RU[1]), 0.0, 0.3, 2)              # bigger flakes
        r = self.rng.random((self.h, self.w))
        scatter(0.00012, rgb(S[5]), 1.0, 0.2)                 # glass glints
        r = self.rng.random((self.h, self.w))
        scatter(0.00015, rgb(B[2]), 0.8, 0.2, 2)              # bottle glass
        r = self.rng.random((self.h, self.w))
        scatter(0.0002, rgb(S[2]), 0.5, 0.4, 3)               # wire and nails
        r = self.rng.random((self.h, self.w))
        scatter(0.00015, rgb(E[3]), 0.0, 0.3, 3)              # wood splinters
        r = self.rng.random((self.h, self.w))
        scatter(0.00006, rgb(RD[1]), 0.2, 0.3, 2)             # chips of red paint

    def sprouts(self):
        ys, xs = np.nonzero(self.rng.random((self.h, self.w)) < 0.00016 *
                            (0.5 + self.sand_mask * 0 + (1 - self.concrete_mask)))
        for y, x in zip(ys, xs):
            dry = self.rng.random() < 0.45
            cols = [rgb(E[3]), rgb(E[4]), rgb(Y[0])] if dry else [rgb(O[0]), rgb(O[1]), rgb(O[2]), rgb(O[3])]
            for b in range(self.rng.integers(2, 5)):
                lean = self.rng.integers(-1, 2)
                h = self.rng.integers(2, 5)
                for k in range(h):
                    yy, xx = (y - k) % self.h, (x + (lean * k) // 2 + b - 1) % self.w
                    self.albedo[yy, xx] = cols[min(len(cols) - 1, k * len(cols) // h)]
                    self.height[yy, xx] += 0.8 + k * 0.4

    # --- lighting ---------------------------------------------------------

    def light(self):
        h = self.height
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
        n = np.stack([-gx, -gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        diff = np.clip((n * LIGHT).sum(-1), 0, 1)
        # Cast shadows: march toward the light over the height field.
        shadow = np.ones_like(h)
        lx, ly, lz = LIGHT
        step_h = lz / math.hypot(lx, ly)
        for k in range(1, 14):
            ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
            other = np.roll(np.roll(h, oy, 0), ox, 1)
            block = other - (h + k * step_h * math.hypot(ox, oy) / k)
            shadow = np.minimum(shadow, np.clip(1 - block * 0.9, 0, 1))
        shadow = ndimage.gaussian_filter(shadow, 0.6, mode="wrap")
        # Ambient occlusion: low spots darker than their surroundings.
        ao = np.clip(1 + 0.12 * (h - ndimage.gaussian_filter(h, 3, mode="wrap")), 0.55, 1.15)
        ao *= np.clip(1 + 0.05 * (h - ndimage.gaussian_filter(h, 12, mode="wrap")), 0.7, 1.1)
        spec = self.shine * np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 24 * 90
        lit = self.albedo * (0.55 * ao + 0.62 * diff * shadow)[..., None] + spec[..., None]
        return lit

    def build(self):
        steps = [self.soil, self.sand, self.damp_and_cracks, self.concrete, self.clods, self.tracks,
                 self.stains, self.gravel, self.debris, self.sprouts]
        for step in steps:
            t0 = time.time()
            step()
            print("  %-16s %.1fs" % (step.__name__, time.time() - t0))
        lit = self.light()
        return np.clip(grade(lit), 0, 255).astype(np.uint8)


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
    Image.fromarray(img).save(os.path.join(OUT, "background-1.png"), optimize=True)
    # Previews: a 640x360 view at 2x, and the whole texture tiled 2x2 small.
    Image.fromarray(img[300:660, 600:1240]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_view.png"))
    Image.fromarray(img[500:680, 1400:1720]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_zoom.png"))
    tiled = np.tile(img, (2, 2, 1))
    Image.fromarray(tiled).resize((1280, 720), Image.LANCZOS).save(os.path.join(PREV, "ground_tiled.png"))
    print("ground %dx%d in %.0fs, %d colours" % (w, h, time.time() - t0,
                                                len(np.unique(img.reshape(-1, 3), axis=0))))


if __name__ == "__main__":
    main()
