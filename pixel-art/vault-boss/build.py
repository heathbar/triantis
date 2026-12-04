"""The Vault boss (robot act): closed strongbox -> grows legs and stands -> walks.

Run:  python3 build.py        (writes out/ and previews/)

Every frame is a 128x128 cell with the same anchor: the ground point under
the box's centre is pixel (64, 98) (ANCHOR below), so the closed vault, the
stand-up and the walk cycles all line up when swapped in-engine.
"""
import math
import os
import sys

from pix import Layer, compose, rgba

HERE = os.path.dirname(os.path.abspath(__file__))
W = H = 128
CX = 63.5            # box centre x (box is 68 px wide: 30..97)
GY = 98              # ground y under the box centre
ANCHOR = (64, 98)
KY = 0.5             # depth foreshortening (top faces)
BOX_W = 68           # box is a cube in plan: 68 x 68, 48 tall
BOX_H = 48
HALF = 34

# --- palette ----------------------------------------------------------------
OUT = "#07080f"
S = ["#121624", "#1f2638", "#2f3a54", "#435373", "#5f7393", "#8598b4", "#b8c7da", "#e6eef6"]
B = ["#3d2410", "#6f4419", "#a66d25", "#d9a441", "#f7dc85"]          # brass
Y = ["#8a5a12", "#d99a1c", "#f5cd3a"]                                  # hazard yellow
R = ["#4a0c19", "#9c1b27", "#e3402f", "#ff9a7a", "#ffe0d0"]           # warning red
G = ["#123d2c", "#2a9a5c", "#7cf0a6"]                                  # status green
C = ["#3a0d06", "#8a240a", "#d9520f", "#ff8f1f", "#ffc94a", "#fff6d6"] # core glow
SHADOW = (0, 0, 0, 84)


def new():
    return Layer(W, H)


# --- the box ------------------------------------------------------------------
def box_rects(lift):
    """Screen rects (inclusive) of the roof and the camera-facing face."""
    x0, x1 = 30, 97
    face_y1 = GY + HALF // 2 - lift          # bottom row of the facing side
    face_y0 = face_y1 - BOX_H + 1
    roof_y1 = face_y0 - 1
    roof_y0 = roof_y1 - HALF + 1             # 34 rows of roof (68 deep * 0.5)
    return (x0, roof_y0, x1, roof_y1), (x0, face_y0, x1, face_y1)


def roof_pt(roof, facing, f, r):
    """Box-local roof point (f forward, r right, -34..34) -> screen."""
    x0, y0, x1, y1 = roof
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    if facing == "S":
        return cx - r, cy + f * KY
    if facing == "N":
        return cx + r, cy - f * KY
    return cx + f, cy + r * KY                # E


def roof_box(roof, facing, f0, r0, f1, r1):
    (ax, ay), (bx, by) = roof_pt(roof, facing, f0, r0), roof_pt(roof, facing, f1, r1)
    return (round(min(ax, bx)), round(min(ay, by)), round(max(ax, bx)), round(max(ay, by)))


