"""Brings the meadow act's original art into the act's look.

Copied from the junkyard's harmonize.py; the recipes are the meadow's.
Reads the original art (orig/, copied from assets/meadow before this pass)
and writes graded copies to out/:
  - every pixel goes through the act's grade (grade.py), keeping the art's
    full colour depth; an optional per-file nudge (hue/saturation/
    brightness) first steers an odd one out (the lime dumpster)
  - (palette snapping, "nearest"/"ramp", is still here for strict-palette
    art, but nothing uses it now)
  - soft edges are hardened (alpha >= 50% -> opaque, else clear)
  - dark pixels on the silhouette (and pure black anywhere) become INK, so
    every prop has the same outline colour

python3 harmonize.py   -> out/   (build.py runs this and the other makers,
                                  and installs into assets/meadow/)
"""
import colorsys, fnmatch, glob, os, shutil, sys
import numpy as np
from PIL import Image

from palette import PALETTE_RGB, RAMPS, INK, hex_rgb
from grade import grade as act_grade
from upgrade import photo_upgrade, actor_upgrade

HERE = os.path.dirname(os.path.abspath(__file__))
ORIG = os.path.join(HERE, "orig")
OUT = os.path.join(HERE, "out")
ASSETS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "meadow"))


# --- colour maths ------------------------------------------------------------

def srgb_to_linear(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def oklab(rgb):
    """(..., 3) uint8 sRGB -> (..., 3) OKLab."""
    l = srgb_to_linear(np.asarray(rgb, dtype=np.float64))
    m1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                   [0.2119034982, 0.6806995451, 0.1073969566],
                   [0.0883024619, 0.2817188376, 0.6299787005]])
    lms = np.cbrt(l @ m1.T)
    m2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                   [1.9779984951, -2.4285922050, 0.4505937099],
                   [0.0259040371, 0.7827717662, -0.8086757660]])
    return lms @ m2.T


def hsv_nudge(rgb, hue=0.0, sat=1.0, val=1.0, warm=0.0):
    """Per-pixel HSV grade of an (N, 3) uint8 array: hue shift in degrees,
    saturation and value multipliers; `warm` pulls the hue toward orange
    (30 degrees) by that share."""
    out = np.empty_like(rgb)
    for i, (r, g, b) in enumerate(rgb / 255.0):
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        h = (h + hue / 360.0) % 1.0
        if warm:
            d = ((30 / 360.0 - h + 0.5) % 1.0) - 0.5
            h = (h + d * warm) % 1.0
        r, g, b = colorsys.hsv_to_rgb(h, min(1.0, s * sat), min(1.0, v * val))
        out[i] = (r * 255, g * 255, b * 255)
    return out


def nearest(rgb, palette, chroma_weight=1.0):
    """Snap (N, 3) colours to the nearest of `palette` (list of RGB) in
    OKLab; chroma_weight > 1 keeps hues apart more than lightness."""
    pal = np.array(palette)
    a = oklab(rgb)
    b = oklab(pal)
    w = np.array([1.0, chroma_weight, chroma_weight])
    d = (((a[:, None, :] - b[None, :, :]) * w) ** 2).sum(-1)
    return pal[d.argmin(1)]


def gradient_map(rgb, ramp, lo=None, hi=None):
    """Map (N, 3) colours onto `ramp` (list of RGB, dark to light) by
    OKLab lightness, stretched so lightness lo..hi spans the ramp (default:
    the 2nd..98th percentile of the input)."""
    L = oklab(rgb)[:, 0]
    lo = np.percentile(L, 2) if lo is None else lo
    hi = np.percentile(L, 98) if hi is None else hi
    t = np.clip((L - lo) / max(hi - lo, 1e-6), 0, 1)
    idx = np.minimum((t * len(ramp)).astype(int), len(ramp) - 1)
    return np.array(ramp)[idx]


# --- per-file recipes ----------------------------------------------------------

def R(*names):
    return [hex_rgb(c) for n in names for c in RAMPS[n]]


# Each: (glob relative to orig/, recipe dict). First match wins.
#   grade: kwargs for grade()   map: "nearest" | "ramp"
#   ramp: colour list for "ramp"; palette: colour list for "nearest"
# Per-kind character settings (actor_upgrade kwargs). The junkyard's metal
# glints suit few meadow creatures: fur, cloth and feathers get none; the
# beetle's shell and the frog's wet skin keep a sheen; small sprites get a
# lighter touch so they don't muddy.
FUR = {"spec": 0.0}
SHINY = {"spec": 0.9}
SMALL = {"spec": 0.0, "volume": 0.22, "parts": 0.15, "relief": 0.3, "texture": 0.04}
GLOW = {"spec": 0.0, "rim": (0.86, 0.72), "halo": False, "volume": 0.25, "occlusion": 0.15, "grime": 0.0,
        "texture": 0.03, "base_dirt": 0.0}

