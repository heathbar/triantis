"""For defenses that aren't all in one sheet: what flies, swings or stands on
them is put back as the game draws it. Run it after defenses.py.

python3 pixel-art/siege/card_pictures.py
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "siege")
BELOW = 32
SIZE = (72, 96)
MIDDLE = (36, 64)


def cell(name, frames=1, frame=0):
    sheet = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
    wide = sheet.width // frames
    return sheet.crop((frame * wide, 0, (frame + 1) * wide, sheet.height // 2))


def put(canvas, picture, at=(0, 0)):
    canvas.alpha_composite(picture, (MIDDLE[0] + at[0] - picture.width // 2, MIDDLE[1] + at[1] - picture.height + BELOW))


def drone_perch():
    canvas = Image.new("RGBA", SIZE)
    put(canvas, cell("drone-perch"))
    put(canvas, cell("drone", 16, 2), (0, -26))
    return canvas


def wrecking_ball():
    canvas = Image.new("RGBA", SIZE)
    put(canvas, cell("wrecking-ball"))
    top, ball = (0, -30), (20, -5)
    for i in range(8):
        t = (i + 0.5) / 8
        x, y = round(top[0] + (ball[0] - top[0]) * t), round(top[1] + (ball[1] - 7 - top[1]) * t)
        link = Image.new("RGBA", (3, 1) if i % 2 else (2, 2), (133, 133, 138, 255) if i % 2 else (92, 92, 102, 255))
        canvas.alpha_composite(link, (MIDDLE[0] + x, MIDDLE[1] + y))
    put(canvas, cell("wrecking-ball-ball"), ball)
    return canvas


def shadow_double():
    canvas = Image.new("RGBA", SIZE)
    put(canvas, cell("shadow-double", 4))
    figure = Image.open(os.path.join(ROOT, "assets", "player", "rogue.png")).convert("RGBA")
    r, g, b, a = figure.split()
    dark = [channel.point(lambda v, m=m: int(v * m)) for channel, m in ((r, 0.42), (g, 0.3), (b, 0.75), (a, 0.75))]
    canvas.alpha_composite(Image.merge("RGBA", dark),
                           (MIDDLE[0] - figure.width // 2, MIDDLE[1] - 16 - figure.height // 2))
    return canvas


for draw in (drone_perch, wrecking_ball, shadow_double):
    picture = draw()
    picture.crop(picture.getbbox()).save(os.path.join(OUT, draw.__name__.replace("_", "-") + "-card.png"))