def draw_roof(L, roof, facing, st):
    x0, y0, x1, y1 = roof
    # Plate: rim, raised inner panel lit from the top-left.
    L.rect(x0, y0, x1, y1, S[4])
    L.rect(x0 + 3, y0 + 2, x1 - 3, y1 - 2, S[5])
    L.line(x0 + 3, y0 + 2, x1 - 3, y0 + 2, S[6])
    L.line(x0 + 3, y0 + 2, x0 + 3, y1 - 2, S[6])
    L.line(x0 + 4, y1 - 2, x1 - 3, y1 - 2, S[4])
    L.line(x1 - 3, y0 + 3, x1 - 3, y1 - 2, S[4])
    # Rim: bright front lip, dark back edge.
    L.line(x0, y1, x1, y1, S[6])
    L.line(x0, y0, x1, y0, S[3])
    L.line(x0, y0, x0, y1, S[5])
    L.line(x1, y0, x1, y1, S[3])
    # Panel seams across the plate (follow the box, not the screen).
    for k in (-12, 12):
        a = roof_pt(roof, facing, k, -31)
        b = roof_pt(roof, facing, k, 31)
        if facing == "E":
            L.line(a[0], y0 + 3, b[0], y1 - 3, S[4], only=S[5])
        else:
            L.line(x0 + 4, a[1], x1 - 4, b[1], S[4], only=S[5])
    # Rivets round the rim.
    for x in range(x0 + 4, x1 - 2, 8):
        L.px(x, y0 + 1, S[6]); L.px(x, y1 - 1, S[3])
    for y in range(y0 + 5, y1 - 2, 6):
        L.px(x0 + 1, y, S[6]); L.px(x1 - 1, y, S[2])

    # Vent grilles down both sides (box-local).
    for side in (-1, 1):
        vx0, vy0, vx1, vy1 = roof_box(roof, facing, -18, side * 19, 6, side * 27)
        L.rect(vx0 - 1, vy0 - 1, vx1 + 1, vy1 + 1, S[3])
        L.rect(vx0, vy0, vx1, vy1, S[1])
        if facing == "E":
            for x in range(vx0 + 1, vx1, 2):
                L.line(x, vy0, x, vy1 - 1, S[4])
        else:
            for y in range(vy0, vy1, 2):
                L.line(vx0 + 1, y, vx1 - 1, y, S[4])
        L.line(vx0 - 1, vy1 + 1, vx1 + 1, vy1 + 1, S[6])

    # front lip pipe with brackets
    py = y1 - 4
    pa = roof_pt(roof, facing, 27, -20)
    pb = roof_pt(roof, facing, 27, 8)
    if facing != "E":
        lo, hi = sorted((round(pa[0]), round(pb[0])))
        L.rect(lo, py - 1, hi, py, S[2])
        L.line(lo, py - 1, hi, py - 1, S[6])
        for bx in range(lo + 3, hi, 9):
            L.rect(bx, py - 2, bx + 1, py + 1, S[1])
    # stub antenna at the back corner
    ax, ay = roof_pt(roof, facing, -28, 27)
    ax, ay = round(ax), round(ay)
    L.rect(ax - 2, ay - 1, ax + 2, ay + 1, S[1])
    L.line(ax, ay - 9, ax, ay - 1, S[2])
    L.px(ax, ay - 10, R[2]); L.px(ax, ay - 9, S[5])
    draw_beacon(L, *roof_pt(roof, facing, -25, -25), st["beacon"])
    draw_gun(L, roof, facing, st)
    draw_mortar(L, *roof_pt(roof, facing, -4, 0), st.get("mortar", 0))


def draw_beacon(L, cx, cy, phase):
    """Rotating red beacon: a dome on a little base; the bright spot goes round."""
    cx, cy = round(cx), round(cy)
    L.rect(cx - 4, cy - 1, cx + 4, cy + 2, S[1])
    L.line(cx - 4, cy - 1, cx + 4, cy - 1, S[3])
    L.rect(cx - 3, cy - 6, cx + 3, cy - 2, R[1])
    L.line(cx - 2, cy - 7, cx + 2, cy - 7, R[1])
    L.rect(cx - 2, cy - 6, cx + 2, cy - 3, R[2])
    # spot sweeping across the dome
    sx = [-2, 0, 2, 0][phase % 4]
    if phase % 4 != 3:
        L.rect(cx + sx - 1, cy - 6, cx + sx, cy - 4, R[3])
        L.px(cx + sx - 1, cy - 6, R[4])
    L.line(cx - 3, cy - 2, cx + 3, cy - 2, R[0])


def draw_mortar(L, cx, cy, kick=0):
    """Mortar: a bolted turret ring on the roof and a short fat tube pointing up."""
    cx, cy = round(cx), round(cy)
    # turret ring
    L.ellipse(cx - 13, cy - 6, cx + 12, cy + 7, S[0])
    L.ellipse(cx - 12, cy - 6, cx + 11, cy + 5, S[2])
    L.ellipse(cx - 12, cy - 6, cx + 11, cy + 3, S[3], only=S[2])
    L.ellipse(cx - 11, cy - 6, cx + 6, cy + 1, S[4], only=S[3])
    for dx, dy in ((-10, -1), (9, -1), (-6, 3), (5, 3)):
        L.px(cx + dx, cy + dy, S[6]); L.px(cx + dx + 1, cy + dy, S[1])
    # tube (12 wide), shaded round: light left, dark right
    top = cy - 15 + kick
    L.rect(cx - 6, top + 3, cx + 5, cy + 1, S[0])
    L.rect(cx - 5, top + 3, cx + 4, cy + 1, S[2])
    L.rect(cx - 5, top + 3, cx - 1, cy + 1, S[3])
    L.rect(cx - 4, top + 3, cx - 3, cy + 1, S[4])
    L.line(cx + 3, top + 3, cx + 3, cy + 1, S[1])
    L.line(cx + 4, top + 3, cx + 4, cy + 1, S[1])
    L.px(cx - 4, top + 5, S[6]); L.px(cx - 4, top + 6, S[5])
    # brass band near the muzzle
    L.rect(cx - 6, top + 7, cx + 5, top + 8, B[1])
    L.rect(cx - 5, top + 7, cx + 1, top + 7, B[3])
    L.px(cx - 4, top + 7, B[4])
    L.line(cx - 5, top + 8, cx + 4, top + 8, B[2])
    # muzzle: thick rim and dark bore
    L.ellipse(cx - 7, top - 1, cx + 6, top + 5, S[0])
    L.ellipse(cx - 6, top, cx + 5, top + 4, S[5])
    L.ellipse(cx - 6, top + 1, cx + 5, top + 4, S[3], only=S[5])
    L.ellipse(cx - 4, top + 1, cx + 3, top + 3, OUT)
    L.line(cx - 3, top + 3, cx + 2, top + 3, S[1])
    L.px(cx - 5, top + 1, S[7])


