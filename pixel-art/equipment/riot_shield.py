"""Riot Shield art: a tall, slightly curved panel of clear polycarbonate in a
black rubber rim, with a grip bar and an arm strap on the back, standing on
the ground the way its owner holds it. Rendered with the junkyard's
ray-marcher (pixel-art/junkyard/pixr.py) like the other equipment, not put
through any act's grade.

The panel is see-through: the scene is rendered twice, with and without the
panel, and the panel's pixels are laid as a pale, half-clear tint (brighter
and more solid where it catches the light) over what's behind it, so the
grip shows through from the front and the player and enemies show through
in the game.

Writes assets/weapons/equipment/riot_shield.png: FRAMES frames side by side,
each W x H, frame k facing screen angle k * 360 / FRAMES degrees (0 = right,
90 = down, toward the camera, like Godot's angles). In every frame the point
on the ground under the shield's middle is at pixel ANCHOR
(scripts/equipment/riot_shield.gd). Previews go to previews/.

    python3 pixel-art/equipment/riot_shield.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))
sys.path.insert(0, HERE)

import pixr  # noqa: E402
from pixr import Scene, Shape, sd_box, sd_capsule, fbm, rot  # noqa: E402
from equipment_hd import _mats, _hex, PREV, EQUIP, GUNMETAL, STEEL  # noqa: E402

FRAMES = 16
TOWARD_CAMERA = 0.5
W, H = 30, 34
ANCHOR = (15, 27)

# Shield shape (world pixels): face toward local +z, bottom held off the ground.
WIDTH = 14.0
BOTTOM, TOP = 2.5, 25.0
THICK = 0.7
BEND = 34.0            # radius the panel curves round (bulges outward)
RIM = 1.0              # rubber rim width over the face
RIM_THICK = 1.5

RUBBER = ["#121218", "#1c1c24", "#272731", "#34343f", "#454552", "#5c5c6a"]
# Panel tint: shadowed -> lit. Clear plastic with a faint blue-grey cast.
GLASS_DARK = np.array(_hex("#4c6274"), float)
GLASS_LIT = np.array(_hex("#c8dcea"), float)
GLASS_SHINE = np.array(_hex("#f4fbff"), float)
LABEL = np.array(_hex("#f0f0ea"), float)


def _bent(p):
    """Panel space: (arc length across, height, distance out from the curve)."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    zc = z + BEND
    r = np.hypot(x, zc)
    s = np.arctan2(x, zc) * BEND
    return np.stack([s, y - (BOTTOM + TOP) / 2, r - BEND], -1)


HALF = np.array([WIDTH / 2, (TOP - BOTTOM) / 2, THICK / 2])


def sd_panel(p):
    return sd_box(_bent(p), HALF - [RIM * 0.5, RIM * 0.5, 0], 0.2)


def sd_rim(p):
    q = _bent(p)
    outer = sd_box(q, [HALF[0], HALF[1], RIM_THICK / 2], 0.5)
    inner = sd_box(q, [HALF[0] - RIM, HALF[1] - RIM, RIM_THICK], 0.0)
    return np.maximum(outer, -inner)


GRIP_Y = (BOTTOM + TOP) / 2 - 1.0
GRIP_Z = -(THICK / 2 + 1.6)


def sd_grip(p):
    """Vertical grip bar on the back, on two stand-offs."""
    bar = sd_capsule(p, (0, GRIP_Y - 3.2, GRIP_Z), (0, GRIP_Y + 3.2, GRIP_Z), 0.75)
    lo = sd_box(p - [0, GRIP_Y - 3.6, GRIP_Z / 2], [0.6, 0.6, abs(GRIP_Z) / 2], 0.2)
    hi = sd_box(p - [0, GRIP_Y + 3.6, GRIP_Z / 2], [0.6, 0.6, abs(GRIP_Z) / 2], 0.2)
    return np.minimum(bar, np.minimum(lo, hi))


def sd_strap(p):
    """Arm strap across the back, higher up."""
    q = _bent(p)
    q[:, 1] -= 5.5
    q[:, 2] += THICK / 2 + 0.5
    return sd_box(q, [2.6, 0.8, 0.45], 0.3)


def glass_paint(pl, pw, n):
    q = _bent(pl)
    # Diagonal sheen bands, like light caught in moulded plastic.
    band = np.mod((q[:, 0] * 0.9 + q[:, 1] * 0.55) / 9.0, 1.0)
    mult = 1.0 + 0.35 * np.exp(-((band - 0.3) / 0.07) ** 2) + 0.2 * np.exp(-((band - 0.55) / 0.04) ** 2)
    mult *= 0.95 + 0.1 * fbm(pl * 0.6, 2, seed=9)
    # A plain white band across the front, near the top.
    m = np.array(["glass"] * len(pl), object)
    band_y = HALF[1] - 4.2
    m[(np.abs(q[:, 1] - band_y) < 1.1) & (q[:, 2] > 0)] = "label"
    return m, mult


