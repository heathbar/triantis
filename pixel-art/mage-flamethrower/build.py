"""Art for the Tank's Flamethrower and the Mage's Arcane Staff (2026-12-18).

Run from anywhere:  python3 pixel-art/mage-flamethrower/build.py [--install]

Writes everything to out/ (1x) plus preview.png (zoomed contact sheet on
grass). With --install it copies the 1x files into the game:
  assets/weapons/guns/flamethrower.png, arcane_staff.png   (held guns)
  assets/weapons/melee/staff.png                           (melee swing)
  assets/class_mods/flame-1..6.png        (Flamethrower puffs, young -> old)
  assets/class_mods/arcane_orb-1..4.png   (orb loop)
  assets/class_mods/arcane_pop-1..5.png   (orb pop)
  assets/class_mods/ice_shatter-1..5.png  (Frost III shatter)
  assets/class_mods/fire_vent-1..6.png    (Afterburner III's vent, 2026-12-19)

Palettes match the existing art: the held guns use the guns' outline and
slate ramp (#181425, #262b44, #3a4466, #5a6988, #8b9bb4) and wood; the melee
image the melee weapons' (#1e1c24 outline, #6e3e22/#a06234/#ce8e52 wood);
fire the burn art's ramp (#fff6c4 .. #8a1e16); ice the ice cube's blues.
Everything is deterministic (seeded noise only).
"""
import math
import random
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
GAME = HERE.parent.parent / "assets"


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# --- palettes -----------------------------------------------------------------
G_OUT = hexc("#181425")
G_D = hexc("#262b44")
G_M = hexc("#3a4466")
G_L = hexc("#5a6988")
G_H = hexc("#8b9bb4")
G_WOOD_D = hexc("#45290d")
G_WOOD = hexc("#673c12")
G_WOOD_L = hexc("#8f563b")
RED_D = hexc("#a22633")
RED = hexc("#e43b44")
RED_L = hexc("#f77a6e")
GOLD = hexc("#feae34")
GOLD_D = hexc("#b86f2a")

M_OUT = hexc("#1e1c24")
M_WOOD_D = hexc("#6e3e22")
M_WOOD = hexc("#a06234")
M_WOOD_L = hexc("#ce8e52")
M_STEEL_D = hexc("#4a4e5c")
M_STEEL = hexc("#96a0b0")

# Arcane: the Mage is Cyan.
A_DEEP = hexc("#124e89")
A_MID = hexc("#0099db")
A_CYAN = hexc("#2ce8f5")
A_PALE = hexc("#a8f4ff")
WHITE = hexc("#ffffff")

FIRE = [hexc("#fff6c4"), hexc("#ffce48"), hexc("#fa8c22"), hexc("#de401c"), hexc("#8a1e16")]
SMOKE = [hexc("#5d4d55"), hexc("#3e3540"), hexc("#28222c")]

ICE = [WHITE, hexc("#d8f2fe"), hexc("#bfe9ff"), hexc("#91b4ce"), hexc("#144d85")]

TRANSPARENT = (0, 0, 0, 0)


# --- helpers ------------------------------------------------------------------

def blank(w, h):
    return Image.new("RGBA", (w, h), TRANSPARENT)


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def from_map(rows, key):
    """An image from a list of equal-length strings; key maps chars -> colour."""
    h = len(rows)
    w = len(rows[0])
    img = blank(w, h)
    for y, row in enumerate(rows):
        assert len(row) == w, (y, row, len(row), w)
        for x, ch in enumerate(row):
            if ch != ".":
                img.putpixel((x, y), key[ch])
    return img


