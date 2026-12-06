"""Photo-real robot pieces for the shop, the lane doors, the signs and the
windows between lanes.

Each keeps the user's design, rebuilt at photo-real detail:
  door-1.png        28x16   lane door: the user's two dark leaves in a
                            frame, as a steel blast door: recessed panels,
                            scuffed edges, pale grab handles by the gap
  roof-1.png        128x328 the shop's roof: the user's blue-violet square
                            tiles (their 24px tile), as anodised steel roof
                            panels, bevelled and riveted, weathered, with a
                            ridge cap and vent grilles along the middle
  store-mat-1.png   48x96   the checkpoint plate: the user's dark gridded
                            mat, as a rubber anti-fatigue mat with drainage
                            holes, worn shiny where feet go, grit in it
  store-sign-1.png  24x24   the shop signs' board tile: dark brushed steel
                            plate, joints at its top and left edges so
                            tiles line up into one board, rivets
                            (the act had none: it used assets/misc/store-sign.png)
  window-1.png      32x32   the panes between lanes: the user's laser
                            fence (same posts, feet and three beams), the
                            posts as steel emitters, the beams glowing
                            (left ungraded: they're light)

Each is a height field and a colour map, lit from the top left like the
ground (ground.py), then put through the act's grade. The helpers (lin,
noise, render, save) are shared with bricks_hd.py and decals_hd.py.

python3 misc_hd.py -> out/environment/*.png, previews/hd_misc.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
C, S, HZ, RU, RD, VI, O, CY = (RAMPS[k] for k in ("concrete", "steel", "hazard", "rust", "red", "violet", "olive", "cyan"))
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def noise(rng, shape, sigma, wrap=True):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap" if wrap else "reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def render(height, albedo, wrap=True, bump=2.0, ambient=0.22, exposure=1.1, shadow_len=3, shine=None, alpha=None,
           graded=True):
    """Light a height field (top-left light), shade albedo (linear), grade."""
    mode = "wrap" if wrap else "nearest"
    roll = (lambda a, s, ax: np.roll(a, s, ax)) if wrap else \
        (lambda a, s, ax: ndimage.shift(a, [s if ax == 0 else 0, s if ax == 1 else 0], order=0, mode="nearest"))
    gx = (roll(height, -1, 1) - roll(height, 1, 1)) / 2
    gy = (roll(height, -1, 0) - roll(height, 1, 0)) / 2
    n = np.stack([-gx * bump, -gy * bump, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones_like(height)
    lx, ly, _ = LIGHT
    for k in range(1, shadow_len + 1):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = roll(roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.4, 0.3, 1))
    ao = np.clip(1 + 0.4 * (height - ndimage.gaussian_filter(height, 1.5, mode=mode)), 0.45, 1.15)
    light = ambient * ao + 0.95 * diff * shadow
    col = albedo * light[..., None] * exposure
    if shine is not None:
        spec = np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 20 * shine
        col = col + spec[..., None] * 0.6
    rgb = linear_to_srgb(col).reshape(-1, 3)
    if graded:
        rgb = grade(rgb)
    rgb = rgb.reshape(height.shape + (3,))
    img = np.zeros(height.shape + (4,), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255 if alpha is None else alpha
    return img


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, name + ".png"))
    return img


def brushed(rng, shape, along=(0.4, 5.0), k=0.07, wrap=True):
    """Brushed-metal streaks (multiplier around 1)."""
    return 1 + k * noise(rng, shape, along, wrap) + 0.035 * rng.standard_normal(shape)


# ---------------------------------------------------------------------------

def door():
    """The user's door: two dark leaves in a frame, each with a recessed
    square panel; as a steel blast door. Pale grab handles by the gap,
    scuffed bright edges, grime along the foot."""
    rng = np.random.default_rng(81)
    h, w = 16, 28
    y, x = np.mgrid[0:h, 0:w].astype(float)
    lx = np.where(x < 14, x, x - 14)
    height = np.full((h, w), 1.2)
    panel = (lx >= 3) & (lx <= 10) & (y >= 3) & (y <= 12)
    rim = (lx >= 2) & (lx <= 11) & (y >= 2) & (y <= 13) & ~panel
    height[panel] = 0.6 + 0.08 * noise(rng, (h, w), 1.0, wrap=False)[panel]
    height[rim] = 0.9
    gap = (x == 13) | (x == 14)
    height[gap] = -0.8
    frame = lin(S[0]) * 0.9
    albedo = np.broadcast_to(frame, (h, w, 3)).copy() * brushed(rng, (h, w), (0.4, 3.0), wrap=False)[..., None]
    albedo[rim] = lin(S[1]) * 0.85 * (0.92 + 0.16 * rng.random((rim.sum(), 1)))
    # The recessed panels: dark steel with a fine cross-hatch tread (the
    # user's panels had a faint pattern), lighter toward the light.
    sheen = 1.15 - 0.04 * (lx - 3) - 0.03 * (y - 3)
    tread = ((np.mod(x + y, 3) == 0) & panel) * 0.06
    height += tread
    steel = lin(S[0]) * (sheen * brushed(rng, (h, w), (0.5, 2.5), wrap=False) * (1 + 0.6 * tread))[..., None]
    albedo[panel] = steel[panel]
    # Bolts at the panel corners.
    for rx in (2, 11):
        for ry in (2, 13):
            for off in (0, 14):
                height[ry, rx + off] += 0.5
                albedo[ry, rx + off] = lin(S[2]) * 0.85
    # Scuffed bright metal along the leaves' outer top edges.
    scuff = (y == 0) & (rng.random((h, w)) < 0.5)
    albedo[scuff] = albedo[scuff] * 0.6 + lin(S[3]) * 0.4
    # Grime along the foot.
    foot = (y >= 13) & ~gap
    albedo[foot] = albedo[foot] * 0.75 + lin(O[0]) * 0.25 * (0.5 + rng.random((foot.sum(), 1)))
    albedo[gap] = lin(INK) * 0.5
    for hx in (11, 16):
        height[6:10, hx] += 1.0
        albedo[6:10, hx] = lin(C[3]) * 0.95
    return save(render(height, albedo, wrap=False, shine=0.4, exposure=0.95), "door-1")


def roof():
    """The user's blue-violet square tiles as anodised steel roof panels:
    16px squares, bevelled, a rivet at each corner, each panel its own
    shade (some faded, a few replaced in bare steel), grime washed down
    the slopes away from the ridge, and a ridge cap with vent grilles."""
    rng = np.random.default_rng(82)
    h, w = 328, 128
    mid = h // 2
    y, x = np.mgrid[0:h, 0:w].astype(float)
    cell = 16
    # Panels on each slope, laid from the ridge outwards (rows stagger).
    dy = np.where(y < mid, mid - 1 - y, y - mid)            # distance from the ridge
    row = (dy // cell).astype(int)
    off = np.where(np.mod(row, 2) == 1, cell // 2, 0)
    col = ((x + off) // cell).astype(int)
    px = np.mod(x + off, cell)
    py = np.mod(dy, cell)
    edge = np.minimum(np.minimum(px, cell - 1 - px), np.minimum(py, cell - 1 - py))
    side = (y >= mid).astype(int)
    pid = (row * 31 + col * 7 + side * 1000)
    ids, inv = np.unique(pid, return_inverse=True)
    inv = inv.reshape(h, w)
    tone = rng.normal(0, 0.09, len(ids))[inv]
    faded = (rng.random(len(ids)) < 0.18)[inv]
    bare = (rng.random(len(ids)) < 0.05)[inv]
    height = np.clip(edge, 0, 2.0) * 0.5 + 0.1 * noise(rng, (h, w), 1.0, wrap=False)
    base = np.where(faded[..., None], lin(VI[1]) * 0.6 + lin(S[2]) * 0.4, lin(VI[0]) * 0.55 + lin(S[1]) * 0.45)
    base = np.where(bare[..., None], lin(S[2]) * 0.8, base)
    albedo = base * (1 + tone)[..., None] * brushed(rng, (h, w), (0.4, 6.0), 0.025, wrap=False)[..., None]
    # Top-left bevel catches the light more (the user's tiles had a light
    # corner): a lighter rim on two sides.
    lit_rim = ((px <= 1) | (np.where(y < mid, py >= cell - 2, py <= 1))) & (edge < 2)
    albedo[lit_rim] *= 1.18
    seam = edge < 0.5
    albedo[seam] = lin(INK) * 1.2
    height[seam] -= 0.6
    # Rivets at panel corners.
    riv = (np.isin(px, [2, cell - 3])) & (np.isin(py, [2, cell - 3]))
    height[riv] += 0.6
    albedo[riv] = lin(S[3]) * 0.7
    # Grime washing down the slope away from the ridge, rust at some rivets.
    run = noise(rng, (h, w), (6.0, 0.8), wrap=False)
    wash = np.clip(run - 0.6, 0, 1) * np.clip(dy / mid, 0.2, 1)
    albedo = albedo * (1 - 0.35 * wash[..., None]) + lin(O[0]) * 0.35 * wash[..., None]
    rusty = riv & (rng.random((h, w)) < 0.35)
    ry, rx = np.nonzero(rusty)
    for yy, xx in zip(ry, rx):
        for k in range(1, int(rng.integers(3, 9))):
            yk = yy + (k if yy >= mid else -k)
            if 0 <= yk < h:
                albedo[yk, xx] = albedo[yk, xx] * 0.6 + lin(RU[1]) * 0.4 * (1 - k / 9)
    # Ridge cap: a raised steel strip with vent grilles every so often.
    cap = np.abs(y - mid + 0.5) <= 5
    height[cap] = 2.2 - 0.12 * np.abs(y[cap] - mid + 0.5)
    albedo[cap] = (lin(S[1]) * brushed(rng, (h, w), (0.3, 8.0), 0.06, wrap=False)[..., None])[cap]
    albedo[np.abs(y - mid + 0.5) == 5.5] = lin(INK)
    for vx in range(10, w - 10, 38):
        vent = cap & (x >= vx) & (x < vx + 14) & (np.abs(y - mid + 0.5) <= 3.5)
        slat = vent & (np.mod(x, 2) == 0)
        height[vent] = 1.4
        height[slat] = 2.0
        albedo[vent] = lin(INK) * 1.4
        albedo[slat] = lin(S[2]) * 0.7
    for bx in range(4, w, 16):
        for by in (mid - 4, mid + 3):
            height[by, bx] += 0.5
            albedo[by, bx] = lin(S[3]) * 0.75
    return save(render(height, albedo, wrap=False, shine=0.3, exposure=1.0), "roof-1")


def store_mat():
    """The user's dark gridded mat: black rubber anti-fatigue matting with
    a grid of drainage holes, worn smooth and shiny where feet go, grit
    and a little oil in it."""
    rng = np.random.default_rng(83)
    h, w = 96, 48
    y, x = np.mgrid[0:h, 0:w].astype(float)
    gx, gy = np.mod(x - 1, 4), np.mod(y - 1, 4)
    hole = (gx >= 1) & (gx <= 2) & (gy >= 1) & (gy <= 2)
    height = np.where(hole, -1.0, 0.6) + 0.12 * noise(rng, (h, w), 1.0, wrap=False)
    rubber = lin(INK) * 1.9 + lin(S[0]) * 0.25
    albedo = np.broadcast_to(rubber, (h, w, 3)).copy() * (1 + 0.08 * rng.standard_normal((h, w)))[..., None]
    albedo[hole] = lin(INK) * 0.55
    # Worn path down the middle: smoother, a little lighter and shinier.
    wear = np.exp(-((x - 24) / 11) ** 2) * (0.6 + 0.4 * noise(rng, (h, w), 6, wrap=False).clip(-1, 1))
    albedo *= (1 + 0.25 * wear)[..., None]
    # Grit and a few chips of concrete caught in the holes.
    grit = hole & (rng.random((h, w)) < 0.05)
    albedo[grit] = lin(C[2]) * (0.5 + 0.4 * rng.random((grit.sum(), 1)))
    height[grit] += 0.6
    oil = noise(rng, (h, w), 4, wrap=False) > 1.5
    albedo[oil] = albedo[oil] * 0.7 + lin(O[0]) * 0.15
    # Bevelled edge.
    edge = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y))
    height -= np.clip(1.5 - edge, 0, 1.5) * 0.6
    shine = 0.15 + 0.25 * wear
    return save(render(height, albedo, wrap=False, shine=shine, exposure=1.05), "store-mat-1")


def store_sign():
    """Dark brushed steel plate: joints at the tile's top and left edges so
    tiles line up into one board, rivets in the corners, scratches."""
    rng = np.random.default_rng(84)
    h = w = 24
    y, x = np.mgrid[0:h, 0:w].astype(float)
    height = 0.05 * noise(rng, (h, w), (0.4, 4.0))
    joint = (y == 0) | (x == 0)
    height[joint] -= 0.8
    albedo = lin(S[0]) * 0.85 * brushed(rng, (h, w), (0.3, 8.0), 0.035)[..., None]
    albedo = np.broadcast_to(albedo, (h, w, 3)).copy()
    albedo[joint] = lin(INK) * 0.8
    for bx, by in [(3, 3), (20, 3), (3, 20), (20, 20)]:
        height[by, bx] += 0.9
        albedo[by, bx] = lin(S[2]) * 0.8
    # A few fine scratches.
    for _ in range(3):
        sx, sy = rng.integers(2, 20), rng.integers(4, 20)
        for k in range(int(rng.integers(3, 8))):
            xx, yy = sx + k, sy + (k // 3)
            if xx < w and yy < h:
                albedo[yy, xx] = albedo[yy, xx] * 0.6 + lin(S[3]) * 0.25
    return save(render(height, albedo, wrap=True, shine=0.3), "store-sign-1")


def window():
    """The user's laser fence, same layout: two posts (x 2-3, 28-29, y 8-22)
    on wider feet (row 23), three beams (rows 10-11, 15-16, 20-21). The
    posts become steel emitter columns, a lens at each beam; the beams a
    hot core with a soft see-through glow (not graded: they're light)."""
    rng = np.random.default_rng(85)
    h = w = 32
    y, x = np.mgrid[0:h, 0:w].astype(float)
    post = ((x >= 2) & (x <= 3) | (x >= 28) & (x <= 29)) & (y >= 8) & (y <= 22)
    foot = (y == 23) & (((x >= 1) & (x <= 4)) | ((x >= 27) & (x <= 30)))
    solid = post | foot
    # Each post a round column: lit on its left pixel.
    height = np.where(solid, 1.5, 0.0)
    height[post & ((x == 2) | (x == 28))] = 1.8
    albedo = np.broadcast_to(lin(S[1]) * 0.8, (h, w, 3)).copy()
    albedo *= brushed(rng, (h, w), (3.0, 0.3), 0.06, wrap=False)[..., None]
    albedo[foot] = lin(S[0]) * 0.8
    albedo[(y == 8) & post] = lin(S[3]) * 0.8                       # caps
    beams = [10, 15, 20]
    for by in beams:
        lens = post & ((y == by) | (y == by + 1)) & ((x == 3) | (x == 28))
        albedo[lens] = lin(RD[0]) * 0.9
    img = render(height, albedo, wrap=False, shine=0.5, exposure=1.0, alpha=np.where(solid, 255, 0).astype(np.uint8))
    # Beams: light, composited over (not graded). Hot pink-white core on
    # the upper row, red on the lower, a faint glow a pixel above and below,
    # flaring at the lenses.
    hot = np.array(hex_rgb("#ffd6d6"), float)
    red = np.array(hex_rgb("#ff2a2a"), float)
    glow = np.array(hex_rgb("#ff3030"), float)
    for by in beams:
        for xx in range(4, 28):
            flicker = 0.92 + 0.08 * rng.random()
            img[by, xx, :3] = np.clip(hot * flicker, 0, 255)
            img[by, xx, 3] = 255
            img[by + 1, xx, :3] = np.clip(red * flicker, 0, 255)
            img[by + 1, xx, 3] = 255
            for gy, a in ((by - 1, 70), (by + 2, 55)):
                img[gy, xx, :3] = glow
                img[gy, xx, 3] = a
        for xx in (4, 27):          # flare at the lenses
            img[by - 1, xx, 3] = 120
            img[by + 2, xx, 3] = 100
    return save(img, "window-1")


def main():
    imgs = [door(), window(), store_sign(), store_mat(), roof()]
    scale = lambda img: 4 if img.shape[0] <= 32 else 2 if img.shape[0] <= 100 else 1
    sheet = np.zeros((340, 4 + sum(i.shape[1] * scale(i) + 8 for i in imgs), 4), np.uint8)
    sheet[..., :3] = hex_rgb(C[1])
    sheet[..., 3] = 255
    x = 4
    for img in imgs:
        sc = scale(img)
        big = np.repeat(np.repeat(img, sc, 0), sc, 1)
        hh, ww = big.shape[:2]
        a = big[..., 3:4] / 255.0
        sheet[4:4 + hh, x:x + ww, :3] = (big[..., :3] * a + sheet[4:4 + hh, x:x + ww, :3] * (1 - a)).astype(np.uint8)
        x += ww + 8
    os.makedirs(PREV, exist_ok=True)
    pixr.save(sheet, os.path.join(PREV, "hd_misc.png"))
    print("drew door, window, sign, mat, roof")


if __name__ == "__main__":
    main()
