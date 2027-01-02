"""The mini turret and the rigged Decoy are ray-marched like the turret and
Decoy they come from, so they need scipy, and they're only redrawn with
--3d. The guns' aim line is the middle row, where player_gun.gd puts the
shoulder.

python3 pixel-art/kits/build.py [--install] [--3d]
"""
import math
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = HERE / "out"
ASSETS = ROOT / "assets"

sys.path.insert(0, str(HERE.parent / "mage-flamethrower"))
import build as mage  # noqa: E402
import gear  # noqa: E402
from build import (FIRE, G_D, G_H, G_L, G_M, G_OUT, G_WOOD, G_WOOD_D, G_WOOD_L, GOLD, GOLD_D,  # noqa: E402
                   M_OUT, WHITE, blank, from_map, hexc, outline, put)

TAN = hexc("#b86f50")
TAN_L = hexc("#e4a672")
TAN_D = hexc("#733e39")

HOT = [hexc("#7a1c14"), hexc("#c43a1a"), hexc("#f77622"), hexc("#ffd35c")]


def marksman_rifle():
    key = {"h": G_H, "l": G_L, "m": G_M, "d": G_D, "T": TAN_L, "t": TAN, "k": TAN_D,
           "g": hexc("#2ce8f5")}
    return outline(from_map([
        "....................................",
        "...........hl.mmmm.lg...............",
        "...........mdldlldldm...............",
        "..............d..d..................",
        ".TT......hllllllllTTTTTTTTT.....l...",
        ".tTTTTTTTmlhhllmmmtktktktktlhlhlhlm.",
        ".tttttttkdmmmmmmmdkkkkkkkkkdmdmdmd..",
        ".tk..kkk.kk.dldmm...................",
        ".kk.....tk..dlm.....................",
        "........kk..dmm.....................",
        "....................................",
    ], key), G_OUT)


def double_barrel():
    key = {"h": G_H, "l": G_L, "m": G_M, "d": G_D, "w": G_WOOD, "W": G_WOOD_D,
           "x": G_WOOD_L, "g": GOLD, "G": GOLD_D}
    return outline(from_map([
        "............................",
        "..........l.................",
        ".........lm..............g..",
        "....xxxxhllhhhhlhhhhhhhhhlh.",
        "..xxwwwwlggmlllllllllllllmd.",
        ".xwwwwwWmgGmdddddddddddddmd.",
        ".wwwWWW.dmmlhhhllllllllllmd.",
        ".wWW....m.mwwxwwwwmmmmmmmmd.",
        ".WW......m.WWWWWWW..........",
        "............................",
    ], key), G_OUT)


def redline_minigun():
    img = Image.open(ASSETS / "weapons/guns/minigun.png").convert("RGBA")
    ramp = [G_OUT, G_D, G_M, G_L, G_H]
    lum = {c[:3]: i for i, c in enumerate(ramp)}
    for y in range(img.height):
        for x in range(img.width):
            c = img.getpixel((x, y))
            i = lum.get(c[:3])
            if c[3] == 0 or i in (None, 0):
                continue
            if x >= 17:
                heat = (x - 17) / 17.0
                step = int(i - 2 + heat * 1.6)
                if step >= 0:
                    img.putpixel((x, y), HOT[min(step, 3)])
            elif y == 5 and 8 <= x <= 15:
                img.putpixel((x, y), hexc("#e43b44"))
            elif y == 6 and 8 <= x <= 15:
                img.putpixel((x, y), hexc("#a22633"))
    return img


EMBER = {mage.A_DEEP[:3]: hexc("#8a1e16"), mage.A_MID[:3]: hexc("#de401c"),
         mage.A_CYAN[:3]: hexc("#fa8c22"), mage.A_PALE[:3]: hexc("#ffce48"),
         WHITE[:3]: hexc("#fff6c4")}


def recolour(img, table):
    img = img.convert("RGBA").copy()
    for y in range(img.height):
        for x in range(img.width):
            c = img.getpixel((x, y))
            if c[3] and c[:3] in table:
                img.putpixel((x, y), table[c[:3]][:3] + (c[3],))
    return img


def rapier():
    """Points up-right like the other melee images: melee_swing.gd turns it."""
    img = blank(48, 48)
    blade_d, blade, blade_l = hexc("#6b7486"), hexc("#a9b3c4"), hexc("#e8eef6")
    grip, grip_l = hexc("#3b2a36"), hexc("#6a4a52")
    for t in range(0, 31):
        x, y = 14 + t, 33 - t
        put(img, x, y, blade_l if t % 9 else WHITE)
        if t < 27:
            put(img, x + 1, y, blade if t < 18 else blade_d)
    for t in range(0, 8):
        put(img, 5 + t, 42 - t, grip_l if t % 2 else grip)
        put(img, 6 + t, 42 - t, grip)
    for x, y, c in [(12, 35, GOLD), (13, 34, WHITE), (13, 35, GOLD), (14, 35, GOLD_D),
                    (12, 34, GOLD), (11, 33, GOLD), (10, 32, GOLD), (9, 32, GOLD),
                    (14, 36, GOLD_D), (15, 37, GOLD_D), (16, 38, GOLD_D), (16, 39, GOLD_D),
                    (15, 40, GOLD_D), (14, 41, GOLD_D), (12, 42, GOLD_D), (13, 42, GOLD_D),
                    (11, 43, GOLD_D), (10, 43, GOLD_D), (9, 44, GOLD_D), (8, 44, GOLD),
                    (4, 43, GOLD), (5, 43, GOLD), (4, 44, GOLD_D), (5, 44, GOLD_D), (3, 44, GOLD),
                    (6, 44, GOLD_D), (7, 44, GOLD)]:
        put(img, x, y, c)
    return outline(img, M_OUT)


