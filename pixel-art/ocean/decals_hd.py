"""High-detail floor decals for the ocean act (scripts/braid/braid_decal.gd).

Copied from the meadow's decals_hd.py (same Canvas, blades and clumps),
reworked for a sea floor. No outlines: they're painted onto the ground.
Shadows are see-through (INK at partial alpha) so they darken whichever
ground tone is under them; everything else lies under the same water as
the ground (water.py's veil), then the act's grade. Each keeps its
junkyard variant's role (the strips' decal nodes pick by variant):

  decal-1  seagrass: a tall clump of ribbon blades with a kelp frond
           (plants: placed at the foot of walls)
  decal-2  anemones: a cluster of sea anemones (rings of tentacles in pink,
           green and violet) and a small orange sponge; a lighter veil and
           a softer chroma knee keep them a colour accent
  decal-3  algal silt: a flat, dark mat of algae on silt, worm casts and
           burrow holes (the junkyard's oil stain: a flat, dark patch)
  decal-4  shells and pebbles: cockles, a clam, pebbles and a starfish
           (rendered in 3D with real cast shadows)
  decal-5  wrack: olive-brown bladder wrack with its air bladders (the
           junkyard's dry grass: a duller, browner plant)

python3 decals_hd.py  -> out/environment/decal-*.png, previews/hd_decals.png
"""
import math, os
import numpy as np

import pixr
from pixr import Material, Scene, Shape, sd_ellipsoid, rot, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade_image, to_oklab, from_oklab
from water import veil as veil_fn

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
WA, TE, SA, KE, CO, GO, VI, S, WO = (RAMPS[k] for k in
                                     ("water", "teal", "sand", "kelp", "coral", "gold", "violet", "stone", "wood"))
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

    def save(self, name, veil=1.0, **grade_kw):
        """Adds a little per-pixel variation to the opaque pixels (so they
        sit in the full-colour ground), puts them under the water's veil
        (water.py; `veil` its strength; INK shadows are left alone, they
        darken whatever is under them), grades everything (grade_kw: the
        grade's strengths, e.g. a softer chroma knee for anemones), saves."""
        rng = np.random.default_rng(len(name) * 31 + ord(name[-1]))
        solid = self.a[..., 3] == 255
        jitter = 1 + 0.07 * rng.standard_normal(solid.shape)
        rgb = self.a[..., :3].astype(float)
        rgb[solid] *= jitter[solid][:, None]
        seen = (self.a[..., 3] > 0) & ~np.all(self.a[..., :3] == hex_rgb(INK), -1)
        rgb[seen] = veil_fn(rgb[seen], veil)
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


def ribbon(c, x0, y0, height, bend, ramp, rng, width=2):
    """A seagrass blade: a flat ribbon `width` px wide, its far edge a shade
    darker, swaying `bend` px by its tip."""
    steps = max(2, int(height * 1.6))
    tint = (1 + 0.1 * rng.standard_normal()) * (1 + 0.06 * rng.standard_normal() * np.array([0.6, 1.0, -0.4]))
    for i in range(steps + 1):
        t = i / steps
        x = x0 + bend * math.sin(t * 1.6) / math.sin(1.6)
        y = y0 - height * t
        c.px(x, y, mix(ramp, 0.15 + 0.85 * t, tint))
        if width > 1 and t < 0.9:
            c.px(x + 1, y, mix(ramp, 0.05 + 0.7 * t, tint))


