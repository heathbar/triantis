"""Photo-real meadow pieces for the shop, the lane doors and the windows.

Each keeps the user's design, rebuilt at photo-real detail:
  door-1.png        28x16   lane door: two grey-painted timber leaves with
                            inset panels, steel handles either side of the gap
  roof-1.png        128x328 the shop's roof: terracotta clay tiles in the
                            orange-red of the user's brick roof, overlapping
                            courses down each slope, a half-round ridge cap
                            along the middle, moss and lichen on the old tiles
  store-mat-1.png   48x96   the checkpoint plate: a coir doormat (bristles,
                            a darker woven border, worn where boots go)
  store-sign-1.png  24x24   the shop signs' board tile: dark stained planks
  window-1.png      32x27   windows between lanes: the user's wooden fence
                            (pointed posts on a rail), see-through

Each is a height field and a colour map, lit from the top left like the
ground (ground.py), then put through the act's grade. The helpers are the
junkyard's misc_hd.py's.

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
G, SG, E, S, BK, Y, RO = (RAMPS[k] for k in ("grass", "sage", "earth", "stone", "bark", "sun", "rose"))
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def noise(rng, shape, sigma, wrap=True):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap" if wrap else "reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def render(height, albedo, wrap=True, bump=2.0, ambient=0.22, exposure=1.1, shadow_len=3, shine=None, alpha=None):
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
    rgb = grade(linear_to_srgb(col).reshape(-1, 3)).reshape(height.shape + (3,))
    img = np.zeros(height.shape + (4,), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = 255 if alpha is None else alpha
    return img


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, name + ".png"))
    return img


# ---------------------------------------------------------------------------

def door():
    """Two grey-painted timber leaves, each with an inset panel, a steel
    rail along the top, handles either side of the gap (the user's design)."""
    rng = np.random.default_rng(61)
    h, w = 16, 28
    y, x = np.mgrid[0:h, 0:w].astype(float)
    leaf = np.where(x < 14, 0, 1)
    lx = np.where(leaf == 0, x, x - 14)
    height = np.full((h, w), 1.0)
    # The inset panel in each leaf, framed by stiles and rails.
    panel = (lx >= 3) & (lx <= 10) & (y >= 3) & (y <= 12)
    height[panel] = 0.55
    height[(lx == 0) | (lx == 13)] = 0.75
    height[:2] = 1.6
    height[(x == 13) | (x == 14)] = -0.8
    # Vertical boards in the panels, grain everywhere.
    grain = noise(rng, (h, w), (2.5, 0.4), wrap=False)
    height += 0.08 * grain + 0.1 * panel * (np.mod(lx - 3, 3) == 0) * -1
    paint = lin("#7f8388") * 0.9
    albedo = np.broadcast_to(paint, (h, w, 3)).copy()
    albedo *= (1 + 0.08 * grain)[..., None]
    # Paint flaking off the lower part, the wood showing through.
    flake = np.clip(noise(rng, (h, w), 0.8, wrap=False) * 0.8 - 0.9 + y / h * 0.6, 0, 1) > 0.3
    albedo[flake] = lin(BK[1]) * 0.8
    # Damp and dirt splashed up from the ground.
    albedo *= (1 - 0.22 * np.clip((y - 9) / 7, 0, 1))[..., None]
    # A dark groove round each inset panel (the user's door has a strong frame line).
    groove = panel & ((lx == 3) | (lx == 10) | (y == 3) | (y == 12))
    height[groove] = 0.25
    albedo[groove] *= 0.6
    albedo[:2] = lin(S[1]) * 0.7
    albedo[(x == 13) | (x == 14)] = lin(INK) * 0.5
    albedo *= (1 + 0.06 * rng.standard_normal((h, w)))[..., None]
    for hx in (11, 16):
        height[7:9, hx] += 1.0
        albedo[7:9, hx] = lin(S[3])
    return save(render(height, albedo, wrap=False, shine=0.25), "door-1")


def roof():
    """Terracotta clay tiles in overlapping courses running down each slope
    from a half-round ridge cap along the middle (light from the top left,
    so the top slope faces it and the bottom one is in shade: the shop
    building darkens its bottom half too)."""
    rng = np.random.default_rng(62)
    h, w = 328, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    mid = h / 2
    course = 9.0                      # each course shows 9px of tile
    tile_w = 8.0
    down = np.where(y < mid, mid - y, y - mid)       # distance from the ridge
    row = np.floor(down / course)
    off = np.where(np.mod(row, 2) == 0, 0.0, tile_w / 2)
    tx = np.mod(x + off, tile_w)
    ty = np.mod(down, course) / course               # 0 at the top edge of a tile's showing part
    tile_id = (row * 37 + np.floor((x + off) / tile_w)).astype(int)
    # Each tile: slightly curved across (a pantile's roll), thicker at its
    # lower (exposed) edge, which casts a shadow on the course below.
    roll = np.cos((tx - tile_w / 2) / tile_w * math.pi) * 0.5
    height = roll + 0.9 * ty + 0.15 * noise(rng, (h, w), 0.8, wrap=True)
    gap = (tx < 0.8)                                   # the joint between tiles
    height[gap] -= 0.5
    # Ridge cap: half-round tiles along the middle.
    ridge = np.abs(y - mid) < 6
    cap = np.mod(x, 14)
    height[ridge] = 2.2 + 1.2 * np.cos((y[ridge] - mid) / 6 * math.pi / 2) - 0.4 * (cap[ridge] < 1)
    # Colour: each tile its own fired clay, mottled, weathered darker.
    clays = ["#a8502f", "#b45b34", "#9c4a2c", "#bf6a3e", "#8f432a", "#a65a3a", "#7d3c27"]
    pick = rng.integers(0, len(clays), tile_id.max() + 1)
    albedo = np.stack([lin(c) for c in clays])[pick[tile_id]] * 0.85
    albedo *= (0.85 + 0.3 * rng.random(tile_id.max() + 1))[tile_id][..., None]
    albedo *= (1 + 0.1 * noise(rng, (h, w), 1.5) + 0.05 * rng.standard_normal((h, w)))[..., None]
    albedo[gap] *= 0.5
    albedo[ridge] = lin("#8a4630") * (0.9 + 0.15 * noise(rng, (h, w), 1.0)[ridge])[..., None]
    # Weathering: soot-dark lower edges, moss in the joints, lichen rosettes.
    albedo *= (1 - 0.18 * ty)[..., None]
    moss = (gap | (ty > 0.82)) & (noise(rng, (h, w), 4.0) > 1.25) & (rng.random((h, w)) < 0.6)
    albedo[moss] = (lin(G[1]) * 0.45 + lin(SG[0]) * 0.55) * (0.7 + 0.5 * rng.random((moss.sum(), 1)))
    height[moss] += 0.3
    lichen = np.clip(noise(rng, (h, w), 1.0) - 2.3, 0, 1) > 0
    albedo[lichen] = albedo[lichen] * 0.55 + lin("#b8a882") * 0.45
    return save(render(height, albedo, wrap=True, bump=1.6, shadow_len=4, shine=0.15), "roof-1")


def store_mat():
    """A coir doormat: stiff bristles in tufted rows, a darker woven border,
    flattened and paler in the middle where boots go, dirt at the edges."""
    rng = np.random.default_rng(63)
    h, w = 96, 48
    y, x = np.mgrid[0:h, 0:w].astype(float)
    bristle = rng.standard_normal((h, w))
    rows = 0.35 * (np.mod(y, 3) == 0)
    height = 1.0 + 0.35 * bristle + rows * -1 + 0.2 * noise(rng, (h, w), 1.5, wrap=False)
    border = np.minimum.reduce([x, w - 1 - x, y, h - 1 - y]) < 4
    weave = np.mod(x + y, 2) == 0
    height[border] = 1.1 + 0.3 * weave[border]
    height[np.minimum.reduce([x, w - 1 - x, y, h - 1 - y]) < 1] = 0.6
    coir = lin("#9a6c3a")
    albedo = coir * (0.8 + 0.35 * rng.random((h, w)))[..., None]
    albedo *= (1 + 0.12 * noise(rng, (h, w), (0.4, 2.5), wrap=False))[..., None]
    albedo[border] = lin("#5a3a22") * (0.8 + 0.3 * weave[border])[..., None]
    worn = np.exp(-(((x - w / 2) / 13) ** 2 + ((y - h / 2) / 30) ** 2))
    albedo *= (1 + 0.15 * worn)[..., None]
    height -= 0.4 * worn
    dirt = np.clip(noise(rng, (h, w), 4, wrap=False) * 0.5 - 0.1, 0, 1)
    albedo = albedo * (1 - 0.45 * dirt[..., None]) + lin(E[1]) * 0.45 * dirt[..., None]
    return save(render(height, albedo, wrap=False, bump=1.2, ambient=0.28), "store-mat-1")


def store_sign():
    """Dark stained planks running across, joints at the tile's top and left
    edges so tiles line up into one board, nail heads at the plank ends."""
    rng = np.random.default_rng(64)
    h = w = 24
    y, x = np.mgrid[0:h, 0:w].astype(float)
    grain = noise(rng, (h, w), (0.5, 4.0))
    height = 0.12 * grain
    joint = (np.mod(y, 8) == 0) | (x == 0)
    height[joint] -= 0.7
    albedo = lin("#3c2a1e") * (1 + 0.22 * grain + 0.05 * rng.standard_normal((h, w)))[..., None]
    plank = np.floor(y / 8)
    albedo *= (0.9 + 0.1 * np.array([0.0, 1.0, 0.5])[plank.astype(int)])[..., None]
    albedo[joint] = lin(INK) * 0.8
    for bx, by in [(2, 3), (2, 11), (2, 19), (21, 3), (21, 11), (21, 19)]:
        height[by, bx] += 0.9
        albedo[by, bx] = lin(S[1])
    return save(render(height, albedo, wrap=True, shine=0.2), "store-sign-1")


def window():
    """The user's fence: three pointed posts on a rail, in weathered wood with
    a grain, see-through between them, with a soft shadow of the wood on
    whatever's under it."""
    rng = np.random.default_rng(65)
    h, w = 27, 32
    y, x = np.mgrid[0:h, 0:w].astype(float)
    solid = np.zeros((h, w), bool)
    height = np.zeros((h, w))
    posts = [(1, 7), (13, 19), (25, 31)]                  # x ranges (the user's layout)
    for x0, x1 in posts:
        cx = (x0 + x1 - 1) / 2
        half = (x1 - x0) / 2
        # A pointed top: rows above y=6 narrow to the point at y=0.
        width_at = np.where(y < 6, half * (y + 1) / 6, half)
        post = (np.abs(x - cx) <= width_at) & (y < 26)
        solid |= post
        height = np.where(post, 1.6 + 0.6 * np.cos(np.clip((x - cx) / max(half, 1), -1, 1) * math.pi / 2), height)
    rail = (y >= 11) & (y <= 13)
    rail_only = rail & ~solid
    solid |= rail
    height = np.where(rail_only, 1.1 + 0.3 * (y == 11), height)
    grain = noise(rng, (h, w), (3.0, 0.4))
    height += 0.12 * grain
    albedo = lin("#8a5a36") * (1 + 0.2 * grain + 0.06 * rng.standard_normal((h, w)))[..., None]
    albedo[rail_only] = lin("#6c4529") * (1 + 0.15 * noise(rng, (h, w), (0.4, 3.0))[rail_only])[..., None]
    # Weathered: grey at the tops, damp and green at the feet.
    albedo = albedo * (1 - 0.3 * np.clip(1 - y / 8, 0, 1))[..., None] + \
        lin(S[2]) * 0.3 * np.clip(1 - y / 8, 0, 1)[..., None]
    foot = np.clip((y - 20) / 6, 0, 1)
    albedo = albedo * (1 - 0.35 * foot[..., None]) + lin(G[0]) * 0.35 * foot[..., None]
    alpha = np.where(solid, 255, 0).astype(np.uint8)
    img = render(height, albedo, wrap=False, bump=1.4, alpha=alpha)
    under = np.zeros((h, w), bool)
    under[1:, 1:] = solid[:-1, :-1]
    under &= ~solid
    img[under, :3] = hex_rgb(INK)
    img[under, 3] = 90
    return save(img, "window-1")


def main():
    imgs = [door(), store_mat(), store_sign(), window(), roof()]
    scale = lambda img: 4 if img.shape[0] <= 32 else 2 if img.shape[0] <= 100 else 1
    sheet = np.zeros((340, 4 + sum(i.shape[1] * scale(i) + 8 for i in imgs), 4), np.uint8)
    sheet[..., :3] = hex_rgb(E[1])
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
    print("drew door, roof, mat, sign, window")


if __name__ == "__main__":
    main()
