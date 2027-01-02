import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../assets/class_mods"))
PREV = os.path.join(HERE, "previews")

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def ramp(*hexes):
    return np.array([rgb(h) for h in hexes])


# The fire trail's and the explosion's colours.
FIRE = ramp("#5a1410", "#8a1e16", "#de401c", "#fa8c22", "#ffce48", "#fff6c4")
WIND = ramp("#24506e", "#2f7c9c", "#55afc8", "#93dbe6", "#d2f6fa", "#ffffff")
DUST = ramp("#3e2f27", "#5e4836", "#7f6449", "#a48a64", "#c9b48b", "#ecdfbe", "#fff8e6")
STEEL = ramp("#1e1619", "#3b3b46", "#57565e", "#7a7678", "#a19c96", "#cbc5b8", "#efe9d8")
TOXIN = ramp("#16300e", "#2e5e16", "#4f8f1e", "#7fc22c", "#b6ea52", "#eaffa8")
BLOOD = ramp("#2e070c", "#5c1018", "#8e1822", "#c22a30", "#ea5a52", "#ffa08c")
SMOKE = ramp("#241e22", "#3c3438", "#58504f", "#7a706a", "#a0968a")
SCORCH = ramp("#160e0e", "#2a1a16", "#40261c", "#5a3422")


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        yy, xx = np.mgrid[0:h, 0:w]
        self.x = xx + 0.5
        self.y = yy + 0.5
        self.bayer = BAYER[yy % 4, xx % 4]

    def paint(self, mask, value, colors, alpha=1.0):
        n = len(colors)
        v = np.clip(np.broadcast_to(value, mask.shape), 0, 1) * (n - 1)
        lo = np.floor(v)
        idx = np.clip(lo + ((v - lo) > self.bayer), 0, n - 1).astype(int)
        col = colors[idx]
        al = np.broadcast_to(np.asarray(alpha, float), mask.shape)
        levels = np.array([0.0, 0.35, 0.6, 0.82, 1.0])
        # Without dither: dithered see-through reads as a checkerboard at game
        # scale.
        ai = np.clip(np.round(np.clip(al, 0, 1) * 4), 0, 4).astype(int)
        al = levels[ai]
        m = mask & (al > 0)
        src_a = np.where(m, al, 0.0)
        out_a = src_a + self.a * (1 - src_a)
        safe = np.maximum(out_a, 1e-6)
        self.rgb = np.where(m[..., None],
                            (col * src_a[..., None] + self.rgb * (self.a * (1 - src_a))[..., None]) / safe[..., None],
                            self.rgb)
        self.a = out_a

    def image(self):
        arr = np.zeros((self.h, self.w, 4), np.uint8)
        arr[..., :3] = np.clip(np.round(self.rgb), 0, 255)
        arr[..., 3] = np.clip(np.round(self.a * 255), 0, 255)
        arr[arr[..., 3] == 0] = 0
        return Image.fromarray(arr, "RGBA")


def hash01(*v):
    s = math.sin(sum((i + 1) * 12.9898 * float(x) + 78.233 * i for i, x in enumerate(v))) * 43758.5453
    return s - math.floor(s)


def vnoise(x, y, seed=0, period_x=None):
    xi = np.floor(x).astype(int)
    yi = np.floor(y).astype(int)
    fx = x - xi
    fy = y - yi
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)

    def h(ix, iy):
        if period_x:
            ix = ix % period_x
        s = np.sin(ix * 127.1 + iy * 311.7 + seed * 74.7) * 43758.5453
        return s - np.floor(s)

    a = h(xi, yi)
    b = h(xi + 1, yi)
    c = h(xi, yi + 1)
    d = h(xi + 1, yi + 1)
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(x, y, seed=0, octaves=3, period_x=None):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        f = 2 ** o
        total = total + amp * vnoise(x * f, y * f, seed + o * 17, period_x * f if period_x else None)
        norm += amp
        amp *= 0.5
    return total / norm


saved = {}


def save(name, img):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    saved[name] = img


