"""What Siege's defense pictures share (defenses.py draws them): materials,
shapes, and rendering with the junkyard's ray-marcher from the game's 3/4
camera under the acts' one sun.

Every picture is a sheet of frames side by side, with the same frames'
shadows on the ground in a second row underneath (white, so the game can
tint them with the act's shadow colour and draw them under everything). In
each frame the middle of the build plate is at (width / 2, height - BELOW).
"""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
for folder in ("junkyard", "equipment", "."):
    sys.path.insert(0, os.path.join(ROOT, "pixel-art", folder))

import pixr  # noqa: E402
from pixr import (Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid,  # noqa: E402,F401
                  sd_ring, sd_torus, fbm, noise, cells, rot, RIGHT, UP, PHI)
from equipment_hd import emissive, glow, sd_crystal  # noqa: E402,F401
import turret as sentry  # noqa: E402

OUT = os.path.join(ROOT, "assets", "siege")
PREV = os.path.join(HERE, "previews")
BELOW = 32
SQUASH = math.sin(PHI)
LEAN = math.cos(PHI)
# Half the plate, in world units: it's as deep as it looks once squashed.
HALF_X = 16.0
HALF_Z = 16.0 / SQUASH
# Shadows as long and as slanted as the actors' (SLANT in game/visuals/sun_shadows.gd).
SUN = np.array([-0.55 * LEAN, 1.0, -0.34 * LEAN / SQUASH])
SUN /= np.linalg.norm(SUN)

