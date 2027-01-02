"""Only for kits that have no weapon of their own to show: the rest use it.
Put together from the art their equipment has in play, so run this again if
that changes.

python3 pixel-art/kits/cards.py [--install]
"""
import math
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ASSETS = ROOT / "assets"
INSTALLED = ASSETS / "ui" / "kits"

sys.path.insert(0, str(HERE.parent / "mage-flamethrower"))
from build import G_D, G_H, G_L, G_M, G_OUT, from_map, hexc, outline  # noqa: E402

GEAR = "weapons/equipment/"
GUNS = "weapons/guns/"
MELEE = "weapons/melee/"
FX = "class_mods/"


def art(name, frames=1, frame=0):
    sheet = Image.open(ASSETS / (name + ".png")).convert("RGBA")
    w = sheet.width // frames
    im = sheet.crop((w * frame, 0, w * (frame + 1), sheet.height))
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 200 and r + g + b < 180:
                px[x, y] = (0, 0, 0, 0)
    return im.crop(im.getbbox())


def join(*placed):
    w = max(x + im.width for im, x, y in placed)
    h = max(y + im.height for im, x, y in placed)
    out = Image.new("RGBA", (w, h))
    for im, x, y in placed:
        out.alpha_composite(im, (x, y))
    return out.crop(out.getbbox())


def tint(im, color, amount=1.0, alpha=1.0):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            t = [round(c * (1 - amount) + c * k / 255 * amount) for c, k in zip((r, g, b), color)]
            px[x, y] = (*t, round(a * alpha))
    return out


def dots(w, h, points):
    im = Image.new("RGBA", (w, h))
    for x, y, color in points:
        if 0 <= x < w and 0 <= y < h:
            im.putpixel((x, y), color if len(color) == 4 else (*color, 255))
    return im


def line(points, color):
    out = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        out += [(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), color) for i in range(n + 1)]
    return out


def one_two():
    return join((art(GUNS + "assault_rifle"), 0, 0), (art(MELEE + "knife"), 12, 12))


def standard_bearer():
    cloth = tint(art(GEAR + "standard_cloth", 4, 1), hexc("#3f74e0")[:3])
    return join((cloth, 6, 4), (art(GEAR + "standard_pole"), 0, 0))


def tightwad():
    key = {"o": hexc("#c99a5b"), "O": hexc("#e6c184"), "d": hexc("#94643a"), "D": hexc("#6a4327"),
           "r": hexc("#d8b04a"), "R": hexc("#8f6a22"), "p": hexc("#4a2f1e")}
    sack = outline(from_map([
        ".........................",
        "........OO.oo.Oo.........",
        "........dOoodoOd.........",
        ".........dOoood..........",
        ".........RrrrrR..........",
        ".........dOoood..........",
        ".......dOOoooood.........",
        "......dOOooooooodd.......",
        ".....dOOoooooooooddD.....",
        "....dOOooooooooooodDD....",
        "...dOOoooooooooooooddD...",
        "...dOOooooooooooooodDD...",
        "..dOOoooooooooooooooddD..",
        "..dOooooooooooooooooddD..",
        "..dOoooooooooooooooodDD..",
        "..dooooooooooooooooddDD..",
        "...dooooooooooooooddDD...",
        "...DddooooooooooodddDD...",
        "....DDdddddddddddDDDD....",
        ".........................",
    ], key), G_OUT)
    coin = art("misc/resource")
    return join((sack, 0, 0), (coin, 1, 15), (coin, 9, 8), (coin, 19, 16))


def smash_and_grab():
    red, red_l, red_d = hexc("#c8322e"), hexc("#ee6a55"), hexc("#7f1d22")
    steel, steel_l, steel_d = hexc("#b9c4cf"), hexc("#eef3f6"), hexc("#7b8794")
    magnet = Image.new("RGBA", (27, 25))
    for y in range(25):
        for x in range(27):
            dx, dy = x - 11.0, y - 12.0
            d = math.hypot(dx, dy) if dx < 0 else abs(dy)
            if not (4.6 <= d <= 10.6) or x > 24:
                continue
            tip = x > 18
            lit = (d - 7.6) * (1 if dy < 0 else -1)
            ramp = (steel_l, steel, steel_d) if tip else (red_l, red, red_d)
            magnet.putpixel((x, y), ramp[0] if lit > 1.4 else ramp[2] if lit < -1.4 else ramp[1])
    magnet = outline(magnet, G_OUT)
    coin = art("misc/resource")
    streak = (190, 225, 255, 200)
    pull = dots(48, 25, line([(27, 6), (30, 6)], streak) + line([(26, 12), (29, 12)], streak)
                + line([(27, 18), (30, 18)], streak))
    return join((pull, 0, 0), (magnet, 0, 0), (coin, 31, 1), (coin, 30, 9), (coin, 32, 16))


