"""High-detail floor decals for the meadow act (scripts/braid/braid_decal.gd).

Copied from the junkyard's decals_hd.py (same Canvas, blades and clumps),
recoloured and reworked for a meadow. No outlines: they're painted onto the
ground. Shadows and stains are see-through (INK at partial alpha) so they
darken whichever ground tone is under them; plants and stones are opaque,
lit from the top left like everything else. Each keeps its junkyard
variant's role (the strips' decal nodes pick by variant):

  decal-1  weeds: a tall clump of meadow grass with seed stalks and a nettle
           (plants: placed at the foot of walls)
  decal-2  wildflowers: daisies, buttercups, a poppy, a cornflower, clover
           heads and a dandelion on leaf rosettes
  decal-3  mud puddle: wet dark mud, rain water showing the sky, hoof prints
  decal-4  mossy stones: rounded field stones half sunk in the turf, moss on
           their tops (rendered in 3D with real cast shadows)
  decal-5  dry grass: straw-coloured blades with seed heads
  decal-6a..d  (meadow only) flower patches for colour: poppies,
           cornflowers and bluebells, buttercups and oxeye daisies, lupins
           and red clover; their grade keeps more of the flowers' colour
  decal-7a..c  (meadow only) coloured rocks: a sandstone boulder with orange
           lichen, a scatter of coloured pebbles, a granite slab with lichen,
           moss and primroses at its foot (rendered in 3D)

python3 decals_hd.py  -> out/environment/decal-*.png, previews/hd_decals.png
"""
import math, os
import numpy as np

