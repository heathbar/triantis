"""High-detail floor decals for the junkyard act (scripts/braid/braid_decal.gd).

No outlines: they're painted onto the ground. Shadows and stains are
see-through (INK at partial alpha) so they darken whichever ground tone is
under them; plants and scrap are opaque palette colours, lit from the top
left like everything else.

  decal-1  weeds: a dense clump of grass blades, a few seed stalks
  decal-2  wildflowers: dandelions, a puffball, daisies and a thistle on
           leaf rosettes
  decal-3  oil stain: layered pool with a rainbow sheen and splashes
  decal-4  scrap bits: nut, bolt, washer, gear, wrench, screw, casing, glass
           (rendered in 3D with real cast shadows)
  decal-5  dry grass: straw-coloured blades with seed heads

python3 decals_hd.py  -> out/environment/decal-*.png, previews/hd_decals.png
"""
import math, os
import numpy as np

import pixr
from pixr import Material, Scene, Shape, sd_box, sd_ring, sd_cyl, sd_capsule, sd_torus, rot, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade_image, to_oklab, from_oklab

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
E, S, RU, RD, Y, O, B, P = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue", "plum"))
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

    def save(self, name):
        """Adds a little per-pixel variation to the opaque pixels (so they
        sit in the full-colour ground), grades everything, saves."""
        rng = np.random.default_rng(len(name) * 31 + ord(name[-1]))
        solid = self.a[..., 3] == 255
        jitter = 1 + 0.07 * rng.standard_normal(solid.shape)
        rgb = self.a[..., :3].astype(float)
        rgb[solid] *= jitter[solid][:, None]
        self.a[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        self.a = grade_image(self.a)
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
    rng = np.random.default_rng(101)
    c = Canvas(44, 28)
    soft_blob(c, 22, 22, 17, 4.5, 0.22, seed=1)
    green = [O[0], O[1], O[1], O[2], O[3]]
    clump(c, 22, 21, 15, 4, 70, green, rng, tall=(3, 13), bend=4.0)
    clump(c, 8, 24, 5, 2, 10, green, rng, tall=(2, 6), bend=2.5)
    clump(c, 37, 24, 5, 2, 9, green, rng, tall=(2, 6), bend=2.5)
    # Seed stalks above the clump, gone a little yellow.
    for x, y, h, b in [(17, 19, 16, 1.2), (28, 18, 14, -1.5), (23, 20, 18, 0.6)]:
        blade(c, x, y, h, b, [O[1], O[2], O[3], Y[0]], rng)
        tip_x, tip_y = int(round(x + b)), int(round(y - h))
        for dx, dy, col in [(0, 0, Y[0]), (0, -1, O[3]), (1, -1, Y[0]), (0, -2, O[3]), (-1, 0, E[3])]:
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
            col = O[2] if math.sin(ang) < 0 else O[1]
            if t > 0.7:
                col = O[1]
            c.px(x, y, col)
            if 0.2 < t < 0.7 and i % 2 == 0:  # serrated edge
                c.px(x + math.sin(ang), y - math.cos(ang) * 0.5, O[1] if col == O[2] else O[0])
        c.shade(cx + math.cos(ang) * length + 1, cy + math.sin(ang) * length * 0.5 + 1, 0.25)
    c.px(cx, cy, O[0])


def stem(c, x, y0, y1, bend=0.0):
    for i, y in enumerate(range(y0, y1 - 1, -1)):
        t = (y0 - y) / max(1, y0 - y1)
        c.px(x + bend * t * t, y, O[1] if t < 0.5 else O[2])


def dandelion(c, x, y):
    for dx, dy, col in [(0, 0, Y[1]), (-1, 0, Y[1]), (1, 0, Y[0]), (0, -1, Y[1]), (0, 1, Y[0]),
                        (-1, -1, S[5]), (1, -1, Y[1]), (-1, 1, Y[0]), (1, 1, RU[2]), (-2, 0, Y[1]), (2, 0, Y[0]),
                        (0, -2, Y[1]), (0, 2, RU[2])]:
        c.px(x + dx, y + dy, col)
    c.px(x, y, RU[3])


def puffball(c, x, y):
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            d = dx * dx + dy * dy
            if d <= 5:
                col = S[5] if dx + dy < -1 else S[4] if dx + dy < 2 else S[3]
                c.px(x + dx, y + dy, col)
    c.px(x, y, S[2])
    c.px(x + 2, y - 2, S[4])  # a seed drifting off
    c.px(x - 3, y - 1, S[4])


def daisy(c, x, y):
    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1)]:
        c.px(x + dx, y + dy, S[5] if dy <= 0 else S[4])
    c.px(x + 1, y - 1, S[4])
    c.px(x - 1, y + 1, S[3])
    c.px(x, y, Y[1])