def draw_gun(L, roof, facing, st):
    """Gun turret at the box's front-right corner of the roof: a hatch while
    closed (st['gun'] 0), the twin-barrel turret once it's up (1)."""
    up = st.get("gun", 0)
    hx, hy = roof_pt(roof, facing, 17, 18)
    hx, hy = round(hx), round(hy)
    if up <= 0:
        L.rect(hx - 7, hy - 4, hx + 7, hy + 4, S[1])
        L.rect(hx - 6, hy - 3, hx + 6, hy + 3, Y[1])
        for i in range(-12, 14, 4):
            L.line(hx + i, hy - 3, hx + i + 6, hy + 3, S[1], only=Y[1])
        L.rect(hx - 4, hy - 1, hx + 4, hy + 1, S[3])
        L.line(hx - 4, hy - 1, hx + 4, hy - 1, S[5])
        L.line(hx - 7, hy + 4, hx + 7, hy + 4, S[6])
        return
    rise = round(6 * min(up, 1.0))
    # open hatch rim
    L.rect(hx - 7, hy - 4, hx + 7, hy + 4, S[0])
    L.rect(hx - 6, hy - 3, hx + 6, hy + 3, Y[1])
    L.rect(hx - 5, hy - 2, hx + 5, hy + 2, S[0])
    ty = hy - rise
    # barrels pointing away / sideways go under the dome
    if facing == "N":
        L.rect(hx - 3, ty - 9, hx + 3, ty, S[1])
        L.rect(hx - 2, ty - 9, hx - 1, ty, S[3])
        L.rect(hx + 1, ty - 9, hx + 2, ty, S[2])
        L.px(hx - 2, ty - 9, S[5])
    elif facing == "E":
        for by, sh in ((ty - 3, S[3]), (ty + 1, S[4])):
            L.rect(hx, by - 1, hx + 13, by + 1, S[1])
            L.line(hx, by - 1, hx + 12, by - 1, sh)
            L.line(hx + 13, by - 2, hx + 13, by + 2, S[1]); L.px(hx + 13, by, OUT)
    # turret dome
    L.ellipse(hx - 7, ty - 6, hx + 7, ty + 4, S[1])
    L.ellipse(hx - 6, ty - 5, hx + 6, ty + 3, S[4])
    L.ellipse(hx - 5, ty - 5, hx + 3, ty + 0, S[5], only=S[4])
    L.px(hx - 3, ty - 4, S[7]); L.px(hx - 2, ty - 4, S[6])
    if facing != "N":
        L.rect(hx - 2, ty - 2, hx + 2, ty - 1, R[1])          # sensor slit
        L.px(hx - 1, ty - 2, R[3])
    if facing == "S":
        # muzzles pointing straight at us: short barrel sleeves, dark bores
        for bx in (hx - 3, hx + 3):
            L.rect(bx - 2, ty + 2, bx + 2, ty + 5, S[1])
            L.rect(bx - 1, ty + 2, bx + 1, ty + 4, S[3])
            L.px(bx - 1, ty + 2, S[5])
            L.circle(bx, ty + 6, 2, S[1]); L.circle(bx, ty + 6, 1, S[4])
            L.px(bx, ty + 6, OUT); L.px(bx - 1, ty + 5, S[6])


def draw_face_frame(L, face):
    x0, y0, x1, y1 = face
    L.rect(x0, y0, x1, y1, S[3])
    # bevel: lit top-left, shaded bottom-right; dark overhang under the roof lip
    L.line(x0, y0, x1, y0, S[1])
    L.line(x0, y0 + 1, x1, y0 + 1, S[2])
    L.line(x0, y0 + 1, x0, y1, S[4])
    L.line(x0 + 1, y0 + 2, x0 + 1, y1, S[4])
    L.line(x1, y0 + 1, x1, y1, S[2])
    L.line(x1 - 1, y0 + 2, x1 - 1, y1, S[2])
    # inner panel line
    L.rect(x0 + 3, y0 + 4, x1 - 3, y1 - 6, S[2], fill=False)
    L.line(x0 + 4, y0 + 5, x1 - 4, y0 + 5, S[4])
    # corner bolts
    for bx, by in ((x0 + 5, y0 + 7), (x1 - 5, y0 + 7), (x0 + 5, y1 - 9), (x1 - 5, y1 - 9)):
        L.rect(bx - 1, by - 1, bx, by, S[5]); L.px(bx, by, S[2]); L.px(bx - 1, by - 1, S[6])
    # hazard band along the bottom
    L.rect(x0 + 2, y1 - 4, x1 - 2, y1 - 1, Y[2])
    for i in range(x0 - 6, x1 + 2, 6):
        for k in range(3):
            L.line(i + k, y1 - 1, i + k + 3, y1 - 4, S[0], only=Y[2])
    L.line(x0 + 2, y1 - 5, x1 - 2, y1 - 5, S[1])
    L.line(x0, y1, x1, y1, S[1])