def decal_seagrass():
    """A clump of tall seagrass, darker than the scattered tufts in the
    sand, swaying with the current, and a broad kelp frond across it."""
    rng = np.random.default_rng(101)
    c = Canvas(44, 30)
    soft_blob(c, 22, 24, 17, 4.5, 0.28, seed=1)
    green = [KE[0], KE[1], KE[1], KE[2], "#b4dc84"]
    roots = []
    for _ in range(26):
        x, y = 22 + rng.uniform(-15, 15), 25 + rng.uniform(-3, 3)
        roots.append((x, y, rng.uniform(6, 18) * (1 - abs(x - 22) / 30), rng.uniform(1.0, 5.0)))
    for x, y, h, b in roots:
        c.shade(x + 1, y + 1, 0.3)
    for x, y, h, b in sorted(roots, key=lambda r: r[1]):
        ribbon(c, x, y, h, b, green, rng, width=2 if h > 9 else 1)
    # A kelp frond: a broad, ruffled golden-brown blade with a midrib.
    x0, y0 = 30, 26
    for i in range(30):
        t = i / 29
        cx = x0 - 18 * t + 2 * math.sin(t * 5)
        cy = y0 - 10 * t - 3 * math.sin(t * 3)
        half = 2.4 * math.sin(math.pi * min(0.1 + t, 1.0)) + 0.4
        for k in np.arange(-half, half + 0.1, 0.5):
            ruffle = 0.15 * math.sin(k * 3 + t * 20)
            col = mix([WO[0], GO[0], GO[1]], 0.35 + 0.3 * (k < 0) + ruffle + 0.2 * t)
            c.px(cx + k * 0.4, cy + k, col)
        c.px(cx, cy, mix([WO[0], GO[0], GO[1]], 0.85))
    return c.save("decal-1", veil=0.8)


def anemone(c, cx, cy, r, ramp, rng, mouth):
    """Seen from above: a disc ringed with tentacles that radiate out and
    curl, dark at the root, glowing at the tips, the mouth in the middle."""
    soft_blob(c, cx + 1.5, cy + 1.5, r + 1, r * 0.8 + 1, 0.35, seed=int(cx))
    n = int(10 + r * 3)
    for k in range(n):
        ang = 2 * math.pi * k / n + rng.uniform(-0.15, 0.15)
        length = r * rng.uniform(0.85, 1.15)
        for s in np.arange(0.35 * r, length, 0.5):
            t = s / length
            a2 = ang + 0.25 * t * t
            lit = 0.15 * math.cos(a2 + 2.3)          # the top-left side catches the light
            c.px(cx + math.cos(a2) * s, cy + math.sin(a2) * s * 0.8, mix(ramp, 0.25 + 0.7 * t + lit))
    for y in range(int(cy - r * 0.4), int(cy + r * 0.4) + 1):
        for x in range(int(cx - r * 0.4), int(cx + r * 0.4) + 1):
            if math.hypot(x - cx, (y - cy) / 0.8) <= r * 0.38:
                c.px(x, y, mix(ramp, 0.35))
    c.px(cx, cy, mouth)
    c.px(cx + 1, cy, mouth)


def decal_anemones():
    rng = np.random.default_rng(202)
    c = Canvas(42, 32)
    soft_blob(c, 21, 18, 18, 11, 0.16, seed=2)
    anemone(c, 13, 13, 7, [CO[0], "#c04a6a", "#e87a9a", "#f8c0cc"], rng, "#6a1a2a")
    anemone(c, 28, 20, 6, [KE[0], TE[1], "#7ad8b0", "#d0f4d8"], rng, "#1e3a2a")
    anemone(c, 33, 9, 4, [VI[0], VI[1], VI[2], "#e8d0f4"], rng, "#2a1a3a")
    anemone(c, 10, 25, 3.5, [CO[0], CO[1], CO[2], CO[3]], rng, "#4a1a1a")
    # A small orange encrusting sponge, pitted with pores.
    for y in range(22, 29):
        for x in range(18, 26):
            d = math.hypot((x - 21.5) / 4, (y - 25.5) / 3.2) + (noise(np.array([[x * 0.6, y * 0.6, 4.0]]), 4)[0] - 0.5) * 0.5
            if d < 1:
                pore = (x * 7 + y * 3) % 5 == 0
                col = mix([GO[0], CO[2], GO[1]], 0.3 + 0.5 * (1 - d) - 0.25 * ((x - 21.5) + (y - 25.5)) / 6)
                c.px(x, y, col * (0.55 if pore else 1.0))
    return c.save("decal-2", veil=0.55, chroma_knee=0.16, chroma_scale=1.0)