def thistle(c, x, y):
    for dx, dy, col in [(0, 0, P[2]), (-1, 0, P[1]), (1, 0, P[1]), (0, -1, P[2]), (-1, -1, P[2]),
                        (1, -1, P[1]), (0, 1, O[2]), (-1, 1, O[2]), (1, 1, O[1]), (0, 2, O[1])]:
        c.px(x + dx, y + dy, col)


def decal_flowers():
    rng = np.random.default_rng(202)
    c = Canvas(40, 32)
    soft_blob(c, 20, 25, 16, 5, 0.2, seed=2)
    rosette(c, 12, 26, rng, 5)
    rosette(c, 27, 27, rng, 4)
    clump(c, 20, 26, 13, 3, 22, [O[0], O[1], O[2], O[3]], rng, tall=(2, 6), bend=2.5)
    flowers = [(12, 25, 14, -1.5, dandelion), (27, 26, 12, 1.0, dandelion), (20, 26, 19, 0.5, puffball),
               (6, 27, 8, -1.0, daisy), (33, 27, 9, 1.5, daisy), (17, 27, 9, -0.5, daisy), (24, 27, 16, 1.5, thistle)]
    for x, y, h, b, kind in sorted(flowers, key=lambda f: -f[2]):
        stem(c, x, y, y - h, b)
        # A leaf partway up.
        ly = y - h // 2
        c.px(x + b * 0.25 - 1, ly, O[2])
        c.px(x + b * 0.25 - 2, ly - 1, O[3])
        kind(c, int(round(x + b)), y - h)
    return c.save("decal-2")


# --- oil stain -----------------------------------------------------------------

def decal_oil():
    c = Canvas(46, 30)
    cx, cy = 22, 15
    sheen = [B[1], B[2], P[1], P[2], RU[2], Y[0], O[2]]
    for y in range(c.h):
        for x in range(c.w):
            p = np.array([[x * 0.11, y * 0.2, 0.0]])
            # A lumpy pool: distance squashed to an ellipse, warped by noise.
            d = math.hypot((x - cx) / 18.0, (y - cy) / 10.0) + (fbm(p, 3, 5)[0] - 0.5) * 0.7
            if d > 1.0:
                continue
            alpha = 0.32 if d > 0.86 else 0.5 if d > 0.62 else 0.66
            c.px(x, y, INK, alpha)
    # Two curving rainbow slicks on the surface, blue through purple to gold.
    slicks = [(0.52, 0.09, -2.8, -0.6), (0.3, 0.07, 0.4, 2.2)]  # ring radius, half width, angle range
    for y in range(c.h):
        for x in range(c.w):
            d = math.hypot((x - cx) / 18.0, (y - cy) / 10.0)
            ang = math.atan2((y - cy) / 10.0, (x - cx) / 18.0)
            for r, hw, a0, a1 in slicks:
                if abs(d - r) < hw and a0 < ang < a1 and c.a[y, x, 3] > 0:
                    t = (ang - a0) / (a1 - a0)
                    col = sheen[min(len(sheen) - 1, int(t * len(sheen)))]
                    c.px(x, y, col, 0.45 if abs(d - r) < hw * 0.5 else 0.3)
    # The wet shine catching the light (upper left of the pool).
    for x, y, a in [(14, 10, 0.55), (15, 10, 0.45), (13, 11, 0.35), (16, 9, 0.35), (28, 16, 0.3)]:
        c.px(x, y, S[5], a)
    # Splashes round the edge.
    for x, y, r in [(42, 22, 1.8), (3, 8, 1.5), (38.5, 4.5, 1.2), (6.5, 24.5, 1.2)]:
        for yy in range(int(y - r - 1), int(y + r + 2)):
            for xx in range(int(x - r - 1), int(x + r + 2)):
                if (xx - x) ** 2 + (yy - y) ** 2 <= r * r:
                    c.px(xx, yy, INK, 0.55)
    return c.save("decal-3")


