"""python3 misc_hd.py"""
import math, os
import numpy as np
from PIL import Image
from scipy import ndimage

import pixr, tufts_hd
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


def door():
    rng = np.random.default_rng(61)
    h, w = 16, 28
    y, x = np.mgrid[0:h, 0:w].astype(float)
    leaf = np.where(x < 14, 0, 1)
    lx = np.where(leaf == 0, x, x - 14)
    height = np.full((h, w), 1.0)
    panel = (lx >= 3) & (lx <= 10) & (y >= 3) & (y <= 12)
    height[panel] = 0.55
    height[(lx == 0) | (lx == 13)] = 0.75
    height[:2] = 1.6
    height[(x == 13) | (x == 14)] = -0.8
    grain = noise(rng, (h, w), (2.5, 0.4), wrap=False)
    height += 0.08 * grain + 0.1 * panel * (np.mod(lx - 3, 3) == 0) * -1
    paint = lin("#7f8388") * 0.9
    albedo = np.broadcast_to(paint, (h, w, 3)).copy()
    albedo *= (1 + 0.08 * grain)[..., None]
    flake = np.clip(noise(rng, (h, w), 0.8, wrap=False) * 0.8 - 0.9 + y / h * 0.6, 0, 1) > 0.3
    albedo[flake] = lin(BK[1]) * 0.8
    albedo *= (1 - 0.22 * np.clip((y - 9) / 7, 0, 1))[..., None]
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
    """The bottom slope is in shade: the shop building darkens its bottom half
    too."""
    rng = np.random.default_rng(62)
    h, w = 328, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    mid = h / 2
    course = 9.0
    tile_w = 8.0
    down = np.where(y < mid, mid - y, y - mid)
    row = np.floor(down / course)
    off = np.where(np.mod(row, 2) == 0, 0.0, tile_w / 2)
    tx = np.mod(x + off, tile_w)
    ty = np.mod(down, course) / course
    tile_id = (row * 37 + np.floor((x + off) / tile_w)).astype(int)
    roll = np.cos((tx - tile_w / 2) / tile_w * math.pi) * 0.5
    height = roll + 0.9 * ty + 0.15 * noise(rng, (h, w), 0.8, wrap=True)
    gap = (tx < 0.8)
    height[gap] -= 0.5
    ridge = np.abs(y - mid) < 6
    cap = np.mod(x, 14)
    height[ridge] = 2.2 + 1.2 * np.cos((y[ridge] - mid) / 6 * math.pi / 2) - 0.4 * (cap[ridge] < 1)
    clays = ["#a8502f", "#b45b34", "#9c4a2c", "#bf6a3e", "#8f432a", "#a65a3a", "#7d3c27"]
    pick = rng.integers(0, len(clays), tile_id.max() + 1)
    albedo = np.stack([lin(c) for c in clays])[pick[tile_id]] * 0.85
    albedo *= (0.85 + 0.3 * rng.random(tile_id.max() + 1))[tile_id][..., None]
    albedo *= (1 + 0.1 * noise(rng, (h, w), 1.5) + 0.05 * rng.standard_normal((h, w)))[..., None]
    albedo[gap] *= 0.5
    albedo[ridge] = lin("#8a4630") * (0.9 + 0.15 * noise(rng, (h, w), 1.0)[ridge])[..., None]
    albedo *= (1 - 0.18 * ty)[..., None]
    moss = (gap | (ty > 0.82)) & (noise(rng, (h, w), 4.0) > 1.25) & (rng.random((h, w)) < 0.6)
    albedo[moss] = (lin(G[1]) * 0.45 + lin(SG[0]) * 0.55) * (0.7 + 0.5 * rng.random((moss.sum(), 1)))
    height[moss] += 0.3
    lichen = np.clip(noise(rng, (h, w), 1.0) - 2.3, 0, 1) > 0
    albedo[lichen] = albedo[lichen] * 0.55 + lin("#b8a882") * 0.45
    return save(render(height, albedo, wrap=True, bump=1.6, shadow_len=4, shine=0.15), "roof-1")


def store_mat():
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
    """Joints only at the tile's top and left edges, so tiles line up into one
    board."""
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


PALE, RAIL = "#836547", "#614b35"
POST_TALL = 26


