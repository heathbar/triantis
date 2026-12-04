"""The Crusher (assets/junkyard/boss/crusher.png), photo-real.

The user's hot rod seen from above, rebuilt as a height field so it can be
lit like the ground: its own pixels are the paint (purple body, orange
flames), and its parts are read from their colours and places in the art:
  - tyres (the navy blocks at the corners): fat cylinders across the car,
    tread grooves, rubber sheen
  - body: rounded shoulders, a raised hood with a centre crease
  - cabin: the windshield sloping up to the roof, side glass sloping down,
    the roof panel on top; the glass reflects the sky
  - the bed at the back: a recessed floor inside raised sides
Lit from the top left with ambient occlusion, glossy clear-coat highlights
on the paint and a sky reflection on the glass, the black outline turned
into a dark rim, then the act's grade (with the boss's softer chroma knee).

python3 boss_hd.py -> out/boss/crusher.png, previews/hd_crusher.png
"""
import math, os
import numpy as np
from PIL import Image
from scipy import ndimage

from grade import grade, srgb_to_linear, linear_to_srgb
from palette import RAMPS, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "orig", "boss", "crusher.png")
OUT = os.path.join(HERE, "out", "boss")
PREV = os.path.join(HERE, "previews")
LIGHT = np.array([-0.55, -0.6, 0.58])
LIGHT /= np.linalg.norm(LIGHT)
VIEW = np.array([0.0, 0.0, 1.0])
SKY = srgb_to_linear(np.array(hex_rgb(RAMPS["earth"][5]), float))   # warm sky, reflected
SKY_LOW = srgb_to_linear(np.array(hex_rgb(RAMPS["blue"][1]), float))


def main():
    img = np.array(Image.open(SRC).convert("RGBA"))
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

    # --- the parts, as heights (px).
    height = np.zeros((h, w))
    # Tyres: cylinders whose axle runs across the car.
    for (x0, x1) in ((0, 13), (39, 52)):
        for (y0, y1) in ((3, 25), (49, 71)):
            sel = tyre & (x >= x0) & (x < x1) & (y >= y0) & (y < y1)
            if not sel.any():
                continue
            ys = y[sel]
            cy, ry = (ys.min() + ys.max()) / 2, (ys.max() - ys.min()) / 2 + 0.5
            u = np.clip((y - cy) / ry, -1, 1)
            height[sel] = (np.sqrt(1 - u * u) * 9.0)[sel]
    # Body: rounded shoulders from the distance to the body's edge.
    body = paint | glass
    dist = ndimage.distance_transform_edt(body)
    shoulder = np.sqrt(np.clip(dist / 4.0, 0, 1))
    height = np.where(body, 7.0 + 4.0 * shoulder, height)
    # Hood: a raised centre crease at the front.
    hood = body & (y < 22)
    height += hood * np.clip(1.6 - np.abs(x - w / 2) / 6.0, 0, 1) * 1.4
    # Cabin: windshield ramp up to the roof, side glass sloping off it.
    cabin = (y >= 22) & (y < 50) & (x >= 12) & (x <= 39)
    roof = cabin & paint & (y >= 33)
    ramp = np.clip((y - 23) / 10.0, 0, 1)
    side = np.clip(1 - np.abs(x - w / 2) / 13.0, 0, 1)
    height = np.where(cabin & glass, 11.0 + 6.0 * ramp * np.minimum(1, side * 2.2), height)
    height = np.where(roof, 17.0 + 1.2 * np.sqrt(side), height)
    # The bed: a sunken floor inside raised sides.
    bed_floor = paint & (y >= 54) & (x > 14) & (x < 38) & (rgb[..., 0] < 170)
    height = np.where(bed_floor, 6.0, height)
    height = ndimage.gaussian_filter(height, 0.6)

    # --- surface: normals, light, occlusion.
    gx, gy = np.gradient(height, axis=1), np.gradient(height, axis=0)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    # Tyre tread grooves run round the tyre (across the image rows).
    groove = tyre & (np.mod(y, 3) < 1)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    ao = np.clip(1 + 0.08 * (height - ndimage.gaussian_filter(height, 3.0)), 0.55, 1.1)
    half = (LIGHT + VIEW) / np.linalg.norm(LIGHT + VIEW)
    nh = np.clip((n * half).sum(-1), 0, 1)
    # Paint keeps the art's own colour (its shading toned down to let the
    # lighting do the work); glass and rubber get their materials.
    albedo = srgb_to_linear(rgb)
    mean_paint = albedo[paint & ~orange].mean(0)
    albedo[paint & ~orange] = albedo[paint & ~orange] * 0.7 + mean_paint * 0.3
    albedo[glass] = srgb_to_linear(np.array([34.0, 32.0, 58.0]))
    albedo[tyre] = srgb_to_linear(np.array([46.0, 44.0, 62.0]))
    albedo[groove] *= 0.45
    light = 0.2 * ao + 0.72 * diff
    col = albedo * light[..., None]
    # Clear coat on the paint: a tight hot highlight and a broad sheen.
    spec = (nh ** 40 * 0.8 + nh ** 6 * 0.06) * paint
    col += spec[..., None] * np.array([1.0, 0.95, 0.9])
    # Glass reflects the sky: bright toward the light, dark below.
    refl = np.clip(0.5 + 0.5 * (n[..., 0] * LIGHT[0] + n[..., 1] * LIGHT[1]) / 0.6, 0, 1) ** 2
    sky = SKY * refl[..., None] + SKY_LOW * (1 - refl[..., None])
    streak = np.clip(1 - np.abs((x - y * 0.6) - 4.0) / 3.0, 0, 1) * glass   # a reflected streak
    col = np.where(glass[..., None], col * 0.8 + sky * (0.12 + 0.25 * streak)[..., None] + (nh ** 60)[..., None] * 0.9,
                   col)
    # Rubber: a faint sheen.
    col += ((nh ** 8) * 0.06 * tyre)[..., None]
    # The black outline becomes a dark rim of the colour inside it.
    rim = np.zeros_like(col)
    cnt = np.zeros((h, w))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            src = np.roll(np.roll(a & ~black, dy, 0), dx, 1)
            rim += np.roll(np.roll(col, dy, 0), dx, 1) * src[..., None]
            cnt += src
    fix = black & (cnt > 0)
    col[fix] = rim[fix] / cnt[fix][:, None] * 0.35
    col[black & (cnt == 0)] = 0.004
    srgb = linear_to_srgb(col * 1.05)
    graded = grade(srgb.reshape(-1, 3), chroma_knee=0.17, chroma_scale=1.0).reshape(h, w, 3)
    out = np.zeros_like(img)
    out[..., :3] = np.clip(np.round(graded), 0, 255)
    out[..., 3] = np.where(a, 255, 0)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "crusher.png"))
    both = np.zeros((h, w * 2 + 6, 4), np.uint8)
    both[:, :w] = img
    both[:, w + 6:] = out
    Image.fromarray(both).resize((both.shape[1] * 6, h * 6), Image.NEAREST).save(os.path.join(PREV, "hd_crusher.png"))
    print("drew crusher")


if __name__ == "__main__":
    main()