# --- scrap bits (rendered) -------------------------------------------------------

def scrap_materials():
    return {
        "steel": Material([SH, S[0], S[1], S[2], S[3], S[4], S[5]], albedo=0.95, ks=0.5, shin=20, dither=0.2),
        "dull": Material([SH, S[0], S[1], S[2], S[3]], albedo=0.9, ks=0.2, dither=0.2),
        "rust": Material([SH, RU[0], RU[1], RU[2]], albedo=0.85, dither=0.2),
        "brass": Material([RU[0], RU[1], Y[0], Y[1], S[5]], albedo=0.95, ks=0.5, shin=20, dither=0.2),
        "glass": Material([B[0], B[1], B[2], S[4], S[5]], albedo=1.0, ks=0.9, shin=30, dither=0.0),
        "ground": Material([SH, SH], albedo=1.0),
    }


def sd_hex_prism(p, r, half_h):
    q = np.abs(p)
    k = np.array([-0.8660254, 0.5])
    xz = np.stack([q[:, 0], q[:, 2]], -1)
    dot = np.minimum((xz * k).sum(-1), 0)
    xz = xz - 2 * dot[:, None] * k
    d1 = np.linalg.norm(xz - np.stack([np.clip(xz[:, 0], -r * 0.57735, r * 0.57735), np.full(len(p), r)], -1),
                        axis=-1) * np.sign(xz[:, 1] - r)
    d2 = q[:, 1] - half_h
    return np.minimum(np.maximum(d1, d2), 0) + np.linalg.norm(np.maximum(np.stack([d1, d2], -1), 0), axis=-1)


def decal_scrap():
    sc = Scene(scrap_materials())
    sc.add(Shape(lambda p: p[:, 1], "ground", obj=0))  # the ground, for shadows
    obj = iter(range(1, 100))
    # Hex nut.
    sc.add(Shape(lambda p: np.maximum(sd_hex_prism(p, 2.4, 1.1), -sd_cyl(p, 1.1, 2.0)), "steel",
                 at=(-14, 1.1, -3), R=rot(yaw=12), obj=next(obj)))
    # Bolt lying down: hex head + threaded shank.
    bolt_R = rot(yaw=-25, roll=90)
    sc.add(Shape(lambda p: sd_hex_prism(p, 1.9, 0.9), "steel", at=(-4, 1.9, -8), R=bolt_R, obj=next(obj)))
    sc.add(Shape(lambda p: sd_cyl(p, 0.95, 4.2) + 0.15 * np.sin(p[:, 1] * 5.0), "dull",
                 at=np.array([-4, 1.9, -8]) + bolt_R @ np.array([0, -5.0, 0]), R=bolt_R, obj=next(obj)))
    # Washer.
    sc.add(Shape(lambda p: sd_ring(p, 1.0, 2.6, 0.35, 0.2), "steel", at=(9, 0.35, -9), obj=next(obj)))
    # Rusty gear.
    def gear(p):
        ang = np.arctan2(p[:, 2], p[:, 0])
        teeth = 1.0 * (np.cos(ang * 12) > 0.15)
        spokes = np.abs(np.sin(ang * 2)) < 0.35
        body = sd_ring(p, 1.5, 4.6 + teeth, 0.7, 0.15)
        holes = np.where(~spokes, sd_ring(p, 2.4, 3.7, 2.0, 0.0), 9.0)
        return np.maximum(np.maximum(body, -holes), -sd_cyl(p, 1.2, 1.0))
    sc.add(Shape(gear, "rust", at=(14, 0.7, 1), R=rot(yaw=8, pitch=6), obj=next(obj),
                 paint=lambda pl, pw, n: (np.where(fbm(pl * 0.8, 2, 3) > 0.62, "dull", "rust").astype(object), None)))
    # An open-ended wrench.
    wrench_R = rot(yaw=-20)
    sc.add(Shape(lambda p: sd_box(p, (5.0, 0.45, 0.75), 0.3), "steel", at=(-13, 0.45, 7), R=wrench_R, obj=next(obj)))
    def jaw(p):
        ring = sd_ring(p, 0.9, 2.1, 0.5, 0.2)
        gap = sd_box(p - np.array([1.8, 0, 0]), (1.6, 2.0, 0.95))
        return np.maximum(ring, -gap)
    head = np.array([-13.0, 0.5, 7.0]) + wrench_R @ np.array([-6.4, 0, 0])
    sc.add(Shape(jaw, "steel", at=head, R=wrench_R @ rot(yaw=180), obj=next(obj)))
    # Screws and a brass shell casing.
    sc.add(Shape(lambda p: sd_capsule(p, (0, 0, 0), (3.2, 0, 1.0), 0.5), "dull", at=(2, 0.5, 6), obj=next(obj)))
    sc.add(Shape(lambda p: sd_cyl(p, 1.0, 0.3), "dull", at=(1.7, 0.6, 6.1), R=rot(roll=80), obj=next(obj)))
    sc.add(Shape(lambda p: sd_cyl(p, 0.8, 2.0, 0.3), "brass", at=(6, 0.8, 9), R=rot(yaw=40, roll=90), obj=next(obj)))
    # Glass shards.
    for at, yaw in [((19, 0.25, -7), 20), ((-19, 0.25, 4), -40), ((22, 0.25, 10), 70)]:
        sc.add(Shape(lambda p: np.maximum(sd_box(p, (1.6, 0.25, 1.0)), (p[:, 0] + p[:, 2] * 1.2) - 0.8), "glass",
                     at=at, R=rot(yaw=yaw), obj=next(obj)))
    w, h = 50, 32
    # Rendered photo-real; the ground plane's shade becomes the see-through
    # shadows round the bits.
    sc.shapes = [s for s in sc.shapes if s.mat != "ground"]
    buf = sc.render(w, h, center=(0.0, 0.0), ground=True)
    img = pixr.to_photo(sc, buf, seed=404, shadow_alpha=0.7, edge=0.75)
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, "decal-4.png"))
    return img