def crescent(c, h, thick, lead_x, frame, seed):
    y0 = c.h / 2.0
    r = h * 0.62
    cx1 = lead_x - r
    cx2 = cx1 - thick
    d1 = np.hypot(c.x - cx1, c.y - y0)
    d2 = np.hypot(c.x - cx2, c.y - y0)
    inside = (d1 <= r) & (d2 > r) & (np.abs(c.y - y0) <= h / 2.0)
    local = np.maximum(r - (d2 - thick) + 0.0, 1e-3)
    depth = np.clip((r - d1) / np.maximum(d2 - d1 + (r - d1), 1e-3), 0, 1)
    along = np.clip((c.y - y0) / (h / 2.0), -1, 1)
    return inside, depth, along


def wind_blade(h, frame):
    w = max(10, int(round(h * 0.6)))
    c = Canvas(w, h)
    thick = max(3.0, h * 0.2)
    for k, (back, al) in enumerate(((thick * 1.25, 0.45), (thick * 2.3, 0.3))):
        ins, depth, along = crescent(c, h * (0.92 - 0.1 * k), thick * 0.55, w - 1.5 - back, frame, k)
        n = fbm(c.x * 0.6 + frame * 1.7 * (k + 1), c.y * 0.35, seed=11 + k)
        m = ins & (n > 0.42 + 0.06 * k) & (np.abs(along) < 0.9)
        c.paint(m, 0.35 + 0.3 * (1 - depth), WIND[1:], alpha=al)
    ins, depth, along = crescent(c, h, thick, w - 0.5, frame, 0)
    taper = 1 - np.abs(along) ** 3
    ang = np.arctan2(c.y - h / 2.0, c.x - (w - 0.5 - h * 0.62))
    streak = 0.5 + 0.5 * np.sin(ang * 9.0 - frame * math.pi / 2.0 + depth * 5.0)
    v = 0.25 + 0.75 * (1 - depth) ** 1.4 + 0.18 * (streak - 0.5)
    v = v * (0.75 + 0.25 * taper)
    al = (0.55 + 0.45 * (1 - depth)) * (0.6 + 0.4 * taper)
    c.paint(ins, v, WIND, alpha=al)
    edge = ins & (depth < 0.22) & (np.abs(along) < 0.95)
    c.paint(edge, 1.0, WIND, alpha=1.0)
    # So it reads on pale ground.
    rim = ins & (depth > 0.82) & (np.abs(along) < 0.75)
    c.paint(rim, 0.08, WIND, alpha=0.7)
    return c.image()


def shockwave(h, frame):
    w = max(12, int(round(h * 0.55)))
    c = Canvas(w, h)
    thick = max(4.0, h * 0.28)
    ins, depth, along = crescent(c, h, thick, w - 0.5, frame, 0)
    taper = 1 - np.abs(along) ** 4
    n = fbm(c.x * 0.45 - frame * 0.9, c.y * 0.45 + frame * 0.6, seed=3, octaves=3)
    body = ins & (n + (1 - depth) * 0.55 > 0.55)
    v = 0.2 + 0.55 * (1 - depth) + 0.35 * (n - 0.5)
    nl = fbm(c.x * 0.45 - frame * 0.9 - 0.7, c.y * 0.45 + frame * 0.6 - 0.7, seed=3, octaves=3)
    v = v + 0.35 * (n - nl)
    c.paint(body, v * (0.8 + 0.2 * taper), DUST[:6], alpha=(0.55 + 0.45 * (1 - depth)) * (0.5 + 0.5 * taper))
    ins2, d2, al2 = crescent(c, h * 0.86, thick * 0.6, w - 0.5 - thick * 1.1, frame, 1)
    n2 = fbm(c.x * 0.5 - frame * 1.3, c.y * 0.5, seed=9)
    c.paint(ins2 & (n2 > 0.5), 0.3 + 0.3 * n2, DUST, alpha=0.4)
    front = ins & (depth < 0.2) & (np.abs(along) < 0.97)
    c.paint(front, 0.85 + 0.15 * taper, DUST, alpha=1.0)
    rng_rocks = 5 if h < 30 else 8
    for i in range(rng_rocks):
        t = hash01(i, h)
        yy = 2 + t * (h - 4)
        along_r = (yy - h / 2) / (h / 2)
        r = h * 0.62
        xx = (w - 0.5 - r) + math.sqrt(max(r * r - (yy - h / 2) ** 2, 0)) - thick * (0.35 + 0.4 * hash01(i, 7))
        hop = math.sin((frame / 4.0 + hash01(i, 3)) * math.tau) * 1.2
        xx += hop * 0.3
        yy += hop
        size = 1.0 + 1.0 * hash01(i, 5) * (h / 40)
        d = np.hypot(c.x - xx, c.y - yy)
        rock = d <= size + 0.4
        lit = np.clip(((c.x - xx) * -0.7 + (c.y - yy) * -0.7) / max(size, 1) * 0.5 + 0.5, 0, 1)
        c.paint(rock, 0.15 + 0.6 * lit, STEEL, alpha=1.0)
    return c.image()