def outline(img, color, diagonal=False):
    """1 px outline outside every opaque pixel (4-connected unless diagonal)."""
    src = img.copy()
    w, h = img.size
    steps = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diagonal:
        steps += [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    for y in range(h):
        for x in range(w):
            if src.getpixel((x, y))[3] > 0:
                continue
            for dx, dy in steps:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src.getpixel((nx, ny))[3] > 0:
                    img.putpixel((x, y), color)
                    break
    return img


def value_noise(seed, w, h, cell):
    rng = random.Random(seed)
    gw, gh = w // cell + 2, h // cell + 2
    grid = [[rng.random() for _ in range(gw)] for _ in range(gh)]

    def at(x, y):
        fx, fy = x / cell, y / cell
        x0, y0 = int(fx), int(fy)
        tx, ty = fx - x0, fy - y0
        tx = tx * tx * (3 - 2 * tx)
        ty = ty * ty * (3 - 2 * ty)
        x0, y0 = x0 % (gw - 1), y0 % (gh - 1)  # wraps past the edge
        a = grid[y0][x0] * (1 - tx) + grid[y0][x0 + 1] * tx
        b = grid[y0 + 1][x0] * (1 - tx) + grid[y0 + 1][x0 + 1] * tx
        return a * (1 - ty) + b * ty
    return at


# --- held guns ----------------------------------------------------------------

def flamethrower():
    # Facing right, grip at the left. Rear grip, receiver, ribbed barrel with
    # a flared nozzle, a red fuel tank slung under the receiver, a pilot
    # light at the nozzle. Row 5 is the aim line (offset -floor(11 / 2)).
    key = {"h": G_H, "l": G_L, "m": G_M, "d": G_D, "R": RED_L, "r": RED, "q": RED_D,
           "w": G_WOOD, "W": G_WOOD_D, "g": GOLD}
    body = from_map([
        "......................",
        "......................",
        "..................hl..",
        "...hhhhhhhh.......lm..",
        "..wllllllllhlhlhlhlm..",
        ".wwmmmmmmmmmdmdmdmlm..",
        ".WW.qRRRRq...dd...md..",
        ".WW.qrrrrq...dd.......",
        ".W...qqqq.............",
        "......................",
        "......................",
    ], key)
    outline(body, G_OUT)
    # Pilot light: a blue base with an orange tip at the nozzle's mouth.
    put(body, 21, 5, hexc("#2ce8f5"))
    put(body, 21, 4, hexc("#feae34"))
    return body


def arcane_staff_held():
    # Held upright beside the player like a staff (player_gun.gd UPRIGHT):
    # the same staff as the melee swing image (same woods, brass claw and
    # stubby crystal), standing on its butt cap. 10x34: outline row 0, the
    # crystal rows 1-7 (cols 2-7, centre (5, 4.5): where orbs come out,
    # PlayerGun.UPRIGHT_TIP), the claw rows 6-9, the 2 px shaft cols 4-5,
    # a grip wrap where the hand holds it, the cap on row 32.
    img = blank(10, 34)
    widths = {1: (4, 5), 2: (3, 6), 3: (2, 7), 4: (2, 7), 5: (2, 7), 6: (3, 6), 7: (4, 5)}
    for y, (x0, x1) in widths.items():
        for x in range(x0, x1 + 1):
            left = x <= 4
            upper = y <= 4
            # Light from the top-left: pale upper-left facet, deep lower-right.
            if left:
                c = A_PALE if upper and x <= 3 else A_CYAN
            else:
                c = A_MID if upper or x == 5 else A_DEEP
            put(img, x, y, c)
    put(img, 3, 3, WHITE)
    put(img, 4, 2, WHITE)
    # Brass claw: a prong up each side of the crystal's lower half, a collar.
    for (x, y, c) in [(2, 6, GOLD), (2, 7, GOLD), (7, 6, GOLD_D), (7, 7, GOLD_D),
                      (3, 8, GOLD), (4, 8, GOLD), (5, 8, GOLD_D), (6, 8, GOLD_D),
                      (4, 9, GOLD), (5, 9, GOLD_D)]:
        put(img, x, y, c)
    # Shaft, lit on the left.
    for y in range(10, 32):
        put(img, 4, y, M_WOOD_L if y % 6 == 1 else M_WOOD)
        put(img, 5, y, M_WOOD_D)
    # Grip wrap around the hand (rows 18-22: the hand is at about row 21).
    for y in (18, 20, 22):
        put(img, 4, y, M_WOOD_D)
        put(img, 5, y, M_OUT)
    # Butt cap.
    put(img, 4, 32, M_STEEL)
    put(img, 5, 32, M_STEEL_D)
    outline(img, M_OUT)
    return img


# --- melee swing image ------------------------------------------------------

def staff_melee():
    # 32x32, handle bottom-left, crystal top-right, like the other melee
    # images. A 2 px wooden shaft on the diagonal with a wrapped grip, a
    # brass collar, then the crystal along the same diagonal.
    img = blank(32, 32)
    # Shaft: from (3, 28) up-right to (21, 10).
    for t in range(0, 19):
        x, y = 3 + t, 28 - t
        put(img, x, y, M_WOOD)          # lit upper-left edge
        put(img, x + 1, y, M_WOOD_D)    # shade lower-right edge
        put(img, x, y - 1, M_WOOD_L) if t % 5 == 2 else None
    # Grip wrap near the butt (darker bands).
    for t in (3, 5, 7):
        put(img, 3 + t, 28 - t, M_WOOD_D)
    # Butt cap.
    put(img, 2, 29, M_STEEL_D)
    put(img, 3, 29, M_STEEL_D)
    put(img, 2, 28, M_STEEL)
    # Brass collar, with a prong up each side of the crystal.
    for (x, y, c) in [(21, 10, GOLD), (22, 10, GOLD_D), (22, 9, GOLD), (21, 11, GOLD_D),
                      (23, 9, GOLD_D), (20, 10, GOLD),
                      (21, 8, GOLD), (21, 7, GOLD), (24, 11, GOLD_D), (25, 11, GOLD_D)]:
        put(img, x, y, c)
    # Crystal: a stubby diamond along the diagonal from (22, 9) to (28, 3)
    # (wide, so it reads as a gem, not a spear point).
    ax, ay, bx, by = 22.0, 9.0, 28.5, 2.5
    lx, ly = bx - ax, by - ay
    length = math.hypot(lx, ly)
    ux, uy = lx / length, ly / length
    for y in range(0, 14):
        for x in range(18, 32):
            px, py = x + 0.5 - ax, y + 0.5 - ay
            t = (px * ux + py * uy) / length
            side = px * -uy + py * ux  # >0: below-right of the axis
            if not 0.0 <= t <= 1.0:
                continue
            half = 3.0 * math.sin(math.pi * min(max(t, 0.0), 1.0) ** 0.9)
            if abs(side) > half:
                continue
            # Light from the top-left: the upper-left facet is pale, the
            # lower-right deep; the tip and the near facet edge glint.
            if side < -0.9:
                c = A_PALE if t > 0.35 else A_CYAN
            elif side < 0.4:
                c = A_CYAN if t > 0.2 else A_MID
            elif side < 1.3:
                c = A_MID
            else:
                c = A_DEEP
            put(img, x, y, c)
    put(img, 24, 5, WHITE)
    put(img, 25, 4, WHITE)
    outline(img, M_OUT)
    return img


# --- flame puffs ------------------------------------------------------------

FLAME_SIZES = [7, 9, 11, 13, 15, 18]


def flame_frame(i):
    """Puff i (0 = just out of the nozzle, 5 = burnt out). Each a ragged blob a
    little longer along x (the way it flies), its colours stepping from a
    white-hot core to red edges, the last ones smoke with embers."""
    n = FLAME_SIZES[i]
    img = blank(n, n)
    noise = value_noise(100 + i * 17, n + 2, n + 2, 3)
    cx = cy = (n - 1) / 2.0
    rx = n / 2.0
    ry = n / 2.0 * 0.86
    age = i / (len(FLAME_SIZES) - 1)
    for y in range(n):
        for x in range(n):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            d = math.hypot(dx, dy) + (noise(x, y) - 0.5) * (0.45 + 0.25 * age)
            if d > 1.0:
                continue
            if i <= 3:
                # Fire: core -> rim, cooling as it ages.
                k = d + age * 0.55
                idx = min(int(k * 3.2), 4)
                c = FIRE[idx]
            elif i == 4:
                # Breaking up: red and dark red, smoke at the rim.
                if d < 0.35:
                    c = FIRE[2]
                elif d < 0.7:
                    c = FIRE[3] if noise(x * 2, y) > 0.4 else FIRE[4]
                else:
                    c = SMOKE[0]
            else:
                # Smoke, see-through, a few embers.
                c = SMOKE[1] if d < 0.6 else SMOKE[2]
                c = (c[0], c[1], c[2], 170 if d < 0.6 else 120)
                if noise(x * 3 + 7, y * 3) > 0.78 and d < 0.8:
                    c = FIRE[3]
            img.putpixel((x, y), c)
    return img


# --- arcane orb + pop -------------------------------------------------------

def orb_frame(i):
    """11x11: a glowing orb (white core, cyan, blue rim) with three sparks
    circling it, a quarter turn further each frame (4-frame loop)."""
    img = blank(11, 11)
    c = 5
    for y in range(11):
        for x in range(11):
            d = math.hypot(x - c, y - c)
            if d <= 1.2:
                col = WHITE
            elif d <= 2.3:
                col = A_PALE
            elif d <= 3.3:
                col = A_CYAN
            elif d <= 4.1:
                col = A_MID
            else:
                continue
            img.putpixel((x, y), col)
    # Light from the top-left: a glint, and the lower-right rim deeper.
    put(img, 4, 3, WHITE)
    for (x, y) in [(8, 6), (7, 8), (6, 8), (8, 7)]:
        put(img, x, y, A_DEEP)
    # Sparks circling (radius 5), three at 120 degrees.
    for k in range(3):
        a = (i / 4.0 + k / 3.0) * math.tau
        sx = round(c + 5.0 * math.cos(a))
        sy = round(c + 5.0 * math.sin(a))
        put(img, sx, sy, A_PALE if k else WHITE)
    return img


def pop_frame(i):
    """40x40: the orb's pop. A white flash, then a cyan ring spreading to the
    pop's 20 px reach with sparks flying out, fading to blue specks."""
    n = 40
    img = blank(n, n)
    c = (n - 1) / 2.0
    radii = [5.0, 9.0, 13.0, 16.5, 19.0]
    widths = [5.0, 2.6, 1.8, 1.4, 1.0]
    r = radii[i]
    wdt = widths[i]
    ring = [WHITE, A_PALE, A_CYAN, A_MID, A_DEEP][i]
    inner = [WHITE, WHITE, A_PALE, A_CYAN, A_MID][i]
    noise = value_noise(300 + i, n + 2, n + 2, 4)
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - c, y - c)
            if i == 0:
                if d <= r:
                    img.putpixel((x, y), WHITE if d < 3 else A_PALE)
                continue
            gap = noise(x, y) > (0.72 if i >= 3 else 0.9)
            if abs(d - r) <= wdt / 2.0 and not gap:
                img.putpixel((x, y), ring)
            elif abs(d - (r - wdt)) <= 0.6 and i <= 2 and not gap:
                img.putpixel((x, y), inner)
    # Sparks thrown out along 8 spokes, further each frame.
    rng = random.Random(77)
    for k in range(8):
        a = k / 8.0 * math.tau + rng.uniform(-0.2, 0.2)
        dist = r + 2.0 + i * 1.5
        if i == 0:
            continue
        sx = round(c + dist * math.cos(a))
        sy = round(c + dist * math.sin(a))
        put(img, sx, sy, WHITE if i < 3 else A_PALE)
        if i <= 2:
            put(img, round(c + (dist - 1.6) * math.cos(a)), round(c + (dist - 1.6) * math.sin(a)), A_CYAN)
    return img