# Each: (glob relative to orig/, recipe dict). First match wins.
#   photo / actor: the photo-real passes (upgrade.py), with optional kwargs
#   loud: the boss grade (keeps more colour)    skip: drawn by another script
RECIPES = [
    # Drawn from scratch: the ground (ground.py), the wall stones
    # (bricks_hd.py), the door, shop roof, mat and fence (misc_hd.py).
    ("environment/background-1.png", {"skip": True}),
    ("environment/block-1?.png", {"skip": True}),
    ("environment/door-1.png", {"skip": True}),
    ("environment/roof-1.png", {"skip": True}),
    ("environment/store-mat-1.png", {"skip": True}),
    ("environment/fence-1.png", {"skip": True}),
    # The user's props (bush, boulders, trees, sunflowers, rocks): photo pass.
    # The user's bright bush was replaced by props_hd.py's dark shrubs (asked 2026-12-25).
    ("environment/block-2a.png", {"skip": True}),
    # The dead trees: mauve wood in a thick black line, pulled round to the
    # brown of the woodpile and the stump, the line tinted (2026-12-26).
    ("environment/block-2[ce].png", {"nudge": {"warm": 0.6, "sat": 0.86},
                                     "photo": {"grain": 0.18, "grain_sigma": (2.2, 0.45), "relief": 0.45,
                                               "outline": (0.8, 0.66), "volume": 0.35}}),
    # The sandstone: a little less pink.
    ("environment/block-3a.png", {"nudge": {"hue": 6.0, "sat": 0.9},
                                  "photo": {"grain": 0.08, "grain_sigma": (0.7, 0.7)}}),
    ("environment/block-3?.png", {"photo": {"grain": 0.08, "grain_sigma": (0.7, 0.7)}}),          # rocks
    ("environment/block-[23]?.png", {"photo": True}),
    # Effects and projectiles: just the grade (spray water, spore cloud,
    # charge dust, darts, the unused fence copy).
    ("enemies/sprayer-spray-*.png", {}),
    ("enemies/bomber-cloud-*.png", {}),
    ("enemies/charger-dust-*.png", {}),
    ("enemies/shooter-dart-*.png", {}),
    ("enemies/fence-1.png", {}),
    # Characters: the photo-real pass, tuned per creature.
    ("enemies/bomber-*.png", {"actor": GLOW, "loud": True}),        # glowing puffball
    ("enemies/grunt-*.png", {"actor": SHINY, "loud": True}),        # beetle (red, blue: loud keeps it off the grass)
    ("enemies/sprayer-*.png", {"actor": SHINY}),                    # frog
    ("enemies/brute-*.png", {"actor": {"spec": 0.3}}),              # mossy stone golem
    ("enemies/swarmling-*.png", {"actor": SMALL}),                  # wasp
    ("enemies/runner-*.png", {"actor": dict(FUR, halo=False)}),     # rabbit (its pale tail isn't a stray speck)
    ("enemies/*.png", {"actor": FUR}),                              # ram, mole, scarecrow
    # Boss art: the boss grade. (The Great Mole is drawn by mole_hd.py.)
    ("boss/*.png", {"actor": {"spec": 0.5}, "loud": True}),
    # Anything else just goes through the act's grade.
    ("*", {}),
]


# Recoloured copies: the green beetle hid in the grass (user, 2026-12-04:
# "replace them with a copy that is red and another copy that is blue").
# orig file glob -> [(output name prefix, OKLab hue in degrees, chroma gain,
# lightness shift)]. The green shell's hues move to the new hue; the dark
# legs and outline (low chroma) stay as they are. The source name itself is
# not written, so the green beetle is gone.
COPIES = {
    "enemies/grunt-1?.png": [("grunt-1", 28.0, 1.35, -0.04),     # ladybird red
                             ("grunt-2", 258.0, 1.25, -0.02)],   # beetle blue
}


