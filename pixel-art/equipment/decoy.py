"""Decoy art (2026-12-22): a straw-stuffed training dummy on a wooden stake,
propped up from behind by a crooked stick. A burlap sack body and head,
tied with twine at the neck, waist and wrists, straw bursting out of every
tie and in a tuft on top of the head, a stitched face, and a red-and-cream
target painted on its chest (so it doesn't read as the meadow's scarecrow
enemy, which wears a hat and coat).

Rendered with the junkyard's ray-marcher (pixel-art/junkyard/pixr.py) like
the other equipment, not put through any act's grade, since it shows up in
every act.

Writes assets/weapons/equipment/decoy.png and a zoomed preview in
previews/. Prints BASE, the picture's pixel where the stake meets the
ground (scripts/equipment/decoy.gd draws the picture so that point sits
at its feet).

    python3 pixel-art/equipment/decoy.py
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))
sys.path.insert(0, HERE)

import pixr  # noqa: E402
from pixr import Scene, Shape, sd_capsule, sd_torus, noise, fbm, rot, VIEW  # noqa: E402
from equipment_hd import _mats, _hex, render, EQUIP  # noqa: E402

W, H = 44, 48
ZOOM = 1.3

# Ramps, dark -> light (cool shadows, warm lights).
BURLAP = ["#2a1e16", "#45321f", "#64492c", "#83633c", "#a2804f", "#c09f68", "#dcc08a"]
STRAW = ["#3c2a0a", "#6a4c12", "#987018", "#c39a28", "#e0bf46", "#f2db7e", "#fff2bc"]
WOOD = ["#1c130e", "#322219", "#4c3324", "#674631", "#835b3f", "#9e7352"]
TWINE = ["#2a2420", "#4a4036", "#6e6150", "#94866c", "#b8aa8a", "#dad0b0"]
PAINT_RED = ["#2a080c", "#561014", "#87191b", "#b42723", "#d6463a", "#ec765f"]
PAINT_CREAM = ["#3e3a32", "#6c665a", "#9a9484", "#c6bfa9", "#e4dcc4", "#f6f0dc"]
THREAD = (34, 24, 22)

# Layout (world pixels, y up, z toward the viewer).
STAKE_TOP = 21.0
WAIST_Y = 12.6
TORSO = ((0.0, 16.8, 0.0), (4.7, 6.3, 3.3))
NECK_Y = 23.3
HEAD = ((0.0, 27.4, 0.4), 4.5)
SHOULDER = 20.6
WRIST_X = 9.0
WRIST_Y = 19.4


def sd_tuft(p, r0, r1, length, jag, waves, seed):
    """Straw bursting out of a tie: a flared cone along local -y, from
    radius r0 at y=0 to r1 at y=-length, its far end ragged (straws of
    different lengths)."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    radial = np.hypot(x, z)
    t = np.clip(-y / length, 0, 1)
    R = r0 + (r1 - r0) * t
    side = (radial - R) * math.cos(math.atan2(r1 - r0, length))
    theta = np.arctan2(z, x)
    ragged = jag * (0.55 + 0.45 * np.sin(theta * waves + seed)) * \
        (0.6 + 0.8 * noise(np.stack([theta * 2.3, np.zeros_like(theta), np.full_like(theta, seed)], -1), int(seed * 10)))
    bottom = (-length + ragged) - y
    top = y
    return np.maximum(side, np.maximum(bottom, top))


def straw_paint(pl, pw, n):
    """Strands: light and dark streaks running along the tuft."""
    theta = np.arctan2(pl[:, 2], pl[:, 0])
    radial = np.hypot(pl[:, 0], pl[:, 2])
    arc = theta * np.maximum(radial, 1.0)
    streak = noise(np.stack([arc * 1.9, pl[:, 1] * 0.25, np.zeros(len(pl))], -1), 7)
    return None, 0.72 + 0.5 * streak


def burlap_paint(seed):
    def paint(pl, pw, n):
        # Coarse weave and lumps where the straw pushes the sack out.
        weave = np.sign(np.sin(pl[:, 0] * 3.1) * np.sin(pl[:, 1] * 3.1))
        lumps = fbm(pl * 0.55, 3, seed=seed)
        return None, 0.86 + 0.2 * lumps + 0.035 * weave
    return paint


