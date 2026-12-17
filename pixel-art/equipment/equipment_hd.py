"""Photo-real pixel art for equipment and pickups that show up in every act,
rendered with the junkyard's ray-marcher (pixel-art/junkyard/pixr.py: lit
from the top left, seen from above at the props' angle, soft edges and a
baked-in ground shadow). Not put through any act's grade, since they appear
in every act.

  tesla_coil.png          a standing tesla coil: steel plinth, copper
                          primary turns, a copper-wound column and a polished
                          toroid on top (scripts/equipment/tesla_coil.gd)
  gravity_well.png        the gravity well's floor vortex: violet spiral
                          arms of dust being dragged in (drawn stretched to
                          the well's radius)
  gravity_well_core.png   its emitter: a dark puck with a glowing ring and
                          three prongs holding a violet singularity
  healing_core.png        the Healing Bubble's emitter: a white enamel medical
                          puck with a red band, a glowing green ring and a
                          green glass lens (scripts/equipment/healing_bubble.gd)
  healing_cross.png       the green glass cross that floats over it
  resource-a/b/c.png      resource pickups: a small glowing blue crystal
                          cluster, three ways round (scripts/resource_pickup.gd)
  resource_icon.png       the same crystal, big, for the UI
                          (scripts/ui/resource_icon.gd)

    python3 pixel-art/equipment/equipment_hd.py [name ...]

Writes into assets/weapons/equipment/ (resources: assets/pickups/), and
zoomed previews into previews/. Prints the anchor numbers the scripts use.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))

import pixr  # noqa: E402
from pixr import (Material, Scene, Shape, sd_cyl, sd_capsule, sd_torus,  # noqa: E402
                  noise, fbm, rot, RIGHT, UP)
from grade import to_oklab, from_oklab  # noqa: E402

EQUIP = os.path.join(ROOT, "assets", "weapons", "equipment")
PICKUPS = os.path.join(ROOT, "assets", "pickups")
PREV = os.path.join(HERE, "previews")

# Ramps, dark -> light (hue-shifted: cool shadows, warm lights).
INK = "#1a1622"
STEEL = ["#2a2a36", "#3e3e4c", "#585866", "#787884", "#9e9ea6", "#c8c6c8", "#ecebe4"]
GUNMETAL = ["#18181f", "#24242e", "#33333f", "#464654", "#5e5e6c", "#7c7c88"]
COPPER = ["#3a1a16", "#6a2c1c", "#9a4a26", "#c4703a", "#e09a5a", "#f6c88e"]
CHROME = ["#262a36", "#4a5060", "#7a8292", "#aab2c0", "#d6dce4", "#f6f8fa"]
CERAMIC = ["#2c1e22", "#4a2e2a", "#6c4234", "#8c5a40", "#a8744e"]
VIOLET = ["#1a0c2a", "#34145a", "#5a2296", "#8840d0", "#b77cf0", "#e6c8ff"]
ENAMEL = ["#262834", "#464a58", "#727684", "#a2a6b0", "#cbced2", "#e9eae6", "#fbfaf4"]
MED_RED = ["#2a0a10", "#5a1018", "#8e1a22", "#c42a2c", "#e65446", "#ff9480"]
MED_GREEN = ["#021a0c", "#04401a", "#08702a", "#10a63c", "#2ad458", "#7cf48e", "#d8ffdc"]
CRYSTAL = ["#0a1640", "#11286e", "#1a44a8", "#2a6ad8", "#5aa2f4", "#a8d8ff", "#eef8ff"]


def _hex(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def _mats(**kw):
    out = {}
    for name, (ramp, args) in kw.items():
        m = Material(ramp, **args)
        out[name] = m
    return out


def render(scene, w, h, name, out_dir, anchor_world=(0, 0, 0), zoom=1.0, center=None,
           exposure=1.55, ground=True, overlay=None, margin=1, seed=0):
    """Renders `scene` to a w x h picture, standing on the bottom edge (or
    at `center`). Returns (img, buf, project) where project(world point)
    gives its pixel position."""
    if center is None:
        center, size = pixr.fit_center(scene, w, h, margin, "bottom", zoom)
        if size[0] > w or size[1] > h - margin:
            print("  warning: %s is %dx%d, canvas %dx%d" % (name, size[0], size[1], w, h))
    buf = scene.render(w, h, center, zoom=zoom, ground=ground)
    img = pixr.to_photo(scene, buf, exposure=exposure, seed=seed or sum(map(ord, name)), grade_it=False)

    def project(p):
        p = np.asarray(p, float)
        u, v = p @ RIGHT, p @ UP
        return ((u - center[0]) * zoom + w / 2, -(v - center[1]) * zoom + h / 2)

    if overlay:
        overlay(img, buf, project)
    save(img, out_dir, name)
    return img, buf, project


def save(img, out_dir, name, zoom=8):
    os.makedirs(out_dir, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(out_dir, name + ".png"))
    os.makedirs(PREV, exist_ok=True)
    pic = Image.fromarray(img, "RGBA")
    bg = Image.new("RGBA", (pic.width + 4, pic.height + 4), (88, 84, 76, 255))
    bg.alpha_composite(pic, (2, 2))
    bg.resize((bg.width * zoom, bg.height * zoom), Image.NEAREST).save(os.path.join(PREV, name + ".png"))


def emissive(img, buf, scene, mat, ramp, fn):
    """Repaints pixels of material `mat` as light sources: fn(x, y) gives
    0..1 along `ramp` (blended in OKLab)."""
    if mat not in scene.names:
        return
    idx = scene.names.index(mat)
    lab = to_oklab(np.array([_hex(c) for c in ramp], float))
    ys, xs = np.nonzero(buf["alpha"] & (buf["mat"] == idx))
    for y, x in zip(ys, xs):
        f = float(np.clip(fn(x, y), 0, 1)) * (len(ramp) - 1)
        i = min(int(f), len(ramp) - 2)
        t = f - i
        rgb = from_oklab((lab[i] * (1 - t) + lab[i + 1] * t)[None])[0]
        img[y, x, :3] = np.clip(np.round(rgb), 0, 255)


def glow(img, cx, cy, radius, color, strength):
    """Adds a soft light around (cx, cy): brightens what's there, and lays
    see-through light on empty pixels."""
    h, w = img.shape[:2]
    col = np.array(_hex(color), float)
    for y in range(h):
        for x in range(w):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) / radius
            if d >= 1:
                continue
            k = strength * (1 - d) ** 2
            if img[y, x, 3] == 255:
                img[y, x, :3] = np.clip(img[y, x, :3] + col * k * 0.6, 0, 255)
            else:
                a0 = img[y, x, 3] / 255.0
                a1 = min(1.0, k * 0.9)
                out_a = a1 + a0 * (1 - a1)
                if out_a <= 0:
                    continue
                rgb = (col * a1 + img[y, x, :3] * a0 * (1 - a1)) / out_a
                img[y, x, :3] = np.clip(rgb, 0, 255)
                img[y, x, 3] = int(round(out_a * 255))


# --- tesla coil ----------------------------------------------------------------

COLUMN_TOP = 24.0
TOROID_Y = 25.6


def tesla_coil():
    mats = _mats(
        plinth=(GUNMETAL, dict(albedo=0.9, ks=0.35, shin=14)),
        steel=(STEEL, dict(albedo=0.95, ks=0.5, shin=22)),
        bolt=(CHROME, dict(albedo=1.0, ks=0.7, shin=30)),
        copper=(COPPER, dict(albedo=1.0, ks=0.55, shin=20)),
        enamel=(COPPER, dict(albedo=0.8, ks=0.3, shin=12)),
        ceramic=(CERAMIC, dict(albedo=0.95, ks=0.45, shin=18)),
        chrome=(CHROME, dict(albedo=0.8, ks=0.8, shin=30)),
    )
    sc = Scene(mats)

    def plinth_paint(pl, pw, n):
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        m = np.array(["plinth"] * len(pl), object)
        mult = 0.9 + 0.2 * fbm(pl * 0.9, 3, seed=3)
        # Six bolts round the top.
        top = pl[:, 1] > 0.9
        k = np.mod(theta / (2 * math.pi) * 6 + 0.25, 1.0)
        bolt = top & (np.abs(r - 6.0) < 0.85) & (np.abs(k - 0.5) < 0.12)
        m[bolt] = "bolt"
        # A worn edge.
        mult[(r > 7.0) & top] *= 1.15
        return m, mult

    sc.add(Shape(lambda p: sd_cyl(p, 8.0, 1.6, 0.6), "plinth", at=(0, 1.6, 0), paint=plinth_paint))
    sc.add(Shape(lambda p: sd_cyl(p, 5.2, 1.0, 0.4), "steel", at=(0, 4.0, 0)))

    # Primary: two thick copper turns round the foot of the column.
    for i, y in enumerate((5.8, 7.4)):
        sc.add(Shape(lambda p, R=5.3 - i * 0.3: sd_torus(p, R, 0.75), "copper", at=(0, y, 0)))

    def column_paint(pl, pw, n):
        y = pl[:, 1]
        m = np.array(["copper"] * len(pl), object)
        # Fine winding: thin dark gaps between turns, a slight spiral.
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        turn = np.mod(y * 0.42 + theta / (2 * math.pi), 1.0)
        mult = np.where(turn < 0.4, 0.5, 1.15) * (0.92 + 0.16 * noise(pl * 2.0, 7))
        # Ceramic insulator collars at both ends.
        m[(y < -7.6) | (y > 7.9)] = "ceramic"
        mult[(y < -7.6) | (y > 7.9)] = 1.0
        return m, mult

    mid = (5.0 + COLUMN_TOP) / 2
    sc.add(Shape(lambda p: sd_cyl(p, 2.9, (COLUMN_TOP - 5.0) / 2, 0.3), "copper", at=(0, mid, 0),
                 paint=column_paint))
    sc.add(Shape(lambda p: sd_torus(p, 5.0, 1.8), "chrome", at=(0, TOROID_Y, 0)))
    sc.add(Shape(lambda p: sd_cyl(p, 1.6, 1.0, 0.4), "steel", at=(0, TOROID_Y, 0)))
    sc.add(Shape(lambda p: np.linalg.norm(p, axis=-1) - 1.1, "chrome", at=(0, TOROID_Y + 1.6, 0)))

    img, buf, project = render(sc, 22, 34, "tesla_coil", EQUIP, margin=1)
    base = project((0, 0, 0))
    top = project((0, TOROID_Y, 0))
    tip = project((0, TOROID_Y + 3.3, 0))
    print("tesla_coil: base", base, "toroid", top, "tip", tip,
          "toroid half-width px", 5.0 + 1.8)
    return img


# --- gravity well ----------------------------------------------------------------

def gravity_core():
    mats = _mats(
        puck=(GUNMETAL, dict(albedo=0.95, ks=0.4, shin=16)),
        trim=(STEEL, dict(albedo=0.95, ks=0.55, shin=24)),
        ring=(VIOLET, dict(albedo=1.0)),
        prong=(STEEL, dict(albedo=0.9, ks=0.6, shin=26)),
        core=(VIOLET, dict(albedo=1.0)),
    )
    sc = Scene(mats)

    def puck_paint(pl, pw, n):
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        m = np.array(["puck"] * len(pl), object)
        top = pl[:, 1] > 1.2
        m[top & (np.abs(r - 5.6) < 0.7)] = "ring"
        m[(r > 7.6)] = "trim"
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        vent = top & (r < 4.4) & (r > 2.0) & (np.mod(theta / (2 * math.pi) * 12, 1.0) < 0.35)
        mult = (0.9 + 0.2 * fbm(pl * 0.8, 3, seed=11)) * np.where(vent, 0.6, 1.0)
        return m, mult

    sc.add(Shape(lambda p: sd_cyl(p, 8.4, 1.7, 0.7), "puck", at=(0, 1.7, 0), paint=puck_paint))
    for k in range(3):
        a = math.radians(90 + k * 120)
        base = (math.cos(a) * 6.4, 3.0, math.sin(a) * 6.4)
        tip = (math.cos(a) * 3.6, 9.4, math.sin(a) * 3.6)
        sc.add(Shape(lambda p, b=base, t=tip: sd_capsule(p, b, t, 0.85), "prong"))
    core_y = 11.0
    sc.add(Shape(lambda p: np.linalg.norm(p, axis=-1) - 3.0, "core", at=(0, core_y, 0)))

    def overlay(img, buf, project):
        cx, cy = project((0, core_y, 0))
        emissive(img, buf, sc, "core", ["#0c0614"] + VIOLET[1:],
                 lambda x, y: 1.0 - math.hypot(x + 0.5 - (cx - 1.0), y + 0.5 - (cy - 1.0)) / 4.2)
        rx, ry = project((0, 3.4, 0))
        emissive(img, buf, sc, "ring", VIOLET,
                 lambda x, y: 0.55 + 0.35 * (1 - abs(y + 0.5 - ry) / 4.0))
        glow(img, cx, cy, 8.0, "#b070ff", 0.55)

    img, buf, project = render(sc, 22, 26, "gravity_well_core", EQUIP, overlay=overlay, margin=1)
    print("gravity_well_core: base", project((0, 0, 0)), "core", project((0, core_y, 0)))
    return img


def gravity_field(size=224, seed=5):
    """The floor vortex (top down): spiral arms of violet dust and debris
    streaks dragged in, a dark pit in the middle, fading out at the rim."""
    rng = np.random.default_rng(seed)
    c = size / 2
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    dx, dy = xx - c, yy - c
    r = np.hypot(dx, dy) / c                 # 0 centre .. 1 rim
    theta = np.arctan2(dy, dx)
    lr = np.log(np.maximum(r, 0.02))
    # Log-spiral coordinates: arms curl in anticlockwise.
    twist = 2.4
    s = theta + twist * lr
    p3 = np.stack([np.cos(s) * 3.0, np.sin(s) * 3.0, lr * 4.0], -1)
    warp = fbm(p3 * 0.9, 4, seed=seed)
    arms = 0.5 + 0.5 * np.cos(3 * (s + 1.4 * (warp - 0.5)))
    arms = arms ** 1.6
    # Streaks along the spiral: noise stretched along it.
    streak_p = np.stack([np.cos(s) * 14.0, np.sin(s) * 14.0, lr * 1.2], -1)
    streaks = fbm(streak_p, 3, seed=seed + 4)
    dust = fbm(np.stack([dx / 9.0, dy / 9.0, np.zeros_like(dx)], -1), 4, seed=seed + 9)
    density = np.clip(0.55 * arms + 0.55 * (streaks - 0.35) + 0.25 * (dust - 0.5), 0, 1)
    # Brighter toward the middle (dragged together), the pit itself dark.
    inner = np.clip(1.25 - r, 0, 1)
    light = density * (0.35 + 0.85 * inner)
    pit = np.clip((r - 0.06) / 0.10, 0, 1)
    rim = np.exp(-((r - 0.17) / 0.035) ** 2)      # bright lensing ring round the pit
    light = light * pit + 0.9 * rim
    light += rng.normal(0, 0.035, light.shape)       # grain
    light = np.clip(light, 0, 1)
    ramp = ["#0a0612", "#1c0c34", "#341656", "#56208a", "#7e3cc0", "#a874e6", "#dcc2ff", "#fbf2ff"]
    lab = to_oklab(np.array([_hex(x) for x in ramp], float))
    f = light * (len(ramp) - 1)
    i = np.clip(np.floor(f).astype(int), 0, len(ramp) - 2)
    t = (f - i)[..., None]
    rgb = from_oklab((lab[i] * (1 - t) + lab[i + 1] * t).reshape(-1, 3)).reshape(size, size, 3)
    alpha = np.clip(0.22 + 0.85 * light, 0, 1)
    alpha *= np.clip((1.0 - r) / 0.18, 0, 1) ** 1.3          # fade at the rim
    alpha = np.where(r < 0.06, 0.92, alpha)                   # the pit is solid dark
    img = np.zeros((size, size, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = np.clip(np.round(alpha * 255), 0, 255)
    # Debris caught in the pull: specks of grit and lit sparks, thicker in
    # the arms and toward the middle.
    n = int(size * size * 0.035)
    px = rng.integers(0, size, n)
    py = rng.integers(0, size, n)
    for x, y in zip(px, py):
        rr = r[y, x]
        if rr > 0.95 or rr < 0.2 or rng.random() > density[y, x] * 1.4 + 0.1:
            continue
        if rng.random() < 0.55:
            img[y, x, :3] = _hex(rng.choice(["#120a1e", "#1e1428", "#2a2030"]))
            img[y, x, 3] = 230
        else:
            img[y, x, :3] = _hex(rng.choice(["#c8a0ff", "#efe0ff", "#9a6ee0"]))
            img[y, x, 3] = 240
    img[r > 1.0] = 0
    save(img, EQUIP, "gravity_well", zoom=3)
    return img


# --- resources -------------------------------------------------------------------

def sd_crystal(p, r, h, tip):
    """A hexagonal prism (axis y) of radius r, from y=0 to y=h, with a
    pointed tip `tip` tall: max of its face planes (a safe bound)."""
    d = -p[..., 1]
    for k in range(6):
        a = k * math.pi / 3
        nx, nz = math.cos(a), math.sin(a)
        side = p[..., 0] * nx + p[..., 2] * nz - r
        d = np.maximum(d, side)
        # tip facet: plane through the rim at y=h and the point at y=h+tip
        ln = math.hypot(tip, r)
        facet = (p[..., 0] * nx + p[..., 2] * nz) * tip / ln + (p[..., 1] - h - tip) * r / ln
        d = np.maximum(d, facet)
    return d


CRYSTALS = [  # (x, z, lean x, lean z, radius, height, tip, spin)
    (0.0, 0.0, 0, 0, 1.6, 4.2, 2.4, 0),
    (-1.9, 0.8, 0, 28, 1.1, 2.4, 1.6, 20),
    (1.8, 0.6, 0, -32, 1.05, 2.0, 1.5, 40),
]


def crystal_scene(scale, yaw):
    mats = _mats(
        gem=(CRYSTAL, dict(albedo=1.05, ks=1.1, shin=40)),
        rock=(GUNMETAL, dict(albedo=0.85, ks=0.1)),
    )
    mats["gem"].albedo_at = 0.6
    sc = Scene(mats)
    R0 = rot(yaw=yaw)
    for x, z, lx, lz, r, h, tip, spin in CRYSTALS:
        R = R0 @ rot(yaw=spin) @ rot(pitch=lx, roll=lz)
        at = (R0 @ np.array([x, 0.0, z])) * scale

        def f(p, r=r, h=h, tip=tip):
            return sd_crystal(p / scale, r, h, tip) * scale

        def paint(pl, pw, n):
            # Inner glow (brighter toward the core) and faint inclusions.
            q = pl / scale
            core = 1.0 - np.clip(np.linalg.norm(q[:, [0, 2]], axis=-1) / 2.0, 0, 1)
            mult = 0.95 + 0.35 * core + 0.12 * (fbm(q * 2.2, 2, seed=21) - 0.5)
            return None, mult

        sc.add(Shape(f, "gem", at=at, R=R.T, paint=paint))
    # A little base of dark rock it grew from.
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p / scale, (2.8, 0.9, 2.0)) * scale, "rock",
                 at=(0, 0.1 * scale, 0), R=R0.T))
    return sc


def white_outline(img, solid):
    """A thick, loud white outline round the `solid` pixels (so pickups
    never get lost in the ground): everything else (soft glow, shadow) is
    cleared, and every pixel touching the figure, corners too, goes white."""
    pad = np.pad(solid, 1)
    ring = np.zeros_like(solid)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ring |= pad[1 + dy:1 + dy + solid.shape[0], 1 + dx:1 + dx + solid.shape[1]]
    ring &= ~solid
    img[~solid] = 0
    img[ring] = (255, 255, 255, 255)


def resources():
    for i, yaw in enumerate((0, 115, 235)):
        sc = crystal_scene(1.45, yaw)
        name = "resource-" + "abc"[i]

        def overlay(img, buf, project):
            cx, cy = project((0, 4.0, 0))
            glow(img, cx, cy, 8.0, "#6ab4ff", 0.4)
            white_outline(img, buf["alpha"])

        render(sc, 18, 19, name, PICKUPS, overlay=overlay, exposure=1.7, margin=2)
    sc = crystal_scene(4.0, 20)

    def overlay(img, buf, project):
        cx, cy = project((0, 10.0, 0))
        glow(img, cx, cy, 24.0, "#6ab4ff", 0.3)

    _, _, project = render(sc, 48, 48, "resource_icon", PICKUPS, overlay=overlay, exposure=1.7,
                           margin=2, ground=True)


# --- healing bubble --------------------------------------------------------------

LENS_Y = 4.2


def _darken_rim(img, alpha, k):
    """Darkens a picture's silhouette pixels by `k` (emissive repaints cover
    to_photo's own edge darkening)."""
    pad = np.pad(alpha, 1)
    rim = alpha & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    img[rim, :3] = (img[rim, :3] * k).astype(np.uint8)