# --- ice shatter ------------------------------------------------------------

def shatter_frame(i):
    """32x32: a frozen enemy bursting. Shards (small light-blue wedges, each
    with a white glint) fly out from the middle and tumble, the last frame
    just specks."""
    n = 32
    img = blank(n, n)
    c = n // 2
    rng = random.Random(41)
    shards = [(k / 9.0 * math.tau + rng.uniform(-0.25, 0.25), rng.uniform(0.75, 1.15), rng.randint(0, 3))
              for k in range(9)]
    if i == 0:
        # The block cracking: a white star.
        for d in range(0, 5):
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                put(img, c + dx * d, c + dy * d, WHITE if d < 3 else ICE[2])
        for (dx, dy) in [(1, 1), (-1, 1), (1, -1), (-1, -1)]:
            for d in range(1, 3):
                put(img, c + dx * d, c + dy * d, ICE[1])
        return img
    for a, speed, spin in shards:
        dist = (3.0 + i * 3.2) * speed
        sx = c + dist * math.cos(a)
        sy = c + dist * math.sin(a)
        size = 3 if i < 3 else (2 if i < 4 else 1)
        # A little wedge pointing outward, turned by its spin.
        ang = a + spin * 0.6 * i
        pts = []
        for s in range(size + 1):
            pts.append((sx + math.cos(ang) * s, sy + math.sin(ang) * s))
            if s < size:
                pts.append((sx + math.cos(ang + 1.6) * (size - s) * 0.5 + math.cos(ang) * s,
                            sy + math.sin(ang + 1.6) * (size - s) * 0.5 + math.sin(ang) * s))
        for k, (px, py) in enumerate(pts):
            col = ICE[3] if k % 3 == 2 else ICE[2]
            if i >= 4:
                col = (col[0], col[1], col[2], 160)
            put(img, round(px), round(py), col)
        put(img, round(sx), round(sy), WHITE if i < 4 else ICE[1])
    return img