RAMPS = {
    "steel": (["#2a2a36", "#3e3e4c", "#585866", "#787884", "#9e9ea6", "#c8c6c8", "#ecebe4"], dict(albedo=0.95, ks=0.5, shin=22)),
    "blade": (["#30343e", "#565e6c", "#8a94a2", "#b8c0ca", "#dfe4e8", "#ffffff"], dict(albedo=1.05, ks=0.9, shin=34)),
    "gunmetal": (["#18181f", "#24242e", "#33333f", "#464654", "#5e5e6c", "#7c7c88"], dict(albedo=1.0, ks=0.55, shin=24)),
    "iron": (["#17171b", "#26262c", "#3a3a42", "#53535c", "#70707a", "#95959c"], dict(albedo=1.0, ks=0.4, shin=16)),
    "black": (["#0e0e12", "#18181e", "#22222a", "#30303a", "#44444e", "#5c5c66"], dict(albedo=1.0, ks=0.6, shin=28)),
    "chrome": (["#262a36", "#4a5060", "#7a8292", "#aab2c0", "#d6dce4", "#f6f8fa"], dict(albedo=1.0, ks=0.8, shin=34)),
    "rubber": (["#101014", "#18181e", "#22222a", "#2e2e38", "#3c3c48"], dict(albedo=0.95, ks=0.18, shin=9)),
    "brass": (["#2c1c08", "#5a3a10", "#8e6418", "#c09428", "#e4c048", "#fff0a0"], dict(albedo=1.0, ks=0.8, shin=28)),
    "gold": (["#3a2408", "#6e4810", "#a87418", "#dca82c", "#f8d45c", "#fff4b8"], dict(albedo=1.05, ks=0.8, shin=26)),
    "copper": (["#3a1a16", "#6a2c1c", "#9a4a26", "#c4703a", "#e09a5a", "#f6c88e"], dict(albedo=1.0, ks=0.55, shin=20)),
    "rust": (["#1e100c", "#3a1c12", "#5e2e1a", "#864624", "#a86434", "#c48a54"], dict(albedo=0.95, ks=0.12, shin=8)),
    "olive": (["#161a0e", "#262c16", "#3a4220", "#52582c", "#6c7038", "#8c8c4c"], dict(albedo=1.0, ks=0.25, shin=14)),
    "hazard": (["#2a1a0a", "#5c380c", "#9c6410", "#d89814", "#f4c024", "#ffe070"], dict(albedo=1.0, ks=0.4, shin=18)),
    "orange": (["#2c1006", "#5e240a", "#983e10", "#d0621c", "#ee8a38", "#ffbc78"], dict(albedo=1.0, ks=0.4, shin=18)),
    "red": (["#2a0806", "#561008", "#8c1c0e", "#c03018", "#e25228", "#f68a50"], dict(albedo=1.0, ks=0.4, shin=18)),
    "lacquer": (["#1e0406", "#46080c", "#7a1014", "#ac1c1c", "#d63a2c", "#f47a58"], dict(albedo=1.0, ks=0.7, shin=30)),
    "enamel": (["#262834", "#464a58", "#727684", "#a2a6b0", "#cbced2", "#e9eae6"], dict(albedo=1.05, ks=0.5, shin=22)),
    "teal": (["#06201e", "#0c3c38", "#146058", "#20887a", "#46b49e", "#96e0c8"], dict(albedo=1.0, ks=0.4, shin=18)),
    "blue": (["#0a1430", "#142a58", "#1e4488", "#2e66b8", "#5a94dc", "#a0c8f4"], dict(albedo=1.0, ks=0.4, shin=18)),
    "purple": (["#160c28", "#2c1a4c", "#4a2c78", "#6e48a6", "#9a76cc", "#ccb0ec"], dict(albedo=1.0, ks=0.3, shin=14)),
    "stone": (["#1e2028", "#32353f", "#4a4e59", "#656973", "#868a90", "#b0b2b2"], dict(albedo=1.0, ks=0.08, shin=6)),
    "basalt": (["#0c0c14", "#171722", "#252533", "#363646", "#4c4c5e", "#6a6a7c"], dict(albedo=1.0, ks=0.3, shin=14)),
    "concrete": (["#2c2b2c", "#45433f", "#625e58", "#827c73", "#a29b90", "#c6c0b4"], dict(albedo=1.0, ks=0.05, shin=6)),
    "wood": (["#22120a", "#3c2212", "#5c381e", "#7e522c", "#a07242", "#c49a66"], dict(albedo=1.0, ks=0.08, shin=8)),
    "oldwood": (["#211b16", "#3a3028", "#574a3c", "#776854", "#968870", "#b8ac92"], dict(albedo=1.0, ks=0.05, shin=6)),
    "bark": (["#170f0a", "#2a1c12", "#42301f", "#5e4830", "#7c6446", "#9c8464"], dict(albedo=1.0, ks=0.04, shin=6)),
    "cutwood": (["#4a2e16", "#7a5228", "#a87a42", "#cfa262", "#e8c68a", "#fae6b8"], dict(albedo=1.05, ks=0.05, shin=6)),
    "jute": (["#2c2114", "#4c3a24", "#705838", "#947850", "#b6996c", "#d6be92"], dict(albedo=1.0, ks=0.02, shin=5)),
    "rope": (["#33240f", "#5a421e", "#846434", "#ac8a50", "#cfb078", "#ecd6a4"], dict(albedo=1.0, ks=0.03, shin=6)),
    "straw": (["#3a2a0e", "#6a4e1a", "#9c782a", "#cca444", "#ecce74", "#fff0b0"], dict(albedo=1.0, ks=0.05, shin=6)),
    "tar": (["#04040a", "#0a0a12", "#12121c", "#1c1c2a", "#2e2e42", "#565672"], dict(albedo=0.9, ks=1.1, shin=40)),
    "goo": (["#1c2c04", "#3a5a08", "#64900c", "#9cc418", "#cfec48", "#f6ffa8"], dict(albedo=1.05, ks=0.8, shin=30)),
    "grass": (["#0c1c10", "#183420", "#285434", "#40784e", "#6ca47c", "#b0d8b8"], dict(albedo=1.05, ks=0.7, shin=24)),
    "dirt": (["#120c08", "#22180f", "#362619", "#4e3926", "#694f38", "#886c50"], dict(albedo=0.95, ks=0.0, shin=5)),
    "violet": (["#1a0c2a", "#34145a", "#5a2296", "#8840d0", "#b77cf0", "#e6c8ff"], dict(albedo=1.0, ks=0.9, shin=30)),
    "ice": (["#123048", "#1e5478", "#3a86ac", "#6cb8d6", "#aee4f4", "#f0fdff"], dict(albedo=1.1, ks=0.9, shin=30)),
    "glass": (["#0c1a1c", "#183236", "#2c5254", "#4a7a78", "#80aea6", "#d0ece2"], dict(albedo=1.0, ks=1.0, shin=36)),
    # Lights: repainted by an overlay.
    "lamp": (["#401010", "#802020", "#c04040", "#ff8080"], dict(albedo=1.0)),
    "lamp2": (["#104010", "#208020", "#40c040", "#80ff80"], dict(albedo=1.0)),
}

