"""Every noise and every scatter wraps at the texture's edges: the level
repeats it, world aligned, at 1 texel = 1 world pixel.

python3 ground.py [--size WxH] [--seed N]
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

C, S, RU, O, CY = (RAMPS[k] for k in ("concrete", "steel", "rust", "olive", "cyan"))
LIGHT = np.array([-0.55, -0.6, 0.58])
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
        self.shine = np.zeros((h, w), F)

    def noise(self, sigma):
        n = ndimage.gaussian_filter(self.rng.standard_normal((self.h, self.w)).astype(F), sigma, mode="wrap")
        return (n - n.mean()) / (n.std() + 1e-9)

    def fbm(self, sigmas, weights=None):
        weights = weights or [0.5 ** i for i in range(len(sigmas))]
        total = sum(wt * self.noise(s) for s, wt in zip(sigmas, weights))
        return total / math.sqrt(sum(wt * wt for wt in weights))

    def mask(self, field, threshold, soft):
        return np.clip((field - threshold) / soft + 0.5, 0, 1)

    def blend(self, m, col, k=1.0):
        m = (m * k)[..., None]
        self.albedo = self.albedo * (1 - m) + col * m

    def at(self, y0, x0, hh, ww):
        return np.ix_((np.arange(hh) + y0) % self.h, (np.arange(ww) + x0) % self.w)

    def slabs(self):
        """Row heights and joint positions sum to the texture size, so the
        joints line up across the seams."""
        rng = self.rng
        rows = []
        while True:
            hs = rng.integers(105, 165, 11)
            if abs(hs.sum() - self.h) < 60:
                break
        hs = np.round(hs * self.h / hs.sum()).astype(int)
        hs[-1] += self.h - hs.sum()
        y = int(rng.integers(0, 40))
        slab_id = np.zeros((self.h, self.w), np.int32)
        row_of = np.zeros(self.h, np.int32)
        dist_top = np.zeros(self.h, F)
        row_tops = []
        for r, hh in enumerate(hs):
            ys = (np.arange(hh) + y) % self.h
            row_of[ys] = r
            dist_top[ys] = np.arange(hh)
            row_tops.append((y, hh))
            y += hh
        joints = []
        for r, (y0, hh) in enumerate(row_tops):
            xs, x = [], int(rng.integers(0, 300))
            start = x
            while x < start + self.w - 70:
                xs.append(x % self.w)
                x += int(rng.choice([rng.integers(45, 120), rng.integers(120, 260), rng.integers(220, 380)],
                                    p=[0.35, 0.45, 0.2]))
            joints.append(sorted(xs))
        self.rows, self.joints, self.row_of = row_tops, joints, row_of
        self.dist_top = np.repeat(dist_top[:, None], self.w, 1)
        dj = np.full((self.h, self.w), 1e4, F)
        wavy_list = []
        n_id = 0
        for r, (y0, hh) in enumerate(row_tops):
            ys = (np.arange(hh) + y0) % self.h
            xs = np.array(joints[r])
            xx = np.arange(self.w, dtype=F)
            # They're left out here and drawn bent below.
            wavy = np.array([rng.random() < 0.35 for _ in xs])
            for jx in xs[wavy]:
                wavy_list.append((r, jx))
            sx = xs[~wavy] if (~wavy).any() else xs[:1]
            d = np.abs(((xx[None, :] - sx[:, None] + self.w / 2) % self.w) - self.w / 2)
            band = d.min(0)
            left = (np.searchsorted(xs, np.arange(self.w), side="right") - 1) % len(xs)
            slab_id[ys] = (left + n_id)[None, :]
            n_id += len(xs)
            dj[ys] = np.minimum(np.minimum(dist_top[ys][:, None], hh - dist_top[ys][:, None]), band[None, :])
        self.slab_id = slab_id
        self.n_slabs = n_id
        wob = 2.5 * self.noise((14, 3)) + 1.2 * self.noise((4, 1.5))
        straight = np.ones((self.h, self.w), bool)
        for r, jx in wavy_list:
            y0, hh = row_tops[r]
            ys = (np.arange(hh) + y0) % self.h
            xs = (np.arange(-9, 10) + jx) % self.w
            straight[np.ix_(ys, xs)] = False
        xw = self.x + np.where(straight, 0, wob)
        for r, jx in wavy_list:
            y0, hh = row_tops[r]
            ys = (np.arange(hh) + y0) % self.h
            xs = (np.arange(-9, 10) + jx) % self.w
            box = np.ix_(ys, xs)
            dx = np.abs(((xw[box] - jx + self.w / 2) % self.w) - self.w / 2)
            dj[box] = np.minimum(dj[box], dx)
        self.joint_dist = dj
        self.wavy = ~straight
        tone = rng.normal(0, 0.055, n_id + 1).astype(F)
        warm = rng.normal(0, 0.5, n_id + 1).astype(F)
        self.slab_tone = tone[slab_id]
        self.slab_warm = warm[slab_id]
        width = np.where(self.wavy, 0.75, 1.0) + 0.25 * self.noise(6)
        groove = np.clip(1.2 - dj / np.maximum(width, 0.4), 0, 1)
        chips = self.mask(self.noise(2.0) + 0.8 * self.noise(7), 1.7, 0.5) * np.clip(1 - (dj - 1) / 3.0, 0, 1) * np.where(self.wavy, 0.4, 1.0)
        self.groove, self.chips = groove, chips
        self.height -= 2.2 * groove + 1.0 * chips

    def concrete(self):
        big = self.fbm([120, 50])
        mid = self.fbm([40, 14])
        fine = self.noise(1.0)
        grain = self.rng.standard_normal((self.h, self.w)).astype(F)
        t = np.clip(0.52 + 0.16 * big + 0.08 * mid + self.slab_tone, 0, 1)[..., None]
        base = rgb(C[1]) * (1 - t) + rgb(C[3]) * t
        warm = (self.slab_warm * 0.5 + 0.25 * self.noise(120))[..., None]
        base = base + warm * np.array([3.0, 1.0, -3.0], F)
        base = base * (1 + 0.03 * fine[..., None] + 0.035 * grain[..., None])
        base += self.rng.standard_normal((self.h, self.w, 3)).astype(F) * 1.6
        self.albedo[:] = base
        self.height += 0.35 * mid + 0.08 * fine + 0.05 * grain
        u = self.rng.random((self.h, self.w))
        pores = (u < 0.003).astype(F) * np.where(self.rng.random((self.h, self.w)) < 0.7, 1.0, 0.5).astype(F)
        pores = np.maximum(pores, ndimage.maximum_filter(u < 0.0005, 2, mode="wrap").astype(F))
        self.albedo *= (1 - 0.35 * pores)[..., None]
        self.height -= 1.3 * pores
        u2 = self.rng.random((self.h, self.w))
        stones = ndimage.grey_dilation((u2 < 0.0016).astype(F), size=(2, 2), mode="wrap")
        tint = np.where(self.rng.random((self.h, self.w)) < 0.5, 1.12, 0.84).astype(F)
        tint = ndimage.maximum_filter(tint * (u2 < 0.0016), 2, mode="wrap")
        tint = np.where(stones > 0, np.maximum(tint, 0.84), 1)
        self.albedo *= tint[..., None]
        self.height += 0.6 * stones
        bloom = self.mask(self.fbm([60, 25]) + 0.4 * big, 1.0, 1.2) * 0.12
        self.albedo *= (1 - bloom)[..., None]
        arcs = np.sin((self.x + 0.6 * self.y + 40 * self.noise(50)) / 9.0)
        trowel = np.clip(arcs - 0.85, 0, 1) * 6 * self.mask(self.noise(45), 0.8, 1.0)
        self.albedo *= (1 + 0.035 * trowel)[..., None]
        rng = self.rng
        for _ in range(int(self.w * self.h / 260000)):
            ph, pw = int(rng.integers(14, 46)), int(rng.integers(18, 70))
            py, px = int(rng.integers(self.h)), int(rng.integers(self.w))
            yy, xx = np.mgrid[0:ph, 0:pw].astype(F)
            wob = rng.normal(0, 0.8, (ph, pw)).astype(F)
            edge = np.minimum(np.minimum(yy, ph - 1 - yy), np.minimum(xx, pw - 1 - xx)) + ndimage.gaussian_filter(wob, 2) * 3
            inside = np.clip(edge, 0, 1)
            line = np.clip(1 - np.abs(edge - 0.5), 0, 1)
            box = self.at(py, px, ph, pw)
            k = rng.choice([0.9, 1.08])
            self.albedo[box] *= (1 + (k - 1) * inside)[..., None]
            self.albedo[box] *= (1 - 0.18 * line)[..., None]
            self.height[box] -= 0.3 * line
        self.albedo *= (1 - 0.42 * self.groove)[..., None]
        self.albedo *= (1 - 0.16 * self.chips)[..., None]
        self.regions = dict(big=big, mid=mid)

    def grime(self):
        cloud = self.mask(self.fbm([70, 30, 12]) - 0.3 * self.regions["big"], 0.6, 1.4)
        self.blend(cloud, rgb(C[0]) * 0.9 + rgb(O[0]) * 0.1, 0.4)
        bright = self.mask(self.fbm([60, 25]) + 0.3 * self.regions["big"], 1.0, 1.2)
        self.blend(bright, rgb(C[3]), 0.16)
        cool = self.fbm([80, 30])
        self.albedo += (np.clip(cool, 0, None) * 1.8)[..., None] * np.array([-1.0, 0.6, 1.0], F)
        self.albedo += (np.clip(-cool, 0, None) * 1.6)[..., None] * np.array([1.0, 0.3, -1.0], F)
        streak = self.noise((28, 1.6)) * 0.7 + self.noise((70, 3.5)) * 0.55
        run = 25 + 150 * np.clip(self.noise((1, 2.5)) * 0.35 + 0.55, 0, 1)
        reach = np.clip(1 - self.dist_top / run, 0, 1) ** 1.3
        along = np.clip(0.65 + 0.35 * self.noise((7, 1.2)), 0, 1)
        start = self.mask(self.noise((1, 30)), 0.2, 1.2)
        drip = np.clip(streak - 0.1, 0, 1) * 2.4 * reach * along * (0.4 + 0.6 * start)
        drip = np.clip(drip, 0, 1)
        self.blend(drip, rgb(C[0]) * 0.7 + rgb(O[1]) * 0.3, 0.6)
        lime = np.clip(self.noise((20, 1.0)) - 1.7, 0, 1) * reach * along * 1.4
        self.blend(np.clip(lime, 0, 1), rgb(C[3]) * 1.05, 0.35)
        tide = np.exp(-np.abs(self.joint_dist - 4 - 2 * self.noise(9)) / 1.2) * self.mask(self.noise(30), 0.9, 0.8)
        self.blend(tide, rgb(C[0]), 0.18)
        sx = self.noise((2.2, 60))
        smear = (np.abs(sx) < 0.06) * self.mask(self.noise((40, 160)), 1.8, 0.5)
        self.blend(smear.astype(F), rgb(O[0]) * 0.5 + rgb(C[0]) * 0.5, 0.22)
        scuff = np.clip(self.noise((1.0, 7)) - 2.6, 0, 1) * self.mask(self.noise(60), 1.2, 0.6)
        self.blend(np.clip(scuff * 1.5, 0, 1), rgb(C[3]), 0.25)
        self.dust = np.clip(self.noise(3) * 0.5 + 0.5, 0, 1)

    def cracks(self):
        rng = self.rng
        mask = np.zeros((self.h, self.w), F)
        n = int(self.w * self.h / 40000)
        for _ in range(n):
            r = rng.integers(len(self.rows))
            y0, hh = self.rows[r]
            if rng.random() < 0.5:
                x = float(rng.integers(self.w))
                y = float(y0 if rng.random() < 0.5 else y0 + hh - 1)
                ang = math.pi / 2 if y == y0 else -math.pi / 2
            else:
                x = float(rng.choice(self.joints[r]))
                y = float(y0 + rng.integers(10, hh - 10))
                ang = 0.0 if rng.random() < 0.5 else math.pi
            ang += rng.normal(0, 0.5)
            length = int(rng.integers(12, 90))
            walkers = [(x, y, ang, length)]
            while walkers:
                x, y, ang, length = walkers.pop()
                for _ in range(length):
                    ang += rng.normal(0, 0.28)
                    x += math.cos(ang)
                    y += math.sin(ang)
                    xi, yi = int(round(x)) % self.w, int(round(y)) % self.h
                    mask[yi, xi] = max(mask[yi, xi], 1.0 if rng.random() < 0.85 else 0.5)
                    if rng.random() < 0.012 and length > 20:
                        walkers.append((x, y, ang + rng.choice([-0.8, 0.8]), length // 3))
        self.albedo *= (1 - 0.3 * mask)[..., None]
        soft = ndimage.gaussian_filter(mask, 0.8, mode="wrap")
        self.albedo *= (1 - 0.1 * soft)[..., None]
        self.height -= 0.9 * mask + 0.3 * soft

    def metal(self):
        rng = self.rng
        bolt_h = np.zeros((self.h, self.w), F)
        bolt_m = np.zeros((self.h, self.w), F)
        rust = np.zeros((self.h, self.w), F)
        holes = np.zeros((self.h, self.w), F)
        yy, xx = np.mgrid[-5:6, -5:6].astype(F)
        rr = np.hypot(yy, xx)
        cap = np.clip(3.9 - rr, 0, 1)
        dome = np.sqrt(np.clip(2.4 ** 2 - rr ** 2, 0, None)) * 1.2 + 0.7 * cap
        for r, (y0, hh) in enumerate(self.rows):
            js = self.joints[r]
            line = y0 + int(hh * rng.uniform(0.35, 0.55))
            for k, jx in enumerate(js):
                nxt = js[(k + 1) % len(js)]
                width = (nxt - jx) % self.w
                if width < 70 or rng.random() < 0.15:
                    continue
                for bx in (jx + width * rng.uniform(0.15, 0.4), jx + width * rng.uniform(0.6, 0.85)):
                    if rng.random() < 0.2:
                        continue
                    by = line + int(rng.integers(-3, 4))
                    box = self.at(by - 5, int(bx) - 5, 11, 11)
                    if rng.random() < 0.25:
                        holes[box] = np.maximum(holes[box], np.clip(1.6 - rr, 0, 1))
                        continue
                    bolt_h[box] = np.maximum(bolt_h[box], dome * 1.4)
                    bolt_m[box] = np.maximum(bolt_m[box], cap)
                    if rng.random() < 0.55:
                        ln = int(rng.integers(10, 45))
                        ys = np.arange(ln)
                        wid = 1.2 + rng.random() * 1.5
                        xs = np.arange(-4, 5)
                        fade = (1 - ys / ln) ** 1.4
                        stain = np.exp(-(xs[None, :] / wid) ** 2) * fade[:, None]
                        b2 = self.at(by + 3, int(bx) - 4, ln, 9)
                        rust[b2] = np.maximum(rust[b2], stain)
            for _ in range(int(rng.integers(0, 3))):
                cx, cy = int(rng.integers(self.w)), y0 + int(hh * rng.uniform(0.5, 0.9))
                sz = int(rng.integers(8, 20))
                g = rng.random((sz, sz)) < 0.18
                g = ndimage.gaussian_filter(g.astype(F), 0.6) * 1.6
                box = self.at(cy, cx, sz, sz)
                rust[box] = np.maximum(rust[box], np.clip(g, 0, 1) * 0.7)
        rust = np.clip(rust * (0.7 + 0.5 * self.noise(2)), 0, 1)
        self.blend(rust, rgb(RU[1]) * 0.7 + rgb(RU[2]) * 0.3, 0.55)
        self.albedo *= (1 - 0.55 * holes)[..., None]
        self.height -= 1.0 * holes
        ring = np.clip(ndimage.maximum_filter(bolt_m, 3) - bolt_m, 0, 1)
        steel = rgb(S[1]) * 0.3 + rgb(C[2]) * 0.7
        self.blend(bolt_m, steel)
        self.albedo *= (1 - 0.4 * ring)[..., None]
        self.height += bolt_h
        self.shine += bolt_m * 0.6
        plates = np.zeros((self.h, self.w), F)
        p_h = np.zeros((self.h, self.w), F)
        n_plates = int(self.w * self.h / 90000)
        for _ in range(n_plates):
            r = int(rng.integers(len(self.rows)))
            y0, hh = self.rows[r]
            kind = rng.choice(["h", "v", "sq"], p=[0.45, 0.4, 0.15])
            if kind == "h":
                pw, ph = int(rng.integers(28, 60)), int(rng.integers(4, 7))
                px, py = int(rng.integers(self.w)), y0 - ph // 2 + (0 if rng.random() < 0.7 else hh)
            elif kind == "v":
                pw, ph = int(rng.integers(4, 7)), int(rng.integers(22, 48))
                px = int(rng.choice(self.joints[r])) + int(rng.choice([-1, 1]) * rng.integers(8, 20))
                py = y0 + int(rng.integers(20, max(21, hh - ph - 10)))
            else:
                pw = ph = int(rng.integers(12, 20))
                px, py = int(rng.integers(self.w)), y0 + int(rng.integers(15, max(16, hh - ph - 15)))
            yy, xx = np.mgrid[0:ph, 0:pw].astype(F)
            edge = np.minimum(np.minimum(yy, ph - 1 - yy), np.minimum(xx, pw - 1 - xx))
            bevel = np.clip(edge / 1.5, 0, 1)
            box = self.at(py, px, ph, pw)
            plates[box] = 1.0
            p_h[box] = np.maximum(p_h[box], 0.6 + 0.9 * bevel)
        ring = np.clip(ndimage.maximum_filter(plates, 3, mode="wrap") - plates, 0, 1)
        brushed = 1 + 0.06 * self.noise((0.6, 6)) + 0.04 * self.rng.standard_normal((self.h, self.w)).astype(F)
        pcol = (rgb(S[1]) * 0.35 + rgb(C[2]) * 0.65) * brushed[..., None]
        prust = self.mask(self.noise(3) + 1.2 * ring, 1.4, 0.8) * plates
        pcol = pcol * (1 - prust[..., None] * 0.4) + rgb(RU[0]) * prust[..., None] * 0.4
        self.albedo = self.albedo * (1 - plates[..., None]) + pcol * plates[..., None]
        self.albedo *= (1 - 0.5 * ring)[..., None]
        self.height = np.where(plates > 0, self.height * 0.2 + p_h, self.height - 0.8 * ring)
        self.shine += plates * 0.5 * (1 - prust)

    def channels(self):
        rng = self.rng
        picks = rng.choice(len(self.rows), size=2, replace=False)
        self.channel_rows = [self.rows[r][0] for r in picks]
        for r in picks:
            y0, _ = self.rows[r]
            ch = int(rng.integers(8, 11))
            top = y0 - ch // 2
            ys = (np.arange(ch) + top) % self.h
            v = np.arange(ch, dtype=F)
            edge = np.minimum(v, ch - 1 - v)
            prof = np.where(edge < 1.5, 1.4, np.where(np.abs(v - (ch - 1) / 2) < 1.2, -0.8, 0.9)).astype(F)
            tone = np.where(np.abs(v - (ch - 1) / 2) < 1.2, 0.35, np.where(edge < 1.5, 1.08, 0.92)).astype(F)
            brushed = 1 + 0.05 * self.noise((0.5, 12))[ys] + 0.035 * rng.standard_normal((ch, self.w)).astype(F)
            col = (rgb(S[1]) * 0.45 + rgb(C[2]) * 0.55) * (tone[:, None] * brushed)[..., None]
            rust = self.mask(self.noise((2, 8))[ys] + 0.8 * self.noise((1, 60))[ys] + 0.5 * (edge[:, None] < 1.5), 1.3, 0.8)
            col = col * (1 - 0.45 * rust[..., None]) + rgb(RU[1]) * 0.45 * rust[..., None]
            self.albedo[ys] = col
            self.height[ys] = self.height[ys] * 0.1 + prof[:, None]
            self.shine[ys] = 0.5 * (1 - rust)
            x = int(rng.integers(0, 200))
            while x < self.w + int(rng.integers(0, 200)):
                xs = (np.arange(2) + x) % self.w
                self.albedo[np.ix_(ys, xs)] *= 0.45
                self.height[np.ix_(ys, xs)] -= 0.8
                for bx in (x + 12, x + 100):
                    for by in (top + 1, top + ch - 2):
                        b = self.at(by - 1, bx - 1, 3, 3)
                        self.height[b] += np.array([[0.3, 0.6, 0.3], [0.6, 1.0, 0.6], [0.3, 0.6, 0.3]], F)
                x += int(rng.integers(180, 260))
            for yy in ((top - 1) % self.h, (top + ch) % self.h):
                self.albedo[yy] *= 0.55
                self.height[yy] -= 1.2

    def oil(self):
        field = self.fbm([30, 10]) + 0.4 * self.noise(4)
        spots = self.mask(self.noise(70), 2.1, 0.3)
        m = self.mask(field, 0.9, 0.5) * spots
        col = rgb(O[0]) * 0.6 + rgb(C[0]) * 0.4
        self.blend(m, col * 0.8, 0.4)
        self.shine += m * 0.5
        rim = np.clip(ndimage.gaussian_filter(m, 2, mode="wrap") - m, 0, 1) * 2
        self.albedo *= (1 - 0.15 * rim)[..., None]
        drops = self.mask(self.noise(5) + 0.6 * self.noise(1.5), 2.6, 0.3) * self.mask(self.noise(90), 1.6, 0.4)
        self.blend(drops, rgb(CY[0]) * 0.5 + rgb(C[1]) * 0.5, 0.45)
        self.shine += drops * 0.6

    def light(self):
        h = self.height
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
        n = np.stack([-gx, -gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        diff = np.clip((n * LIGHT).sum(-1), 0, 1)
        shadow = np.ones_like(h)
        lx, ly, lz = LIGHT
        step_h = lz / math.hypot(lx, ly)
        for k in range(1, 14):
            ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
            other = np.roll(np.roll(h, oy, 0), ox, 1)
            block = other - (h + k * step_h * math.hypot(ox, oy) / k)
            shadow = np.minimum(shadow, np.clip(1 - block * 0.9, 0, 1))
        shadow = ndimage.gaussian_filter(shadow, 0.6, mode="wrap")
        ao = np.clip(1 + 0.12 * (h - ndimage.gaussian_filter(h, 3, mode="wrap")), 0.55, 1.15)
        ao *= np.clip(1 + 0.05 * (h - ndimage.gaussian_filter(h, 12, mode="wrap")), 0.7, 1.1)
        spec = self.shine * np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 24 * 90
        pool = 1 + 0.06 * self.fbm([200, 110])
        lit = self.albedo * ((0.55 * ao + 0.62 * diff * shadow) * pool)[..., None] + spec[..., None]
        return lit

    def build(self):
        steps = [self.slabs, self.concrete, self.grime, self.cracks, self.metal, self.channels, self.oil]
        for step in steps:
            t0 = time.time()
            step()
            print("  %-16s %.1fs" % (step.__name__, time.time() - t0))
        lit = self.light()
        return np.clip(np.round(grade(lit)), 0, 255).astype(np.uint8)


def main():
    w, h, seed = 2560, 1440, 11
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
    Image.fromarray(img[300:660, 600:1240]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_view.png"))
    Image.fromarray(img[500:680, 1400:1720]).resize((1280, 720), Image.NEAREST).save(os.path.join(PREV, "ground_zoom.png"))
    tiled = np.tile(img, (2, 2, 1))
    Image.fromarray(tiled).resize((1280, 720), Image.LANCZOS).save(os.path.join(PREV, "ground_tiled.png"))
    Image.fromarray(tiled[h - 180:h + 180, w - 320:w + 320]).resize((1280, 720), Image.NEAREST).save(
        os.path.join(PREV, "ground_seam.png"))
    print("ground %dx%d in %.0fs, %d colours" % (w, h, time.time() - t0,
                                                len(np.unique(img.reshape(-1, 3), axis=0))))


if __name__ == "__main__":
    main()