# --- dry grass -----------------------------------------------------------------

def decal_dry_grass():
    rng = np.random.default_rng(505)
    c = Canvas(46, 26)
    soft_blob(c, 23, 20, 18, 4, 0.18, seed=5)
    straw = [E[1], E[2], E[3], E[4], E[5]]
    roots = clump(c, 23, 19, 17, 4, 55, straw, rng, tall=(3, 11), bend=4.5)
    # Seed heads on the tallest stalks; a couple of broken, bent-over ones.
    tall = sorted(roots, key=lambda r: -r[2])[:9:2]
    for x, y, h, b in tall:
        tx, ty = int(round(x + b)), int(round(y - h))
        for dy, dx, col in [(0, 0, E[4]), (1, 0, Y[0]), (2, 0, E[4]), (1, -1, E[3]), (3, 0, Y[0]), (2, 1, E[5])]:
            c.px(tx + dx, ty - dy, col)
    for x, y in [(9, 21), (34, 20)]:
        for i in range(7):
            c.px(x + i, y - 3 + i // 3, E[3] if i < 4 else E[4])
    # A few green shoots still coming through.
    clump(c, 20, 21, 6, 2, 6, [O[0], O[1], O[2]], rng, tall=(2, 4), bend=1.5)
    return c.save("decal-5")


def preview(images):
    ground = np.array(pixr.Image.open(os.path.join(HERE, "out", "environment", "background-1.png")).convert("RGBA"))
    tile = ground[120:240, 300:560].copy()
    x = 6
    for img in images:
        h, w = img.shape[:2]
        y = (tile.shape[0] - h) // 2
        region = tile[y:y + h, x:x + w].astype(float)
        a = img[..., 3:4] / 255.0
        region[..., :3] = img[..., :3] * a + region[..., :3] * (1 - a)
        tile[y:y + h, x:x + w] = region.astype(np.uint8)
        x += w + 4
    big = np.repeat(np.repeat(tile, 5, 0), 5, 1)
    pixr.save(big, os.path.join(PREV, "hd_decals.png"))


if __name__ == "__main__":
    imgs = [decal_weeds(), decal_flowers(), decal_oil(), decal_scrap(), decal_dry_grass()]
    preview(imgs)
    print("drew decals")
