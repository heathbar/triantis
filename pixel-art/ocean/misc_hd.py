"""Photo-real ocean pieces for the shop, the lane doors and the signs.

Each keeps the user's design, rebuilt at photo-real detail:
  door-1.png        28x16   lane door: the user's steel hatch, two leaves
                            in a dark navy frame, each with a pitted,
                            wet steel panel, pale handles by the gap,
                            barnacles and rust along the foot
  roof-1.png        128x328 the shop's roof: the user's mossy green stones
                            (their 24px tile), as big water-worn stones
                            under algae and moss, a row of capstones along
                            the ridge in the middle
  store-mat-1.png   48x96   the checkpoint plate: the user's seaweed, as a
                            thick mat of kelp and sea lettuce fronds inside
                            a border of tarred rope
  store-sign-1.png  24x24   the shop signs' board tile: bleached driftwood
                            planks (the act had none: it used the shared
                            assets/misc/store-sign.png)
The fences between lanes are in fences_hd.py.

Each is a height field and a colour map, lit from the top left like the
ground (ground.py), then seen through some of the ground's water (water.py,
so the shop stands in the same sea as the floor round it) and put through the
act's grade. The helpers are the junkyard's misc_hd.py's.

python3 misc_hd.py -> out/environment/*.png, previews/hd_misc.png
"""
import math, os
import numpy as np
from scipy import ndimage

import pixr
from palette import RAMPS, INK, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
from water import veil

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")
KE, TE, SA, S, WO, GO, CO, VI, WA = (RAMPS[k] for k in ("kelp", "teal", "sand", "stone", "wood", "gold", "coral", "violet", "water"))
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def noise(rng, shape, sigma, wrap=True):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap" if wrap else "reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def render(height, albedo, wrap=True, bump=2.0, ambient=0.22, exposure=1.1, shadow_len=3, shine=None, alpha=None,
           water=0.0):
    """Light a height field (top-left light), shade albedo (linear), put
    `water` (0..1) of the ground's water over it (water.py), grade."""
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
    rgb = veil(linear_to_srgb(col).reshape(-1, 3), water)
    rgb = grade(rgb).reshape(height.shape + (3,))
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
    """The user's steel hatch: two leaves in a dark navy frame, each with an
    inset steel panel (pitted, blotched with wet and dry patches), pale
    handles either side of the gap, barnacles and rust along the foot."""
    rng = np.random.default_rng(61)
    h, w = 16, 28
    y, x = np.mgrid[0:h, 0:w].astype(float)
    leaf = np.where(x < 14, 0, 1)
    lx = np.where(leaf == 0, x, x - 14)
    height = np.full((h, w), 1.2)
    panel = (lx >= 3) & (lx <= 10) & (y >= 3) & (y <= 12)
    rim = (lx >= 2) & (lx <= 11) & (y >= 2) & (y <= 13) & ~panel
    height[panel] = 0.7 + 0.12 * noise(rng, (h, w), 1.2, wrap=False)[panel]
    height[rim] = 0.95
    height[(x == 13) | (x == 14)] = -0.8
    frame = lin("#1e2a3e")
    albedo = np.broadcast_to(frame, (h, w, 3)).copy() * (1 + 0.08 * rng.standard_normal((h, w)))[..., None]
    albedo[rim] = lin("#34445c") * (0.9 + 0.2 * rng.random((rim.sum(), 1)))
    # Steel: lighter toward the top left (the user's panels catch the light
    # there), a soft mottle of wet and dry, fine pitting.
    sheen = 1.25 - 0.06 * (lx - 3) - 0.04 * (y - 3)
    steel = lin("#56627a") * (sheen + 0.1 * noise(rng, (h, w), 1.0, wrap=False) + 0.05 * rng.standard_normal((h, w)))[..., None]
    albedo[panel] = steel[panel]
    pits = panel & (rng.random((h, w)) < 0.04)
    height[pits] -= 0.25
    albedo[pits] *= 0.65
    # Rivets round each panel.
    for rx in (2, 11):
        for ry in (2, 13):
            for off in (0, 14):
                height[ry, rx + off] += 0.5
                albedo[ry, rx + off] = lin(S[2]) * 0.9
    # Rust weeping from the rivets, barnacles along the foot.
    rust = (rim | panel) & (noise(rng, (h, w), (2.0, 0.5), wrap=False) > 1.4) & (y > 8)
    albedo[rust] = albedo[rust] * 0.5 + lin("#7a4a30") * 0.5
    for bx in rng.choice(np.r_[1:12, 16:27], 6, replace=False):
        by = rng.integers(13, 16)
        albedo[by, bx] = lin("#a8a496") * (0.8 + 0.3 * rng.random())
        height[by, bx] += 0.6
    albedo[(x == 13) | (x == 14)] = lin(INK) * 0.5
    for hx in (11, 16):
        height[7:9, hx] += 1.0
        albedo[7:9, hx] = lin(S[3]) * 0.9
    return save(render(height, albedo, wrap=False, shine=0.35, exposure=1.05, water=0.2), "door-1")