GLOW_RED = ["#2a0004", "#6a0410", "#b0101c", "#ee2c2c", "#ff7a5a", "#ffd8c0"]
GLOW_GREEN = ["#021a0c", "#04501e", "#0a8a34", "#28d455", "#7cf48e", "#e2ffe6"]
GLOW_TOXIC = ["#142404", "#2e5a06", "#5c9c0c", "#9cdc1c", "#d8ff5c", "#fbffd0"]
GLOW_BLUE = ["#081838", "#0e3a86", "#1c6cd8", "#4aa8ff", "#a4dcff", "#f4fdff"]
GLOW_VIOLET = ["#1a0c2a", "#40146e", "#7430b8", "#a860ec", "#d4a8ff", "#fbf0ff"]
GLOW_AMBER = ["#3a1402", "#8a3a06", "#dc7a14", "#ffb43c", "#ffe08c", "#fffbe0"]
GLOW_WHITE = ["#8a8878", "#c8c4a8", "#f4f0d0", "#ffffff"]
GLOW_ICE = ["#1a5078", "#3a8ab4", "#74c4e4", "#b8ecfc", "#ffffff"]


def scene():
    return Scene({name: Material(ramp, **args) for name, (ramp, args) in RAMPS.items()})


# --- textures ----------------------------------------------------------------------

def worn(mat, seed=1, amp=0.2, scale=0.8, chip=None, chip_at=0.72, extra=None):
    """Mottled `mat`, chipped down to `chip`; extra(pl, n, m, mult) for more."""
    def paint(pl, pw, n):
        m = np.array([mat] * len(pl), object)
        mult = 1 - amp / 2 + amp * fbm(pl * scale + 31.7, 3, seed=seed)
        if chip:
            m[fbm(pl * 0.6 + 11.3, 3, seed=seed + 5) > chip_at] = chip
        if extra:
            m, mult = extra(pl, n, m, mult)
        return m, mult
    return paint


def rusty(mat="iron", seed=1, amount=0.5, extra=None):
    """Bare metal with rust blooming over it."""
    def more(pl, n, m, mult):
        bloom = fbm(pl * 0.55 + 7.1, 4, seed=seed + 40)
        m[bloom > 1.02 - amount] = "rust"
        if extra:
            m, mult = extra(pl, n, m, mult)
        return m, mult
    return worn(mat, seed, 0.26, 1.0, extra=more)


def grain(mat="wood", axis=0, seed=1, plank=0.0, across=2, extra=None):
    """Wood grain running along `axis`; planks `plank` wide side by side along
    `across`."""
    other = [k for k in (0, 1, 2) if k != axis]

    def paint(pl, pw, n):
        m = np.array([mat] * len(pl), object)
        q = np.zeros_like(pl)
        q[:, 0] = pl[:, axis] * 0.12
        q[:, 1] = pl[:, other[0]] * 1.4
        q[:, 2] = pl[:, other[1]] * 1.4
        mult = np.ones(len(pl))
        if plank:
            k = np.floor(pl[:, across] / plank)
            q[:, 0] += k * 9.7
            mult *= 0.86 + 0.26 * noise(np.stack([k, k * 0, k * 0], -1) + 0.5, seed + 3)
            gap = np.abs(np.mod(pl[:, across] / plank, 1.0) - 0.5) > 0.5 - 0.09
            mult = np.where(gap, mult * 0.45, mult)
        g = fbm(q, 4, seed=seed)
        mult *= 0.7 + 0.6 * g
        mult *= np.where(np.abs(np.mod(g * 7.0, 1.0) - 0.5) < 0.09, 0.78, 1.0)
        if extra:
            m, mult = extra(pl, n, m, mult)
        return m, mult
    return paint


