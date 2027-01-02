"""Import it with the pixel-art folder on the path. The act's modules
(palette, grade, upgrade, pixr) are imported by name, so they resolve to
the calling act's copies."""
import os
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.normpath(os.path.join(HERE, "..", "assets"))


class side_view:
    """Characters read better nearly side-on, like the act's other enemies.
    The camera is put back after, so other art built in the same run
    (build.py) is unaffected."""

    def __init__(self, pixr, phi_deg):
        import math
        self.pixr = pixr
        self.saved = (pixr.FWD, pixr.UP, pixr.VIEW, pixr.HALF)
        phi = math.radians(phi_deg)
        self.view = (np.array([0.0, -math.sin(phi), -math.cos(phi)]),
                     np.array([0.0, math.cos(phi), -math.sin(phi)]))

    def __enter__(self):
        p = self.pixr
        p.FWD, p.UP = self.view
        p.VIEW = -p.FWD
        p.HALF = (p.LIGHT + p.VIEW) / np.linalg.norm(p.LIGHT + p.VIEW)
        return self

    def __exit__(self, *exc):
        p = self.pixr
        p.FWD, p.UP, p.VIEW, p.HALF = self.saved
        return False


def highlight(img, buf, obj, color):
    ys, xs = np.nonzero((buf["obj"] == obj) & buf["alpha"])
    if len(xs):
        i = np.argmin(xs + ys * 1.2)
        put(img, xs[i], ys[i], color)


def ramp_lab(ramp_hex):
    from grade import to_oklab
    from palette import hex_rgb
    return to_oklab(np.array([hex_rgb(c) for c in ramp_hex], float))


def source_pixels(scene, buf, gamma=0.85, inner=0.55, inner_depth=2.0, outline=True, lift=0.0):
    from grade import from_oklab
    from palette import INK, hex_rgb
    h, w = buf["alpha"].shape
    a = buf["alpha"]
    labs = {name: ramp_lab([_hex(c) for c in m.ramp]) for name, m in scene.materials.items()}
    lab = np.zeros((h, w, 3))
    for y in range(h):
        for x in range(w):
            if a[y, x]:
                name = scene.names[buf["mat"][y, x]]
                L = labs[name]
                f = np.clip(np.clip(buf["light"][y, x], 0, 1) ** gamma + lift, 0, 1) * (len(L) - 1)
                i = int(np.clip(np.floor(f), 0, len(L) - 2))
                t = float(np.clip(f - i, 0, 1))
                lab[y, x] = L[i] * (1 - t) + L[i + 1] * t
    rgb = from_oklab(lab.reshape(-1, 3)).reshape(h, w, 3)
    d, o = buf["depth"], buf["obj"]
    for y in range(h):
        for x in range(w):
            if not a[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and a[ny, nx] and o[ny, nx] != o[y, x] \
                        and d[y, x] - d[ny, nx] > inner_depth:
                    rgb[y, x] *= inner
                    break
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = np.where(a, 255, 0)
    if outline:
        pad = np.pad(a, 1)
        edge = a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        # As INK, thin tips would read as stray dots.
        nbrs = (pad[:-2, 1:-1].astype(int) + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:])
        tip = edge & (nbrs <= 1)
        img[tip, :3] = (img[tip, :3] * 0.6).astype(np.uint8)
        img[edge & ~tip, :3] = hex_rgb(INK)
    return img


def outline_out(img):
    from palette import INK, hex_rgb
    a = img[..., 3] >= 128
    pad = np.pad(a, 1)
    ring = ~a & (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:])
    out = img.copy()
    out[ring, :3] = hex_rgb(INK)
    out[ring, 3] = 255
    return out


def _hex(c):
    return c if isinstance(c, str) else "#%02x%02x%02x" % tuple(c)


def put(img, x, y, color, alpha=255):
    from palette import hex_rgb
    h, w = img.shape[:2]
    if 0 <= x < w and 0 <= y < h:
        img[y, x, :3] = hex_rgb(color) if isinstance(color, str) else color
        img[y, x, 3] = alpha


def finish(img, actor=None, loud=False):
    """In the same order as harmonize.py finishes the act's other enemies.
    Alpha is kept."""
    from upgrade import actor_upgrade
    from grade import grade
    out = actor_upgrade(img, **(actor or {}))
    seen = out[..., 3] > 0
    kw = {"chroma_knee": 0.17, "chroma_scale": 1.0} if loud else {}
    out[..., :3][seen] = np.clip(np.round(grade(out[..., :3][seen].astype(np.float64), **kw)), 0, 255)
    assert (out[..., 3] == img[..., 3]).all()
    return out


def grade_only(img, loud=False):
    from grade import grade
    out = img.copy()
    seen = out[..., 3] > 0
    kw = {"chroma_knee": 0.17, "chroma_scale": 1.0} if loud else {}
    out[..., :3][seen] = np.clip(np.round(grade(out[..., :3][seen].astype(np.float64), **kw)), 0, 255)
    return out