def weathered(albedo, y):
    albedo = albedo * (1 - 0.3 * np.clip(1 - y / 8, 0, 1))[..., None] + \
        lin(S[2]) * 0.3 * np.clip(1 - y / 8, 0, 1)[..., None]
    foot = np.clip((y - 20) / 6, 0, 1)
    return albedo * (1 - 0.35 * foot[..., None]) + lin(G[0]) * 0.35 * foot[..., None]


def under_shadow(img):
    solid = img[..., 3] == 255
    under = np.zeros(solid.shape, bool)
    under[1:, 1:] = solid[:-1, :-1]
    under &= ~solid
    img[under, :3] = hex_rgb(INK)
    img[under, 3] = 90
    return img


def fence():
    rng = np.random.default_rng(65)
    h, w = 27, 32
    y, x = np.mgrid[0:h, 0:w].astype(float)
    solid = np.zeros((h, w), bool)
    height = np.zeros((h, w))
    posts = [(1, 7), (13, 19), (25, 31)]
    for x0, x1 in posts:
        cx = (x0 + x1 - 1) / 2
        half = (x1 - x0) / 2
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
    albedo = lin(PALE) * (1 + 0.2 * grain + 0.06 * rng.standard_normal((h, w)))[..., None]
    albedo[rail_only] = lin(RAIL) * (1 + 0.15 * noise(rng, (h, w), (0.4, 3.0))[rail_only])[..., None]
    alpha = np.where(solid, 255, 0).astype(np.uint8)
    img = render(height, weathered(albedo, y), wrap=False, bump=1.4, alpha=alpha)
    return save(under_shadow(img), "fence-1")


# cast_shadows.py goes by these too. Seen from its end, posts as close together
# as in fence-1 hide all but each other's tips and look like one long pole, so
# they stand a gap apart, and are a little stouter. A bare line of them is hard
# to make out in the grass, and much narrower than the wall it stands for (32
# px, 16 in a strip), so it runs along a bed that fills that.
SIDE_LENGTH = 192
SIDE_FEET = (26, 65, 103, 141, 180)
SIDE_POST, SIDE_WIDE = 12, 8
SIDE_RAIL, RAIL_WIDE = 14, 4
RAIL_UP = 14
SIDE_TUFTS = (((1, -3, 1, 0.92), (2, 3, 1, 0.74)), ((4, -2, 1, 0.9),), ((7, -4, 0, 0.92), (5, 2, 2, 0.78)),
              ((2, -1, 1, 0.88),), ((5, -3, 1, 0.92), (1, 3, 2, 0.74)))
STONE_WIDE, STONE_LONG = 6.0, (5.0, 11.5)
FIELDSTONE = ("#969ba1", "#a39d8c", "#b0a994", "#868c90")


def side_post(k):
    rng = np.random.default_rng([66, k])
    y, x = np.mgrid[0:POST_TALL, 0:SIDE_WIDE].astype(float)
    off = (x - (SIDE_WIDE - 1) / 2) / (SIDE_WIDE / 2)
    solid = np.abs(off) <= np.where(y < 6, (y + 1) / 6, 1.0)
    grain = noise(rng, y.shape, (3.0, 0.4), wrap=False)
    height = np.where(solid, 1.6 + 0.6 * np.cos(off * math.pi / 2), 0.0) + 0.12 * grain
    albedo = lin(PALE) * (1 + 0.2 * grain + 0.06 * rng.standard_normal(y.shape))[..., None]
    alpha = np.where(solid, 255, 0).astype(np.uint8)
    # A px of nothing round it, so its edges are lit as edges.
    pad = lambda v: np.pad(v, [(0, 0), (1, 1)] + [(0, 0)] * (v.ndim - 2))
    return render(pad(height), pad(weathered(albedo, y)), wrap=False, bump=1.4, alpha=pad(alpha))[:, 1:-1]