def stones(rng, h, w, cell, relax=4):
    """A wrapping field of rounded stones: (id per pixel, -1 = joint; dome
    0..1). Feature points on a jittered grid of `cell` px, relaxed."""
    ny, nx = h // cell, w // cell
    gy, gx = np.mgrid[0:ny, 0:nx]
    pts = np.stack([(gx + 0.15 + 0.7 * rng.random((ny, nx))) * cell,
                    (gy + 0.15 + 0.7 * rng.random((ny, nx))) * cell], -1).reshape(-1, 2)
    yy, xx = np.mgrid[0:h, 0:w] + 0.5
    def dists(p):
        out = np.full((2, h, w), 1e9)
        own = np.zeros((h, w), int)
        for k, (px, py) in enumerate(p):
            d = np.hypot((xx - px + w / 2) % w - w / 2, (yy - py + h / 2) % h - h / 2)
            closer = d < out[0]
            out[1] = np.where(closer, out[0], np.minimum(out[1], d))
            out[0] = np.where(closer, d, out[0])
            own = np.where(closer, k, own)
        return out, own
    for _ in range(relax):
        _, own = dists(pts)
        for k in range(len(pts)):
            sel = own == k
            if sel.any():
                pts[k] = (np.angle(np.exp(2j * np.pi * xx[sel] / w).mean()) / (2 * np.pi) * w % w,
                          np.angle(np.exp(2j * np.pi * yy[sel] / h).mean()) / (2 * np.pi) * h % h)
    d, own = dists(pts)
    ident = np.where(d[1] - d[0] > 1.6, own, -1)
    inside = ndimage.distance_transform_edt(np.tile(ident >= 0, (3, 3)))[h:2 * h, w:2 * w]
    dome = np.zeros((h, w))
    for k in range(len(pts)):
        sel = ident == k
        if sel.any():
            dome[sel] = inside[sel] / inside[sel].max()
    return ident, dome