def draw_door(L, face, st):
    x0, y0, x1, y1 = face
    cx, cy = (x0 + x1) / 2.0, y0 + 25
    # recess and door slab (lit top-left)
    L.ellipse(cx - 20.5, cy - 20, cx + 20.5, cy + 20, S[1])
    L.ellipse(cx - 19.5, cy - 19, cx + 19.5, cy + 19, S[4])
    L.ellipse(cx - 19.5, cy - 19, cx + 17.5, cy + 17, S[5], only=S[4])
    L.ellipse(cx - 17.5, cy - 17, cx + 19.5, cy + 19, S[3], only=S[5])
    L.ellipse(cx - 15.5, cy - 15, cx + 15.5, cy + 15, S[2])
    L.ellipse(cx - 14.5, cy - 14, cx + 14.5, cy + 14, S[4])
    L.ellipse(cx - 13.5, cy - 13, cx + 14.5, cy + 14, S[3], only=S[4])
    L.ellipse(cx - 9.5, cy - 9, cx + 9.5, cy + 9, S[2], fill=False)
    # locking bolts round the rim
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        bx, by = cx + math.cos(a) * 17.2, cy + math.sin(a) * 17.2
        bx, by = round(bx - 0.5), round(by - 0.5)
        L.rect(bx, by, bx + 1, by + 1, S[6]); L.px(bx + 1, by + 1, S[2])
    # hinges on the left
    for hy in (cy - 11, cy + 7):
        hy = round(hy)
        L.rect(x0 + 6, hy, x0 + 15, hy + 4, S[1])
        L.rect(x0 + 7, hy + 1, x0 + 14, hy + 3, S[4])
        L.line(x0 + 7, hy + 1, x0 + 14, hy + 1, S[6])
        L.rect(x0 + 5, hy - 2, x0 + 8, hy + 6, S[1])
        L.rect(x0 + 6, hy - 1, x0 + 7, hy + 5, S[5])
        L.px(x0 + 6, hy - 1, S[7])
    # status lights on the right
    lit = st["leds"]
    for i, (col, on) in enumerate(((G, lit[0]), (G, lit[1]), (R, lit[2]))):
        lx, ly = x1 - 8, y0 + 13 + i * 6
        L.rect(lx - 1, ly - 1, lx + 2, ly + 2, S[1])
        if on:
            L.rect(lx, ly, lx + 1, ly + 1, col[1]); L.px(lx, ly, col[2])
        else:
            L.rect(lx, ly, lx + 1, ly + 1, col[0])
    # brass wheel: hub, three spokes with knobs
    a0 = st["wheel"]
    for k in range(3):
        a = a0 + k * 2 * math.pi / 3
        ex, ey = cx + math.cos(a) * 10, cy + math.sin(a) * 10
        L.bar((cx, cy), (ex, ey), 3, 2, B[1])
        L.line(round(cx - 0.4), round(cy - 0.4), round(ex - 0.4), round(ey - 0.4), B[3])
    for k in range(3):
        a = a0 + k * 2 * math.pi / 3
        ex, ey = round(cx + math.cos(a) * 10), round(cy + math.sin(a) * 10)
        L.rect(ex - 1, ey - 1, ex + 1, ey + 1, B[1])
        L.rect(ex - 1, ey - 1, ex, ey, B[3]); L.px(ex - 1, ey - 1, B[4])
    hx, hy = round(cx), round(cy)
    L.circle(hx, hy, 3, B[0])
    L.circle(hx, hy, 2, B[2])
    L.rect(hx - 1, hy - 2, hx, hy - 1, B[4]); L.px(hx + 1, hy + 1, B[1])
    # little combination dial above the wheel
    dx, dy = round(cx + 9), round(cy - 9)
    L.circle(dx, dy, 3, S[1]); L.circle(dx, dy, 2, S[6]); L.px(dx, dy, S[1])
    L.px(dx, dy - 2, R[2])


