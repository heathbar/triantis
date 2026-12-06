"""Cluster Grenade, thrown: a round olive shell studded with red bomblets,
a steel fuse cap, a lever (spoon) down its side and a gold pin ring.

Drawn from shapes per frame so every tumble angle is crisp pixel art (the
light stays top-left while the grenade turns). Writes
assets/weapons/equipment/cluster_grenade.png: FRAMES frames side by side,
each SIZE x SIZE, turning a full circle (scripts/equipment/cluster_grenade.gd
plays them while it flies). Also previews/cluster_grenade.png (zoomed).

    python3 pixel-art/equipment/cluster_grenade.py
"""
import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "weapons", "equipment", "cluster_grenade.png")

SIZE = 16
FRAMES = 8
SS = 6                      # supersampling for coverage tests

OUTLINE = (26, 24, 42)
# Ramps, darkest -> lightest (hue-shifted: shadows cool, lights warm).
SHELL = [(38, 48, 52), (58, 72, 60), (86, 102, 70), (122, 138, 88), (170, 180, 120)]
BOMB = [(96, 24, 40), (150, 38, 36), (208, 74, 44), (246, 136, 70), (255, 206, 140)]
STEEL = [(60, 64, 86), (98, 104, 124), (146, 152, 168), (204, 208, 216)]
GOLD = [(150, 98, 40), (226, 178, 64), (255, 232, 150)]

LIGHT = np.array([-0.55, -0.65, 0.52])
LIGHT /= np.linalg.norm(LIGHT)

# Geometry in grenade space (unrotated, y down, origin = shell centre).
R_SHELL = 4.6
# Bomblet studs on the shell: (angle round the shell seen from the front,
# how far out from the centre 0..1, radius).
STUDS = [(-135, 0.6, 1.0), (-45, 0.6, 1.0), (45, 0.6, 1.0), (135, 0.6, 1.0),
         (0, 0.0, 1.0)]
# A dark socket this much wider than each stud separates it from the shell.
SOCKET = 0.5
CAP = (-1.6, -7.2, 1.6, -4.0)          # x0, y0, x1, y1
LEVER = [(1.2, -6.4), (3.0, -6.2), (4.2, -3.8), (4.6, -0.6)]
RING_C = (-3.4, -6.6)
RING_R = (1.2, 2.0)                     # inner, outer
CENTRE = np.array([SIZE / 2.0 - 0.0, SIZE / 2.0 + 0.8])


def quant(v, ramp):
    return ramp[int(np.clip(round(v * (len(ramp) - 1)), 0, len(ramp) - 1))]


def sphere_shade(dx, dy, r):
    """Lambert + a little ambient for a point on a sphere of radius r."""
    nz2 = max(0.0, 1.0 - (dx * dx + dy * dy) / (r * r))
    n = np.array([dx / r, dy / r, math.sqrt(nz2)])
    lam = max(0.0, float(n @ LIGHT))
    spec = lam ** 18
    return min(1.0, 0.12 + 0.78 * lam + 0.5 * spec)


def frame(angle_deg):
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    img = np.zeros((SIZE, SIZE, 4), np.uint8)
    for py in range(SIZE):
        for px in range(SIZE):
            # Majority vote over sub-samples: which part is this pixel?
            votes = {}
            shades = {}
            for sy in range(SS):
                for sx in range(SS):
                    wx = px + (sx + 0.5) / SS - CENTRE[0]
                    wy = py + (sy + 0.5) / SS - CENTRE[1]
                    # into grenade space (undo the turn)
                    x = ca * wx + sa * wy
                    y = -sa * wx + ca * wy
                    part, shade = sample(x, y, wx, wy)
                    if part:
                        votes[part] = votes.get(part, 0) + 1
                        shades.setdefault(part, []).append(shade)
            if not votes:
                continue
            total = sum(votes.values())
            if total < SS * SS * 0.42:
                continue
            part = max(votes, key=lambda k: (PRIORITY[k], votes[k]) if votes[k] >= SS * SS * 0.3 else (-1, votes[k]))
            s = float(np.mean(shades[part]))
            ramp = {"shell": SHELL, "bomb": BOMB, "cap": STEEL, "lever": STEEL, "ring": GOLD}[part]
            img[py, px, :3] = quant(s, ramp)
            img[py, px, 3] = 255
    return outline(img)