def torso_paint(pl, pw, n):
    _, mult = burlap_paint(31)(pl, pw, n)
    m = np.array(["burlap"] * len(pl), object)
    # The target, painted on the front (projected straight back along z).
    front = pl[:, 2] > 0.4
    r = np.hypot(pl[:, 0] - 0.2, (pl[:, 1] - 0.6) * 1.05)
    m[front & (r < 3.5)] = "red"
    m[front & (r < 2.55)] = "cream"
    m[front & (r < 1.4)] = "red"
    # Paint soaked into burlap: a little blotchy.
    painted = front & (r < 3.5)
    mult = np.where(painted, 0.92 + 0.14 * fbm(pl * 1.3, 2, seed=5), mult)
    return m, mult


def wood_paint(pl, pw, n):
    grain = noise(np.stack([pl[:, 0] * 2.6, pl[:, 1] * 0.35, pl[:, 2] * 2.6], -1), 11)
    return None, 0.8 + 0.32 * grain


def twine_paint(pl, pw, n):
    # Twisted strands: diagonal light bands.
    twist = 0.5 + 0.5 * np.sin((np.arctan2(pl[:, 2], pl[:, 0]) * 3 + pl[:, 1] * 5.0))
    return None, 0.85 + 0.25 * twist


def scaled(sdf, sx, sy, sz):
    """Squashes `sdf` by (sx, sy, sz) (kept a safe distance bound)."""
    s = np.array([sx, sy, sz])
    k = min(sx, sy, sz)
    return lambda p: sdf(p / s) * k


def scene():
    mats = _mats(
        burlap=(BURLAP, dict(albedo=0.98, ks=0.05, shin=8, dither=0.45)),
        straw=(STRAW, dict(albedo=1.0, ks=0.3, shin=14, dither=0.45)),
        wood=(WOOD, dict(albedo=0.95, ks=0.1, shin=10)),
        twine=(TWINE, dict(albedo=1.0, ks=0.1, shin=10)),
        red=(PAINT_RED, dict(albedo=1.0, ks=0.12, shin=10)),
        cream=(PAINT_CREAM, dict(albedo=1.0, ks=0.12, shin=10)),
    )
    sc = Scene(mats)

    # The stake, driven into the ground, up into the body.
    sc.add(Shape(lambda p: sd_capsule(p, (0, -1.0, 0), (0, STAKE_TOP, 0), 1.05), "wood",
                 paint=wood_paint))
    # The prop: a crooked stick from the ground behind and to the right,
    # leaning on the dummy's back.
    foot, knee, top = (8.2, -0.5, -5.6), (5.0, 7.5, -4.2), (1.6, 15.5, -2.4)
    sc.add(Shape(lambda p: sd_capsule(p, foot, knee, 0.75), "wood", paint=wood_paint))
    sc.add(Shape(lambda p: sd_capsule(p, knee, top, 0.7), "wood", paint=wood_paint))

    # The body: a stuffed sack.
    (tc, tr) = TORSO
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p, tr), "burlap", at=tc, paint=torso_paint,
                 bump=lambda p: 0.35 * fbm(p * 0.6, 2, seed=3), bump_k=1.0))
    # Twine round the waist, and the straw skirt bursting out under it.
    sc.add(Shape(scaled(lambda p: sd_torus(p, 3.55, 0.62), 1.0, 1.0, 0.72), "twine",
                 at=(0, WAIST_Y, 0), paint=twine_paint))
    sc.add(Shape(lambda p: sd_tuft(p, 3.4, 5.0, 4.6, 1.5, 9, 1.0), "straw",
                 at=(0, WAIST_Y - 0.2, 0), R=np.diag([1.0, 1.0, 0.8]), paint=straw_paint))

    # Arms: stuffed sleeves on a crossbar, drooping a little, tied at the
    # wrists with straw sticking out of the ends.
    for s in (-1, 1):
        sh, wr = (s * 3.4, SHOULDER, 0.0), (s * WRIST_X, WRIST_Y, 0.3)
        sc.add(Shape(lambda p, a=sh, b=wr: sd_capsule(p, a, b, 1.85), "burlap",
                     paint=burlap_paint(40 + s)))
        R = rot(roll=-s * 90 + s * 7)  # local -y points out along the arm
        sc.add(Shape(lambda p: sd_torus(p, 1.65, 0.55), "twine",
                     at=(s * (WRIST_X - 0.3), WRIST_Y + 0.05, 0.3), R=R, paint=twine_paint))
        sc.add(Shape(lambda p, k=s: sd_tuft(p, 1.4, 2.7, 3.6, 1.2, 7, 2.0 + k), "straw",
                     at=(s * (WRIST_X + 0.1), WRIST_Y, 0.3), R=R, paint=straw_paint))

    # The neck: twine gathering the head sack, a ruff of straw under it.
    sc.add(Shape(lambda p: sd_torus(p, 1.75, 0.6), "twine", at=(0, NECK_Y + 0.4, 0.2),
                 paint=twine_paint))
    sc.add(Shape(lambda p: sd_tuft(p, 1.8, 3.9, 1.9, 0.7, 8, 4.0), "straw",
                 at=(0, NECK_Y + 0.1, 0.2), R=np.diag([1.0, 1.0, 0.85]), paint=straw_paint))

    # The head: a stuffed sack, a little flattened, straw poking out on top.
    (hc, hr) = HEAD
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p, (hr, hr * 0.95, hr * 0.9)), "burlap", at=hc,
                 paint=burlap_paint(52), bump=lambda p: 0.3 * fbm(p * 0.7, 2, seed=9)))
    hair_at = (hc[0] - 0.4, hc[1] + hr * 0.82, hc[2] - 0.6)
    sc.add(Shape(lambda p: sd_tuft(p, 1.0, 2.4, 2.6, 1.2, 6, 5.0), "straw", at=hair_at,
                 R=rot(roll=180 + 12), paint=straw_paint))
    return sc


