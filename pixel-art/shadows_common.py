"""The shadows an act's pictures cast on the ground, worked out from their
shape: shared by pixel-art/<act>/cast_shadows.py. Import it with the pixel-art
folder on the path:
    sys.path.insert(0, os.path.join(HERE, ".."))

The sun is at the top left, as in all the art. A picture stands on the ground
along its foot (the lowest opaque pixel of each column, as long as that's near
the bottom: a branch in the air has no foot), and every pixel h px above its
foot throws its shadow SLANT * h px right and down from there: the same slant
as the shadows of the players and enemies (game/visuals/sun_shadows.gd). The shadow
is darkest and sharpest at the foot, and softer and paler with height.

The act's palette is imported by name, so INK is the calling act's own.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from palette import INK, hex_rgb

SLANT = (0.55, 0.34)       # px right and down for each px of height
NEAR, FAR = 0.6, 0.38      # alpha at the foot and at the top of a tall picture
TALL = 64.0
FINE = 4                   # worked out this many times finer, for soft edges
# A wall's shadow in the game (SunShadows.WALL_LAYERS): the alpha of the rim,
# RIM px wide, and of what it has on top further in and, FOOT px long, right
# at its foot.
RIM, RIM_ALPHA, CORE_ALPHA = 2, 0.22, 0.36
FOOT, FOOT_ALPHA = 3, 0.2


def opaque(path):
    """The picture at `path` (RGBA array) and which of its pixels are solid."""
    art = np.array(Image.open(path).convert("RGBA"))
    return art, art[..., 3] == 255


def foot_line(body, rise=0.2):
    """Where each column of `body` stands on the ground: its lowest opaque
    pixel's bottom edge, but at most `rise` of the height above the lowest."""
    h, w = body.shape
    rows = np.nonzero(body.any(1))[0]
    bottom, top = rows.max() + 1, rows.min()
    low = np.array([np.nonzero(body[:, x])[0].max() + 1 if body[:, x].any() else 0 for x in range(w)], float)
    line = np.maximum(low, bottom - rise * (bottom - top))
    return ndimage.gaussian_filter1d(line, 1.5, mode="nearest")


def cast(body, pad, near=NEAR, far=FAR, rise=0.2):
    """The shadow of the opaque pixels `body` as alpha (0..1), on a canvas
    `pad` (right, down) px bigger."""
    h, w = body.shape
    foot = foot_line(body, rise)
    H, W = h + pad[1], w + pad[0]
    ys, xs = np.nonzero(body)
    # Four points in each pixel are enough: neighbours overlap.
    best = np.zeros((H * FINE, W * FINE))
    for sy in (0.0, 0.25, 0.5, 0.75):
        for sx in (0.0, 0.25, 0.5, 0.75):
            up = np.maximum(foot[xs] - (ys + sy), 0.0)
            tx = xs + sx + up * SLANT[0]
            ty = foot[xs] - 1.0 + up * SLANT[1]
            ix, iy = (tx * FINE).astype(int), (ty * FINE).astype(int)
            ok = (ix >= 0) & (ix < W * FINE) & (iy >= 0) & (iy < H * FINE)
            a = near + (far - near) * np.clip(up / TALL, 0, 1)
            np.maximum.at(best, (iy[ok], ix[ok]), a[ok])
    # Close the pinholes the slant leaves, then soften: more, farther up.
    best = ndimage.grey_closing(best, size=(3, 3))
    small = best.reshape(H, FINE, W, FINE).mean((1, 3))
    sharp = ndimage.gaussian_filter(small, 0.6, mode="constant")
    soft = ndimage.gaussian_filter(small, 1.7, mode="constant")
    base = foot.max()
    t = np.clip((np.arange(H)[:, None] - base) / (TALL * SLANT[1]), 0, 1)
    return sharp * (1 - t) + soft * t


def cast_apart(body, pad, **settings):
    """cast() for a picture of several things, each standing on the ground by
    itself (its parts that don't touch), not all on the lowest one's foot."""
    parts, count = ndimage.label(body, np.ones((3, 3)))
    return np.max([cast(parts == k, pad, **settings) for k in range(1, count + 1)], axis=0)