def burn_strip(frame):
    w, h = 16, 8
    c = Canvas(w, h)
    cy = h / 2.0
    edge = fbm(c.x * 0.5, c.y * 0.0 + 3.0, seed=21, period_x=8) * 1.6
    dist = np.abs(c.y - cy)
    rib = dist < 2.0 + edge
    c.paint(rib, 0.25 + 0.6 * (1 - dist / 3.6), SCORCH, alpha=0.82)
    seam_n = fbm(c.x * 0.375, 5.0, seed=5, period_x=6)
    pulse = 0.5 + 0.5 * np.sin(frame * math.pi / 2.0 + seam_n * 9.0)
    seam = dist < 0.55 + 0.9 * seam_n
    c.paint(rib & seam, 0.3 + 0.35 * pulse + 0.25 * (1 - dist), FIRE, alpha=1.0)
    for i in range(3):
        ex = (i * 5.3 + 2.0) % w
        ey = cy + (1.6 if i % 2 else -1.6) * (0.6 + 0.4 * hash01(i, 2))
        on = 0.5 + 0.5 * math.sin(frame * math.pi / 2.0 + i * 2.1)
        m = (np.abs(c.x - ex) < 0.5) & (np.abs(c.y - ey) < 0.5)
        c.paint(m, 0.45 + 0.5 * on, FIRE)
    return c.image()


def flame(c, base_x, base_y, height, width, sway, seed, vmax=1.0):
    t = np.clip((base_y - c.y) / height, -0.2, 1.2)
    centre = base_x + sway * t * t
    half = width * 0.5 * np.clip(np.sqrt(np.clip(1 - t, 0, 1)) * (0.6 + 0.8 * t) * (1.25 - t), 0, 2)
    half = np.where(t < 0, width * 0.5 * np.clip(1 + t * 4, 0, 1), half)
    dx = np.abs(c.x - centre)
    inside = (dx <= half + 0.15) & (t > -0.15) & (t < 1.0)
    core = 1 - np.clip(dx / np.maximum(half, 0.5), 0, 1)
    v = (0.25 + 0.7 * core * (1 - 0.7 * t) + 0.25 * (1 - t)) * vmax
    v = v + 0.15 * (fbm(c.x * 0.8, c.y * 0.8 + seed, seed=seed) - 0.5)
    c.paint(inside, v, FIRE, alpha=1.0)


def burn_flame(frame):
    w, h = 7, 12
    c = Canvas(w, h)
    heights = [10.5, 8.5, 11.5, 9.0]
    sways = [-1.2, 0.8, 1.4, -0.6]
    flame(c, 3.5, 11.6, heights[frame], 6.5, sways[frame], seed=frame)
    sx = 3.5 + sways[frame] * 1.3 + (1 if frame % 2 else -1)
    sy = 11.6 - heights[frame] - 0.8
    if 0 <= sy < h:
        c.paint((np.abs(c.x - sx) < 0.5) & (np.abs(c.y - sy) < 0.5), 0.85, FIRE)
    return c.image()