def closed_on_ground(st, legs=None, door="closed"):
    """The box sitting on the ground (stages 1-2, and the start of the stand-up)."""
    shadow, far, body, near = new(), new(), new(), new()
    roof, face = box_rects(0)
    shadow.poly([(33, face[3] - 30), (102, face[3] - 30), (102, face[3] + 3), (33, face[3] + 3)], SHADOW)
    for name, (grow, off, up) in (legs or {}).items():
        if grow <= 0:
            continue
        hip, knee, foot = leg_points("S", name, 0, grow, off, up)
        fx, fy = proj((foot[0], foot[1], 0))
        shadow.ellipse(fx - 6, fy - 2, fx + 6, fy + 2, SHADOW, only="empty")
        layer = new()
        draw_leg(layer, hip, knee, foot, grow)
        layer.outline(OUT)
        (far if hip[1] < 0 else near).over(layer)
    draw_face_frame(body, face)
    (draw_door if door == "closed" else draw_hole)(body, face, st)
    draw_roof(body, roof, "S", st)
    body.outline(OUT)
    return compose([shadow, far, body, near], W, H)


def vault_closed(t):
    """Stage 1/2: the closed vault sitting on the ground. t = frame 0..3."""
    st = {
        "beacon": t,
        "wheel": -math.pi / 2 + t * (2 * math.pi / 3) / 4,
        "leds": [(t % 2) == 0, True, (t // 2) % 2 == 0],
        "gun": 0,
    }
    return closed_on_ground(st)


# --- the walker -----------------------------------------------------------------
HIP_OUT = 34          # hips sit on the box's left/right sides ...
HIP_FWD = 22          # ... this far forward/back of centre
HIP_UP = 10           # ... this far above the box's bottom
REACH = 26            # standing foot: this far out from the hip (diagonally)
THIGH, SHIN = 24, 34
STAND = 22            # box bottom height when standing
STRIDE = 6            # foot travel each side of planted, screen px
# leg = (forward sign, right sign); trot pairs FL+BR and FR+BL
LEGS = {"FL": (1, -1), "FR": (1, 1), "BL": (-1, -1), "BR": (-1, 1)}
PAIR = {"FL": 0, "BR": 0, "FR": 1, "BL": 1}


def to_world(facing, f, r, z):
    if facing == "S":
        return -r, f, z
    if facing == "N":
        return r, -f, z
    return f, r, z


def proj(p):
    X, Yw, Z = p
    return CX + X, GY + Yw * KY - Z


def ik(hip, foot, l1, l2):
    """Knee for a two-bone leg, bending up and outward, in 3D."""
    hx, hy, hz = hip
    fx, fy, fz = foot
    dx, dy, dz = fx - hx, fy - hy, fz - hz
    dh = math.hypot(dx, dy)
    d = math.hypot(dh, dz)
    ux, uy = (dx / dh, dy / dh) if dh > 1e-6 else (0.0, 0.0)
    phi = math.atan2(dz, dh)
    if d >= l1 + l2 - 1e-6:
        ang = phi
    else:
        c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        ang = phi + math.acos(max(-1.0, min(1.0, c)))
    kh, kz = math.cos(ang) * l1, math.sin(ang) * l1
    return hx + ux * kh, hy + uy * kh, hz + kz


def leg_points(facing, name, lift, grow=1.0, off=0.0, up=0.0):
    """3D hip/knee/foot for one leg. grow scales the leg (0 hidden .. 1 full),
    off slides the foot along the box's forward axis (screen px), up lifts it."""
    sf, sr = LEGS[name]
    hip_l = (sf * HIP_FWD, sr * HIP_OUT, lift + HIP_UP)
    diag = REACH * grow / math.sqrt(2)
    fwd = off / KY if facing in ("S", "N") else off
    foot_l = (sf * (HIP_FWD + diag) + fwd, sr * (HIP_OUT + diag), up)
    facing = "E" if facing == "W" else facing
    hip = to_world(facing, *hip_l)
    foot = to_world(facing, *foot_l)
    knee = ik(hip, foot, THIGH * grow, SHIN * grow)
    return hip, knee, foot


def draw_leg(L, hip, knee, foot, grow=1.0):
    h, k, f = proj(hip), proj(knee), proj(foot)
    t = max(grow, 0.35)
    # thigh: armoured, lit along its top edge
    L.bar(h, k, round(8 * t), round(7 * t), S[2])
    L.bar((h[0], h[1] - 1), (k[0], k[1] - 1), max(2, round(4 * t)), max(2, round(3 * t)), S[4], only=S[2])
    L.line(h[0], h[1] - 3 * t, k[0], k[1] - 3 * t, S[5], only=S[4])
    # hydraulic piston from thigh to shin
    mid_t = ((h[0] + k[0]) / 2, (h[1] + k[1]) / 2 + 3)
    mid_s = (k[0] + (f[0] - k[0]) * 0.45, k[1] + (f[1] - k[1]) * 0.45)
    # shin: lighter, tapering to the ankle
    ank = (f[0], f[1] - 3)
    L.bar(k, ank, round(6 * t), round(4 * t), S[3])
    L.bar((k[0] - 1, k[1]), (ank[0] - 1, ank[1]), max(1, round(2 * t)), 1, S[5], only=S[3])
    if grow > 0.6:
        # hazard band on the shin
        hb = (k[0] + (f[0] - k[0]) * 0.62, k[1] + (f[1] - k[1]) * 0.62)
        L.bar((hb[0], hb[1] - 1), (hb[0], hb[1] + 1), 6, 6, Y[2], only=[S[3], S[5]])
        L.line(hb[0] - 3, hb[1] + 1, hb[0] + 3, hb[1] + 1, Y[0], only=Y[2])
    # foot pad
    fx, fy = round(f[0]), round(f[1])
    fw = max(2, round(5 * t))
    L.rect(fx - fw, fy - 2, fx + fw, fy, S[1])
    L.rect(fx - fw + 1, fy - 3, fx + fw - 1, fy - 2, S[3])
    L.line(fx - fw + 1, fy - 3, fx + fw - 2, fy - 3, S[5])
    L.line(fx - fw, fy, fx + fw, fy, S[0])
    # knee joint
    kx, ky = round(k[0]), round(k[1])
    kr = max(1, round(3 * t))
    L.circle(kx, ky, kr, S[1])
    L.circle(kx, ky, max(0, kr - 1), S[4])
    L.px(kx - 1, ky - 1, S[6])
    if grow > 0.6:
        L.px(kx, ky, R[2])
    # hip joint
    hx, hy = round(h[0]), round(h[1])
    hr = max(1, round(4 * t))
    L.circle(hx, hy, hr, S[0])
    L.circle(hx, hy, hr - 1, S[2])
    L.circle(hx - 1, hy - 1, max(0, hr - 2), S[4])
    L.px(hx - 1, hy - 1, S[6])


def draw_hole(L, face, st):
    """The front with its door blown off: a dark hole and the glowing core."""
    x0, y0, x1, y1 = face
    cx, cy = (x0 + x1) / 2.0, y0 + 25
    L.ellipse(cx - 20.5, cy - 20, cx + 20.5, cy + 20, S[1])
    L.ellipse(cx - 19.5, cy - 19, cx + 19.5, cy + 19, S[0])
    # scorched, torn rim
    for k in range(14):
        a = k * 2 * math.pi / 14 + 0.2
        r = 19.5 if k % 3 else 18.5
        L.px(cx + math.cos(a) * r - 0.5, cy + math.sin(a) * r, S[2])
    # machinery ring inside
    L.ellipse(cx - 15.5, cy - 15, cx + 15.5, cy + 15, S[1], fill=False)
    for k in range(6):
        a = k * math.pi / 3 + st["spin"]
        L.rect(round(cx + math.cos(a) * 13 - 1), round(cy + math.sin(a) * 13 - 1),
               round(cx + math.cos(a) * 13), round(cy + math.sin(a) * 13), S[2])
    # core glow
    p = st["pulse"]
    L.circle(round(cx), round(cy), 11 + p, C[0])
    L.circle(round(cx), round(cy), 9 + p, C[1])
    L.circle(round(cx), round(cy), 7 + p, C[2])
    L.circle(round(cx) - 1, round(cy) - 1, 5 + p, C[3])
    L.circle(round(cx) - 1, round(cy) - 1, 3 + p, C[4])
    L.rect(round(cx) - 3, round(cy) - 3, round(cx) - 2, round(cy) - 2, C[5])
    # torn hinge stubs
    for hy in (cy - 11, cy + 7):
        hy = round(hy)
        L.rect(x0 + 5, hy - 2, x0 + 8, hy + 6, S[1])
        L.rect(x0 + 6, hy - 1, x0 + 7, hy + 5, S[5])
        L.rect(x0 + 9, hy + 1, x0 + 11, hy + 3, S[2])
        L.px(x0 + 11, hy + 1, S[0])
    lit = st["leds"]
    for i in range(3):
        lx, ly = x1 - 8, y0 + 13 + i * 6
        L.rect(lx - 1, ly - 1, lx + 2, ly + 2, S[1])
        on = lit[i]
        L.rect(lx, ly, lx + 1, ly + 1, R[2] if on else R[0])
        if on:
            L.px(lx, ly, R[3])


def draw_back(L, face, st):
    """Back panel: a big cooling fan and two exhaust stacks."""
    x0, y0, x1, y1 = face
    cx, cy = (x0 + x1) / 2.0, y0 + 24
    L.ellipse(cx - 18.5, cy - 18, cx + 18.5, cy + 18, S[1])
    L.ellipse(cx - 17.5, cy - 17, cx + 17.5, cy + 17, S[0])
    a0 = st["spin"]
    for k in range(5):
        a = a0 + k * 2 * math.pi / 5
        pts = []
        for j in range(7):
            t = j / 6
            ang = a + t * 0.9
            rr = 4 + t * 12
            pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
        for j in range(6, -1, -1):
            t = j / 6
            ang = a + 0.55 + t * 0.5
            rr = 4 + t * 12
            pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
        L.poly(pts, S[3])
        L.line(pts[0][0], pts[0][1], pts[6][0], pts[6][1], S[5])
    L.circle(round(cx), round(cy), 4, S[1])
    L.circle(round(cx), round(cy), 3, Y[1])
    L.circle(round(cx), round(cy), 1, S[1])
    # guard bars
    for k in (-10, 0, 10):
        L.line(cx + k, cy - 17, cx + k, cy + 17, S[4], only=[S[0], S[3], S[5]])
    # exhaust stacks either side
    for sx in (x0 + 6, x1 - 9):
        L.rect(sx - 1, y0 + 8, sx + 4, y1 - 9, S[1])
        L.rect(sx, y0 + 8, sx + 3, y1 - 9, S[3])
        L.line(sx, y0 + 8, sx, y1 - 9, S[5])
        L.rect(sx - 1, y0 + 6, sx + 4, y0 + 8, S[0])
        L.rect(sx, y0 + 7, sx + 3, y0 + 7, S[2])
        for by in (y0 + 15, y1 - 15):
            L.line(sx - 1, by, sx + 4, by, S[1])


def draw_side(L, face, st, mirrored=False):
    """Side panel: the leg mounts, a warning plate and a stencilled 20."""
    x0, y0, x1, y1 = face
    cx = (x0 + x1) / 2.0
    # recessed rails the legs run in
    for rx in (x0 + 9, x1 - 13):
        L.rect(rx, y0 + 9, rx + 4, y1 - 9, S[1])
        L.rect(rx + 1, y0 + 10, rx + 3, y1 - 10, S[0])
        L.line(rx, y1 - 8, rx + 4, y1 - 8, S[4])
    # warning triangle
    tx, ty = round(cx), y0 + 10
    L.poly([(tx, ty), (tx + 9, ty + 15), (tx - 9, ty + 15)], S[1])
    L.poly([(tx, ty + 2), (tx + 7, ty + 14), (tx - 7, ty + 14)], Y[2])
    L.rect(tx, ty + 6, tx, ty + 10, S[0]); L.px(tx, ty + 12, S[0])
    # stencilled 20
    digits = {"2": ["###", "..#", "###", "#..", "###"], "0": ["###", "#.#", "#.#", "#.#", "###"]}
    sx0, sy0 = round(cx) - 7, y0 + 29
    # (drawn back to front when the frame will be flipped for west, so it reads right)
    for i, ch in enumerate("02" if mirrored else "20"):
        for r, row in enumerate(digits[ch]):
            for c2, v in enumerate(row[::-1] if mirrored else row):
                if v == "#":
                    L.rect(sx0 + i * 9 + c2 * 2, sy0 + r * 2, sx0 + i * 9 + c2 * 2 + 1, sy0 + r * 2 + 1, S[5])


def walker_frame(facing, lift, legs, st, door="open"):
    """legs: name -> (grow, off, up)."""
    shadow, far, body, near = new(), new(), new(), new()
    roof, face = box_rects(lift)
    # ground shadow under the box and each foot
    shadow.ellipse(CX - 38, GY - 19, CX + 40, GY + 20, SHADOW)
    for name, (grow, off, up) in legs.items():
        if grow <= 0:
            continue
        hip, knee, foot = leg_points(facing, name, lift, grow, off, up)
        fx, fy = proj((foot[0], foot[1], 0))
        shadow.ellipse(fx - 6, fy - 2, fx + 6, fy + 2, SHADOW, only="empty")
        layer = new()
        draw_leg(layer, hip, knee, foot, grow)
        layer.outline(OUT)
        (far if hip[1] < 0 else near).over(layer)
    draw_face_frame(body, face)
    if facing == "S":
        (draw_door if door == "closed" else draw_hole)(body, face, st)
    elif facing == "N":
        draw_back(body, face, st)
    else:
        draw_side(body, face, st, mirrored=(facing == "W"))
    draw_roof(body, roof, "E" if facing == "W" else facing, st)
    body.outline(OUT)
    out = compose([shadow, far, body, near], W, H)
    if facing == "W":
        out.flip_x()
    return out


def gait(k):
    """Frame k of 8 -> {leg: (grow, off, up)} and the body bob."""
    legs = {}
    for name, pair in PAIR.items():
        j = (k - 4 * pair) % 8          # 0 = just landed
        if j <= 4:
            off = STRIDE - j * STRIDE / 2.0
            up = 0.0
        else:
            u = (j - 4) / 4.0
            off = -STRIDE + u * 2 * STRIDE
            up = 7.0 * math.sin(math.pi * u)
        legs[name] = (1.0, off, up)
    bob = [-1, 0, 1, 0, -1, 0, 1, 0][k]
    return legs, bob


def walk_cycle(facing):
    frames = []
    for k in range(8):
        legs, bob = gait(k)
        st = {"beacon": k % 4, "spin": k * 0.45, "pulse": [0, 1, 1, 0, 0, 1, 1, 0][k],
              "leds": [k % 2 == 0, k % 4 < 2, True], "gun": 1}
        frames.append(walker_frame(facing, STAND + bob, legs, st))
    return frames


def standing(facing, k):
    """Standing still (stage 3, not walking): 4 frames of hydraulic breathing."""
    legs = {n: (1.0, 0.0, 0.0) for n in LEGS}
    st = {"beacon": k, "spin": k * 0.45, "pulse": [0, 1, 1, 0][k],
          "leds": [k % 2 == 0, k < 2, True], "gun": 1}
    return walker_frame(facing, STAND + [0, 0, -1, -1][k], legs, st)


# The stand-up (front view): (duration ms, leg growth, lift, shake x, gun)
RISE = [
    (200, 0.0, 0, -1, 0.0),    # door blown off (the game's explosion covers it)
    (130, 0.25, 0, 1, 0.0),    # legs poke out of the sides
    (130, 0.5, 0, -1, 0.0),
    (130, 0.75, 0, 1, 0.0),
    (150, 1.0, 0, 0, 0.0),     # feet planted wide, still crouched
    (150, 1.0, 5, 0, 0.0),     # pushing up
    (150, 1.0, 12, 0, 0.0),
    (150, 1.0, 19, 0, 0.3),
    (150, 1.0, 25, 0, 0.6),    # overshoot
    (200, 1.0, 22, 0, 1.0),    # settle, gun up
    (460, 1.0, 22, 0, 1.0),    # hold (= the standing pose)
]


def rise_frames():
    out = []
    for i, (ms, grow, lift, dx, gun) in enumerate(RISE):
        legs = {n: (grow, 0.0, 0.0) for n in LEGS}
        st = {"beacon": i % 4, "spin": i * 0.45, "pulse": 1 if i in (0, 9) else 0,
              "leds": [i % 2 == 0] * 3, "gun": gun}
        if lift == 0:
            f = closed_on_ground(st, legs, "open")
        else:
            f = walker_frame("S", lift, legs, st)
        if dx:
            f.shift(dx, 0)
        out.append(f)
    return out, [r[0] for r in RISE]


# --- output -------------------------------------------------------------------
def save_strip(frames, path, scale=1):
    from PIL import Image
    n = len(frames)
    sheet = Image.new("RGBA", (W * n, H), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.alpha_composite(f.image(), (i * W, 0))
    if scale != 1:
        sheet = sheet.resize((sheet.width * scale, sheet.height * scale), 0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)


def preview(frames, path, scale=4, bg=(102, 103, 103, 255)):
    """Frames side by side on the robot floor grey, integer scaled."""
    from PIL import Image
    n = len(frames)
    sheet = Image.new("RGBA", (W * n + 4 * (n - 1), H), bg)
    for i, f in enumerate(frames):
        sheet.alpha_composite(f.image(), (i * (W + 4), 0))
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), 0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)


def gif(frames, path, ms, scale=3, bg=(102, 103, 103, 255)):
    from PIL import Image
    ims = []
    for f in frames:
        base = Image.new("RGBA", (W, H), bg)
        base.alpha_composite(f.image())
        ims.append(base.convert("RGB").resize((W * scale, H * scale), 0))
    ms = ms if isinstance(ms, list) else [ms] * len(ims)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=ms, loop=0, disposal=2)


def export(name, frames, ms):
    """1x strip for the game, 4x copy to look at, and a GIF on the floor grey."""
    out = os.path.join(HERE, "out")
    save_strip(frames, os.path.join(out, name + ".png"))
    save_strip(frames, os.path.join(out, "x4", name + "_x4.png"), scale=4)
    gif(frames, os.path.join(HERE, "previews", name + ".gif"), ms, scale=4)
    preview(frames, os.path.join(HERE, "previews", name + ".png"), scale=2)


if __name__ == "__main__":
    export("vault_closed", [vault_closed(t) for t in range(4)], 160)
    rise, ms = rise_frames()
    export("vault_rise", rise, ms)
    for fc in "SNEW":
        export("vault_walk_" + fc.lower(), walk_cycle(fc), 130)
        export("vault_stand_" + fc.lower(), [standing(fc, k) for k in range(4)], 220)
    print("rise total ms:", sum(ms))