def tumble(img):
    return [np.ascontiguousarray(np.rot90(img, -k)) for k in range(4)]


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(img, "RGBA").save(path)


def ground_crop(theme, w, h, at=(300, 200)):
    path = os.path.join(ASSETS, theme, "environment", "background-1.png")
    g = Image.open(path).convert("RGBA")
    return g.crop((at[0], at[1], at[0] + w, at[1] + h))


def contact_shadow(canvas, sprite_box, ink):
    x0, y0, x1, y1 = sprite_box
    cx, cy = (x0 + x1) / 2, y1 - 0.5
    rx, ry = (x1 - x0) * 0.42, max((x1 - x0) * 0.12, 1.5)
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    for k, a in ((1.0, 50), (0.75, 50), (0.5, 50)):
        d.ellipse((cx - rx * k, cy - ry * k, cx + rx * k, cy + ry * k), fill=(*ink, a))
    canvas.alpha_composite(sh)


def preview(theme, rows, path, scale=5, ink=(20, 20, 20), others=()):
    pad = 6
    items = []
    for label, frames in rows:
        items.append((label, [Image.fromarray(f, "RGBA") for f in frames]))
    if others:
        items.append(("act's others", [Image.open(p).convert("RGBA") for p in others]))
    width = max(sum(im.width + pad for im in ims) for _, ims in items) + pad
    heights = [max(im.height for im in ims) + pad * 2 + 8 for _, ims in items]
    W, H = width, sum(heights)
    bg = ground_crop(theme, W, H)
    d = ImageDraw.Draw(bg)
    y = 0
    for (label, ims), hh in zip(items, heights):
        x = pad
        base = y + hh - pad
        for im in ims:
            a = np.array(im)[..., 3]
            ys, xs = np.nonzero(a)
            if len(xs):
                box = (x + xs.min(), base - im.height + ys.min(), x + xs.max() + 1, base - im.height + ys.max() + 1)
                contact_shadow(bg, box, ink)
            bg.alpha_composite(im, (x, base - im.height))
            x += im.width + pad
        y += hh
    big = bg.resize((W * scale, H * scale), Image.NEAREST)
    d = ImageDraw.Draw(big)
    y = 0
    for (label, _), hh in zip(items, heights):
        d.text((4, y * scale + 2), label, fill=(255, 255, 255))
        y += hh
    big.save(path)


def ell(c, r, R=None):
    from pixr import sd_ellipsoid
    c = np.asarray(c, float)
    R = np.eye(3) if R is None else np.asarray(R, float)
    return lambda p: sd_ellipsoid((p - c) @ R, np.asarray(r, float))


def cap(a, b, r):
    from pixr import sd_capsule
    a, b = np.asarray(a, float), np.asarray(b, float)
    return lambda p: sd_capsule(p, a, b, r)


def box(c, half, R=None, round_=0.0):
    from pixr import sd_box
    c = np.asarray(c, float)
    R = np.eye(3) if R is None else np.asarray(R, float)
    return lambda p: sd_box((p - c) @ R, half, round_)


def cyl(c, r, half_h, R=None, round_=0.0):
    from pixr import sd_cyl
    c = np.asarray(c, float)
    R = np.eye(3) if R is None else np.asarray(R, float)
    return lambda p: sd_cyl((p - c) @ R, r, half_h, round_)


def blend(fns, k):
    from pixr import smin

    def f(p):
        d = fns[0](p)
        for g in fns[1:]:
            d = smin(d, g(p), k) if k > 0 else np.minimum(d, g(p))
        return d
    return f


def tube(points, radii, k=0.6):
    segs = [cap(points[i], points[i + 1], (radii[i] + radii[i + 1]) / 2) for i in range(len(points) - 1)]
    return blend(segs, k)


def bezier(p0, p1, p2, n):
    p0, p1, p2 = (np.asarray(v, float) for v in (p0, p1, p2))
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t ** 2 * p2


def fit_strip(pixr, scenes, w, h, margin=0):
    return pixr.fit_center(scenes[0], w, h, margin=margin, anchor="bottom")


def project(pixr, p, center, w, h):
    p = np.asarray(p, float)
    u, v = p @ pixr.RIGHT, p @ pixr.UP
    return u - center[0] + w / 2, -(v - center[1]) + h / 2


def stamp(img, sprite, cx, cy):
    sh, sw = sprite.shape[:2]
    x0, y0 = int(round(cx - sw / 2)), int(round(cy - sh / 2))
    h, w = img.shape[:2]
    for y in range(sh):
        for x in range(sw):
            if sprite[y, x, 3] >= 128 and 0 <= x0 + x < w and 0 <= y0 + y < h:
                img[y0 + y, x0 + x] = sprite[y, x]
    return img