def spike_trap(frame):
    n = 23
    c = Canvas(n, n)
    cx = cy = n / 2.0
    grow = [0.45, 0.78, 1.0][frame]
    dx = c.x - cx
    dy = c.y - cy
    r = np.hypot(dx, dy)
    sh = np.hypot(dx - 1.0, dy - 1.0) < 7.5 * (0.6 + 0.4 * grow)
    c.paint(sh, 0.0, SMOKE, alpha=0.35)
    plate = r < 4.2
    nplate = fbm(c.x * 0.9, c.y * 0.9, seed=31)
    lit = np.clip(0.5 - (dx + dy) / 8.0, 0, 1)
    c.paint(plate, 0.15 + 0.4 * lit + 0.2 * (nplate - 0.5), STEEL, alpha=1.0)
    c.paint(plate & (r > 3.4), 0.1, STEEL)
    # Each turned a little so the ring isn't perfectly regular.
    for k in range(8):
        a = k * math.tau / 8 + math.pi / 8 + (hash01(k, 1) - 0.5) * 0.25
        length = (9.8 if k % 2 == 0 else 7.6) * grow
        ux, uy = math.cos(a), math.sin(a)
        along = dx * ux + dy * uy
        perp = -dx * uy + dy * ux
        t = (along - 2.0) / max(length - 2.0, 0.1)
        half = 1.35 * (1 - np.clip(t, 0, 1)) + 0.15
        m = (t >= 0) & (t <= 1) & (np.abs(perp) <= half)
        side = np.sign(perp) * np.sign(-(ux * -0.7 + uy * -0.7) * 0 + (-uy * -0.7 + ux * -0.7))
        facing = (-uy * -0.7 + ux * -0.7)
        lit_side = np.where(perp * np.sign(facing if facing != 0 else 1) > 0, 1.0, 0.0)
        v = 0.3 + 0.35 * lit_side + 0.3 * t + 0.05 * (hash01(k, 2) - 0.5)
        rust = fbm(c.x * 1.2, c.y * 1.2, seed=40 + k) > 0.66
        c.paint(m, v, STEEL, alpha=1.0)
        c.paint(m & rust & (t < 0.7), 0.35, ramp("#3a1e18", "#6b2c1e", "#9a4524", "#c66e30"))
        tip = m & (t > 0.8)
        c.paint(tip, 0.95, STEEL)
    head = r < 2.3
    v = np.clip(0.55 - (dx + dy) / 4.0 - r / 6.0, 0, 1)
    c.paint(head, v, STEEL)
    c.paint((np.abs(dx + 0.9) < 0.5) & (np.abs(dy + 0.9) < 0.5), 1.0, STEEL)
    return c.image()


DOT_W, DOT_H = 20, 24


def dot_burn(frame):
    c = Canvas(DOT_W, DOT_H)
    tongues = [(5.5, 0.0, 0.6), (10.0, 1.6, 1.0), (14.5, 3.1, 0.75)]
    for i, (x, phase, size) in enumerate(tongues):
        t = frame / 6.0 * math.tau + phase
        height = (9 + 5 * size) * (0.8 + 0.2 * math.sin(t))
        sway = 1.6 * math.sin(t * 1.0 + i)
        flame(c, x, 21.5 - 1.5 * abs(i - 1), height, 4.0 + 2.0 * size, sway, seed=i * 5 + frame)
    for i in range(4):
        p = (frame / 6.0 + hash01(i, 9)) % 1.0
        ex = 4 + 12 * hash01(i, 3) + math.sin(p * 6 + i) * 1.5
        ey = 14 - p * 13
        m = (np.abs(c.x - ex) < 0.5) & (np.abs(c.y - ey) < 0.5)
        c.paint(m, 1.0 - 0.6 * p, FIRE, alpha=1.0 - 0.5 * p)
    return c.image()


def dot_toxin(frame):
    c = Canvas(DOT_W, DOT_H)
    haze = fbm(c.x * 0.3 + frame * 0.4, c.y * 0.3 - frame * 0.5, seed=61)
    body = np.hypot((c.x - 10) / 8.0, (c.y - 15) / 8.0) < 1.0
    c.paint(body & (haze > 0.62), 0.5, TOXIN, alpha=0.35)
    for i in range(6):
        p = (frame / 6.0 + i / 6.0 + 0.13 * hash01(i, 1)) % 1.0
        bx = 4 + 12 * hash01(i, 4) + 1.2 * math.sin(p * 7 + i)
        by = 21 - p * 18
        rad = 0.9 + 1.6 * hash01(i, 8) * (0.5 + 0.5 * p)
        d = np.hypot(c.x - bx, c.y - by)
        if p > 0.86:
            ring = (np.abs(d - rad - 1.0) < 0.55) & (((c.x - bx) * 3 + (c.y - by) * 5).astype(int) % 2 == 0)
            c.paint(ring, 0.8, TOXIN, alpha=0.8)
            continue
        ball = d <= rad + 0.25
        lit = np.clip(0.5 - ((c.x - bx) + (c.y - by)) / (2.5 * rad + 0.5), 0, 1)
        c.paint(ball, 0.25 + 0.55 * lit, TOXIN, alpha=0.9)
        c.paint(ball & (d > rad - 0.6), 0.12, TOXIN, alpha=0.9)
        if rad >= 1.4:
            c.paint((np.abs(c.x - (bx - rad * 0.45)) < 0.5) & (np.abs(c.y - (by - rad * 0.45)) < 0.5),
                    1.0, TOXIN)
    p = (frame / 6.0) % 1.0
    dy = 18 + p * 5
    drip = (np.abs(c.x - 13) < 0.6 + 0.4 * (c.y > dy - 0.5)) & (c.y > dy - 2.0) & (c.y < dy + 0.7)
    c.paint(drip, 0.55, TOXIN, alpha=0.9)
    return c.image()