def cast_slices(slices, size, near=NEAR, far=FAR):
    """The shadow (alpha, on a canvas of `size`) of something solid whose shape
    is known, not just how it looks from the front: `slices` of it, lying flat,
    each [how high it is, its outline as it'd be drawn on the ground]."""
    w, h = size
    high = Image.new("F", (w * FINE, h * FINE), -1.0)
    pen = ImageDraw.Draw(high)
    for up, outline in sorted(slices, key=lambda s: -s[0]):       # the lowest one shades it most
        pen.polygon([((x + up * SLANT[0]) * FINE, (y + up * SLANT[1]) * FINE) for x, y in outline], fill=float(up))
    high = np.array(high)
    covered = high >= 0
    alpha = np.where(covered, near + (far - near) * np.clip(high / TALL, 0, 1), 0.0)

    def small(a):
        return a.reshape(h, FINE, w, FINE).mean((1, 3))
    sharp = ndimage.gaussian_filter(small(alpha), 0.6, mode="constant")
    soft = ndimage.gaussian_filter(small(alpha), 1.7, mode="constant")
    # How high what shades it is, for each pixel in the shadow or just out of it.
    seen = ndimage.gaussian_filter(small(covered), 1.5, mode="constant")
    t = ndimage.gaussian_filter(small(np.where(covered, high, 0.0)), 1.5, mode="constant") / np.maximum(seen, 1e-6)
    t = np.clip(t / TALL, 0, 1)
    return sharp * (1 - t) + soft * t


def cast_low(ground, reach):
    """The shadow (alpha) of something low and square that stands on the mask
    `ground` (on a canvas with room for it): just what the game draws for a
    wall, `reach` px down and right."""
    def slid(far, inset=0):
        covered = np.zeros_like(ground)
        for t in range(far + 1):
            covered[t:, t:] |= ground[:ground.shape[0] - t, :ground.shape[1] - t]
        return ndimage.binary_erosion(covered, np.ones((1, 2 * inset + 1))) if inset else covered
    return 1 - (1 - RIM_ALPHA * slid(reach)) * (1 - CORE_ALPHA * slid(reach - RIM, 1)) * (1 - FOOT_ALPHA * slid(FOOT))


def room(tall):
    """How much bigger (right, down) a canvas has to be for the shadow of
    something `tall` px high."""
    return int(tall * SLANT[0]) + 5, int(tall * SLANT[1]) + 5


def shade(alpha, colour=INK):
    """`alpha` (0..1) as a picture, all `colour`."""
    img = np.zeros(alpha.shape + (4,), np.uint8)
    img[..., :3] = hex_rgb(colour)
    img[..., 3] = np.clip(np.round(alpha * 255), 0, 255)
    img[img[..., 3] < 5] = (*hex_rgb(colour), 0)
    return img


def clumpy_edge(width=64, depth=6, seed=5):
    """The far edge of a hedge's or a reef's shadow (alpha), tiling: rounded
    clumps. The shadow itself is plain rectangles, all the walls' at once
    (game/visuals/sun_shadows.gd); this goes along its edge, the first RIM rows
    over its paler rim, the rest past it."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:depth, 0:width] + 0.5
    rim = np.zeros((depth, width), bool)
    core = np.zeros((depth, width), bool)
    at = 0.0
    while at < width - 3:
        half = rng.uniform(2.5, 5.0)
        tall = rng.uniform(0.8, depth - RIM)
        for off in (-width, 0, width):
            d = 1 - ((x - at - half - off) / half) ** 2
            reach = tall * np.sqrt(np.clip(d, 0, 1))
            rim |= (y < RIM + reach) & (y > RIM) & (d > 0)
            core |= (y < min(RIM + reach.max(), RIM + 1.0) * np.clip(d * 1.6, 0, 1)) & (d > 0) & (tall > 1.5)
        at += half * 2 * rng.uniform(0.75, 1.15)
    alpha = np.where(rim, RIM_ALPHA, 0.0)
    return np.where(core, 1 - (1 - alpha) * (1 - CORE_ALPHA), alpha)


def preview(pairs, ground, path, cell=112, tall=100, cols=6, scale=3):
    """`pairs` of (art, shadow) on a piece of the act's ground, as the game
    shows them."""
    rows = -(-len(pairs) // cols)
    back = Image.open(ground).convert("RGBA").crop((700, 300, 700 + cell * cols, 300 + tall * rows))
    for i, (art, img) in enumerate(pairs):
        at = (6 + i % cols * cell, 4 + i // cols * tall)
        back.alpha_composite(Image.fromarray(img, "RGBA"), at)
        back.alpha_composite(Image.fromarray(art, "RGBA"), at)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    back.resize((back.width * scale, back.height * scale), Image.NEAREST).save(path)