def two_for_one():
    left, right = art(GEAR + "mini_turret", 32, 14), art(GEAR + "mini_turret", 32, 2)
    return join((left, 0, 0), (right, 14, 7))


def percussive_maintenance():
    return join((art(GEAR + "turret", 32, 2), 0, 5), (art(MELEE + "wrench").transpose(Image.FLIP_LEFT_RIGHT), 13, 0))


def live_wire():
    post = art(GEAR + "wire_post")
    glow, core = (110, 205, 255, 255), (235, 250, 255, 255)
    zig = [(5, 3), (9, 6), (12, 3), (17, 7), (20, 4), (25, 7), (30, 5)]
    halo = [(x, y + d, (*glow[:3], 110)) for x, y, _ in line(zig, glow) for d in (-1, 1)]
    return join((post, 0, 0), (post, 25, 2), (dots(40, 14, halo), 0, 0), (dots(40, 14, line(zig, core)), 0, 0))


def door_kicker():
    shield = art(GEAR + "riot_shield", 16, 6).transpose(Image.FLIP_LEFT_RIGHT)
    rush = (170, 210, 245)
    marks = []
    for y, x0 in ((4, 4), (9, 0), (14, 6), (19, 1)):
        marks += [(x, y, (*rush, min(255, 40 + (x - x0) * 20))) for x in range(x0, 14)]
    return join((dots(16, 24, marks), 0, 0), (shield, 16, 0))