def dot_bleed(frame):
    c = Canvas(DOT_W, DOT_H)
    drops = [(6.5, 0.0), (12.5, 0.38), (9.0, 0.7), (15.0, 0.18)]
    for i, (x, phase) in enumerate(drops):
        p = (frame / 6.0 + phase) % 1.0
        top = 8 + 3 * hash01(i, 2)
        if p < 0.45:
            k = p / 0.45
            yb = top + 2 + 3 * k
            rad = 0.8 + 0.9 * k
        else:
            k = (p - 0.45) / 0.55
            yb = top + 5 + 14 * k * k
            rad = 1.6
        tail = top if p < 0.45 else yb - 3.5
        d = np.hypot(c.x - x, c.y - yb)
        ball = d <= rad + 0.2
        trail = (np.abs(c.x - x) < 0.55) & (c.y >= tail) & (c.y <= yb)
        lit = np.clip(0.5 - ((c.x - x) + (c.y - yb)) / (3 * rad), 0, 1)
        c.paint(trail, 0.4, BLOOD, alpha=0.9)
        c.paint(ball, 0.3 + 0.5 * lit, BLOOD, alpha=1.0)
        if rad > 1.2:
            c.paint((np.abs(c.x - (x - 0.6)) < 0.5) & (np.abs(c.y - (yb - 0.6)) < 0.5), 0.95, BLOOD)
    for i in range(5):
        if (frame + i) % 3 == 0:
            continue
        sx = 3 + 14 * hash01(i, frame // 2)
        sy = 6 + 12 * hash01(i + 9, frame // 2)
        c.paint((np.abs(c.x - sx) < 0.5) & (np.abs(c.y - sy) < 0.5), 0.45, BLOOD, alpha=0.8)
    return c.image()


def flak_shard(frame):
    n = 5
    c = Canvas(n, n)
    a = frame * math.pi / 2.0 * 0.5 + 0.4
    pts = [(2.4, 0.0), (-1.6, -1.4), (-0.6, 0.2), (-1.8, 1.5)]
    pts = [(n / 2 + x * math.cos(a) - y * math.sin(a), n / 2 + x * math.sin(a) + y * math.cos(a)) for x, y in pts]
    inside = np.zeros((n, n), bool)
    for i in range(len(pts)):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % len(pts)]
        cond = ((y1 > c.y) != (y2 > c.y)) & (c.x < (x2 - x1) * (c.y - y1) / (y2 - y1 + 1e-9) + x1)
        inside ^= cond
    lit = np.clip(0.5 - ((c.x - n / 2) + (c.y - n / 2)) / 4.0, 0, 1)
    c.paint(inside, 0.3 + 0.6 * lit, STEEL)
    tipx, tipy = pts[0]
    c.paint(inside & (np.hypot(c.x - tipx, c.y - tipy) < 1.4), 0.75, FIRE)
    return c.image()


def flak_burst(frame):
    n = 20
    c = Canvas(n, n)
    dx = c.x - n / 2
    dy = c.y - n / 2
    r = np.hypot(dx, dy)
    k = frame / 4.0
    sm = fbm(c.x * 0.4 + frame, c.y * 0.4 - frame * 0.5, seed=71)
    rad = 3.5 + 5.5 * k
    smoke = (r < rad + 2.5 * (sm - 0.5) * 2) & (r > rad * 0.35 * k)
    lit = np.clip(0.5 - (dx + dy) / (2 * rad + 1), 0, 1)
    c.paint(smoke, 0.2 + 0.55 * lit + 0.2 * (sm - 0.5), SMOKE, alpha=0.9 - 0.8 * k)
    if frame < 3:
        fr = [5.5, 4.0, 2.5][frame]
        nf = fbm(c.x * 0.7, c.y * 0.7, seed=frame + 80)
        fl = r < fr + 1.5 * (nf - 0.5) * 2
        c.paint(fl, 1.0 - frame * 0.22 - r / (fr * 3), FIRE)
    for i in range(7):
        a = i * math.tau / 7 + hash01(i, 1)
        d = 3 + 9 * k + 1.5 * hash01(i, 2)
        sx, sy = n / 2 + math.cos(a) * d, n / 2 + math.sin(a) * d
        if frame < 4:
            c.paint((np.abs(c.x - sx) < 0.5) & (np.abs(c.y - sy) < 0.5), 0.9 - 0.5 * k, FIRE)
    return c.image()


def dash_streak(frame):
    w, h = 32, 12
    c = Canvas(w, h)
    t = c.x / w
    cy = h / 2.0
    front = 0.97 - 0.012 * (c.y - cy) ** 2
    wedge = (np.abs(c.y - cy) < 0.6 + 4.6 * t ** 0.8) & (t < front)
    c.paint(wedge & (t > 0.45), 0.55 + 0.3 * t, WIND, alpha=0.3 * (t - 0.45) / 0.55)
    # Each starts at its own point so the tail is ragged.
    for i, off in enumerate((-3.5, -2.0, -0.5, 1.0, 2.5, 4.0)):
        y = cy + off
        length = 0.75 - 0.09 * abs(off) + (hash01(i, frame) - 0.5) * 0.2
        s0 = 0.95 - length
        m = (np.abs(c.y - y) < 0.5) & (t > s0) & (t < front - 0.03) & (np.abs(c.y - cy) < 0.6 + 4.6 * t ** 0.8)
        v = np.clip((t - s0) / length, 0, 1)
        c.paint(m, 0.45 + 0.55 * v, WIND, alpha=0.2 + 0.8 * v)
    return c.image()


def dash_dust(frame):
    w, h = 16, 12
    c = Canvas(w, h)
    k = frame / 4.0
    for i in range(5):
        a = math.pi + (i - 2) * 0.5
        d = 2 + 5 * k * (0.6 + 0.4 * hash01(i, 1))
        px = w / 2 + math.cos(a) * d * 1.2 + 2
        py = h - 3 - abs(math.sin(a)) * d * 0.5 - k * 2.5
        rad = (1.4 + 1.6 * hash01(i, 2)) * (0.7 + 0.6 * k)
        dd = np.hypot(c.x - px, (c.y - py) * 1.2)
        ball = dd < rad
        lit = np.clip(0.5 - ((c.x - px) + (c.y - py)) / (2.2 * rad), 0, 1)
        c.paint(ball, 0.25 + 0.6 * lit, DUST[1:], alpha=max(0.0, 0.95 - 0.85 * k))
    return c.image()


# Not the junkyard tide's lime ooze: a toxic yellow-chartreuse acid. The film
# itself is drawn in the engine (damage_zone.gd), scaled to the radius; these
# are the bits laid on it.

ACID = ramp("#2a2a08", "#545410", "#8a8a16", "#bcbe22", "#e2e43a", "#f6f88c", "#ffffe0")
FUME = ramp("#6e7050", "#a2a47a", "#d2d4ac", "#f4f6dc")
ETCH = ramp("#120f0a", "#262012", "#3e3418", "#58501e", "#767028")


def acid_bubble(frame):
    n = 7
    c = Canvas(n, n)
    cx = cy = 3.5
    d = np.hypot(c.x - cx, c.y - cy)
    if frame < 3:
        rad = [1.2, 2.0, 2.8][frame]
        ball = d <= rad + 0.45
        lit = np.clip(0.5 - ((c.x - cx) + (c.y - cy)) / (2.5 * rad + 0.5), 0, 1)
        c.paint(ball, 0.35 + 0.45 * lit, ACID, alpha=0.82)
        c.paint(ball & (d > rad - 0.7), 0.2, ACID, alpha=0.82)
        if rad >= 2.0:
            c.paint((np.abs(c.x - (cx - rad * 0.4)) < 0.5) & (np.abs(c.y - (cy - rad * 0.4)) < 0.5), 1.0, ACID)
    elif frame == 3:
        ring = (np.abs(d - 2.4) < 0.6) & (((c.x * 3 + c.y * 5).astype(int)) % 3 != 0)
        c.paint(ring, 0.6, ACID, alpha=0.82)
    else:
        for i in range(5):
            a = i * math.tau / 5 + 0.4
            px, py = cx + math.cos(a) * 3.0, cy + math.sin(a) * 3.0
            c.paint((np.abs(c.x - px) < 0.5) & (np.abs(c.y - py) < 0.5), 0.7, ACID, alpha=0.6)
    return c.image()


def acid_fume(frame):
    w, h = 7, 10
    c = Canvas(w, h)
    k = frame / 3.0
    up = (h - c.y) / h
    xc = w / 2 + 1.3 * np.sin(up * 4.0 + frame * 1.4) * up
    width = (2.2 - 1.0 * up) * (0.8 + 0.4 * k)
    lift = 1.0 + k * 3.0
    col = (np.abs(c.x - xc) < width) & (c.y < h - lift) & (c.y > 0.5 + (1 - k) * 2.5)
    br = fbm(c.x * 0.5, c.y * 0.5 + frame, seed=150)
    lit = np.clip(0.5 - (c.x - xc) / (2 * width + 0.5), 0, 1)
    c.paint(col & (br > 0.2 + 0.25 * k), 0.25 + 0.6 * lit, FUME, alpha=0.6 - 0.25 * k - 0.15 * up)
    return c.image()


def _blob(c, cx, cy, rx, ry, seed, rough=0.35):
    a = np.arctan2(c.y - cy, c.x - cx)
    wob = 1.0 + rough * (fbm(np.cos(a) * 1.5 + seed, np.sin(a) * 1.5, seed=seed) - 0.5) * 2
    return np.hypot((c.x - cx) / rx, (c.y - cy) / ry) < wob


def acid_drop(variant):
    sizes = [(4, 4), (5, 5), (7, 6), (11, 6)]
    w, h = sizes[variant]
    c = Canvas(w, h)
    if variant == 3:
        body = _blob(c, 6.5, 3.0, 3.2, 2.0, 90 + variant, 0.2) | \
            ((np.abs(c.y - 3.0) < 0.6 + 0.12 * (c.x - 2)) & (c.x > 2.5) & (c.x < 6.5))
        c.paint((np.abs(c.x - 1.0) < 0.6) & (np.abs(c.y - 3.0) < 0.6), 0.55, ACID, alpha=0.82)
        cx, cy, r = 6.5, 3.0, 2.5
    else:
        cx, cy = w / 2, h / 2
        r = min(w, h) / 2 - 0.3
        body = _blob(c, cx, cy, w / 2 - 0.2, h / 2 - 0.2, 90 + variant, 0.15)
    lit = np.clip(0.5 - ((c.x - cx) + (c.y - cy)) / (2.2 * r + 0.5), 0, 1)
    c.paint(body, 0.3 + 0.45 * lit, ACID, alpha=0.82)
    edge = body & ~np.roll(np.roll(body, -1, 0), -1, 1)
    c.paint(edge, 0.12, ACID, alpha=0.82)
    if variant > 0:
        c.paint((np.abs(c.x - (cx - r * 0.4)) < 0.5) & (np.abs(c.y - (cy - r * 0.45)) < 0.5), 1.0, ACID)
    return c.image()


def acid_sheen(variant):
    w, h = 13, 5
    c = Canvas(w, h)
    bend = [0.04, -0.03, 0.06][variant]
    length = [11, 8, 12][variant]
    x0 = (w - length) / 2
    t = (c.x - x0) / length
    yc = 2.5 + bend * (c.x - w / 2) ** 2 - 1.0
    m = (np.abs(c.y - yc) < 0.55 + 0.6 * np.sin(np.clip(t, 0, 1) * math.pi)) & (t > 0) & (t < 1)
    c.paint(m, 0.75 + 0.25 * np.sin(np.clip(t, 0, 1) * math.pi), ACID, alpha=0.35)
    core = (np.abs(c.y - yc) < 0.5) & (t > 0.25) & (t < 0.75)
    c.paint(core, 1.0, ACID, alpha=0.6)
    return c.image()


def acid_etch(variant):
    sizes = [(9, 7), (12, 9), (14, 10), (8, 8)]
    w, h = sizes[variant]
    c = Canvas(w, h)
    cx, cy = w / 2, h / 2
    stain = _blob(c, cx, cy, w / 2 - 0.5, h / 2 - 0.5, 130 + variant, 0.5)
    n = fbm(c.x * 0.6, c.y * 0.6, seed=140 + variant)
    rim = np.hypot((c.x - cx) / (w / 2), (c.y - cy) / (h / 2))
    c.paint(stain, 0.18 + 0.35 * (rim - 0.4) + 0.2 * (n - 0.5), ETCH, alpha=0.6 + 0.22 * (rim < 0.7))
    for i in range(3 + variant):
        px = 1.5 + (w - 3) * hash01(i, variant, 3)
        py = 1.5 + (h - 3) * hash01(i, variant, 7)
        pr = 0.4 + 0.7 * hash01(i, variant, 9)
        d = np.hypot(c.x - px, c.y - py)
        pit = stain & (d < pr + 0.2)
        c.paint(pit, 0.0, ETCH, alpha=1.0)
        lip = stain & (d >= pr + 0.2) & (d < pr + 1.1) & ((c.x - px) + (c.y - py) > 0.4)
        c.paint(lip, 0.95, ETCH, alpha=0.6)
    return c.image()


def build():
    for h in (16, 28):
        for f in range(4):
            save(f"wind_blade_{h}-{f + 1}", wind_blade(h, f))
    for h in (24, 40):
        for f in range(4):
            save(f"shockwave_{h}-{f + 1}", shockwave(h, f))
    for f in range(4):
        save(f"burn_strip-{f + 1}", burn_strip(f))
        save(f"burn_flame-{f + 1}", burn_flame(f))
        save(f"flak_shard-{f + 1}", flak_shard(f))
    for f in range(3):
        save(f"spike_trap-{f + 1}", spike_trap(f))
        save(f"dash_streak-{f + 1}", dash_streak(f))
    for f in range(5):
        save(f"flak_burst-{f + 1}", flak_burst(f))
        save(f"dash_dust-{f + 1}", dash_dust(f))
    for f in range(6):
        save(f"dot_burn-{f + 1}", dot_burn(f))
        save(f"dot_toxin-{f + 1}", dot_toxin(f))
        save(f"dot_bleed-{f + 1}", dot_bleed(f))
    for f in range(5):
        save(f"acid_bubble-{f + 1}", acid_bubble(f))
    for f in range(4):
        save(f"acid_fume-{f + 1}", acid_fume(f))
        save(f"acid_drop-{f + 1}", acid_drop(f))
        save(f"acid_etch-{f + 1}", acid_etch(f))
    for f in range(3):
        save(f"acid_sheen-{f + 1}", acid_sheen(f))
    preview()


def preview(scale=6):
    os.makedirs(PREV, exist_ok=True)
    groups = {}
    for name, img in saved.items():
        groups.setdefault(name.rsplit("-", 1)[0], []).append(img)
    rows = list(groups.items())
    pad = 4 * scale
    row_h = [max(i.height for i in imgs) * scale + pad for _, imgs in rows]
    row_w = [sum(i.width * scale + pad for i in imgs) for _, imgs in rows]
    W = max(row_w) * 2 + pad * 3
    H = sum(row_h) + pad
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    half = max(row_w) + pad
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet)
    d.rectangle([0, 0, half, H], fill=(88, 118, 56, 255))
    d.rectangle([half, 0, W, H], fill=(46, 44, 52, 255))
    y = pad // 2
    for (name, imgs), rh in zip(rows, row_h):
        for x0 in (pad, half + pad):
            x = x0
            for im in imgs:
                sheet.alpha_composite(im.resize((im.width * scale, im.height * scale), Image.NEAREST), (x, y))
                x += im.width * scale + pad
        y += rh
    sheet.save(os.path.join(PREV, "sheet.png"))


if __name__ == "__main__":
    build()