# --- Afterburner vent ---------------------------------------------------------

VENT_N = 116           # canvas: the vent reaches 48 px, its flames a little past
VENT_R = [11, 20, 30, 39, 45, 48]    # ring radius per frame
VENT_W = [0, 9, 8, 7, 5, 4]          # band width (frame 0 is a filled burst)
VENT_TONGUE = [3, 7, 9, 8, 5, 2]     # how far flame tongues lick outward


def _tongues(seed, n=128):
    """A ragged outline round the ring: n samples of summed waves with whole
    cycles (so it closes up), 0..1."""
    rng = random.Random(seed)
    waves = [(k, rng.uniform(0, math.tau), rng.uniform(0.5, 1.0)) for k in (6, 9, 13, 19, 27)]
    vals = []
    for j in range(n):
        th = j / n * math.tau
        vals.append(sum(a * math.sin(k * th + ph) for k, ph, a in waves))
    lo, hi = min(vals), max(vals)
    return [(v - lo) / (hi - lo) for v in vals]


def vent_frame(i):
    """Afterburner III: a ring of fire bursting out from the Tank to the
    vent's 48 px. A white-hot burst, then a ring of flame spreading with
    tongues licking outward, hottest in the middle of the band and cooling
    behind it, breaking up red and ending as a ring of smoke and embers."""
    n = VENT_N
    img = blank(n, n)
    c = (n - 1) / 2.0
    age = i / (len(VENT_R) - 1)
    r = VENT_R[i]
    w = VENT_W[i]
    amp = VENT_TONGUE[i]
    tongue = _tongues(500 + i * 3)
    noise = value_noise(520 + i * 11, n + 2, n + 2, 3)
    embers = value_noise(560 + i, n + 2, n + 2, 2)
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c
            d = math.hypot(dx, dy)
            th = math.atan2(dy, dx) % math.tau
            lick = tongue[int(th / math.tau * len(tongue)) % len(tongue)]
            wobble = (noise(x, y) - 0.5) * 2.2
            if i == 0:
                edge = r + lick * amp + wobble
                if d > edge:
                    continue
                k = d / max(edge, 1.0)
                img.putpixel((x, y), FIRE[0] if k < 0.4 else FIRE[1] if k < 0.7 else FIRE[2])
                continue
            inner = r - w / 2.0 + wobble * 0.6
            outer = r + w / 2.0 + (lick ** 1.6) * amp + wobble   # pointed tongues
            if inner <= d <= outer:
                t = (d - inner) / max(outer - inner, 1.0)   # 0 behind .. 1 at the tongue tips
                if i <= 3:
                    # Yellow in the middle of the band (white only in its
                    # hottest flecks), orange behind, red at the tips.
                    k = 0.85 + abs(t - 0.4) * 4.0 + age * 1.2 + (noise(x * 2, y * 2) - 0.5) * 1.0
                    img.putpixel((x, y), FIRE[max(0, min(int(k), 4))])
                elif i == 4:
                    if noise(x * 2 + 5, y * 2) > 0.7:
                        continue            # breaking up
                    if t > 0.25:
                        img.putpixel((x, y), FIRE[3] if t > 0.35 and noise(x, y * 2) > 0.45 else FIRE[4])
                    elif noise(x * 3, y * 3 + 4) > 0.5:
                        col = SMOKE[0]
                        img.putpixel((x, y), (col[0], col[1], col[2], 150))
                else:
                    if noise(x * 2 + 9, y * 2) > 0.62:
                        continue
                    col = SMOKE[1] if t < 0.6 else SMOKE[2]
                    img.putpixel((x, y), (col[0], col[1], col[2], 150 if t < 0.6 else 100))
                    if embers(x * 2, y * 2) > 0.8:
                        img.putpixel((x, y), FIRE[3])
            elif d < inner and i >= 2:
                # Behind the ring: thin smoke and a few embers drifting.
                fade = 1.0 - d / max(inner, 1.0)
                if embers(x, y) > 0.86 - 0.04 * i and d > inner - 10:
                    img.putpixel((x, y), FIRE[2] if i < 4 else FIRE[3])
                elif i >= 3 and noise(x * 3, y * 3) > 0.74 and d > inner - 6:
                    col = SMOKE[0]
                    img.putpixel((x, y), (col[0], col[1], col[2], int(110 * (1.0 - fade))))
    return img