def recolour(a, hue, gain, dl):
    """Moves every green (OKLab hue 90-210 degrees) pixel of RGBA `a` to
    `hue`, scaling its chroma by `gain` and shifting lightness by `dl`; the
    amount fades in with chroma so near-greys (legs, outline) stay put."""
    from grade import to_oklab, from_oklab
    out = a.copy()
    seen = a[..., 3] > 0
    lab = to_oklab(a[..., :3][seen].astype(np.float64))
    C = np.hypot(lab[:, 1], lab[:, 2])
    h = np.degrees(np.arctan2(lab[:, 2], lab[:, 1])) % 360
    w = np.clip((C - 0.015) / 0.03, 0, 1) * ((h > 90) & (h < 210))
    new_h = np.radians(hue)
    new = np.stack([lab[:, 0] + dl, C * gain * np.cos(new_h), C * gain * np.sin(new_h)], -1)
    lab = lab * (1 - w[:, None]) + new * w[:, None]
    out[..., :3][seen] = np.clip(np.round(from_oklab(lab)), 0, 255)
    return out


def recipe_for(rel):
    for pattern, recipe in RECIPES:
        if fnmatch.fnmatch(rel, pattern):
            return recipe
    return {}


def harmonize(src, dst, recipe, colour=None):
    im = Image.open(src).convert("RGBA")
    a = np.array(im)
    if colour:
        a = recolour(a, *colour)
    if recipe.get("blur"):
        from scipy import ndimage
        a = a.astype(np.float64)
        for i in range(3):
            a[..., i] = ndimage.gaussian_filter(a[..., i], recipe["blur"], mode="wrap")
        a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    if recipe.get("nudge"):
        keep = a[..., 3] >= 128
        a[..., :3][keep] = np.clip(hsv_nudge(a[..., :3][keep].astype(np.uint8), **recipe["nudge"]), 0, 255)
    if recipe.get("photo") or recipe.get("actor"):
        if recipe.get("actor"):
            kw = recipe["actor"] if isinstance(recipe["actor"], dict) else {}
            out = actor_upgrade(a, **kw)
        else:
            kw = recipe["photo"] if isinstance(recipe["photo"], dict) else {}
            out = photo_upgrade(a, seed=sum(map(ord, os.path.basename(src))), **kw)
        seen = out[..., 3] > 0
        # The boss keeps more of its colour (a softer chroma knee) so it stays
        # the loudest thing in the act; everything else takes the full grade.
        kw = {"chroma_knee": 0.17, "chroma_scale": 1.0} if recipe.get("loud") else {}
        out[..., :3][seen] = np.clip(np.round(act_grade(out[..., :3][seen].astype(np.float64), **kw)), 0, 255)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        Image.fromarray(out.astype(np.uint8), "RGBA").save(dst)
        return
    alpha = a[..., 3]
    solid = alpha >= 128
    rgb = a[..., :3][solid].astype(np.float64)
    if recipe.get("map") == "ramp":
        mapped = gradient_map(rgb.astype(np.uint8), recipe["ramp"])
    elif recipe.get("map") == "nearest":
        # Unique colours only: the ground is 3.7M pixels but 45 colours.
        uniq, inv = np.unique(rgb.astype(np.uint8), axis=0, return_inverse=True)
        mapped = nearest(uniq, recipe.get("palette", PALETTE_RGB), recipe.get("chroma", 1.0))[inv.ravel()]
    else:
        # The act's grade (grade.py): full colour depth, one shared look.
        mapped = np.clip(np.round(act_grade(rgb)), 0, 255)
    out = np.zeros_like(a)
    out[..., :3][solid] = mapped
    out[..., 3] = np.where(solid, 255, 0)
    # One outline colour: dark pixels on the silhouette edge become INK.
    if not solid.all():
        pad = np.pad(solid, 1, constant_values=False)
        edge = solid & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        L = oklab(out[..., :3].reshape(-1, 3)).reshape(solid.shape + (3,))[..., 0]
        out[edge & (L < 0.42)] = (*hex_rgb(INK), 255)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    Image.fromarray(out.astype(np.uint8), "RGBA" if not solid.all() else None).convert(
        "RGBA" if not solid.all() else "RGB").save(dst)


def main():
    files = sorted(glob.glob(os.path.join(ORIG, "**", "*.png"), recursive=True))
    for src in files:
        rel = os.path.relpath(src, ORIG)
        recipe = recipe_for(rel)
        if recipe.get("skip"):
            continue
        copies = [c for pattern, cs in COPIES.items() if fnmatch.fnmatch(rel, pattern) for c in cs]
        if not copies:
            harmonize(src, os.path.join(OUT, rel), recipe)
        for prefix, *colour in copies:
            # grunt-1a.png -> <prefix>a.png
            name = prefix + os.path.basename(rel).split("-")[-1][1:]
            harmonize(src, os.path.join(OUT, os.path.dirname(rel), name), recipe, colour)
    print("harmonized", len(files), "files ->", OUT)

if __name__ == "__main__":
    main()