def decal_silt():
    """A flat patch of dark silt under a mat of brown-green algae, the odd
    worm cast (coiled sand) and burrow hole: the junkyard oil stain's role,
    a flat dark patch that breaks up the sand."""
    rng = np.random.default_rng(303)
    c = Canvas(46, 30)
    cx, cy = 23, 15
    for y in range(c.h):
        for x in range(c.w):
            p = np.array([[x * 0.12, y * 0.2, 0.0]])
            d = math.hypot((x - cx) / 20.0, (y - cy) / 12.0) + (fbm(p, 3, 7)[0] - 0.5) * 0.7
            if d > 1.0:
                continue
            if d > 0.72:                       # the edge: see-through, darkens the sand
                c.px(x, y, INK, 0.18 + 0.3 * (1.0 - d) / 0.28)
            else:
                m = fbm(np.array([[x * 0.45, y * 0.45, 3.0]]), 3, 9)[0]
                col = mix([SH, KE[0], SA[0], KE[1]], 0.15 + 0.7 * m)
                c.px(x, y, col * (0.85 + 0.25 * rng.random()))
    # Worm casts: little coils of pale sand.
    for wx, wy in [(14, 11), (30, 17), (22, 21)]:
        for k in range(9):
            ang = k * 0.9
            r = 0.6 + k * 0.22
            c.px(wx + math.cos(ang) * r * 1.3, wy + math.sin(ang) * r, mix([SA[1], SA[2], SA[3]], 0.3 + 0.07 * k))
    # Burrow holes: dark pits with a pale rim on the lit side.
    for hx, hy in [(19, 15), (33, 11), (11, 18), (27, 9)]:
        c.px(hx, hy, INK)
        c.px(hx + 1, hy, INK, 0.8)
        c.px(hx - 1, hy - 1, SA[2])
    return c.save("decal-3")


def decal_shells():
    mats = {
        "cockle": Material(["#6a5a48", "#a89478", "#d8c8a8", "#f0e6d0"], albedo=0.95, ks=0.3, shin=18, dither=0.2),
        "pink": Material(["#7a4a4a", "#b87a76", "#e0b0a4", "#f4dcd0"], albedo=0.95, ks=0.3, shin=18, dither=0.2),
        "clam": Material(["#3a3448", "#5a5068", "#8a7c94", "#c4b8c8"], albedo=0.9, ks=0.5, shin=24, dither=0.15),
        "pebble": Material([SH, S[0], S[1], S[2]], albedo=0.9, ks=0.2, shin=14, dither=0.2),
        "sandy": Material([SH, SA[0], SA[1], SA[2]], albedo=0.9, ks=0.1, dither=0.2),
    }
    sc = Scene(mats)

    def ribs(base, seed):
        def f(pl, pw, n):
            ang = np.arctan2(pl[:, 2], pl[:, 0])
            groove = np.sin(ang * 14) > 0.55
            out = np.full(len(pl), base, object)
            return out, np.where(groove, 0.72, 1.0)
        return f

    items = [  # (x, z, radii, yaw, seed, material, paint)
        (-12, -3, (4.2, 1.8, 3.6), 20, 1, "cockle", ribs("cockle", 1)),
        (3, -5, (3.4, 1.5, 3.0), -40, 2, "pink", ribs("pink", 2)),
        (11, 3, (4.6, 1.6, 2.8), 60, 3, "clam", None),
        (-4, 5, (2.6, 1.6, 2.2), 0, 4, "pebble", None),
        (-18, 6, (2.0, 1.2, 1.7), 30, 5, "sandy", None),
        (18, -4, (2.2, 1.3, 1.9), 10, 6, "pebble", None),
        (5, 7, (1.6, 1.0, 1.4), 0, 7, "cockle", None),
    ]
    for k, (x, z, radii, yaw, seed, mat, paint) in enumerate(items):
        sunk = radii[1] * 0.3
        sc.add(Shape(lambda p, r=radii, s=seed: sd_ellipsoid(p, r) + 0.2 * (fbm(p * 0.8, 2, s) - 0.5),
                     mat, at=(x, radii[1] - sunk, z), R=rot(yaw=yaw), obj=k + 1, paint=paint))
    buf = sc.render(46, 28, center=(0.5, 0.0), ground=True, zoom=1.45)
    img = pixr.to_photo(sc, buf, seed=404, shadow_alpha=0.55, edge=0.75, exposure=1.25, grade_it=False)
    c = Canvas(46, 28)
    c.a = img
    # A starfish lying beside them (drawn flat: it hugs the floor).
    sx, sy = 33, 20
    for k in range(5):
        ang = -math.pi / 2 + k * 2 * math.pi / 5 + 0.3
        for s in np.arange(0, 5.5, 0.5):
            t = s / 5.5
            col = mix([CO[0], CO[1], CO[2], CO[3]], 0.75 - 0.4 * t + 0.15 * math.cos(ang + 2.3))
            c.px(sx + math.cos(ang) * s, sy + math.sin(ang) * s * 0.85, col)
        c.shade(sx + math.cos(ang) * 5.5 + 1, sy + math.sin(ang) * 4.7 + 1, 0.3)
    c.px(sx, sy, CO[3])
    return c.save("decal-4", veil=0.75)