# --- build ------------------------------------------------------------------

def main():
    OUT.mkdir(exist_ok=True)
    files = {}
    files["guns/flamethrower.png"] = flamethrower()
    files["guns/arcane_staff.png"] = arcane_staff_held()
    files["melee/staff.png"] = staff_melee()
    for i in range(len(FLAME_SIZES)):
        files["class_mods/flame-%d.png" % (i + 1)] = flame_frame(i)
    for i in range(4):
        files["class_mods/arcane_orb-%d.png" % (i + 1)] = orb_frame(i)
    for i in range(5):
        files["class_mods/arcane_pop-%d.png" % (i + 1)] = pop_frame(i)
    for i in range(5):
        files["class_mods/ice_shatter-%d.png" % (i + 1)] = shatter_frame(i)
    for i in range(len(VENT_R)):
        files["class_mods/fire_vent-%d.png" % (i + 1)] = vent_frame(i)
    for name, img in files.items():
        path = OUT / name
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path)
    preview(files)
    if "--install" in sys.argv:
        for name in files:
            dest = GAME / ("weapons/" + name if not name.startswith("class_mods") else name)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(OUT / name, dest)
            print("installed", dest.relative_to(GAME.parent))


def preview(files):
    """A contact sheet at 8x on meadow-ish grass, next to two existing guns
    for scale and style, plus a flame stream and an orb in flight."""
    scale = 8
    ref = []
    for f in ["weapons/guns/shotgun.png", "weapons/guns/minigun.png", "weapons/melee/knife.png"]:
        p = GAME / f
        if p.exists():
            ref.append(Image.open(p).convert("RGBA"))
    rows = [
        ref[:2] + [files["guns/flamethrower.png"], files["guns/arcane_staff.png"]] + held(files),
        [ref[2] if len(ref) > 2 else blank(32, 32), files["melee/staff.png"]],
        [files["class_mods/flame-%d.png" % (i + 1)] for i in range(6)] + [stream()],
        [files["class_mods/arcane_orb-%d.png" % (i + 1)] for i in range(4)],
        [files["class_mods/arcane_pop-%d.png" % (i + 1)] for i in range(5)],
        [files["class_mods/ice_shatter-%d.png" % (i + 1)] for i in range(5)],
        [files["class_mods/fire_vent-%d.png" % (i + 1)] for i in range(3)],
        [files["class_mods/fire_vent-%d.png" % (i + 1)] for i in range(3, 6)] + [vent_scene(files)],
    ]
    pad = 4
    width = max(sum(im.width + pad for im in row) + pad for row in rows)
    height = sum(max(im.height for im in row) + pad for row in rows) + pad
    sheet = Image.new("RGBA", (width, height), hexc("#3f6b3a"))
    y = pad
    for row in rows:
        x = pad
        for im in row:
            sheet.alpha_composite(im, (x, y))
            x += im.width + pad
        y += max(im.height for im in row) + pad
    sheet = sheet.resize((width * scale, height * scale), Image.NEAREST)
    sheet.save(HERE / "preview.png")