def roof():
    """The user's mossy green stones, big and water-worn, under a coat of
    moss and algae (thicker in the joints and on the stones' shaded feet),
    with a row of larger capstones along the ridge in the middle (light from
    the top left; the shop building shades the bottom half itself)."""
    rng = np.random.default_rng(62)
    h, w = 328, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    ident, dome = stones(rng, h, w, 16, relax=3)
    mid = h / 2
    is_stone = ident >= 0
    height = np.where(is_stone, 0.6 + 2.2 * np.sqrt(dome), -0.5) + 0.12 * noise(rng, (h, w), 0.8)
    # Ridge: capstones (a row of big rounded blocks) along the middle.
    ridge = np.abs(y - mid) < 8
    cap = np.mod(x + 3, 16)
    cap_dome = np.sqrt(np.clip(1 - ((y - mid) / 8) ** 2, 0, 1)) * np.sin(np.clip(cap - 1, 0, 14) / 14 * math.pi) ** 0.4
    height = np.where(ridge, 1.6 + 3.2 * cap_dome, height)
    is_stone = is_stone & ~(ridge & (cap < 1.5))
    height[ridge & (cap < 1.5)] = -0.5
    n = ident.max() + 1
    greys = np.stack([lin(c) for c in ("#5e6a5c", "#535e56", "#6a7466", "#4c5650", "#707868")])
    albedo = greys[rng.integers(0, len(greys), n)][np.maximum(ident, 0)] * (0.85 + 0.3 * rng.random(n))[np.maximum(ident, 0)][..., None]
    albedo *= (1 + 0.12 * noise(rng, (h, w), 1.2) + 0.06 * rng.standard_normal((h, w)))[..., None]
    albedo[~is_stone] = lin("#1e2a20") * (0.7 + 0.5 * rng.random((h, w)))[~is_stone][..., None]
    albedo[ridge] = lin("#5a6458") * (0.85 + 0.3 * noise(rng, (h, w), 1.2)[ridge])[..., None]
    # Moss and algae: the user's roof is green, so most stones are mossed,
    # the tops lighter and sunlit, the feet and joints deep and dark.
    cover = np.clip(0.75 + 0.5 * noise(rng, (h, w), 3.0) + 0.6 * (1 - dome) - 0.2 * ridge, 0, 1)
    tuft = rng.random((h, w))
    moss_col = (lin(KE[1]) * (0.6 + 0.8 * dome[..., None]) * 0.75 + lin(KE[2]) * 0.25 * dome[..., None])
    moss_col *= (0.75 + 0.5 * tuft)[..., None]
    m = (cover > 0.45) & (tuft < 0.55 + 0.4 * cover)
    albedo[m] = albedo[m] * 0.15 + moss_col[m] * 0.85
    height[m] += 0.35 * tuft[m]
    deep = (~is_stone) & (rng.random((h, w)) < 0.7)
    albedo[deep] = lin(KE[0]) * (0.5 + 0.4 * rng.random((deep.sum(), 1)))
    height[deep] += 0.4
    # The odd barnacle cluster and a pink coralline crust on bare stone.
    albedo[ridge & (cap < 1.5)] = lin("#1e2a20") * 0.8
    crust = is_stone & ~m & (noise(rng, (h, w), 3.0) > 1.9)
    albedo[crust] = albedo[crust] * 0.6 + (lin(CO[3]) * 0.6 + lin(VI[2]) * 0.4) * 0.4 * 0.8
    return save(render(height, albedo, wrap=True, bump=1.9, shadow_len=4, shine=0.12, exposure=1.36, water=0.4), "roof-1")