def healing_core():
    mats = _mats(
        enamel=(ENAMEL, dict(albedo=0.95, ks=0.45, shin=20)),
        stripe=(MED_RED, dict(albedo=1.0, ks=0.35, shin=16)),
        ring=(MED_GREEN, dict(albedo=1.0)),
        trim=(GUNMETAL, dict(albedo=0.95, ks=0.5, shin=22)),
        bolt=(CHROME, dict(albedo=1.0, ks=0.7, shin=30)),
        lens=(MED_GREEN, dict(albedo=1.0)),
    )
    sc = Scene(mats)

    def puck_paint(pl, pw, n):
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        m = np.array(["enamel"] * len(pl), object)
        top = pl[:, 1] > 1.0
        # A red band round the side, like an ambulance's.
        m[(r > 11.0) & (np.abs(pl[:, 1] + 0.05) < 0.75)] = "stripe"
        # The glowing ring on top, broken by four bolts.
        k = np.mod(theta / (2 * math.pi) * 4 + 0.125, 1.0)
        near_ring = top & (np.abs(r - 9.0) < 1.1)
        bolt = near_ring & (np.abs(k - 0.5) <= 0.09)
        m[near_ring & ~bolt & (np.abs(r - 9.0) < 0.75)] = "ring"
        m[bolt] = "bolt"
        # Fine panel seams between ring and lens.
        seam = top & (r > 5.6) & (r < 7.9) & (np.abs(np.mod(theta / (2 * math.pi) * 8, 1.0) - 0.5) < 0.04)
        mult = (0.93 + 0.1 * fbm(pl * 0.9, 3, seed=21)) * np.where(seam, 0.72, 1.0)
        # A little grime toward the floor.
        mult = mult * np.where(pl[:, 1] < -0.6, 0.85, 1.0)
        return m, mult

    sc.add(Shape(lambda p: sd_cyl(p, 12.0, 1.9, 0.9), "enamel", at=(0, 1.9, 0), paint=puck_paint))
    sc.add(Shape(lambda p: pixr.sd_ring(p, 3.9, 5.5, 0.8, 0.35), "trim", at=(0, 4.1, 0)))
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p, (4.2, 2.6, 4.2)), "lens", at=(0, LENS_Y, 0)))

    def overlay(img, buf, project):
        cx, cy = project((0, LENS_Y + 1.4, 0))
        light = buf["light"]
        # The lens: lit glass, brightest at its top left, a white glint.
        emissive(img, buf, sc, "lens", MED_GREEN,
                 lambda x, y: 0.28 + 0.75 * min(light[y, x], 1.0) ** 1.4)
        gx, gy = int(cx - 1.5), int(cy - 1.0)
        img[gy, gx, :3] = (236, 255, 238)
        emissive(img, buf, sc, "ring", MED_GREEN,
                 lambda x, y: 0.66 + 0.28 * min(light[y, x], 1.0))
        glow(img, cx, cy, 7.0, "#40e468", 0.35)

    img, buf, project = render(sc, 30, 21, "healing_core", EQUIP, overlay=overlay, margin=1)
    print("healing_core: base", project((0, 0, 0)), "lens", project((0, LENS_Y + 1.4, 0)))
    return img