def face_point(lx, ly):
    """World point on the front of the head at head-local (lx, ly), as the
    camera sees it."""
    (hc, hr) = HEAD
    rx, ry, rz = hr, hr * 0.95, hr * 0.9
    # Head-local direction facing the camera, nudged to (lx, ly).
    zz = rz * math.sqrt(max(0.0, 1 - (lx / rx) ** 2 - (ly / ry) ** 2))
    return (hc[0] + lx, hc[1] + ly, hc[2] + zz)


def overlay(img, buf, project):
    """The stitched face: X eyes and a sewn smile, in dark thread, laid
    pixel by pixel so they stay crisp."""
    def put(px, py, col=THREAD, k=1.0):
        x, y = int(round(px)), int(round(py))
        if 0 <= x < img.shape[1] and 0 <= y < img.shape[0] and img[y, x, 3] > 0:
            img[y, x, :3] = np.round(img[y, x, :3] * (1 - k) + np.array(col) * k)

    # (The camera looks down, so the front of the head shows below its middle:
    # the features sit high on the sack to land mid-face on screen.)
    for s in (-1, 1):
        ex, ey = project(face_point(s * 1.65, 1.55))
        cx, cy = int(round(ex - 0.5)), int(round(ey - 0.5))
        for dx, dy in ((0, 0), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            put(cx + dx, cy + dy)
    # Mouth: a short sewn line with a tick at each end.
    m0 = project(face_point(-1.5, -0.55))
    m1 = project(face_point(1.5, -0.55))
    y = int(round((m0[1] + m1[1]) / 2 - 0.5))
    x0, x1 = int(round(m0[0] - 0.5)), int(round(m1[0] - 0.5))
    for x in range(x0, x1 + 1):
        put(x, y, k=0.85)
    for x in (x0, x1):
        put(x, y - 1, k=0.7)


def main():
    sc = scene()
    img, buf, project = render(sc, W, H, "decoy", EQUIP, zoom=ZOOM, overlay=overlay, margin=8)
    base = project((0, 0, 0))
    print("decoy: BASE", (round(base[0], 1), round(base[1], 1)),
          "head", tuple(round(v, 1) for v in project(HEAD[0])),
          "size", (W, H))


if __name__ == "__main__":
    main()