def store_mat():
    """The user's seaweed as a mat: a thick tangle of kelp and sea lettuce
    fronds inside a border of tarred rope, trodden flat in the middle."""
    rng = np.random.default_rng(63)
    h, w = 96, 48
    y, x = np.mgrid[0:h, 0:w].astype(float)
    height = np.zeros((h, w))
    albedo = np.broadcast_to(lin(KE[0]) * 0.5, (h, w, 3)).copy()
    # Fronds: thick strokes in random directions, drawn lowest first.
    greens = [lin(KE[0]), lin(KE[1]), lin(KE[1]), lin(KE[2]) * 0.8, lin(KE[1]) * 0.6 + lin(TE[1]) * 0.4,
              lin(KE[1]) * 0.75 + lin(GO[0]) * 0.25]
    for i in range(1100):
        cx, cy = rng.random() * w, rng.random() * h
        ang = rng.normal(-1.2, 0.6) if rng.random() < 0.7 else rng.random() * math.tau
        length = rng.uniform(9, 20)
        width = rng.uniform(0.9, 1.8)
        col = greens[rng.integers(len(greens))] * rng.uniform(0.75, 1.15)
        base = i / 900 * 1.5
        for s in np.arange(0, length, 0.5):
            t = s / length
            px = cx + math.cos(ang + 0.4 * t * t) * s
            py = cy + math.sin(ang + 0.4 * t * t) * s
            wd = width * math.sin(math.pi * min(0.15 + t, 1.0)) + 0.3
            sel = (np.hypot(x - px, y - py) < wd)
            hh = base + 0.6 * (1 - abs(2 * t - 1)) + 0.25 * np.cos((np.hypot(x - px, y - py) / max(wd, 0.5)) * math.pi / 2)
            sel &= hh > height
            rib = np.hypot(x - px, y - py) < 0.6
            albedo[sel] = col * (0.75 + 0.35 * t) * np.where(rib[sel], 1.25, 1.0)[..., None]
            height[sel] = hh[sel]
    height *= 0.7
    worn = np.exp(-(((x - w / 2) / 13) ** 2 + ((y - h / 2) / 30) ** 2))
    height -= 0.6 * worn
    albedo *= (1 + 0.08 * rng.standard_normal((h, w)))[..., None]
    # Tarred rope border: twisted strands, 4 px.
    edge = np.minimum.reduce([x, w - 1 - x, y, h - 1 - y])
    border = edge < 4
    along = np.where((x < 4) | (x > w - 5), y, x)
    twist = np.mod(along + edge * 1.0, 4)
    height[border] = 1.6 + 0.6 * np.cos((edge[border] - 1.5) / 2.0 * math.pi / 2) - 0.5 * (twist[border] < 1)
    albedo[border] = lin("#3a2e24") * (0.75 + 0.15 * twist[border] / 4)[..., None]
    albedo[border & (twist < 1)] *= 0.55
    albedo[edge < 1] *= 0.6
    return save(render(height, albedo, wrap=False, bump=1.1, ambient=0.28, shine=0.35, exposure=1.32, water=0.34),
                "store-mat-1")


def store_sign():
    """Weathered driftwood planks (dark and wet, so the white lettering reads) running across, joints at the tile's top
    and left edges so tiles line up into one board, worn grain, salt-white
    at the edges, a few barnacles, nail heads at the plank ends."""
    rng = np.random.default_rng(64)
    h = w = 24
    y, x = np.mgrid[0:h, 0:w].astype(float)
    grain = noise(rng, (h, w), (0.5, 4.0))
    height = 0.2 * grain
    joint = (np.mod(y, 8) == 0) | (x == 0)
    height[joint] -= 0.7
    plank = np.floor(y / 8).astype(int)
    tones = np.stack([lin("#3e3630"), lin("#4a4038"), lin("#38302a")])     # wet, weathered
    albedo = tones[plank] * (1 + 0.25 * grain + 0.06 * rng.standard_normal((h, w)))[..., None]
    py = np.mod(y, 8)
    salt = (py == 1) | (py == 7)
    albedo[salt] = albedo[salt] * 0.8 + lin(S[2]) * 0.12
    albedo[joint] = lin(INK) * 0.8
    for bx, by in [(2, 3), (2, 11), (2, 19), (21, 3), (21, 11), (21, 19)]:
        height[by, bx] += 0.9
        albedo[by, bx] = lin("#6a4a34")
    for bx, by in [(9, 6), (10, 6), (15, 14), (6, 22)]:
        height[by, bx] += 0.6
        albedo[by, bx] = lin("#a8a496")
    return save(render(height, albedo, wrap=True, shine=0.2, exposure=1.25, water=0.25), "store-sign-1")


def main():
    imgs = [door(), store_mat(), store_sign(), roof()]
    scale = lambda img: 4 if img.shape[0] <= 32 else 2 if img.shape[0] <= 100 else 1
    sheet = np.zeros((340, 4 + sum(i.shape[1] * scale(i) + 8 for i in imgs), 4), np.uint8)
    sheet[..., :3] = hex_rgb(WA[0])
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
    print("drew door, roof, mat, sign")


if __name__ == "__main__":
    main()