PRIORITY = {"ring": 1, "lever": 3, "cap": 2, "bomb": 4, "shell": 0}


def sample(x, y, wx, wy):
    """(part, shade 0..1) at grenade-space (x, y); wx, wy are screen space
    offsets from the centre (lighting is in screen space)."""
    hits = []
    # lever: a thick polyline
    for (x0, y0), (x1, y1) in zip(LEVER, LEVER[1:]):
        vx, vy = x1 - x0, y1 - y0
        t = max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / (vx * vx + vy * vy)))
        d = math.hypot(x - (x0 + vx * t), y - (y0 + vy * t))
        if d < 0.62:
            return "lever", 0.45 + 0.4 * (1 - t) - 0.25 * (wy > 0)
    # bomblet studs (on the shell, seen as discs)
    for ang, out, r in STUDS:
        cx = math.cos(math.radians(ang)) * R_SHELL * out
        cy = math.sin(math.radians(ang)) * R_SHELL * out
        d = math.hypot(x - cx, y - cy)
        if d < r and math.hypot(x, y) < R_SHELL + 0.2:
            return "bomb", stud_shade(x - cx, y - cy, r, wx, wy, x, y)
        if d < r + SOCKET and math.hypot(x, y) < R_SHELL:
            return "shell", 0.0
    if math.hypot(x, y) < R_SHELL:
        return "shell", min(1.0, sphere_shade(wx, wy, R_SHELL) + 0.08)
    x0, y0, x1, y1 = CAP
    if x0 <= x <= x1 and y0 <= y <= y1:
        # a little cylinder: lit on its screen-left side
        across = (x - x0) / (x1 - x0)
        return "cap", 0.85 - 0.7 * across + (0.15 if y < y0 + 1.0 else 0.0)
    d = math.hypot(x - RING_C[0], y - RING_C[1])
    if RING_R[0] <= d <= RING_R[1]:
        return "ring", 0.75 - 0.35 * (wy - 0) / 8.0 - 0.3 * ((x - RING_C[0]) > 0)
    return None, 0.0


def stud_shade(dx, dy, r, wx, wy, x, y):
    # dome normal in grenade space -> turn it to screen space by the same
    # angle the point was turned (dx, dy rotate with the grenade)
    # wx/wy - (x, y) rotation gives the turn; recover it:
    ang = math.atan2(wy, wx) - math.atan2(y, x) if (x or y) else 0.0
    c, s = math.cos(ang), math.sin(ang)
    sdx, sdy = c * dx - s * dy, s * dx + c * dy
    base = sphere_shade(sdx, sdy, r * 1.15)
    # the shell's own light falls on the stud too
    return min(1.0, 0.35 * sphere_shade(wx, wy, R_SHELL + 1.0) + 0.75 * base)


def outline(img):
    op = img[..., 3] > 0
    out = img.copy()
    H, W = op.shape
    for y in range(H):
        for x in range(W):
            if op[y, x]:
                continue
            if any(0 <= y + dy < H and 0 <= x + dx < W and op[y + dy, x + dx]
                   for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                out[y, x, :3] = OUTLINE
                out[y, x, 3] = 255
    return out


def main():
    frames = [frame(i * 360.0 / FRAMES) for i in range(FRAMES)]
    sheet = np.concatenate(frames, axis=1)
    Image.fromarray(sheet).save(OUT)
    os.makedirs(os.path.join(HERE, "previews"), exist_ok=True)
    bg = Image.new("RGBA", (sheet.shape[1] + 2, SIZE + 2), (92, 88, 80, 255))
    bg.alpha_composite(Image.fromarray(sheet), (1, 1))
    bg.resize((bg.width * 10, bg.height * 10), Image.NEAREST).save(
        os.path.join(HERE, "previews", "cluster_grenade.png"))
    print("wrote", OUT, sheet.shape)


if __name__ == "__main__":
    main()