def plant(canvas, kind, x, y, light):
    """Carried on over the tile's ends, so it tiles."""
    tuft = tufts_hd.tuft(kind)
    tuft[..., :3] = np.round(tuft[..., :3] * light)
    for wrap in (-SIDE_LENGTH, 0, SIDE_LENGTH):
        layer = Image.new("RGBA", canvas.size)
        layer.paste(Image.fromarray(tuft, "RGBA"), (x - tufts_hd.W // 2, y - tufts_hd.H + wrap))
        canvas.alpha_composite(layer)


def fence_bed():
    """As wide as the block players bump into; a narrower one shows its left
    and right edges, brought together under the rail (braid_block.gd)."""
    rng = np.random.default_rng(80)
    h, w = SIDE_LENGTH, 32
    y, x = np.mgrid[0:h, 0:w].astype(float)
    height = 0.25 * noise(rng, (h, w), 1.0)
    albedo = lin(E[0]) * (0.8 + 0.25 * rng.random((h, w)))[..., None]
    stone = np.zeros((h, w), bool)
    for middle in (STONE_WIDE / 2 + 0.6, w - STONE_WIDE / 2 - 0.6):
        long_ = []
        while sum(long_) < h:
            long_.append(rng.uniform(*STONE_LONG))
        long_ = np.array(long_) * h / sum(long_)
        at = rng.uniform(0, 8) + np.cumsum(long_) - long_ / 2
        for cy, size in zip(at, long_):
            rx, ry = STONE_WIDE / 2 * rng.uniform(0.84, 1.1), size / 2 * 1.03
            dx, dy = x + 0.5 - middle - rng.uniform(-0.45, 0.45), (y - cy + h / 2) % h - h / 2
            dx = dx + dy * rng.uniform(-0.12, 0.12)
            power = rng.uniform(2.1, 3.0)
            d = (np.abs(dx / rx) ** power + np.abs(dy / ry) ** power) ** (1 / power)
            dome = 1.0 + rng.uniform(2.0, 2.7) * np.sqrt(np.clip(1 - d ** 2.4, 0, 1))
            on = (d < 1) & (dome > height)
            height[on] = dome[on]
            stone |= on
            tone = lin(FIELDSTONE[rng.integers(len(FIELDSTONE))]) * rng.uniform(0.85, 1.2)
            albedo[on] = tone * (0.9 + 0.2 * rng.random((on.sum(), 1)))
    height += 0.14 * noise(rng, (h, w), 0.7) * stone
    moss = stone & (noise(rng, (h, w), 2.2) > 1.35)
    albedo[moss] = albedo[moss] * 0.45 + lin(G[1]) * 0.55
    img = render(height, albedo, wrap=True, bump=1.1, shadow_len=2)
    # The outside follows the stones, not a ruled line.
    side = np.minimum(x, w - 1 - x) < STONE_WIDE / 2 + 0.6
    img[side & ~stone] = 0
    canvas = Image.fromarray(img, "RGBA")
    spots = sorted((int(rng.integers(h)), int(rng.choice([9, 23]) + rng.integers(-1, 2)), k) for k in range(30))
    for row, column, k in spots:
        flower = k < 5
        plant(canvas, 8 + k % 2 if flower else int(rng.integers(8)), column, row, 1.0 if flower else rng.uniform(0.7, 0.98))
    return save(np.array(canvas), "fence-bed-1")


def fence_side():
    rng = np.random.default_rng(67)
    img = np.zeros((SIDE_LENGTH, 32, 4), np.uint8)
    y = np.arange(SIDE_LENGTH)
    shade = np.ones(SIDE_LENGTH)
    for foot in SIDE_FEET:
        shade[(y - (foot - POST_TALL + 3)) % SIDE_LENGTH < POST_TALL - RAIL_UP + 2] = 0.74
    grain = noise(rng, (SIDE_LENGTH, RAIL_WIDE), (3.5, 0.4))
    faces = np.array([1.0, 0.95, 0.8, 0.45])
    wood = lin(RAIL) * ((1 + 0.17 * grain) * faces * shade[:, None])[..., None]
    rail = np.s_[:, SIDE_RAIL:SIDE_RAIL + RAIL_WIDE]
    img[rail][..., :3] = np.clip(np.round(grade(linear_to_srgb(wood.reshape(-1, 3)))), 0, 255).reshape(wood.shape)
    img[rail][..., 3] = 255
    for k, foot in enumerate(SIDE_FEET):
        post = side_post(k)
        solid = post[..., 3] == 255
        img[foot - POST_TALL:foot, SIDE_POST:SIDE_POST + SIDE_WIDE][solid] = post[solid]
    canvas = Image.fromarray(under_shadow(img), "RGBA")
    for foot, tufts in zip(SIDE_FEET, SIDE_TUFTS):
        for kind, right, down, light in tufts:
            plant(canvas, kind, SIDE_POST + SIDE_WIDE // 2 + right, foot + down, light)
    return save(np.array(canvas), "fence-side-1")


def main():
    imgs = [door(), store_mat(), store_sign(), fence(), fence_bed(), fence_side(), roof()]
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
    print("drew door, roof, mat, sign, fences")


if __name__ == "__main__":
    main()