def scene(yaw, with_panel=True):
    mats = _mats(
        glass=(STEEL, dict(albedo=1.0, ks=0.9, shin=40)),
        label=(["#8a8a86", "#b4b4ae", "#d8d8d0", "#f2f2ea"], dict(albedo=1.0, ks=0.3, shin=16)),
        rubber=(RUBBER, dict(albedo=0.9, ks=0.25, shin=12)),
        grip=(GUNMETAL, dict(albedo=0.9, ks=0.4, shin=18)),
        strap=(RUBBER, dict(albedo=0.8, ks=0.1, shin=8)),
    )
    sc = Scene(mats)
    R = rot(yaw=yaw)
    if with_panel:
        sc.add(Shape(sd_panel, "glass", R=R, paint=glass_paint, obj=1))
    sc.add(Shape(sd_rim, "rubber", R=R, obj=2))
    sc.add(Shape(sd_grip, "grip", R=R, obj=3))
    sc.add(Shape(sd_strap, "strap", R=R, obj=4))
    return sc


def render_frame(k):
    ang = 2 * math.pi * k / FRAMES
    fx, fy = math.cos(ang), math.sin(ang)
    # Screen down is world +z (toward the camera); local +z is the face.
    # Turned partly toward the camera, so side views show some of the face
    # instead of a sliver of edge.
    yaw = math.degrees(math.atan2(fx, fy + TOWARD_CAMERA))
    center = (W / 2 - ANCHOR[0], ANCHOR[1] - H / 2)
    full_sc = scene(yaw, True)
    full = full_sc.render(W, H, center, ground=True)
    back_sc = scene(yaw, False)
    back = back_sc.render(W, H, center, ground=True)
    img = pixr.to_photo(back_sc, back, exposure=1.55, grade_it=False, seed=31 + k)
    gi = full_sc.names.index("glass")
    glass = full["alpha"] & (full["mat"] == gi)
    # The band is solid paint on the face: copy it over as it is.
    label_img = pixr.to_photo(full_sc, full, exposure=1.55, grade_it=False, seed=31 + k)
    li = full_sc.names.index("label")
    lab = full["alpha"] & (full["mat"] == li)
    # Which way the face looks: lit from the front-left more than the back.
    for y, x in zip(*np.nonzero(glass)):
        light = float(np.clip(full["light"][y, x], 0, 1.6))
        if light > 1.0:
            col = GLASS_LIT + (GLASS_SHINE - GLASS_LIT) * min(1.0, (light - 1.0) / 0.4)
            a = 0.75 + 0.2 * min(1.0, (light - 1.0) / 0.4)
        else:
            col = GLASS_DARK + (GLASS_LIT - GLASS_DARK) * light ** 1.4
            a = 0.5 + 0.25 * light
        dst = img[y, x].astype(float)
        da = dst[3] / 255.0
        out_a = a + da * (1 - a)
        rgb = (col * a + dst[:3] * da * (1 - a)) / max(out_a, 1e-6)
        img[y, x, :3] = np.clip(np.round(rgb), 0, 255)
        img[y, x, 3] = int(round(out_a * 255))
    img[lab] = label_img[lab]
    # The panel casts a lighter shadow than solid stuff would.
    sh = (~full["alpha"]) & (~back["alpha"]) & (full["shade"] > 0.04)
    extra = np.clip(full["shade"] * 0.6 * 255 * 0.45, 0, 255).astype(np.uint8)
    img[sh, :3] = _hex(pixr.INK) if hasattr(pixr, "INK") else (26, 22, 34)
    img[sh, 3] = np.maximum(img[sh, 3], extra[sh])
    return img


def main():
    frames = [render_frame(k) for k in range(FRAMES)]
    sheet = np.concatenate(frames, axis=1)
    out = os.path.join(EQUIP, "riot_shield.png")
    Image.fromarray(sheet, "RGBA").save(out)
    # Preview: frames on a mid ground, zoomed.
    os.makedirs(PREV, exist_ok=True)
    pic = Image.fromarray(sheet, "RGBA")
    bg = Image.new("RGBA", (pic.width, pic.height), (96, 104, 78, 255))
    bg.alpha_composite(pic)
    for k in range(FRAMES):
        bg.putpixel((k * W + ANCHOR[0], ANCHOR[1]), (255, 0, 255, 255))
    bg.resize((bg.width * 6, bg.height * 6), Image.NEAREST).save(os.path.join(PREV, "riot_shield.png"))
    print("riot_shield: %d frames of %dx%d, anchor %s" % (FRAMES, W, H, ANCHOR))


if __name__ == "__main__":
    main()
