"""Helpers shared by every act's pixr-rendered block props
(pixel-art/<act>/props_hd.py: block-2 pictures 64x64, block-3 48x48).
Import it with the pixel-art folder on the path:
    sys.path.insert(0, os.path.join(HERE, ".."))

The act's modules (palette, grade, pixr) are imported by name, so they
resolve to the calling act's copies: each prop comes out in its own act's
grade, photo-real like the junkyard's props_hd.py (pixr.to_photo: no
outline, soft dark edges, a see-through contact shadow baked in on the
ground to the bottom right).
"""
import math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.normpath(os.path.join(HERE, "..", "assets"))


def finish(scene, w, h, name, act, anchor="bottom", margin=2, overlay=None, zoom=None, side=1, **photo):
    """Renders `scene` into a w x h picture and saves it as
    pixel-art/<act>/out/environment/<name>.png, with an 8x preview on the
    act's own ground in pixel-art/<act>/previews/hd_<name>.png.

    Blocks collide as their whole rectangle, so by default (zoom None) the
    scene is scaled to fill the canvas: `side` px clear left and right and
    at the top, `margin` px at the bottom for the contact shadow."""
    import pixr
    if zoom is None:
        _, raw = pixr.fit_center(scene, w, h, margin, anchor, 1.0)
        zoom = min((w - 2 * side) / raw[0], (h - margin - side) / raw[1])
        # The quick fit is one sample a pixel: nudge down until it's inside.
        for _ in range(8):
            _, size = pixr.fit_center(scene, w, h, margin, anchor, zoom)
            if size[0] <= w - 2 * side and size[1] <= h - margin - side:
                break
            zoom *= 0.98
    center, size = pixr.fit_center(scene, w, h, margin, anchor, zoom)
    if size[0] > w or size[1] > h - margin:
        print("  warning: %s is %dx%d, canvas %dx%d" % (name, size[0], size[1], w, h))
    buf = scene.render(w, h, center, zoom=zoom, ground=True)
    img = pixr.to_photo(scene, buf, seed=sum(map(ord, name)), **photo)
    if overlay:
        overlay(img, buf)
    out = os.path.join(HERE, act, "out", "environment")
    os.makedirs(out, exist_ok=True)
    pixr.save(img, os.path.join(out, name + ".png"))
    prev = os.path.join(HERE, act, "previews")
    os.makedirs(prev, exist_ok=True)
    on_ground(img, act).resize((w * 8, h * 8), Image.NEAREST).save(os.path.join(prev, "hd_%s.png" % name))
    print("drew", act, name, "%dx%d" % tuple(size), "zoom %.2f" % zoom)
    return img


def on_ground(img, act, at=(200, 200)):
    """The picture over a patch of the act's ground (as an RGBA image)."""
    pic = Image.fromarray(img, "RGBA") if isinstance(img, np.ndarray) else img
    bg = Image.open(os.path.join(ASSETS, act, "environment", "background-1.png")).convert("RGBA")
    tile = bg.crop((at[0], at[1], at[0] + pic.width, at[1] + pic.height))
    tile.alpha_composite(pic)
    return tile


def sheet(act, names, path, scale=4, gap=2):
    """A contact sheet of the act's block-2/3 pictures on its ground: the
    ones already installed in assets/ first, then the new ones (from out/,
    marked with a light bar underneath)."""
    import glob
    env = os.path.join(ASSETS, act, "environment")
    old = [p for p in sorted(glob.glob(os.path.join(env, "block-[23]*.png")))
           if os.path.basename(p)[:-4] not in names]
    new = [os.path.join(HERE, act, "out", "environment", n + ".png") for n in names]
    pics = [(Image.open(p).convert("RGBA"), p in new) for p in old + new]
    cell = 64
    out = Image.new("RGBA", ((cell + gap) * len(pics) * scale, (cell + gap + 3) * scale), (18, 18, 20, 255))
    for i, (pic, is_new) in enumerate(pics):
        tile = on_ground(Image.new("RGBA", (cell, cell)), act)
        tile.alpha_composite(pic, ((cell - pic.width) // 2, cell - pic.height))
        x = i * (cell + gap) * scale
        out.paste(tile.resize((cell * scale, cell * scale), Image.NEAREST), (x, 0))
        if is_new:
            out.paste((235, 225, 190, 255), (x, (cell + 1) * scale, x + cell * scale, (cell + 2) * scale))
    out.save(path)
    return out


# --- shapes ----------------------------------------------------------------

def tube(points, r):
    """A bent rod through `points` (world units), radius r (or one per point)."""
    from pixr import sd_capsule
    pts = [np.asarray(p, float) for p in points]
    rs = r if isinstance(r, (list, tuple)) else [r] * len(pts)

    def sd(p):
        d = None
        for (a, b), ra, rb in zip(zip(pts, pts[1:]), rs, rs[1:]):
            e = sd_capsule(p, a, b, (ra + rb) / 2)
            d = e if d is None else np.minimum(d, e)
        return d
    return sd


def radial(p, axis=(0, 2)):
    """Radius and angle of local points round the axis left out of `axis`."""
    return np.linalg.norm(p[:, list(axis)], axis=-1), np.arctan2(p[:, axis[1]], p[:, axis[0]])


def rand1(x, seed=0):
    """A repeatable pseudo-random value in [0, 1) per (integer-ish) x."""
    return np.mod(np.sin(np.asarray(x, float) * 12.9898 + seed * 78.233) * 43758.5453, 1.0)


def gear_sd(r_root, r_tip, teeth, half_t, round_=0.3, hole=0.0, windows=0):
    """A cog lying flat (axis local y): teeth round the rim, an optional
    hole in the middle and `windows` round holes cut between hub and rim."""
    from pixr import sd_cyl

    def sd(p):
        r, ang = radial(p)
        sector = 2 * math.pi / teeth
        a = np.mod(ang + sector / 2, sector) - sector / 2
        # Tooth profile: flat-topped trapezoid, half as wide as the pitch.
        tooth = np.abs(a) * r - (sector * r_tip * 0.22 + (r_tip - r) * 0.35)
        rim = np.maximum(r - r_tip, tooth)
        d2 = np.minimum(r - r_root, rim)
        d = np.maximum(d2, np.abs(p[:, 1]) - half_t)
        if hole:
            d = np.maximum(d, -(r - hole))
        if windows:
            w = 2 * math.pi / windows
            a2 = np.mod(ang + w / 2, w) - w / 2
            rc = (max(hole, r_root * 0.3) + r_root) / 2
            wr = (r_root - max(hole, r_root * 0.3)) * 0.36
            d = np.maximum(d, -(np.hypot(r * np.cos(a2) - rc, r * np.sin(a2)) - wr))
        return d - round_
    return sd