def decal_wrack():
    """Olive-brown bladder wrack: forked, flattened fronds with paired air
    bladders, duller than the seagrass (the dry grass's role)."""
    rng = np.random.default_rng(505)
    c = Canvas(46, 26)
    soft_blob(c, 23, 19, 18, 4.5, 0.2, seed=5)
    olive = [WO[0], "#6a5a2a", "#8a7a3a", "#a89a52", "#c8ba72"]

    def frond(x, y, ang, length, depth):
        for s in np.arange(0, length, 0.5):
            t = s / length
            px, py = x + math.cos(ang) * s, y + math.sin(ang) * s
            c.px(px, py, mix(olive, 0.35 + 0.45 * t + 0.1 * math.cos(ang + 2.3)))
            c.px(px + 1, py, mix(olive, 0.2 + 0.35 * t))
            if depth > 0 and abs(s - length * 0.5) < 0.3:
                for side in (-1, 1):            # a pair of air bladders
                    bx, by = px + side * 1.5 * math.sin(ang), py - side * 1.5 * math.cos(ang)
                    c.px(bx, by, mix(olive, 0.85))
                    c.px(bx + 0.7, by + 0.7, mix(olive, 0.45))
        ex, ey = x + math.cos(ang) * length, y + math.sin(ang) * length
        if depth > 0:
            spread = rng.uniform(0.35, 0.6)
            frond(ex, ey, ang - spread, length * 0.75, depth - 1)
            frond(ex, ey, ang + spread, length * 0.75, depth - 1)

    for x, y, ang in [(12, 22, -1.9), (22, 23, -1.5), (32, 22, -1.2), (17, 23, -2.4), (28, 23, -0.7),
                      (38, 21, -1.0), (7, 21, -2.2)]:
        c.shade(x + 1, y + 1, 0.3)
        frond(x, y, ang + rng.uniform(-0.2, 0.2), rng.uniform(5, 8), 2)
    return c.save("decal-5", veil=0.85)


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


DECALS = [decal_seagrass, decal_anemones, decal_silt, decal_shells, decal_wrack]


def main():
    imgs = [make() for make in DECALS]
    preview(imgs)
    print("drew decals")


if __name__ == "__main__":
    main()