def held(files):
    """Two players holding the upright staff, facing right and left, placed
    as player_gun.gd does (canvas left edge 4 px right of the figure's
    centre, bottom edge 16 px below it), with an orb just out of the top."""
    out = []
    staff = files["guns/arcane_staff.png"]
    orb = files["class_mods/arcane_orb-1.png"] if "class_mods/arcane_orb-1.png" in files else None
    for skin in ["army.png", "anime_girl.png"]:
        p = GAME / "player" / skin
        if not p.exists():
            continue
        fig = Image.open(p).convert("RGBA")
        for left in (False, True):
            img = blank(48, 40)
            bx, by = fig.getbbox()[0], fig.getbbox()[1]
            # figure centre at (24, 20)
            cx, cy = 24, 20
            bb = fig.getbbox()
            fc = ((bb[0] + bb[2]) // 2, (bb[1] + bb[3]) // 2)
            f = fig.transpose(Image.FLIP_LEFT_RIGHT) if left else fig
            fx = cx - (fig.width - fc[0] if left else fc[0])
            img.alpha_composite(f, (fx, cy - fc[1]))
            st = staff.transpose(Image.FLIP_LEFT_RIGHT) if left else staff
            sx = cx - 4 - staff.width if left else cx + 4
            img.alpha_composite(st, (sx, cy + 16 - staff.height))
            if orb:
                tipx = cx + (-9 if left else 9)
                tipy = cy + 16 - staff.height + 4.5
                ox = int(tipx + (-8 if left else 8) - orb.width / 2)
                img.alpha_composite(orb, (max(ox, 0), int(tipy - orb.height / 2)))
            out.append(img)
    return out


def vent_scene(files):
    """The vent's third frame round a player with a flamethrower, at the
    game's scale, to judge its size against the figure."""
    img = files["class_mods/fire_vent-3.png"].copy()
    p = GAME / "player" / "army.png"
    if p.exists():
        fig = Image.open(p).convert("RGBA")
        bb = fig.getbbox()
        fc = ((bb[0] + bb[2]) // 2, (bb[1] + bb[3]) // 2)
        c = VENT_N // 2
        under = blank(VENT_N, VENT_N)
        under.alpha_composite(fig, (c - fc[0], c - fc[1]))
        gun = files["guns/flamethrower.png"]
        under.alpha_composite(gun, (c - 3 + 3, c - 2 - gun.height // 2))
        under.alpha_composite(img)
        img = under
    return img


def stream():
    """What a stream of puffs looks like mid-fire: puffs every ~1.8 px of
    age, spread a little, older ones further out (as in the game)."""
    img = blank(120, 30)
    rng = random.Random(5)
    for k in range(9, -1, -1):
        age = k / 9.0
        i = min(int(age * 6), 5)
        f = flame_frame(i)
        x = 4 + age * 100 - f.width / 2
        y = 15 + rng.uniform(-1, 1) * age * 10 - f.height / 2
        img.alpha_composite(f, (int(max(x, 0)), int(max(y, 0))))
    return img


if __name__ == "__main__":
    main()
