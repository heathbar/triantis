"""Mock-up of the Campaign shop (braid_shop_building.gd) in ocean art, with
the code-drawn colours put through the act's grade as ActTheme.grade does.

python3 shop_mock.py out.png
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from grade import grade

HERE = os.path.dirname(os.path.abspath(__file__))
ENV = os.path.join(HERE, "out", "environment")


def g(rgba):
    r, gg, b = grade(np.array([rgba[:3]], float))[0]
    return (int(round(r)), int(round(gg)), int(round(b)), rgba[3])


def C(r, gg, b, a=1.0):
    return (int(r * 255), int(gg * 255), int(b * 255), int(a * 255))


def rect(canvas, box, fill=None, outline=None, width=1):
    """A rectangle composited over the canvas (blending alpha)."""
    layer = Image.new("RGBA", canvas.size)
    ImageDraw.Draw(layer).rectangle(box, fill=fill, outline=outline, width=width)
    canvas.alpha_composite(layer)


def tiled(im, size):
    """`im` tiled from its top-left to `size` (as the game's texture repeat)."""
    out = Image.new("RGBA", size)
    for y in range(0, size[1], im.size[1]):
        for x in range(0, size[0], im.size[0]):
            out.alpha_composite(im, (x, y))
    return out


def main(out, env=ENV, graded=True):
    """env: an environment/ folder (out/ or orig/; orig/ has no sign: the
    shared one). graded=False draws the code colours as they were."""
    global g
    if not graded:
        g = lambda c: c
    W, H = 360, 360
    bg = Image.open(os.path.join(env, "background-1.png")).convert("RGBA").crop((900, 400, 900 + W, 400 + H))
    canvas = bg.copy()
    d = ImageDraw.Draw(canvas, "RGBA")
    size = (128, 328)
    ox, oy = 180, 16
    mid = size[1] // 2
    # Plate (welcome mat) to the left.
    mat = tiled(Image.open(os.path.join(env, "store-mat-1.png")).convert("RGBA"), (48, 96))
    px, py = ox - 48 - 4, oy + (size[1] - 96) // 2
    rect(canvas, (px + 2, py + 3, px + 49, py + 98), fill=g(C(0, 0, 0, 0.3)))
    canvas.alpha_composite(mat, (px, py))
    d = ImageDraw.Draw(canvas, "RGBA")
    rect(canvas, (px, py, px + 47, py + 95), outline=g(C(0.24, 0.15, 0.08)))
    # Building.
    rect(canvas, (ox + 4, oy + 6, ox + 4 + size[0] - 1, oy + 6 + size[1] - 1), fill=g(C(0, 0, 0, 0.3)))
    roof = tiled(Image.open(os.path.join(env, "roof-1.png")).convert("RGBA"), size)
    canvas.alpha_composite(roof.crop((0, 0) + size), (ox, oy))
    d = ImageDraw.Draw(canvas, "RGBA")
    rect(canvas, (ox, oy + mid, ox + size[0] - 1, oy + size[1] - 1), fill=g(C(0, 0, 0, 0.5)))
    rect(canvas, (ox, oy, ox + size[0] - 1, oy + size[1] - 1), outline=g(C(0.22, 0.12, 0.1)), width=2)
    for dx in (-2, size[0] - 6 + 2):
        r = (ox + dx, oy + mid - 20, ox + dx + 5, oy + mid + 19)
        rect(canvas, r, fill=g(C(0.36, 0.24, 0.14)), outline=g(C(0.24, 0.15, 0.08)))
    sp = os.path.join(env, "store-sign-1.png")
    sign = Image.open(sp if os.path.exists(sp) else os.path.join(HERE, "..", "..", "assets", "misc", "store-sign.png")).convert("RGBA")
    left = ox + (size[0] - 96) // 2
    for top, rows in ((oy + mid - 64, 2), (oy + mid + 14, 2)):
        rect(canvas, (left + 2, top + 3, left + 97, top + 3 + rows * 24 - 1), fill=g(C(0, 0, 0, 0.3)))
        for ry in range(rows):
            for rx in range(4):
                canvas.alpha_composite(sign, (left + rx * 24, top + ry * 24))
        d = ImageDraw.Draw(canvas, "RGBA")
    d = ImageDraw.Draw(canvas)
    d.text((left + 33, oy + mid - 48), "SHOP", fill=g(C(1, 1, 1)))
    d.text((left + 33, oy + mid + 30), "OPEN", fill=C(1.0, 0.22, 0.45))
    canvas.resize((W * 2, H * 2), Image.NEAREST).save(out)


if __name__ == "__main__":
    main(sys.argv[1])
    if len(sys.argv) > 2:      # a before/after pair: python3 shop_mock.py after.png before.png
        main(sys.argv[2], os.path.join(HERE, "orig", "environment"), graded=False)
