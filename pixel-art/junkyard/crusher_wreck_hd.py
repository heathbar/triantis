"""Made from the Crusher's own art, so it matches. The front and back share a
canvas, so the two line up as the truck did.

python3 crusher_wreck_hd.py [--install]
"""
import math, os, shutil, sys
import numpy as np
from PIL import Image
from scipy import ndimage

from grade import grade
from palette import RAMPS, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
ORIG = os.path.join(HERE, "orig", "boss", "crusher.png")
ART = os.path.join(HERE, "out", "boss", "crusher.png")
OUT = os.path.join(HERE, "out", "boss")
PREV = os.path.join(HERE, "previews")
ASSETS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "junkyard", "boss"))
LIGHT = np.array([-0.55, -0.6])
LIGHT /= np.linalg.norm(LIGHT)
RNG = np.random.default_rng(23)
TEAR_Y = 48


def parts():
    """As boss_hd.py reads them."""
    img = np.array(Image.open(ORIG).convert("RGBA"))
    h, w = img.shape[:2]
    a = img[..., 3] >= 128
    rgb = img[..., :3].astype(float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    black = a & (rgb.sum(-1) < 30)
    navy = a & ~black & (b > r) & (b > g) & (r < 90)
    orange = a & (r > 200) & (g > 110) & (b < 90)
    tyre = navy & ((x < 13) | (x > 38))
    glass = navy & ~tyre
    paint = a & ~black & ~navy
    return a, black, tyre, glass, paint, orange


def smooth_noise(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    n = rng.random((h // scale + 3, w // scale + 3))
    n = ndimage.zoom(n, scale, order=3)[:h, :w]
    return (n - n.min()) / max(n.max() - n.min(), 1e-6)


def wheel():
    hd = np.array(Image.open(ART).convert("RGBA")).astype(float)
    a, black, tyre, glass, paint, orange = parts()
    rubber = hd[tyre][:, :3].mean(0)
    purple = hd[paint & ~orange][:, :3].mean(0)
    steel = [np.array(hex_rgb(c), float) for c in RAMPS["steel"]]
    n = 24
    c = (n - 1) / 2.0
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = x - c, y - c
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    facing = -(dx * LIGHT[0] + dy * LIGHT[1]) / np.maximum(r, 1e-6)
    R = 11.4
    col = np.zeros((n, n, 3))
    alpha = np.zeros((n, n))
    lug = np.mod(ang * 12 / (2 * math.pi) + 0.12 * (r - 9), 1.0) < 0.6
    outer = np.where(lug, R, R - 0.75)
    tyre_m = (r <= outer) & (r > 6.4)
    bulge = np.clip(1 - np.abs(r - 8.9) / 2.6, 0, 1)
    shade = 0.55 + 0.3 * bulge * (0.5 + 0.5 * facing) + 0.12 * facing
    col[tyre_m] = (rubber * shade[..., None])[tyre_m]
    col[tyre_m & ~lug & (r > R - 2.4)] *= 0.62
    fleck = tyre_m & (np.abs(r - 8.6) < 0.6) & (np.mod(ang * 40 / (2 * math.pi), 1.0) < 0.3) & (dy < -3)
    col[fleck] = col[fleck] * 0.6 + steel[2] * 0.4
    alpha[tyre_m] = 1
    lip = (r <= 6.4) & (r > 5.3)
    col[lip] = (purple * (0.75 + 0.35 * facing[..., None]))[lip]
    dish = (r <= 5.3) & (r > 2.4)
    # The dish slopes down toward the middle: its far side catches the light.
    d_shade = np.clip(0.45 - 0.35 * facing + 0.15 * (r - 3.8) / 1.5, 0.15, 0.9)
    col[dish] = (steel[1] * (1 - d_shade[..., None]) + steel[4] * d_shade[..., None])[dish]
    spoke = dish & (np.mod(ang * 5 / (2 * math.pi) + 0.1, 1.0) < 0.22)
    col[spoke] = col[spoke] * 0.6 + steel[4] * 0.4
    hub = r <= 2.4
    col[hub] = (steel[3] * (0.8 + 0.3 * facing[..., None]))[hub]
    nuts = (np.abs(r - 3.2) < 0.7) & (np.mod(ang * 5 / (2 * math.pi), 1.0) < 0.2)
    col[nuts] = steel[0]
    alpha[r <= 6.4] = 1
    col[(r < 1.5) & (dx < 0) & (dy < 0)] = steel[5]
    soot = smooth_noise(n, n, 4, 5) * np.clip(-facing, 0, 1)
    col *= (1 - 0.35 * soot)[..., None]
    edge = (alpha > 0) & ~ndimage.binary_erosion(alpha > 0)
    col[edge] *= 0.45
    out = np.zeros((n, n, 4), np.uint8)
    out[..., :3] = np.clip(np.round(grade(col.reshape(-1, 3), chroma_knee=0.17, chroma_scale=1.0).reshape(n, n, 3)), 0, 255)
    out[..., 3] = (alpha * 255).astype(np.uint8)
    return out


def wreck():
    hd = np.array(Image.open(ART).convert("RGBA")).astype(float)
    a, black, tyre, glass, paint, orange = parts()
    h, w = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    body = a & ~tyre
    # Outline pixels that only bordered a tyre go with it.
    near_body = ndimage.binary_dilation(paint | glass, np.ones((3, 3), bool))
    body &= ~(black & ~near_body)
    col = hd[..., :3].copy()
    lum = col @ np.array([0.3, 0.55, 0.15])
    k = 0.5 + 0.45 * smooth_noise(h, w, 6, 1) + 0.25 * smooth_noise(h, w, 2, 2) - 0.12
    k += 0.25 * np.clip(1 - y / 18.0, 0, 1)
    k += 0.3 * np.clip(1 - np.abs(y - TEAR_Y) / 6.0, 0, 1)
    k = np.clip(k, 0.35, 0.97)
    soot = np.array([22.0, 19.0, 20.0]) + (lum / 255.0)[..., None] * np.array([70.0, 58.0, 52.0])
    col = col * (1 - k[..., None]) + soot * k[..., None]
    rust = [np.array(hex_rgb(c_), float) for c_ in RAMPS["rust"]]
    blister = (smooth_noise(h, w, 3, 3) > 0.72) & paint
    col[blister] = col[blister] * 0.45 + rust[0] * 0.55
    col[orange] = col[orange] * 0.55 + rust[1] * 0.45 * (0.6 + 0.4 * smooth_noise(h, w, 2, 4)[orange])[:, None]
    hole = glass.copy()
    col[hole] = np.array([12.0, 10.0, 12.0]) + 10 * smooth_noise(h, w, 2, 6)[hole][:, None]
    frame = glass & ndimage.binary_dilation(~glass & body, np.ones((3, 3), bool))
    shard = frame & (RNG.random((h, w)) < 0.18)
    col[shard] = np.array([78.0, 80.0, 92.0]) * (0.7 + 0.5 * RNG.random(shard.sum()))[:, None]
    for _ in range(9):
        cy, cx = RNG.integers(4, h - 4), RNG.integers(14, w - 14)
        rr = RNG.uniform(1.5, 3.0)
        d = np.hypot(y - cy, x - cx)
        m = (d < rr) & paint
        col[m] *= 0.7
        lipm = (np.abs(d - rr) < 0.6) & paint & ((x - cx) * LIGHT[0] + (y - cy) * LIGHT[1] < 0)
        col[lipm] = np.minimum(col[lipm] * 1.4, 255)
    seams = body & ~black & (k > 0.75)
    idx = np.argwhere(seams)
    for yy, xx in idx[RNG.choice(len(idx), size=min(14, len(idx)), replace=False)]:
        col[yy, xx] = (255, 150, 50) if RNG.random() < 0.5 else (210, 70, 30)
    cut = TEAR_Y + np.round(np.cumsum(RNG.integers(-1, 2, w)) * 0.5).clip(-2, 2)
    front = body & (y < cut[None, :])
    back = body & (y >= cut[None, :] + 1)
    for m, side in ((front, -1), (back, 1)):
        edge = m & ~ndimage.binary_erosion(m, np.ones((3, 3), bool))
        torn = edge & (np.abs(y - cut[None, :]) <= 2)
        col[torn] = col[torn] * 0.35
        bite = torn & (RNG.random((h, w)) < 0.3) & ~black
        m &= ~bite
    col[black & body] = col[black & body] * 0.3
    graded = grade(col.reshape(-1, 3), chroma_knee=0.17, chroma_scale=0.9).reshape(h, w, 3)
    outs = []
    for m in (front, back):
        o = np.zeros((h, w, 4), np.uint8)
        o[..., :3] = np.clip(np.round(graded), 0, 255)
        o[..., 3] = np.where(m, 255, 0)
        outs.append(o)
    return outs


def scrap(front, back):
    cuts = [(front, 3, 19, 10, 7), (front, 30, 2, 6, 9), (front, 0, 16, 10, 4), (back, 66, 15, 9, 5)]
    out = []
    for i, (src, y0, x0, w_, h_) in enumerate(cuts):
        piece = src[y0:y0 + h_, x0:x0 + w_].copy()
        yy, xx = np.mgrid[0:h_, 0:w_].astype(float)
        e = np.minimum.reduce([xx, yy, w_ - 1 - xx, h_ - 1 - yy])
        keep = (e > 0.5) | (RNG.random((h_, w_)) < 0.55)
        keep &= ~((e < 1.5) & (np.minimum(xx, w_ - 1 - xx) + np.minimum(yy, h_ - 1 - yy) < 1.5))
        piece[..., 3] = np.where(keep & (piece[..., 3] > 0), 255, 0)
        if piece[..., 3].sum() == 0:
            piece[..., 3] = np.where(keep, 255, 0)
            piece[..., :3] = (60, 52, 50)
        m = piece[..., 3] > 0
        edge = m & ~ndimage.binary_erosion(m)
        piece[..., :3][edge] = (piece[..., :3][edge] * 0.5).astype(np.uint8)
        out.append(piece)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    files = {}
    files["crusher-wheel.png"] = wheel()
    front, back = wreck()
    files["crusher-wreck-front.png"] = front
    files["crusher-wreck-back.png"] = back
    for i, p in enumerate(scrap(front, back)):
        files["crusher-scrap-%d.png" % (i + 1)] = p
    for name, arr in files.items():
        Image.fromarray(arr, "RGBA").save(os.path.join(OUT, name))
    hd = Image.open(ART).convert("RGBA")
    W, H = 200, 90
    prev = Image.new("RGBA", (W, H), (96, 88, 78, 255))
    prev.alpha_composite(hd, (4, 9))
    prev.alpha_composite(Image.fromarray(front), (66, 6))
    prev.alpha_composite(Image.fromarray(back).rotate(-8, resample=Image.NEAREST, center=(26, 36)), (69, 14))
    prev.alpha_composite(Image.fromarray(files["crusher-wheel.png"]), (126, 8))
    prev.alpha_composite(Image.fromarray(files["crusher-wheel.png"]).rotate(70, resample=Image.NEAREST), (154, 30))
    xx = 126
    for i in range(4):
        p = Image.fromarray(files["crusher-scrap-%d.png" % (i + 1)])
        prev.alpha_composite(p, (xx, 64))
        xx += p.width + 6
    prev.resize((W * 5, H * 5), Image.NEAREST).save(os.path.join(PREV, "hd_crusher_wreck.png"))
    if "--install" in sys.argv:
        for name in files:
            shutil.copy(os.path.join(OUT, name), os.path.join(ASSETS, name))
        print("installed", ", ".join(files))
    print("drew crusher wreck")


if __name__ == "__main__":
    main()