def fireball(k):
    """The same size of ball as the Arcane Orb it stands in for. It doesn't
    turn with its flight."""
    n = 15
    img = blank(n, n)
    c = (n - 1) / 2.0
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c
            r = math.hypot(dx, dy)
            a = math.atan2(dy, dx)
            turn = k * math.tau / 4.0
            edge = 5.5 + 0.55 * math.sin(a * 7 + turn * 3) + 0.45 * math.sin(a * 4 - turn + 1.3)
            if r > edge:
                continue
            f = r / edge
            core = math.hypot(dx + 0.8, dy + 0.8) / edge
            i = 0 if core < 0.3 else 1 if core < 0.55 else 2 if f < 0.8 else 3
            if f > 0.88 and dx + dy > 1.5:
                i = 4
            img.putpixel((x, y), FIRE[i])
    sparks = [[(1, 3), (13, 5), (5, 14)], [(3, 1), (14, 9), (1, 10)],
              [(11, 0), (0, 7), (12, 13)], [(13, 2), (2, 13), (0, 4)]][k]
    for i, (x, y) in enumerate(sparks):
        put(img, x, y, FIRE[1 + i % 3])
    return img


def hue_to(img, ramp):
    img = img.convert("RGBA").copy()
    lights = sorted({round(0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2])
                     for _, c in img.getcolors(1 << 16) if c[3]})
    lo, hi = lights[0], lights[-1]
    for y in range(img.height):
        for x in range(img.width):
            c = img.getpixel((x, y))
            if c[3] == 0:
                continue
            t = (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2] - lo) / max(hi - lo, 1)
            f = t * (len(ramp) - 1)
            i = min(int(f), len(ramp) - 2)
            a, b = ramp[i], ramp[i + 1]
            img.putpixel((x, y), tuple(round(a[j] + (b[j] - a[j]) * (f - i)) for j in range(3)) + (c[3],))
    return img


BRASS = [hexc(h) for h in ("#22140a", "#5a3412", "#94601c", "#cc962e", "#eec862", "#fff2bc")]
PLAGUE = [hexc(h) for h in ("#1e1808", "#4a4210", "#7e7a18", "#b4b428", "#dfe05c", "#fbfbc8")]


def tint_greens(img):
    img = img.convert("RGBA").copy()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = img.getpixel((x, y))
            if a and g > r + 12 and g > b + 4:
                img.putpixel((x, y), (min(255, round(g * 0.86)), round(g * 0.88), round(min(r, b) * 0.45), a))
    return img


def flat_art():
    art = {
        "weapons/guns/marksman_rifle.png": marksman_rifle(),
        "weapons/guns/double_barrel.png": double_barrel(),
        "weapons/guns/redline_minigun.png": redline_minigun(),
        "weapons/guns/fire_staff.png": recolour(Image.open(ASSETS / "weapons/guns/arcane_staff.png"), EMBER),
        "weapons/melee/fire_staff.png": recolour(Image.open(ASSETS / "weapons/melee/staff.png"), EMBER),
        "weapons/melee/rapier.png": rapier(),
        "weapons/equipment/grapple_hook.png":
            hue_to(Image.open(ASSETS / "weapons/equipment/chain_hook.png"), BRASS),
        "weapons/equipment/plague_core.png":
            tint_greens(Image.open(ASSETS / "weapons/equipment/healing_core.png")),
        "weapons/equipment/plague_cross.png":
            tint_greens(Image.open(ASSETS / "weapons/equipment/healing_cross.png")),
    }
    for k in range(4):
        art["class_mods/fireball-%d.png" % (k + 1)] = fireball(k)
    for k in range(1, 7):
        path = ASSETS / ("class_mods/dot_toxin-%d.png" % k)
        if path.exists():
            art["class_mods/dot_plague-%d.png" % k] = hue_to(Image.open(path), PLAGUE)
    art.update(gear.art(ASSETS, recolour))
    return art


def preview(paths):
    zoom, width = 8, 1500
    sheet = Image.new("RGBA", (width, 2000), (104, 122, 84, 255))
    x = y = 12
    row = 0
    for path in paths:
        img = Image.open(path).convert("RGBA")
        if img.width > 200:
            img = img.crop((0, 0, 200, img.height))
        big = img.resize((img.width * zoom, img.height * zoom), Image.NEAREST)
        if big.width > width - 24:
            big = big.crop((0, 0, width - 24, big.height))
        if x + big.width > width:
            x, y, row = 12, y + row + 12, 0
        sheet.alpha_composite(big, (x, y))
        x += big.width + 16
        row = max(row, big.height)
    sheet.crop((0, 0, width, min(y + row + 12, 2000))).save(HERE / "preview.png")


def main():
    OUT.mkdir(exist_ok=True)
    for path, img in flat_art().items():
        (OUT / path).parent.mkdir(parents=True, exist_ok=True)
        img.save(OUT / path)
    if "--3d" in sys.argv:
        import solid
        solid.render_all(OUT / "weapons/equipment")
        gear.wire_post(str(OUT / "weapons/equipment/wire_post.png"))
    files = sorted(OUT.rglob("*.png"))
    preview(files)
    if "--install" in sys.argv:
        for path in files:
            shutil.copyfile(path, ASSETS / path.relative_to(OUT))


if __name__ == "__main__":
    main()