def rough(mat="stone", seed=1, crack=True, extra=None):
    """Stone or concrete: blotches, pits, hairline cracks, grime low down."""
    def paint(pl, pw, n):
        m = np.array([mat] * len(pl), object)
        mult = 0.78 + 0.44 * fbm(pl * 0.35 + 3.3, 4, seed=seed)
        mult *= 0.9 + 0.2 * noise(pl * 2.3, seed + 2)
        if crack:
            _, edge = cells(pl * 0.09 + 5.5 + 0.5 * fbm(pl * 0.3, 2, seed=seed + 8)[:, None], seed=seed + 4)
            mult *= np.where(edge < 0.012, 0.6, 1.0)
        mult *= np.clip(0.78 + pw[:, 1] * 0.05, 0.78, 1.0)
        if extra:
            m, mult = extra(pl, n, m, mult)
        return m, mult
    return paint


def pits(seed=1, depth=0.35, scale=0.9):
    return lambda p: depth * fbm(p * scale, 3, seed=seed)


def weave(p):
    """Sacking: threads over and under."""
    return 0.10 * (np.sin(p[:, 0] * 5.2) * np.sin((p[:, 1] + p[:, 2]) * 5.2)) + 0.5 * fbm(p * 0.5, 2, seed=4)


def stripes(a="hazard", b="black", width=3.0, along=(0, 1), seed=1, chip="steel"):
    """Slanting hazard stripes over the two local axes `along`."""
    def extra(pl, n, m, mult):
        k = np.mod((pl[:, along[0]] + pl[:, along[1]]) / (2 * width), 1.0) < 0.5
        keep = m == a
        m[keep & k] = b
        return m, mult
    return worn(a, seed, 0.18, 0.8, chip=chip, chip_at=0.76, extra=extra)


# --- shapes ------------------------------------------------------------------------

def sd_cone(p, r, h):
    """Standing on y = 0, its point at h."""
    q = np.linalg.norm(p[:, [0, 2]], axis=-1)
    return np.maximum((q * h + p[:, 1] * r - r * h) / math.hypot(h, r), np.maximum(-p[:, 1], p[:, 1] - h))


def add(sc, sdf, mat, at=(0, 0, 0), R=None, paint=None, bump=None, bump_k=1.0, obj=None):
    return sc.add(Shape(sdf, mat, at=at, R=R, paint=paint, bump=bump, bump_k=bump_k, obj=obj))


def box(sc, half, at, mat, round_=0.5, **kw):
    return add(sc, lambda p: sd_box(p, half, min(round_, min(half) * 0.95)), mat, at, **kw)


def cyl(sc, r, half_h, at, mat, round_=0.3, **kw):
    return add(sc, lambda p: sd_cyl(p, r, half_h, min(round_, half_h * 0.9, r * 0.9)), mat, at, **kw)


def rod(sc, a, b, r, mat, **kw):
    return add(sc, lambda p: sd_capsule(p, a, b, r), mat, **kw)


def ball(sc, radii, at, mat, **kw):
    radii = (radii,) * 3 if np.isscalar(radii) else radii
    return add(sc, lambda p: sd_ellipsoid(p, radii) * 0.9, mat, at, **kw)


def spike(sc, at, to, r, mat="blade", **kw):
    """A cone from `at` to its point `to`."""
    at, to = np.asarray(at, float), np.asarray(to, float)
    y = to - at
    h = np.linalg.norm(y)
    y = y / h
    side = np.cross(y, [0.0, 0.0, 1.0])
    if np.linalg.norm(side) < 1e-3:
        side = np.array([1.0, 0.0, 0.0])
    side = side / np.linalg.norm(side)
    R = np.stack([side, y, np.cross(side, y)], -1)
    return add(sc, lambda p: sd_cone(p, r, h), mat, at, R=R, **kw)