def flash_and_clear():
    rays = []
    for i in range(12):
        a = i * math.tau / 12
        far = 15 if i % 3 == 0 else 11
        for r in range(8, far):
            rays.append((round(16 + math.cos(a) * r), round(16 + math.sin(a) * r),
                         (255, 250, 215, 255 - (r - 8) * 22)))
    can = art(GEAR + "flashbang")
    return join((dots(33, 33, rays), 0, 0), (can, 16 - can.width // 2, 16 - can.height // 2))


def smoke_and_mirrors():
    me = art("player/adventurer")
    double = tint(me, (150, 120, 255), 1.0, 0.8)
    puff = art(FX + "smoke_puff-4")
    return join((puff, 0, 14), (double, 5, 0), (me, 19, 2))


def plague_doctor():
    return join((art(GEAR + "plague_core"), 0, 12), (art(GEAR + "plague_cross"), 5, 0))


def house_call():
    ball = art(GEAR + "bubble_grenade")
    ring, arc = (120, 245, 160), []
    for i in range(80):
        a = i * math.tau / 80
        arc.append((round(24 + math.cos(a) * 11), round(12 + math.sin(a) * 11), (*ring, 235)))
    trail = [(x, round(24 - 11 * math.sin((x + 2) / 17 * 1.5)), (225, 240, 230, 60 + x * 14)) for x in range(0, 13, 2)]
    return join((dots(38, 26, arc + trail), 0, 0), (ball, 24 - ball.width // 2, 12 - ball.height // 2))


def daisy_chain():
    mine = art(GEAR + "daisy_mine")
    cord = [(6, 16), (12, 14), (19, 11), (25, 9), (31, 6)]
    dark = [(x, y + 1, hexc("#211a1f")) for x, y, _ in line(cord, None)]
    red = line(cord, hexc("#c43a36"))
    return join((dots(40, 24, dark + red), 0, 0), (mine, 0, 12), (mine, 13, 6), (mine, 26, 0))


def coolant_flush():
    gun = art(GUNS + "minigun")
    steam = [art(FX + "steam-%d" % k) for k in (2, 3, 4)]
    return join((gun, 0, 11), (steam[0], 6, 2), (steam[1], 15, 0), (steam[2], 25, 3))


def special_delivery():
    hook = art(GEAR + "grapple_hook", 16, 14)
    rope, rope_d = hexc("#c9a06a"), hexc("#7a5634")
    way = [(0, 27), (6, 26), (12, 22), (16, 15)]
    cord = [(x, y + d, c) for d, c in ((0, rope), (1, rope_d)) for x, y, _ in line(way, None)]
    return join((dots(30, 30, cord), 0, 0), (hook, 14, 3))


def killing_spree():
    # Drawn upright, then turned: a syringe held like the blades are.
    glass, glass_d = hexc("#cfe6ee"), hexc("#8fb0bd")
    red, red_l, red_d = hexc("#d0232b"), hexc("#ff6a5e"), hexc("#861420")
    key = {"s": G_L, "S": G_M, "D": G_D, "h": G_H, "g": glass, "G": glass_d, "r": red, "l": red_l, "d": red_d}
    upright = from_map([
        "......s......",
        "......s......",
        "......s......",
        "......S......",
        "......S......",
        ".....hsD.....",
        "....hssSD....",
        "...gllrrdG...",
        "...glrrrdG...",
        "...glrrrdG...",
        "...glrrrdG...",
        "...glrrrdG...",
        "...glrrrdG...",
        "...glrrrdG...",
        "...ghhhggG...",
        "...ggggggG...",
        "...gDDDDDG...",
        "..hssssssSD..",
        ".....sSD.....",
        ".....sSD.....",
        ".....sSD.....",
        "...hssssSD...",
        "...SSSSSDD...",
    ], key)
    big = upright.resize((upright.width * 8, upright.height * 8), Image.NEAREST)
    big = big.rotate(-45, expand=True, resample=Image.NEAREST)
    small = big.resize((round(big.width / 8), round(big.height / 8)), Image.NEAREST)
    return outline(small.crop(small.getbbox()), G_OUT)


def lock():
    key = {"h": hexc("#fff0b8"), "g": hexc("#ffcf5a"), "G": hexc("#c98d2b"), "d": hexc("#7d5218"),
           "s": hexc("#d3dae2"), "S": hexc("#8b96a5"), "k": hexc("#2c1c10")}
    return outline(from_map([
        "............",
        "....ssSS....",
        "...s....S...",
        "...s....S...",
        "...s....S...",
        ".hhggggggGd.",
        ".hggggggGGd.",
        ".hgggkkgGGd.",
        ".hgggkkgGGd.",
        ".hggggkgGGd.",
        ".gGGGGGGGdd.",
        "............",
    ], key), G_OUT)


CARDS = {
    "booby_trap": lambda: art(GEAR + "booby_trap"),
    "one_two": one_two,
    "standard_bearer": standard_bearer,
    "tightwad": tightwad,
    "smash_and_grab": smash_and_grab,
    "ghillie_suit": lambda: art(GEAR + "ghillie_leaves"),
    "two_for_one": two_for_one,
    "percussive_maintenance": percussive_maintenance,
    "live_wire": live_wire,
    "door_kicker": door_kicker,
    "flash_and_clear": flash_and_clear,
    "smoke_and_mirrors": smoke_and_mirrors,
    "plague_doctor": plague_doctor,
    "house_call": house_call,
    "daisy_chain": daisy_chain,
    "coolant_flush": coolant_flush,
    "special_delivery": special_delivery,
    "killing_spree": killing_spree,
    "lock": lock,
}


def main():
    out = HERE / "out" / "cards"
    out.mkdir(parents=True, exist_ok=True)
    made = {name: draw() for name, draw in CARDS.items()}
    for name, im in made.items():
        im.save(out / (name + ".png"))
        print("%-24s %dx%d" % (name, *im.size))
    zoom, cell = 5, 220
    sheet = Image.new("RGBA", (cell * 5, cell * 4), (38, 42, 44, 255))
    for i, im in enumerate(made.values()):
        big = im.resize((im.width * zoom, im.height * zoom), Image.NEAREST)
        sheet.alpha_composite(big, (cell * (i % 5) + (cell - big.width) // 2, cell * (i // 5) + (cell - big.height) // 2))
    sheet.save(HERE / "cards-preview.png")
    if "--install" in sys.argv:
        INSTALLED.mkdir(parents=True, exist_ok=True)
        for name in made:
            shutil.copy(out / (name + ".png"), INSTALLED / (name + ".png"))


if __name__ == "__main__":
    main()