def healing_cross():
    mats = _mats(gem=(MED_GREEN, dict(albedo=1.0, ks=0.85, shin=30)))
    sc = Scene(mats)
    # Turned a little first, then tipped back to face the camera, so it stays upright.
    R = rot(pitch=-30) @ rot(yaw=20)

    def cross(p):
        a = pixr.sd_box(p, (7.8, 2.6, 2.0), 1.3)
        b = pixr.sd_box(p, (2.6, 7.8, 2.0), 1.3)
        return np.minimum(a, b)

    sc.add(Shape(cross, "gem", at=(0, 0, 0), R=R))
    w = h = 25
    center, _ = pixr.fit_center(sc, w, h, 0, "center")

    def overlay(img, buf, project):
        light = buf["light"]
        cx, cy = project((0, 0, 0))
        # Green glass lit from inside: brightest at the middle, darker toward
        # the arm tips, with the surface light (bevels, shine) on top.
        emissive(img, buf, sc, "gem", MED_GREEN,
                 lambda x, y: 0.08 + 0.62 * min(light[y, x], 1.0) ** 1.5
                 + 0.34 * max(0.0, 1.0 - math.hypot(x + 0.5 - cx, y + 0.5 - cy) / 7.5))
        _darken_rim(img, buf["alpha"], 0.6)
        glow(img, cx, cy, 12.0, "#40e468", 0.34)

    img, buf, project = render(sc, w, h, "healing_cross", EQUIP, overlay=overlay, ground=False,
                               center=center)
    print("healing_cross: centre", project((0, 0, 0)))
    return img


ALL = {"tesla_coil": tesla_coil, "healing": lambda: (healing_core(), healing_cross()), "gravity_well": lambda: (gravity_field(), gravity_core()),
       "resources": resources}

if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