def bag(sc, at, half=(7.5, 2.7, 4.6), yaw=0.0, seed=1, mat="jute", tint=1.0, obj=None):
    """A filled sandbag, its neck tied at one end."""
    half = np.asarray(half, float)

    def sdf(p):
        sag = 0.35 * np.cos(p[:, 0] / half[0] * 1.4)
        q = p.copy()
        q[:, 1] = p[:, 1] * (1.0 + 0.12 * np.abs(p[:, 0]) / half[0])
        return sd_box(q, half + [0, 0.1, 0], min(half) * 0.88) - sag * 0.5

    def extra(pl, n, m, mult):
        seam = np.abs(pl[:, 2] - half[2] * 0.15) < 0.28
        mult = mult * tint * np.where(seam & (pl[:, 1] > 0), 0.72, 1.0)
        mult *= np.where(np.abs(np.abs(pl[:, 0]) - half[0] * 0.86) < 0.35, 0.7, 1.0)
        return m, mult

    return add(sc, sdf, mat, at, R=rot(yaw=yaw), paint=worn(mat, seed, 0.3, 0.7, extra=extra), bump=weave,
               bump_k=0.8, obj=obj)


def log(sc, a, b, r, seed=1, mat="bark", ends="cutwood", obj=None):
    """A round log from a to b with bark, its sawn ends showing rings."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    y = b - a
    h = np.linalg.norm(y)
    y = y / h
    side = np.cross(y, [0.0, 0.0, 1.0])
    if np.linalg.norm(side) < 1e-3:
        side = np.array([1.0, 0.0, 0.0])
    side = side / np.linalg.norm(side)
    R = np.stack([side, y, np.cross(side, y)], -1)

    def paint(pl, pw, n):
        m = np.array([mat] * len(pl), object)
        q = np.stack([np.arctan2(pl[:, 2], pl[:, 0]) * 1.6, pl[:, 1] * 0.16, pl[:, 1] * 0], -1)
        mult = 0.68 + 0.64 * fbm(q + seed, 4, seed=seed)
        end = np.abs(pl[:, 1]) > h / 2 - 0.25
        rad = np.hypot(pl[:, 0], pl[:, 2])
        m[end] = ends
        mult = np.where(end, 0.82 + 0.2 * np.sin(rad * 4.5 + noise(pl, seed) * 2), mult)
        return m, mult

    return add(sc, lambda p: sd_cyl(p, r, h / 2, 0.4), mat, (a + b) / 2, R=R, paint=paint,
               bump=lambda p: 0.3 * fbm(np.stack([np.arctan2(p[:, 2], p[:, 0]) * 3, p[:, 1] * 0.3, p[:, 1] * 0], -1),
                                        3, seed=seed), obj=obj)


def rivets(sc, points, r=0.6, mat="chrome", obj=None):
    pts = np.asarray(points, float)

    def sdf(p):
        d = np.full(len(p), 1e9)
        for c in pts:
            d = np.minimum(d, np.linalg.norm(p - c, axis=-1) - r)
        return d
    return add(sc, sdf, mat, obj=obj)


# --- pictures ----------------------------------------------------------------------

class Prop:
    def __init__(self, name, w, h, frames, zoom, exposure, draw, pit=None):
        self.name, self.w, self.h, self.frames = name, w, h + BELOW - 24, frames
        self.zoom, self.exposure, self.draw, self.pit = zoom, exposure, draw, pit


PROPS = {}


def prop(name, w, h, frames=1, zoom=1.0, exposure=1.7, pit=None):
    """draw(frame) -> scene, or (scene, overlay(img, buf, project)). `pit`: half
    the width and depth of a hole in the ground, seen only through its mouth."""
    def register(draw):
        PROPS[name] = Prop(name, w, h, frames, zoom, exposure, draw, pit)
        return draw
    return register


def _bury(buf, ground, pit):
    outside = (np.abs(ground[..., 0]) > pit[0]) | (np.abs(ground[..., 2]) > pit[1])
    under = buf["depth"] > ground @ pixr.FWD + 300.0 + 0.4
    hide = outside & under & buf["alpha"]
    buf["alpha"][hide] = False
    buf["mat"][hide] = -1
    buf["obj"][hide] = -1
    buf["depth"][hide] = np.inf


def _ground(w, h, center, zoom, ss=2):
    sub = (np.arange(ss) + 0.5) / ss
    px = (np.arange(w)[:, None] + sub[None, :]).reshape(-1)
    py = (np.arange(h)[:, None] + sub[None, :]).reshape(-1)
    U, V = np.meshgrid((px - w / 2) / zoom + center[0], -(py - h / 2) / zoom + center[1])
    return np.stack([U.reshape(-1), np.zeros(U.size), -V.reshape(-1) / SQUASH], -1)


def shadow(sc, w, h, center, zoom):
    """How dark the ground is at each pixel (0..1)."""
    p = _ground(w, h, center, zoom)
    up = np.tile(np.array([0.0, 1.0, 0.0]), (len(p), 1))
    near, _ = sc.dist(p)
    dark = np.zeros(len(p))
    sel = near < 48
    lit = sc._shadow(p[sel] + up[sel] * 0.2, k=9.0, light_dir=SUN, floor=0.0)
    ao = sc._ao(p[sel], up[sel])
    dark[sel] = np.clip((1 - lit) * 0.5 + (1 - ao) * 0.5, 0, 0.68)
    return dark.reshape(h, 2, w, 2).mean((1, 3))


def frame(name, k):
    """One frame of prop `name`: (picture, shadow), both w x h RGBA."""
    it = PROPS[name]
    out = it.draw(k)
    sc, overlay = out if isinstance(out, tuple) else (out, None)
    w, h, zoom = it.w, it.h, it.zoom
    center = sentry.center_for((0, 0, 0), (w / 2, h - BELOW), w, h, zoom)
    buf = sc.render(w, h, center, zoom=zoom)
    if it.pit:
        _bury(buf, _ground(w, h, center, zoom, 1).reshape(h, w, 3), it.pit)
    img = pixr.to_photo(sc, buf, exposure=it.exposure, grade_it=False, seed=sum(map(ord, name)) + k)

    def project(p):
        return sentry.project(center, w, h, p, zoom)

    if overlay:
        overlay(img, buf, project)
    dark = shadow(sc, w, h, center, zoom)
    dark[buf["alpha"]] = 0.0
    shade = np.zeros((h, w, 4), np.uint8)
    shade[..., :3] = 255
    shade[..., 3] = np.where(dark > 0.03, np.round(dark * 255), 0)
    return img, shade


def light(sc, mat, ramp, fn=None, glow_at=None, radius=8.0, color="#ffffff", strength=0.5):
    """An overlay that makes `mat` glow: fn(x, y, light) 0..1 along `ramp`,
    and a soft light round the world point `glow_at`."""
    def overlay(img, buf, project):
        lit = buf["light"]
        f = fn or (lambda x, y, l: 0.45 + 0.55 * min(l, 1.0))
        emissive(img, buf, sc, mat, ramp, lambda x, y: f(x, y, lit[y, x]))
        if glow_at is not None:
            points = [glow_at] if np.isscalar(glow_at[0]) else glow_at
            for p in points:
                x, y = project(p)
                glow(img, x, y, radius, color, strength)
    return overlay


def together(*overlays):
    def overlay(img, buf, project):
        for o in overlays:
            o(img, buf, project)
    return overlay


def save(name, frames):
    """Crops (keeping the plate's middle where it is) and writes the sheet."""
    pics = [f[0] for f in frames]
    shades = [f[1] for f in frames]
    h, w = pics[0].shape[:2]
    used = np.zeros((h, w), bool)
    for f in pics + shades:
        used |= f[..., 3] > 0
    ys, xs = np.nonzero(used)
    if xs.min() == 0 or xs.max() == w - 1 or ys.min() == 0 or ys.max() == h - 1:
        print("  warning: %s touches its canvas edge (x %d..%d of %d, y %d..%d of %d)" % (
            name, xs.min(), xs.max(), w, ys.min(), ys.max(), h))
    side = int(max(w // 2 - xs.min(), xs.max() + 1 - w // 2))
    x0, x1, y0 = w // 2 - side, w // 2 + side, int(ys.min())
    row = [np.concatenate([p[y0:, x0:x1] for p in rows], axis=1) for rows in (pics, shades)]
    sheet = Image.fromarray(np.concatenate(row, axis=0), "RGBA")
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name.replace("_", "-") + ".png")
    sheet.save(path)
    print("%s: %d x %dx%d" % (os.path.basename(path), len(frames), 2 * side, h - y0))
    return sheet


def aim_R(k, frames):
    return sentry.head_R(2 * math.pi * k / frames)
