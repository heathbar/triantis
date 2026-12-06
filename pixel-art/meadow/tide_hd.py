"""The meadow tide: a wildfire burning along the lane (scripts/braid/braid_tide.gd).

  tide-flame-1.png  big flame, 8 looping frames side by side (34x46 each)
  tide-flame-2.png  small flame, 8 looping frames side by side (22x30 each)
  tide-smoke-1a..c  smoke puffs (40, 30, 20 px), soft and see-through
  tide-embers-1a,b  128x128 seamless see-through layers of glowing embers
                    (they pulse out of step in the game, so they twinkle)
  tide-body-1.png   the burnt ground: the meadow's background-1.png (same
                    size, same world-aligned tiling) after the fire

The flames are drawn standing on the tide's front edge (bottom centre of the
frame on the edge), rising up the screen whichever way the lane runs. Each
frame samples one periodic noise field a step further along, so the 8 frames
loop without a jump. Everything goes through the act's grade (grade.py),
the flames more gently (they give off light, so they keep their heat).

python3 tide_hd.py  -> out/environment/tide-*.png, previews/hd_tide.png
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

from grade import grade_image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from tide_common import SS, periodic_noise, sample  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREVIEWS = os.path.join(HERE, "previews")
FRAMES = 8


# Fire colour by temperature: dull red at the ragged edge to a cream core.
FIRE_STOPS = [
    (0.00, (92, 22, 14)),
    (0.16, (150, 36, 18)),
    (0.34, (206, 70, 22)),
    (0.52, (236, 118, 30)),
    (0.70, (248, 166, 44)),
    (0.86, (252, 210, 96)),
    (1.00, (255, 240, 180)),
]


def fire_colour(t):
    t = np.clip(t, 0, 1)
    xs = [s[0] for s in FIRE_STOPS]
    return np.stack([np.interp(t, xs, [s[1][c] for s in FIRE_STOPS]) for c in range(3)], -1)


def flame_frames(w, h, seed, lean=0.0):
    """FRAMES RGBA frames of one patch of burning grass, w x h pixels, its
    base at the bottom centre: a glowing bed at the foot, flames rising off
    it. The body is a rounded dome; vertically stretched noise rising through
    it (stronger higher up) eats it into ragged, licking tongues, so the
    shape comes out different every frame and loops after FRAMES."""
    rng = np.random.default_rng(seed)
    W, H = w * SS, h * SS
    period = H * 2                      # the noise repeats every `period` rows
    turb = periodic_noise((period, W * 2), 1.15, rng, low_cut=2.0)
    warp = periodic_noise((period, W * 2), 1.7, rng, low_cut=1.5)
    fine = periodic_noise((period, W * 2), 0.7, rng, low_cut=6.0)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    up = 1.0 - (yy + 0.5) / H           # 0 at the base, 1 at the top
    cx = (xx + 0.5) / W - 0.5           # -0.5..0.5
    frames = []
    for i in range(FRAMES):
        ph = 2 * np.pi * i / FRAMES
        scroll = period * i / FRAMES    # the noise rises one period per loop
        ys = yy * 0.4 + scroll          # stretched: features run upward
        wx = sample(warp, ys * 1.6, xx * 0.5) * W * (0.1 + 0.25 * up)
        sway = (0.05 * np.sin(ph) + 0.03 * np.sin(2 * ph + 1.1)) * up ** 1.5 + lean * up ** 2
        x = cx + wx / W + sway
        # A rounded dome, breathing a little with the loop.
        top = 1.05 + 0.05 * np.sin(ph + 0.4)
        # (Rounded off at the foot too, so a flame drawn over the ash
        # doesn't end in a flat line.)
        half = (0.48 * np.clip(1 - up / top, 0, 1) ** 0.6 + 0.02) * np.clip(up / 0.16, 0, 1) ** 0.5
        across = np.clip(1 - (np.abs(x) / half) ** 2, 0, 1)
        n = sample(turb, ys, xx * 0.6 + wx) * 0.75 + sample(fine, ys * 1.5, xx * 1.5 + wx) * 0.25
        heat = across * (1.3 - 0.8 * up) - np.clip(n + 0.2, 0, None) * (0.2 + 1.9 * up) \
            + np.clip(-n, 0, None) * 0.25 * (1 - up)
        # The burning bed at the foot: an ellipse of glowing grass.
        bed = np.clip(1 - (cx / 0.46) ** 2 - ((up - 0.12) / 0.1) ** 2, 0, 1)
        heat = np.maximum(heat, bed * (0.55 + 0.25 * n))
        thr = 0.2
        t = np.clip((heat - thr) / 0.75, 0, 1) ** 0.85
        t = t * (1.0 - 0.35 * up)        # cooler up top
        rgb = fire_colour(t)
        solid = (heat > thr).astype(float)
        halo = ((heat > thr - 0.1) & (heat <= thr)).astype(float)
        a = solid + halo * 0.45
        rgb = np.where(halo[..., None] > 0, fire_colour(np.full_like(t, 0.22)), rgb)
        # Downsample: average colour over the covered subpixels.
        cov = a.reshape(h, SS, w, SS).mean((1, 3))
        col = (rgb * a[..., None]).reshape(h, SS, w, SS, 3).sum((1, 3))
        col /= np.maximum(a.reshape(h, SS, w, SS).sum((1, 3))[..., None], 1e-6)
        out = np.zeros((h, w, 4), np.uint8)
        out[..., :3] = np.clip(np.round(col), 0, 255).astype(np.uint8)
        # A few alpha steps: solid flame, a see-through flickering fringe.
        alpha = np.where(cov > 0.7, 255, np.where(cov > 0.4, 200, np.where(cov > 0.18, 110, 0)))
        keep = alpha > 0
        # Only the flame itself: bits torn off the tips would read as dirt
        # (the code draws bright embers flying off instead).
        lab, count = ndimage.label(keep)
        if count > 1:
            sizes = ndimage.sum(keep, lab, range(1, count + 1))
            keep = lab == (1 + int(np.argmax(sizes)))
        out[..., 3] = np.where(keep, alpha, 0)
        out[~keep, :3] = 0
        frames.append(out)
    return frames


def grade_fire(img):
    # Gentle: a flame gives off light, so it keeps most of its heat.
    return grade_image(img, hue_pull=0.12, chroma_scale=1.0, chroma_knee=0.16, tone=0.15)


def sheet(frames):
    h, w, _ = frames[0].shape
    s = np.zeros((h, w * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        s[:, i * w:(i + 1) * w] = f
    return s


def smoke_puff(size, seed):
    rng = np.random.default_rng(seed)
    S = size * SS
    yy, xx = np.mgrid[0:S, 0:S].astype(float)
    c = (S - 1) / 2
    n = periodic_noise((S, S), 1.4, rng, low_cut=1.5)
    # A clump of three or four round billows.
    dens = np.zeros((S, S))
    for k in range(4):
        ang = rng.uniform(0, 2 * np.pi)
        off = rng.uniform(0.0, 0.22) * S
        rad = rng.uniform(0.26, 0.36) * S
        bx, by = c + np.cos(ang) * off, c + np.sin(ang) * off * 0.8
        r = np.hypot(xx - bx, yy - by) / rad + n * 0.22
        dens = np.maximum(dens, np.clip(1 - r, 0, 1) ** 0.7)
    # Lit from the top left: lighter there, darker under.
    lit = 0.5 + 0.5 * np.clip(((c - xx) + (c - yy)) / S, -1, 1)
    grey = 118 + 72 * lit + n * 12
    rgb = np.stack([grey * 1.02, grey, grey * 0.94], -1)
    a = np.clip(dens * 1.1, 0, 0.9)
    rgb = rgb.reshape(size, SS, size, SS, 3).mean((1, 3))
    a = a.reshape(size, SS, size, SS).mean((1, 3))
    # Few alpha steps: pixel art smoke, not a blur.
    a = np.round(a * 5) / 5
    out = np.zeros((size, size, 4), np.uint8)
    out[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    out[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    return out


def burnt_ground(seed=7):
    """The meadow ground (out/environment/background-1.png) burnt: the same
    size and tiling, drawn world-aligned like it, so every blade of grass
    turns to char and ash right where it grew. Blades go charcoal with pale
    ash on their lit tops, bare soil goes dark and scorched, flowers go to
    ash; wide drifts of grey-white ash and black soot vary it."""
    rng = np.random.default_rng(seed)
    src = np.asarray(Image.open(os.path.join(OUT, "background-1.png")).convert("RGB"), float)
    h, w, _ = src.shape
    r, g, b = src[..., 0], src[..., 1], src[..., 2]
    lum = 0.3 * r + 0.55 * g + 0.15 * b
    grass = np.clip((g - (r + b) / 2 - 4) / 22, 0, 1)
    colour = np.clip((np.max(src, -1) - np.min(src, -1) - 60) / 40, 0, 1) * (1 - grass)
    # Big drifts (wrap with the ground's own tiling).
    drift = periodic_noise((h, w), 2.0, rng, low_cut=3.0)
    soot = periodic_noise((h, w), 1.6, rng, low_cut=8.0)
    speck = periodic_noise((h, w), 0.6, rng, low_cut=40.0)
    lt = np.clip((lum - 40) / 120, 0, 1)
    # Grass: charcoal, the lit tops of blades ashen.
    char = np.array([30, 26, 23], float)
    ash_grey = np.array([112, 107, 99], float)
    ash_white = np.array([182, 176, 162], float)
    tip = np.clip((lt - 0.6) * 2.0, 0, 1)[..., None] * 0.6
    burnt_grass = char * (1 - tip) + ash_grey * tip
    burnt_grass = burnt_grass * (0.7 + 0.45 * lt[..., None])
    # Soil: the same pattern, scorched dark and greyed.
    grey = lum[..., None]
    burnt_soil = (src * 0.35 + grey * 0.65) * 0.5 + np.array([6, 2, 0])
    out = burnt_soil * (1 - grass[..., None]) + burnt_grass * grass[..., None]
    out = out * (1 - colour[..., None]) + ash_white * colour[..., None]
    # Drifts of ash (stronger on lit pixels: it settles on top) and soot.
    a = np.clip((drift * 1.2 + speck * 0.35 - 0.1) * 1.8, 0, 1)[..., None] * (0.35 + 0.65 * lt[..., None])
    out = out * (1 - a * 0.75) + (ash_grey * 0.6 + ash_white * 0.4) * a * 0.75
    s = np.clip((soot * 1.4 - 0.25) * 2.0, 0, 1)[..., None]
    out = out * (1 - 0.45 * s)
    # Dark, dying embers (the live ones are drawn in code and twinkle).
    n = int(h * w / 2500)
    ys, xs = rng.integers(0, h, n), rng.integers(0, w, n)
    out[ys, xs] = np.array([108, 36, 22])
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(np.round(out), 0, 255).astype(np.uint8)
    img[..., 3] = 255
    return grade_image(img)


def ember_layer(seed, size=128, count=70):
    """A seamless see-through layer of glowing embers for the smouldering ash
    just behind the front. Two of them (a, b) pulse out of step in the game,
    so the embers twinkle."""
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), np.uint8)
    for _ in range(count):
        x, y = rng.integers(0, size, 2)
        hot = rng.random()
        core = fire_colour(np.array(0.55 + 0.45 * hot))
        rim = fire_colour(np.array(0.12 + 0.15 * hot))
        cells = [(0, 0)] + ([(1, 0)] if rng.random() < 0.35 else []) + ([(0, 1)] if rng.random() < 0.2 else [])
        for dx, dy in cells:
            img[(y + dy) % size, (x + dx) % size] = [*np.round(core).astype(int), 255]
        # A dim glow round the bigger ones.
        if len(cells) > 1 or hot > 0.7:
            for dx, dy in ((-1, 0), (2, 0), (0, -1), (1, -1), (0, 2), (1, 1)):
                px, py = (x + dx) % size, (y + dy) % size
                if img[py, px, 3] == 0:
                    img[py, px] = [*np.round(rim).astype(int), 120]
    return img


def build():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREVIEWS, exist_ok=True)
    big = [grade_fire(f) for f in flame_frames(34, 46, 11)]
    small = [grade_fire(f) for f in flame_frames(22, 30, 23, lean=0.04)]
    Image.fromarray(sheet(big)).save(os.path.join(OUT, "tide-flame-1.png"))
    Image.fromarray(sheet(small)).save(os.path.join(OUT, "tide-flame-2.png"))
    for letter, size, seed in (("a", 40, 3), ("b", 30, 5), ("c", 20, 9)):
        Image.fromarray(grade_image(smoke_puff(size, seed))).save(
            os.path.join(OUT, "tide-smoke-1%s.png" % letter))
    for letter, seed in (("a", 31), ("b", 37)):
        Image.fromarray(grade_fire(ember_layer(seed))).save(
            os.path.join(OUT, "tide-embers-1%s.png" % letter))
    Image.fromarray(burnt_ground()).save(os.path.join(OUT, "tide-body-1.png"))
    return big, small


if __name__ == "__main__":
    build()
    print("built tide art")