import pixr
from pixr import Material, Scene, Shape, sd_ellipsoid, rot, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade_image, to_oklab, from_oklab

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
G, SG, E, S, BK, Y, B, RO, VI = (RAMPS[k] for k in
                                 ("grass", "sage", "earth", "stone", "bark", "sun", "sky", "rose", "violet"))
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
        """Adds a little per-pixel variation to the opaque pixels (so they
        sit in the full-colour ground), grades everything (grade_kw: the
        grade's strengths, e.g. a softer chroma knee for flowers), saves."""
        rng = np.random.default_rng(len(name) * 31 + ord(name[-1]))
        solid = self.a[..., 3] == 255
        jitter = 1 + 0.07 * rng.standard_normal(solid.shape)
        rgb = self.a[..., :3].astype(float)
        rgb[solid] *= jitter[solid][:, None]
        self.a[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        self.a = grade_image(self.a, **grade_kw)
        os.makedirs(OUT, exist_ok=True)
        pixr.save(self.a, os.path.join(OUT, name + ".png"))
        return self.a


def soft_blob(c, cx, cy, rx, ry, alpha, seed=0, rough=0.35):
    """A see-through shadow patch with a ragged edge."""
    for y in range(int(cy - ry - 2), int(cy + ry + 3)):
        for x in range(int(cx - rx - 2), int(cx + rx + 3)):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            wobble = (noise(np.array([[x * 0.45, y * 0.45, seed]]), seed)[0] - 0.5) * rough * 2
            if d + wobble < 1.0:
                c.shade(x, y, alpha)


# --- plants ------------------------------------------------------------------

def mix(ramp, t, tint=(1.0, 1.0, 1.0)):
    """A colour `t` (0-1) along `ramp`, blended smoothly in OKLab, tinted."""
    lab = to_oklab(np.array([hex_rgb(c) for c in ramp], float))
    f = np.clip(t, 0, 1) * (len(ramp) - 1)
    i = int(min(np.floor(f), len(ramp) - 2))
    col = from_oklab((lab[i] * (1 - (f - i)) + lab[i + 1] * (f - i))[None])[0]
    return np.clip(col * np.array(tint), 0, 255)


def blade(c, x0, y0, height, bend, ramp, rng, width=1, lit_bias=0):
    """One blade of grass from its root (x0, y0) up `height` px, curving
    `bend` px sideways by the tip. Shaded smoothly from dark at the root to
    light at the tip, each blade its own slight tint; blades bending toward
    the light (left) are brighter, ones at the back darker."""
    steps = max(2, int(height * 1.6))
    lean_light = 0.15 if bend < -0.5 else 0.0
    # Each blade a little brighter or darker, a little more yellow or not.
    tint = (1 + 0.1 * rng.standard_normal()) * (1 + 0.08 * rng.standard_normal() * np.array([1.0, 0.6, -1.0]))
    last = None
    for i in range(steps + 1):
        t = i / steps
        x = x0 + bend * t * t
        y = y0 - height * t
        p = (int(round(x)), int(round(y)))
        if p == last:
            continue
        last = p
        shade = t * 0.85 + 0.1 + lean_light + lit_bias * 0.15
        c.px(p[0], p[1], mix(ramp, shade, tint))
        if width > 1 and t < 0.45:
            c.px(p[0] + 1, p[1], mix(ramp, shade - 0.25, tint))


def clump(c, cx, cy, rx, ry, count, ramp, rng, tall=(3, 9), bend=3.0):
    roots = []
    while len(roots) < count:
        x, y = cx + rng.uniform(-rx, rx), cy + rng.uniform(-ry, ry)
        d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        if d <= 1:
            h = tall[0] + (tall[1] - tall[0]) * (1 - d) * rng.uniform(0.55, 1.0)
            roots.append((x, y, h, rng.uniform(-bend, bend)))
    for x, y, h, b in roots:
        c.shade(x + 1, y + 1, 0.3)
        c.shade(x + 2, y + 1, 0.22)
    for x, y, h, b in sorted(roots, key=lambda r: r[1]):
        back = y < cy - ry * 0.3
        blade(c, x, y, h, b, ramp, rng, width=2 if h > tall[1] * 0.75 else 1, lit_bias=-1 if back else 0)
    return roots


def decal_weeds():
    """A clump of tall meadow grass, darker and taller than the turf round
    it, with seed stalks and a nettle's toothed leaves at one side."""
    rng = np.random.default_rng(101)
    c = Canvas(44, 30)
    soft_blob(c, 22, 24, 17, 4.5, 0.26, seed=1)
    green = [SH, G[0], G[1], G[1], G[2], G[3]]
    clump(c, 8, 26, 5, 2, 12, green, rng, tall=(2, 6), bend=2.5)
    clump(c, 37, 26, 5, 2, 10, green, rng, tall=(2, 6), bend=2.5)
    clump(c, 22, 23, 15, 4, 48, green, rng, tall=(4, 15), bend=4.5)
    # A nettle: a stem with pairs of toothed, dark leaves.
    x0, y0 = 33, 25
    stem(c, x0, y0, y0 - 13, -0.5)
    for k, ly in enumerate((y0 - 3, y0 - 7, y0 - 11)):
        size = 4 - k
        for side in (-1, 1):
            for i in range(size + 1):
                col = SG[0] if i == size else (G[1] if side < 0 else G[0])
                c.px(x0 + side * (i + 1), ly - (i // 2), col)
                if i < size:
                    c.px(x0 + side * (i + 1), ly - (i // 2) + 1, G[0])
    # Seed stalks above the clump, gone straw-yellow at the tips.
    for x, y, h, b in [(16, 21, 19, 1.2), (27, 20, 17, -1.5), (22, 22, 21, 0.6), (11, 23, 13, -1.0)]:
        blade(c, x, y, h, b, [G[1], G[2], G[3], Y[0]], rng)
        tip_x, tip_y = int(round(x + b)), int(round(y - h))
        for dx, dy, col in [(0, 0, Y[0]), (0, -1, E[3]), (1, -1, Y[0]), (0, -2, E[4]), (-1, 0, E[3]),
                            (0, -3, E[3])]:
            c.px(tip_x + dx, tip_y + dy, col)
    return c.save("decal-1")


def rosette(c, cx, cy, rng, size=4):
    """Dandelion leaves fanning flat round a centre."""
    for ang in np.linspace(0, 2 * math.pi, 7, endpoint=False) + rng.uniform(0, 1):
        length = size * rng.uniform(0.8, 1.2)
        for i in range(int(length * 1.5)):
            t = i / (length * 1.5)
            x = cx + math.cos(ang) * length * t
            y = cy + math.sin(ang) * length * t * 0.5
            col = G[3] if math.sin(ang) < 0 else G[2]
            if t > 0.7:
                col = G[2]
            c.px(x, y, col)
            if 0.2 < t < 0.7 and i % 2 == 0:  # serrated edge
                c.px(x + math.sin(ang), y - math.cos(ang) * 0.5, G[2] if col == G[3] else G[1])
        c.shade(cx + math.cos(ang) * length + 1, cy + math.sin(ang) * length * 0.5 + 1, 0.25)
    c.px(cx, cy, G[1])


def stem(c, x, y0, y1, bend=0.0):
    for i, y in enumerate(range(y0, y1 - 1, -1)):
        t = (y0 - y) / max(1, y0 - y1)
        c.px(x + bend * t * t, y, G[1] if t < 0.5 else G[2])


def dandelion(c, x, y):
    for dx, dy, col in [(0, 0, Y[1]), (-1, 0, Y[1]), (1, 0, Y[0]), (0, -1, Y[2]), (0, 1, Y[0]),
                        (-1, -1, Y[2]), (1, -1, Y[1]), (-1, 1, Y[0]), (1, 1, Y[0]), (-2, 0, Y[1]), (2, 0, Y[0]),
                        (0, -2, Y[1]), (0, 2, Y[0])]:
        c.px(x + dx, y + dy, col)
    c.px(x, y, "#c98a2a")


def buttercup(c, x, y):
    for dx, dy, col in [(0, 0, Y[2]), (-1, 0, Y[1]), (1, 0, Y[1]), (0, -1, Y[2]), (0, 1, Y[0])]:
        c.px(x + dx, y + dy, col)


def daisy(c, x, y):
    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1)]:
        c.px(x + dx, y + dy, S[4] if dy <= 0 else S[3])
    c.px(x + 1, y - 1, S[4])
    c.px(x - 1, y + 1, S[3])
    c.px(x, y, Y[1])


def poppy(c, x, y):
    for dx, dy, col in [(0, 0, INK), (-1, 0, RO[1]), (1, 0, RO[0]), (0, -1, RO[1]), (0, 1, RO[0]),
                        (-1, -1, RO[1]), (1, -1, RO[1]), (-1, 1, RO[0]), (1, 1, RO[0]), (-2, 0, RO[1]),
                        (0, -2, RO[1])]:
        c.px(x + dx, y + dy, col)


def cornflower(c, x, y):
    for dx, dy, col in [(0, 0, B[0]), (-1, 0, B[1]), (1, 0, B[1]), (0, -1, B[2]), (-1, -1, B[1]),
                        (1, -1, B[1]), (0, 1, B[0])]:
        c.px(x + dx, y + dy, col)


def clover_head(c, x, y):
    for dx, dy, col in [(0, 0, VI[0]), (-1, 0, "#b88ac0"), (1, 0, VI[0]), (0, -1, "#c9a0cc"), (0, 1, "#6e3f86")]:
        c.px(x + dx, y + dy, col)


def decal_flowers():
    rng = np.random.default_rng(202)
    c = Canvas(42, 32)
    soft_blob(c, 21, 25, 17, 5, 0.2, seed=2)
    rosette(c, 12, 26, rng, 5)
    rosette(c, 29, 27, rng, 4)
    clump(c, 21, 26, 14, 3, 26, [G[0], G[1], G[2], G[3]], rng, tall=(2, 7), bend=2.5)
    flowers = [(12, 25, 14, -1.5, dandelion), (29, 26, 10, 1.0, buttercup), (21, 26, 18, 0.5, poppy),
               (6, 27, 8, -1.0, daisy), (35, 27, 9, 1.5, daisy), (17, 27, 9, -0.5, daisy),
               (25, 27, 15, 1.5, cornflower), (9, 28, 5, 0.5, clover_head), (32, 29, 5, -0.5, clover_head),
               (15, 26, 12, 1.0, buttercup), (37, 28, 6, 0.0, buttercup)]
    for x, y, h, b, kind in sorted(flowers, key=lambda f: -f[2]):
        stem(c, x, y, y - h, b)
        ly = y - h // 2
        c.px(x + b * 0.25 - 1, ly, G[2])
        c.px(x + b * 0.25 - 2, ly - 1, G[3])
        kind(c, int(round(x + b)), y - h)
    return c.save("decal-2")


# --- mud puddle ------------------------------------------------------------------

def decal_mud():
    """A rain puddle in a trodden muddy dip: wet mud darkening the ground,
    a sheet of water showing the pale sky with ripples, hoof prints in the
    soft edge and a few blades of grass standing in it."""
    rng = np.random.default_rng(303)
    c = Canvas(46, 30)
    cx, cy = 23, 15
    mud = np.array(hex_rgb(E[1]), float)
    for y in range(c.h):
        for x in range(c.w):
            p = np.array([[x * 0.12, y * 0.2, 0.0]])
            d = math.hypot((x - cx) / 19.0, (y - cy) / 11.0) + (fbm(p, 3, 7)[0] - 0.5) * 0.6
            if d > 1.0:
                continue
            if d > 0.78:                       # damp edge: see-through, darkens the ground
                c.px(x, y, INK, 0.28 + 0.2 * (1.0 - d) / 0.22)
            elif d > 0.42:                     # wet mud
                tone = 0.75 + 0.35 * fbm(np.array([[x * 0.5, y * 0.5, 3.0]]), 2, 9)[0]
                c.px(x, y, mud * tone)
            else:                              # water: the sky, darkening toward the near edge
                # The sky in the water: pale toward the top left (the
                # sun's side), deeper blue-grey toward the bottom right.
                t = np.clip(((x - cx) / 19.0 + (y - cy) / 11.0) * 0.9 + 0.5, 0, 1)
                col = np.array(hex_rgb(S[3]), float) * (1 - t) + np.array(hex_rgb(B[0]), float) * t
                col = col * 0.62 + mud * 0.38 * (0.7 + 0.3 * t)
                c.px(x, y, col)
    # Ripple rings and the bright sky glint (top left of the water).
    for r, a0, a1 in [(3.5, 3.6, 5.6), (2.5, 0.6, 2.2)]:
        for k in range(40):
            ang = a0 + (a1 - a0) * k / 39
            x, y = cx - 3 + math.cos(ang) * r * 1.6, cy + math.sin(ang) * r * 0.8
            if c.a[int(round(y)), int(round(x)), 3] == 255:
                c.px(x, y, np.array(c.a[int(round(y)), int(round(x)), :3], float) * 1.1)
    for x, y in [(18, 11), (19, 11)]:
        c.px(x, y, S[4], 0.7)
    # Hoof prints pressed into the mud's edge: dark cloven pairs.
    for hx, hy in [(8, 17), (11, 21), (37, 12), (34, 8)]:
        for dx, dy, a in [(0, 0, 0.6), (1, 0, 0.6), (0, 1, 0.5), (2, 0, 0.6), (3, 0, 0.6), (3, 1, 0.5),
                          (1, -1, 0.35), (2, -1, 0.35)]:
            c.px(hx + dx, hy + dy, INK, a)
    # Grass blades standing in the shallows and the wet edge.
    for x, y in [(6, 13), (7, 14), (40, 18), (39, 19), (30, 23), (12, 9)]:
        blade(c, x, y, rng.uniform(3, 6), rng.uniform(-1.5, 1.5), [G[0], G[1], G[2], G[3]], rng)
    return c.save("decal-3")


# --- mossy stones (rendered) ------------------------------------------------------

def decal_stones():
    mats = {
        "stone": Material([SH, S[0], S[1], S[2], S[3]], albedo=0.9, ks=0.15, shin=12, dither=0.2),
        "dark": Material([SH, S[0], S[1], S[2]], albedo=0.9, ks=0.1, dither=0.2),
        "moss": Material([SH, G[0], G[1], SG[1], G[2]], albedo=0.8, dither=0.3),
        "lichen": Material([E[2], E[3], Y[0], E[4]], albedo=0.95, dither=0.25),
        "ground": Material([SH, SH], albedo=1.0),
    }
    sc = Scene(mats)
    sc.add(Shape(lambda p: p[:, 1], "ground", obj=0))

    def paint(seed):
        def f(pl, pw, n):
            up = n[:, 1] if n is not None else np.ones(len(pl))
            m = fbm(pl * 0.55, 3, seed)
            out = np.where((up > 0.45) & (m > 0.56), "moss", "stone").astype(object)
            out = np.where((m < 0.3) & (up > 0.2), "lichen", out)
            return out, None
        return f

    stones = [  # (centre x, z, radii, yaw, seed)
        ((-9, -2), (6.5, 3.2, 4.5), 15, 1), ((5, -5), (5.0, 2.6, 3.8), -30, 2), ((13, 4), (3.8, 2.0, 3.0), 50, 3),
        ((-17, 6), (3.0, 1.6, 2.4), -10, 4), ((1, 7), (2.6, 1.4, 2.0), 20, 5), ((20, -6), (2.0, 1.1, 1.6), 0, 6),
    ]
    for k, ((x, z), radii, yaw, seed) in enumerate(stones):
        sunk = radii[1] * 0.35
        sc.add(Shape(lambda p, r=radii, s=seed: sd_ellipsoid(p, r) + 0.35 * (fbm(p * 0.7, 3, s) - 0.5),
                     "stone", at=(x, radii[1] - sunk, z), R=rot(yaw=yaw), obj=k + 1, paint=paint(seed)))
    sc.shapes = [s for s in sc.shapes if s.mat != "ground"]
    buf = sc.render(50, 32, center=(1.0, 0.0), ground=True, zoom=1.45)
    img = pixr.to_photo(sc, buf, seed=404, shadow_alpha=0.6, edge=0.75, exposure=1.2)
    # Turf growing round their bases: a few blades over the stones' feet.
    c = Canvas(50, 32)
    c.a = img
    rng = np.random.default_rng(404)
    alpha = img[..., 3]
    ys, xs = np.nonzero(alpha == 255)
    for _ in range(26):
        i = rng.integers(len(ys))
        x, y = xs[i], ys[i]
        if y + 1 < c.h and alpha[min(y + 2, c.h - 1), x] < 255:
            blade(c, x, y + 1, rng.uniform(2, 4), rng.uniform(-1.2, 1.2), [G[0], G[1], G[2], G[3]], rng)
    os.makedirs(OUT, exist_ok=True)
    pixr.save(c.a, os.path.join(OUT, "decal-4.png"))
    return c.a


# --- dry grass -----------------------------------------------------------------

def decal_dry_grass():
    rng = np.random.default_rng(505)
    c = Canvas(46, 26)
    soft_blob(c, 23, 20, 18, 4, 0.18, seed=5)
    straw = [E[1], E[2], E[3], E[4], Y[2]]
    roots = clump(c, 23, 19, 17, 4, 55, straw, rng, tall=(3, 11), bend=4.5)
    tall = sorted(roots, key=lambda r: -r[2])[:9:2]
    for x, y, h, b in tall:
        tx, ty = int(round(x + b)), int(round(y - h))
        for dy, dx, col in [(0, 0, E[4]), (1, 0, Y[0]), (2, 0, E[4]), (1, -1, E[3]), (3, 0, Y[0]), (2, 1, Y[2])]:
            c.px(tx + dx, ty - dy, col)
    for x, y in [(9, 21), (34, 20)]:
        for i in range(7):
            c.px(x + i, y - 3 + i // 3, E[3] if i < 4 else E[4])
    # Green shoots still coming through.
    clump(c, 20, 21, 6, 2, 8, [G[0], G[1], G[2]], rng, tall=(2, 4), bend=1.5)
    return c.save("decal-5")


# --- colourful flower patches (variant 6) ----------------------------------------

# The flowers' grade: a softer chroma knee than the act's, so the petals keep
# their colour (as the boss does).
FLOWER_GRADE = {"chroma_knee": 0.16, "chroma_scale": 1.0}
ORANGE = "#d8742c"


def big_poppy(c, x, y):
    for dx, dy, col in [(0, 0, INK), (-1, 0, RO[1]), (1, 0, RO[0]), (0, -1, "#e0605a"), (0, 1, RO[0]),
                        (-1, -1, "#e0605a"), (1, -1, RO[1]), (-1, 1, RO[1]), (1, 1, RO[0]), (-2, 0, RO[1]),
                        (2, 0, RO[0]), (0, -2, "#e0605a"), (-2, -1, RO[1]), (2, 1, "#7a2230")]:
        c.px(x + dx, y + dy, col)


def poppy_bud(c, x, y):
    c.px(x, y, G[2]); c.px(x, y - 1, RO[0])


def bluebell(c, x, y):
    """Drooping bells on an arched stem."""
    for k, (dx, dy) in enumerate([(0, 0), (1, 1), (-1, 2), (1, 3)]):
        c.px(x + dx, y + dy, B[1] if k % 2 else "#6a5fc8")
        c.px(x + dx, y + dy + 1, B[0])


def big_cornflower(c, x, y):
    for dx, dy, col in [(0, 0, "#2a3a8c"), (-1, 0, B[1]), (1, 0, B[1]), (0, -1, B[2]), (0, 1, B[0]),
                        (-2, -1, B[1]), (2, -1, B[2]), (-1, -2, B[2]), (1, 1, B[0]), (-2, 1, B[0]), (2, 1, B[1])]:
        c.px(x + dx, y + dy, col)


def oxeye(c, x, y):
    for dx, dy in [(-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1), (-2, -1), (2, 1)]:
        c.px(x + dx, y + dy, S[4] if dy <= 0 else S[3])
    for dx, dy, col in [(0, 0, Y[1]), (-1, 0, Y[1]), (1, 0, Y[0]), (0, -1, Y[2]), (0, 1, Y[0])]:
        c.px(x + dx, y + dy, col)


def lupin(c, x, y, cols):
    """A spike of pea flowers, pale at the tip, deep at the base."""
    for k in range(6):
        col = cols[min(len(cols) - 1, k * len(cols) // 6)]
        c.px(x, y + k, col)
        if 1 <= k <= 4:
            c.px(x - 1 + (k % 2) * 2, y + k, col)


def red_clover(c, x, y):
    for dx, dy, col in [(0, 0, "#c8507a"), (-1, 0, "#e07aa0"), (1, 0, "#a33e66"), (0, -1, "#ef9cbb"),
                        (0, 1, "#8e3358"), (-1, -1, "#e07aa0"), (1, 1, "#8e3358")]:
        c.px(x + dx, y + dy, col)


def marigold(c, x, y):
    for dx, dy, col in [(0, 0, "#a8521e"), (-1, 0, ORANGE), (1, 0, "#c25e22"), (0, -1, "#eea04a"),
                        (0, 1, "#c25e22"), (-1, -1, "#eea04a"), (1, 1, "#b0561f")]:
        c.px(x + dx, y + dy, col)


def flower_patch(name, seed, w, h, heads, leaves=26, extra=None):
    """A patch of wildflowers: a leafy base, then flowers on stems of
    different heights (`heads`: (painter, count, height range)), tallest
    drawn first so the nearer, shorter ones sit in front."""
    rng = np.random.default_rng(seed)
    c = Canvas(w, h)
    cx, cy = w / 2, h - 6
    soft_blob(c, cx, cy + 1, w * 0.42, 4.5, 0.22, seed=seed)
    clump(c, cx, cy, w * 0.36, 3, leaves, [G[0], G[1], G[2], G[3]], rng, tall=(2, 6), bend=2.5)
    rosette(c, cx - w * 0.2, cy + 1, rng, 4)
    rosette(c, cx + w * 0.22, cy + 2, rng, 3)
    flowers = []
    for paint, count, (h0, h1) in heads:
        for _ in range(count):
            x = cx + rng.uniform(-w * 0.38, w * 0.38)
            y = cy + rng.uniform(-2, 3)
            flowers.append((x, int(round(y)), int(rng.integers(h0, h1 + 1)), rng.uniform(-1.5, 1.5), paint))
    for x, y, hh, b, paint in sorted(flowers, key=lambda f: (-f[2], f[1])):
        stem(c, x, y, y - hh, b)
        if hh > 6:
            ly = y - hh // 2
            c.px(x + b * 0.25 - 1, ly, G[2])
            c.px(x + b * 0.25 + 1, ly - 1, G[3])
        paint(c, int(round(x + b)), y - hh)
    if extra:
        extra(c, rng)
    return c.save(name, **FLOWER_GRADE)


def decal_poppies():
    return flower_patch("decal-6a", 601, 40, 30, [(big_poppy, 11, (6, 17)), (poppy_bud, 5, (5, 13)),
                                                  (big_cornflower, 3, (7, 12)), (daisy, 3, (3, 7))])


def decal_bluebells():
    return flower_patch("decal-6b", 602, 38, 28, [(bluebell, 9, (7, 14)), (big_cornflower, 7, (5, 13)),
                                                  (daisy, 4, (3, 7)), (buttercup, 2, (4, 8))])


def decal_buttercups():
    return flower_patch("decal-6c", 603, 42, 28, [(oxeye, 7, (7, 15)), (buttercup, 14, (3, 11)),
                                                  (marigold, 4, (6, 11)), (dandelion, 2, (5, 8))], leaves=30)


def decal_lupins():
    pink = ["#f2c2d6", "#e48ab0", "#c8507a", "#8e3358"]
    violet = ["#d8c4f0", "#a88ad8", VI[0], "#5a3a86"]
    return flower_patch("decal-6d", 604, 40, 32, [
        (lambda c, x, y: lupin(c, x, y, pink), 4, (11, 17)), (lambda c, x, y: lupin(c, x, y, violet), 4, (10, 16)),
        (red_clover, 8, (3, 7)), (daisy, 3, (4, 7))])


# --- coloured rocks (variant 7) ---------------------------------------------------

def rock_scene(stones, w=46, h=30, zoom=1.45, center=(1.0, 0.0), extra_mats=None):
    """Rounded rocks half sunk in the turf. `stones`: (x, z, radii, yaw,
    seed, material, paint) each; paint picks a material per surface point
    (lichen, moss) or None."""
    mats = {
        "sandstone": Material([SH, "#7a5a3a", "#a87e50", "#c9a46c", "#e2c895"], albedo=0.95, dither=0.2),
        "ironstone": Material([SH, "#5a2e24", "#86422e", "#a8603e", "#c68a5e"], albedo=0.9, dither=0.2),
        "slate": Material([SH, "#363a42", "#50565f", "#6e757e", "#8f969d"], albedo=0.92, ks=0.25, shin=14,
                          dither=0.2),
        "granite": Material([SH, S[0], S[1], S[2], S[3]], albedo=0.9, ks=0.15, dither=0.2),
        "quartz": Material(["#8c8a86", "#c2beb4", "#e6e2d6", "#f6f2e8"], albedo=0.95, ks=0.6, shin=24, dither=0.1),
        "lichen_o": Material(["#7a3a18", "#b8561e", ORANGE, "#eca050"], albedo=0.95, dither=0.3),
        "lichen_y": Material(["#5e6a2a", "#8e9a3a", "#b8c05a", "#d6d88a"], albedo=0.95, dither=0.3),
        "moss": Material([SH, G[0], G[1], SG[1], G[2]], albedo=0.85, dither=0.3),
    }
    sc = Scene(mats)
    sc.add(Shape(lambda p: p[:, 1], "granite", obj=0))
    for k, (x, z, radii, yaw, seed, mat, paint) in enumerate(stones):
        sunk = radii[1] * 0.35
        sc.add(Shape(lambda p, r=radii, s=seed: sd_ellipsoid(p, r) + 0.3 * (fbm(p * 0.7, 3, s) - 0.5),
                     mat, at=(x, radii[1] - sunk, z), R=rot(yaw=yaw), obj=k + 1, paint=paint))
    sc.shapes = [s for s in sc.shapes if s.obj != 0]
    buf = sc.render(w, h, center=center, ground=True, zoom=zoom)
    return pixr.to_photo(sc, buf, seed=707, shadow_alpha=0.6, edge=0.75, exposure=1.25, grade_it=False)


def lichen(base, spots, seed, moss=None):
    def f(pl, pw, n):
        up = n[:, 1] if n is not None else np.ones(len(pl))
        m = fbm(pl * 0.6, 3, seed)
        out = np.full(len(pl), base, object)
        for mat, lo, hi in spots:
            out = np.where((m > lo) & (m < hi) & (up > 0.1), mat, out)
        if moss:
            out = np.where((up > 0.55) & (fbm(pl * 0.4, 2, seed + 9) > moss), "moss", out)
        return out, None
    return f


def finish_rocks(name, img, flowers=(), seed=0):
    """Grass and a few flowers round the rocks' feet, then the flower grade."""
    c = Canvas(img.shape[1], img.shape[0])
    c.a = img
    rng = np.random.default_rng(seed)
    alpha = img[..., 3]
    ys, xs = np.nonzero(alpha == 255)
    for _ in range(22):
        i = rng.integers(len(ys))
        x, y = xs[i], ys[i]
        if y + 2 < c.h and alpha[y + 2, x] < 255:
            blade(c, x, y + 1, rng.uniform(2, 4), rng.uniform(-1.2, 1.2), [G[0], G[1], G[2], G[3]], rng)
    for paint, x, y in flowers:
        stem(c, x, y, y - 3, 0)
        paint(c, x, y - 3)
    return c.save(name, **FLOWER_GRADE)


def decal_sandstone():
    stones = [(-4, -1, (9.0, 4.2, 6.0), 12, 11, "sandstone",
               lichen("sandstone", [("lichen_o", 0.6, 0.75), ("lichen_y", 0.25, 0.33)], 11, moss=0.62)),
              (11, 5, (3.2, 1.8, 2.6), 40, 12, "ironstone", lichen("ironstone", [("lichen_o", 0.62, 0.8)], 12)),
              (-16, 6, (2.4, 1.3, 2.0), -20, 13, "sandstone", None)]
    img = rock_scene(stones)
    return finish_rocks("decal-7a", img, [(buttercup, 33, 24), (daisy, 8, 25)], seed=71)


def decal_pebbles():
    mats = ["slate", "ironstone", "sandstone", "quartz", "granite", "ironstone", "sandstone"]
    spots = [(-14, -3), (-5, 4), (4, -4), (12, 3), (-12, 7), (17, -3), (3, 8)]
    rng = np.random.default_rng(72)
    stones = []
    for k, m in enumerate(mats):
        r = rng.uniform(2.6, 4.4)
        x, z = spots[k]
        stones.append((x + rng.uniform(-1, 1), z, (r, r * 0.6, r * rng.uniform(0.65, 0.9)),
                       rng.uniform(0, 180), 20 + k, m,
                       lichen(m, [("lichen_o", 0.68, 0.8)], 20 + k) if m in ("granite", "sandstone") else None))
    img = rock_scene(stones)
    return finish_rocks("decal-7b", img, [(red_clover, 30, 26), (cornflower, 12, 27)], seed=72)


def decal_slate():
    stones = [(-2, 0, (10.0, 3.0, 6.5), -8, 31, "granite",
               lichen("granite", [("lichen_y", 0.6, 0.7), ("lichen_o", 0.3, 0.38)], 31, moss=0.58)),
              (13, -4, (3.0, 1.6, 2.4), 30, 32, "quartz", None)]
    img = rock_scene(stones)
    primrose = lambda c, x, y: [c.px(x + dx, y + dy, col) for dx, dy, col in
                                [(0, 0, "#e8a83a"), (-1, 0, "#f4e08a"), (1, 0, "#f4e08a"), (0, -1, "#f8eaa0"),
                                 (0, 1, "#e6cf70")]]
    return finish_rocks("decal-7c", img, [(primrose, 7, 26), (primrose, 30, 27), (primrose, 36, 25),
                                          (bluebell, 20, 23)], seed=73)


def preview(images):
    """Every decal at 5x on the ground: top row on grass, bottom on dirt."""
    ground = np.array(pixr.Image.open(os.path.join(HERE, "out", "environment", "background-1.png")).convert("RGBA"))
    width = sum(i.shape[1] + 6 for i in images) + 6
    rows = []
    for y0, x0 in ((340, 120), (390, 1050)):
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


DECALS = [lambda: decal_weeds(), lambda: decal_flowers(), lambda: decal_mud(), lambda: decal_stones(),
          lambda: decal_dry_grass(), decal_poppies, decal_bluebells, decal_buttercups, decal_lupins,
          decal_sandstone, decal_pebbles, decal_slate]


def main():
    imgs = [make() for make in DECALS]
    preview(imgs)
    print("drew decals")


if __name__ == "__main__":
    main()
