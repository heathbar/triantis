"""High-detail floor decals for the robot act (scripts/braid/braid_decal.gd).

Same approach as the other acts' decals_hd.py (a Canvas, see-through INK
shadows, pixr for the 3D bits), on a concrete floor. No outlines: they're
painted onto the ground. Shadows and stains are see-through, so they darken
whichever ground tone is under them; then the act's grade. Each keeps its
junkyard variant's role (the strips' decal nodes pick by variant; 1, 2 and
5 were placed preferring the foot of walls):

  decal-1  cables: a bundle of loose cables snaking along the floor, one
           ending in a plug (junkyard: weeds)
  decal-2  coolant leak: a teal-green puddle with drips, wet and glossy,
           a dark damp ring round it (junkyard: flowers, the colour accent)
  decal-3  oil stain: a flat, dark, see-through stain with a faint sheen and
           a track smear through it (junkyard: oil stain)
  decal-4  scrap bits: nuts, washers, a bolt, a spring and a shard of
           circuit board (rendered in 3D with real cast shadows)
  decal-5  cracked concrete: a spalled crack with chips, grit, dust and
           rust flakes (junkyard: dry grass)

python3 decals_hd.py  -> out/environment/decal-*.png, previews/hd_decals.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from pixr import Material, Scene, Shape, sd_cyl, sd_ring, sd_box, sd_capsule, sd_torus, rot, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade_image, to_oklab, from_oklab

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
C, S, HZ, RU, RD, G, CY, O = (RAMPS[k] for k in ("concrete", "steel", "hazard", "rust", "red", "green", "cyan", "olive"))
SH = SHADOW


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    def px(self, x, y, color, alpha=1.0, over=True):
        x, y = int(round(x)), int(round(y))
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        if not over and self.a[y, x, 3] > 0:
            return
        self.a[y, x, :3] = hex_rgb(color) if isinstance(color, str) else np.clip(np.round(color), 0, 255)
        self.a[y, x, 3] = int(round(alpha * 255))

    def shade(self, x, y, alpha):
        """A see-through shadow pixel (only on empty ground or other shadow)."""
        x, y = int(round(x)), int(round(y))
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        cur = self.a[y, x]
        if cur[3] == 0 or (tuple(cur[:3]) == hex_rgb(INK) and cur[3] < 255):
            self.a[y, x, :3] = hex_rgb(INK)
            self.a[y, x, 3] = max(cur[3], int(round(alpha * 255)))

    def save(self, name, **grade_kw):
        """A little per-pixel variation on the opaque pixels (so they sit in
        the full-colour ground), the grade (grade_kw: its strengths), save."""
        rng = np.random.default_rng(len(name) * 31 + ord(name[-1]))
        solid = self.a[..., 3] == 255
        jitter = 1 + 0.06 * rng.standard_normal(solid.shape)
        rgb = self.a[..., :3].astype(float)
        rgb[solid] *= jitter[solid][:, None]
        self.a[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        self.a = grade_image(self.a, **grade_kw)
        os.makedirs(OUT, exist_ok=True)
        pixr.save(self.a, os.path.join(OUT, name + ".png"))
        return self.a


def mix(ramp, t, tint=(1.0, 1.0, 1.0)):
    """A colour `t` (0-1) along `ramp`, blended smoothly in OKLab, tinted."""
    lab = to_oklab(np.array([hex_rgb(c) for c in ramp], float))
    f = np.clip(t, 0, 1) * (len(ramp) - 1)
    i = int(min(np.floor(f), len(ramp) - 2))
    col = from_oklab((lab[i] * (1 - (f - i)) + lab[i + 1] * (f - i))[None])[0]
    return np.clip(col * np.array(tint), 0, 255)


def field(w, h, sigma, seed):
    rng = np.random.default_rng(seed)
    n = ndimage.gaussian_filter(rng.standard_normal((h, w)), sigma)
    return (n - n.mean()) / (n.std() + 1e-9)


def stain(c, mask, color, alpha):
    """A see-through coloured stain where `mask` (0-1) is set, on empty
    pixels only (keeps what's already drawn)."""
    for y, x in zip(*np.nonzero(mask > 0.02)):
        if c.a[y, x, 3] == 0:
            c.a[y, x, :3] = hex_rgb(color) if isinstance(color, str) else np.clip(color, 0, 255)
            c.a[y, x, 3] = int(np.clip(mask[y, x] * alpha * 255, 0, 255))


# --- decals --------------------------------------------------------------------

def decal_cables():
    """Loose cables: four of them in a loose bundle, each a 1-2 px round
    cable (dark under-edge, a lit top edge, a specular glint), crossing
    over each other; a plug on one end; soft shadows to the bottom right."""
    rng = np.random.default_rng(11)
    w, h = 48, 28
    c = Canvas(w, h)
    cols = [["#141418", "#26262e", "#4a4a56"], [RD[0], RD[1], "#e87070"],
            ["#5a4a14", HZ[0], HZ[1]], [S[0], S[1], S[2]]]
    paths = []
    for k in range(4):
        pts = []
        ph = rng.uniform(0, 6.3)
        amp = rng.uniform(3, 6)
        for i in range(140):
            t = i / 139
            x = 3 + (w - 8) * t
            y = 14 + (k - 1.5) * 1.6 + amp * math.sin(t * 5.2 + ph) * (0.5 + 0.5 * t) + 2.5 * math.sin(t * 11 + k)
            pts.append((x, y))
        paths.append(pts)
    # Shadows first (offset bottom right), then cables back to front.
    for pts in paths:
        for x, y in pts:
            c.shade(x + 1, y + 1.5, 0.35)
            c.shade(x + 2, y + 2, 0.18)
    for k in np.argsort(rng.random(4)):
        ramp = cols[k]
        last = None
        for i, (x, y) in enumerate(paths[k]):
            p = (int(round(x)), int(round(y)))
            if p == last:
                continue
            last = p
            nx = paths[k][min(i + 1, len(paths[k]) - 1)][0] - x
            ny = paths[k][min(i + 1, len(paths[k]) - 1)][1] - y
            # The lit side faces up-left.
            c.px(p[0], p[1], mix(ramp, 0.85 if ny > 0.3 else 0.6))
            c.px(p[0], p[1] + 1, mix(ramp, 0.2))
            if rng.random() < 0.06:
                c.px(p[0], p[1], mix(ramp, 1.0) * 1.15)
    # A plug on the grey cable's end: a small box with two prongs.
    x0, y0 = int(paths[3][-1][0]) - 1, int(paths[3][-1][1]) - 2
    for yy in range(5):
        for xx in range(4):
            c.shade(x0 + xx + 1, y0 + yy + 1, 0.4)
            c.px(x0 + xx, y0 + yy, mix(["#18181c", "#303038", "#5a5a66"], 0.8 - 0.12 * xx - 0.08 * yy))
    for yy in (1, 3):
        c.px(x0 + 4, y0 + yy, S[3])
    return c.save("decal-1")


def decal_coolant():
    """A coolant leak: a glossy teal-green puddle with a couple of drips
    off it, a darker damp ring where it soaked into the concrete, and a
    bright glint (a reflected tube light)."""
    w, h = 44, 28
    c = Canvas(w, h)
    f = field(w, h, 2.2, 21) + 0.6 * field(w, h, 0.9, 22)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d = ((x - 21) / 15) ** 2 + ((y - 13) / 8.5) ** 2
    for cx, cy, rx, ry in ((34, 20, 4, 2.5), (9, 19, 3, 2)):
        d = np.minimum(d, ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
    pool = d + 0.25 * f < 1.0
    damp = (d + 0.35 * f < 1.45) & ~pool
    # The pool: see-through (the concrete shows), deeper and greener in the
    # middle, a soft lighter meniscus only on the edges facing the light.
    depth = np.clip(1 - d, 0, 1)
    for yy, xx in zip(*np.nonzero(pool)):
        t = 0.3 + 0.4 * depth[yy, xx] - 0.1 * (yy - 13) / 8
        col = mix([CY[0], "#2a7a6e", "#4aa894"], t)
        c.px(xx, yy, col * 0.9, alpha=0.5 + 0.3 * depth[yy, xx])
    pad = np.pad(pool, 1)
    lit = pool & ~pad[:-2, 1:-1] & (x < 26)
    for yy, xx in zip(*np.nonzero(lit)):
        c.px(xx, yy, mix([CY[1], CY[2]], 0.4), alpha=0.6)
    # A reflected tube light: a short bright streak.
    for k in range(5):
        c.px(15 + k, 9 + k // 3, "#c8f4ea", alpha=0.85)
    stain(c, damp.astype(float), INK, 0.3)
    return c.save("decal-2", chroma_knee=0.14)


def decal_oil():
    """A flat, see-through oil stain: dark at the heart, soaking out ragged,
    a faint violet-green sheen in one part, and a track smear through it."""
    w, h = 48, 30
    c = Canvas(w, h)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    f = field(w, h, 2.5, 31) + 0.5 * field(w, h, 1.0, 32)
    d = ((x - 23) / 18) ** 2 + ((y - 15) / 10) ** 2
    m = np.clip((1.0 - d - 0.3 * f) * 1.6, 0, 1)
    smear = np.exp(-((y - 0.25 * x - 9) / 2.2) ** 2) * (np.abs(x - 26) < 20) * 0.5
    m = np.clip(m + smear * (field(w, h, (0.6, 3), 33) > -0.3), 0, 1)
    sheen = (field(w, h, 2.0, 34) > 1.0) & (m > 0.6)
    for yy, xx in zip(*np.nonzero(m > 0.03)):
        if sheen[yy, xx]:
            k = (xx + yy) % 3
            col = ["#4a3a5a", "#3a4a3a", "#4a4a2e"][k]
            c.px(xx, yy, col, alpha=0.75 * m[yy, xx])
        else:
            c.px(xx, yy, mix(["#101014", "#1e1c18", O[0]], 0.3 * (1 - m[yy, xx])), alpha=0.68 * m[yy, xx])
    return c.save("decal-3")


def decal_scrap():
    """Scrap bits, 3D: two hex nuts, two washers, a bolt, a coil spring and a
    shard of green circuit board, with real cast shadows."""
    mats = {
        "steel": Material([SH, S[0], S[1], S[2], S[3]], albedo=0.95, ks=0.7, shin=30, dither=0.1),
        "zinc": Material([SH, "#4a4e56", "#7a808a", "#b4bac2", "#dde2e8"], albedo=0.95, ks=0.8, shin=34, dither=0.1),
        "brass": Material([SH, HZ[0], "#b08a3a", "#d8b868"], albedo=0.95, ks=0.6, shin=26, dither=0.1),
        "rust": Material([SH, RU[0], RU[1], RU[2]], albedo=0.9, ks=0.1, shin=10, dither=0.2),
        "pcb": Material([SH, G[0], "#2e6a3a", "#4e9a5a"], albedo=0.9, ks=0.4, shin=20, dither=0.1),
    }
    sc = Scene(mats)

    def hexnut(p, r=2.4, hh=1.0):
        """A nut: a short cylinder (6 flats cut in) with a hole."""
        ang = np.arctan2(p[:, 2], p[:, 0])
        flats = np.hypot(p[:, 0], p[:, 2]) * np.cos(np.mod(ang + np.pi / 6, np.pi / 3) - np.pi / 6) - r
        outer = np.maximum(flats, np.abs(p[:, 1]) - hh)
        hole = np.hypot(p[:, 0], p[:, 2]) - r * 0.45
        return np.maximum(outer, -hole)

    def _old_hexnut(p, r=2.4, hh=1.0):
        q = np.abs(p)
        k = np.array([-0.8660254, 0.5])
        xz = np.stack([q[:, 0], q[:, 2]], -1)
        dot = np.minimum(xz @ k, 0)[:, None]
        xz = xz - 2 * dot * k
        dx = np.hypot(xz[:, 0] - np.clip(xz[:, 0], -r * 0.577, r * 0.577), xz[:, 1] - r) * np.sign(xz[:, 1] - r)
        outer = np.maximum(dx, q[:, 1] - hh)
        hole = np.hypot(p[:, 0], p[:, 2]) - r * 0.45
        return np.maximum(outer, -hole)

    def spring(p):
        ang = np.arctan2(p[:, 1], p[:, 2])
        x = p[:, 0] - ang / (2 * np.pi) * 1.6
        x = np.mod(x + 0.8, 1.6) - 0.8
        ring = np.hypot(np.hypot(p[:, 1], p[:, 2]) - 1.4, x) - 0.45
        return np.maximum(ring, np.abs(p[:, 0]) - 4.5)

    items = [
        Shape(lambda p: hexnut(p, 2.2, 0.9), "zinc", at=(-10, 0.9, -2.5), R=rot(yaw=15), obj=1),
        Shape(lambda p: hexnut(p, 1.8, 0.8), "rust", at=(6, 0.8, 5), R=rot(yaw=40), obj=2),
        Shape(lambda p: sd_ring(p, 0.8, 2.0, 0.3), "steel", at=(-4, 0.3, 5), obj=3),
        Shape(lambda p: sd_ring(p, 0.7, 1.7, 0.3), "brass", at=(11, 0.3, -4.5), obj=4),
        Shape(lambda p: np.minimum(sd_capsule(p, np.array([-3.5, 0, 0]), np.array([4.0, 0, 0]), 0.8),
                                   hexnut(p - np.array([-4.5, 0, 0]), 1.6, 0.9)),
              "steel", at=(0, 0.9, -4), R=rot(yaw=-20), obj=5),
        Shape(lambda p: sd_box(p, np.array([2.8, 0.3, 2.0]), 0.2), "pcb", at=(12.5, 0.3, 4), R=rot(yaw=25), obj=7,
              paint=lambda pl, pw, n: (np.where((np.abs(np.mod(pl[:, 0], 1.4) - 0.7) < 0.18) & (pl[:, 1] > 0.15),
                                                "brass", "pcb").astype(object), None)),
    ]
    for s in items:
        sc.add(s)
    buf = sc.render(46, 28, center=(1.0, 0.0), ground=True, zoom=1.55)
    img = pixr.to_photo(sc, buf, seed=505, shadow_alpha=0.6, edge=0.72, exposure=1.3, grade_it=False)
    c = Canvas(46, 28)
    c.a = img
    # A few metal filings round them.
    rng = np.random.default_rng(5)
    for _ in range(14):
        xx, yy = rng.integers(2, 44), rng.integers(2, 26)
        if c.a[yy, xx, 3] == 0:
            c.px(xx, yy, mix([S[1], S[3]], rng.random()), alpha=0.9)
    return c.save("decal-4")


def decal_crack():
    """Cracked concrete: a branching crack with spalled edges (chips lifted
    out, their broken faces lit on the far side), grit and dust collected
    along it, a few rust flakes."""
    rng = np.random.default_rng(51)
    w, h = 46, 30
    c = Canvas(w, h)
    crack = np.zeros((h, w))
    walkers = [(3.0, 15.0, 0.1, 44)]
    while walkers:
        x, y, ang, n = walkers.pop()
        for _ in range(n):
            ang += rng.normal(0, 0.35)
            ang = np.clip(ang, -1.0, 1.0)
            x += math.cos(ang)
            y += math.sin(ang) * 0.9
            if 0 <= int(y) < h and 0 <= int(x) < w:
                crack[int(y), int(x)] = 1
            if rng.random() < 0.06 and n > 10:
                walkers.append((x, y, ang + rng.choice([-1.0, 1.0]), n // 3))
    near = ndimage.gaussian_filter(crack, 1.6)
    spall = (near > 0.1) & (field(w, h, 1.0, 52) > 0.1) & (crack == 0)
    dust = ndimage.gaussian_filter(crack, 3.0) * (0.6 + 0.4 * field(w, h, 1.5, 53))
    # Dust and grit (lighter, see-through) round the crack.
    for yy, xx in zip(*np.nonzero(dust > 0.03)):
        c.px(xx, yy, C[3], alpha=float(np.clip(dust[yy, xx] * 3.0, 0, 0.45)))
    # Spalled chips: a darker pit, its lower-right broken face lit.
    for yy, xx in zip(*np.nonzero(spall)):
        c.px(xx, yy, mix([C[0], C[1]], 0.55), alpha=0.6)
        if xx + 1 < w and yy + 1 < h and not spall[yy + 1, xx] and not crack[yy + 1, xx]:
            c.px(xx, yy + 1, C[3], alpha=0.55)
    # The crack itself: dark, its upper-left lip shadowed.
    for yy, xx in zip(*np.nonzero(crack)):
        c.px(xx, yy, mix([INK, SH, C[0]], 0.55), alpha=0.85)
        if yy + 1 < h and not crack[yy + 1, xx]:
            c.shade(xx + 1, yy + 1, 0.3)
    # Grit: little stones and chips, some lit, some rust.
    for _ in range(26):
        xx, yy = rng.integers(1, w - 1), rng.integers(1, h - 1)
        if near[yy, xx] > 0.05:
            if rng.random() < 0.25:
                c.px(xx, yy, mix([RU[0], RU[1], RU[2]], rng.random()))
            else:
                c.px(xx, yy, mix([C[1], C[3], C[4]], rng.random()))
                c.shade(xx + 1, yy + 1, 0.35)
    return c.save("decal-5")


def preview(images):
    """Every decal at 5x on the ground: two different stretches of floor."""
    ground = np.array(pixr.Image.open(os.path.join(HERE, "out", "environment", "background-1.png")).convert("RGBA"))
    width = sum(i.shape[1] + 6 for i in images) + 6
    rows = []
    for y0, x0 in ((470, 640), (260, 1500)):
        tile = ground[y0:y0 + 44, x0:x0 + width].copy()
        x = 6
        for img in images:
            h, w = img.shape[:2]
            y = (tile.shape[0] - h) // 2
            region = tile[y:y + h, x:x + w].astype(float)
            a = img[..., 3:4] / 255.0
            region[..., :3] = img[..., :3] * a + region[..., :3] * (1 - a)
            tile[y:y + h, x:x + w] = region.astype(np.uint8)
            x += w + 6
        rows.append(tile)
    big = np.repeat(np.repeat(np.concatenate(rows, 0), 5, 0), 5, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_decals.png"))


DECALS = [decal_cables, decal_coolant, decal_oil, decal_scrap, decal_crack]


def main():
    imgs = [make() for make in DECALS]
    preview(imgs)
    print("drew decals")


if __name__ == "__main__":
    main()
