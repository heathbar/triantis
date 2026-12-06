"""Before/after showcases on the ground: every enemy look (with the game's
contact shadow after), and the Vault (closed, walking, standing) inside a
stretch of its grate wall with the floor shadow.

python3 showcase.py -> previews/enemies_showcase.png, previews/boss_showcase.png
"""
import glob, os, re
from PIL import Image, ImageDraw
from palette import INK, hex_rgb
import mock

INK_RGB = hex_rgb(INK)


def contact_shadow(canvas, e, ex, ey):
    bbox = e.getbbox() or (0, 0, e.size[0], e.size[1])
    width = max((bbox[2] - bbox[0]) * 0.95, 6.0)
    depth = max(width * 0.3, 3.0)
    cx = ex + (bbox[0] + bbox[2]) / 2 + 2
    cy = ey + bbox[3] - depth * 0.2 + 1
    for i in range(4):
        k = 1 - i * 0.2
        layer = Image.new("RGBA", canvas.size)
        ImageDraw.Draw(layer).ellipse((cx - width / 2 * k, cy - depth / 2 * k, cx + width / 2 * k,
                                       cy + depth / 2 * k), fill=INK_RGB + (28,))
        canvas.alpha_composite(layer)


def enemies(root, photo):
    bg = Image.open(os.path.join(root, "environment", "background-1.png")).convert("RGBA").crop((300, 520, 700, 600))
    looks, seen = [], set()
    for p in sorted(glob.glob(os.path.join(root, "enemies", "*.png"))):
        m = re.match(r"([a-z]+)-(\d+)[a-z]?\.png$", os.path.basename(p))
        if m and (m.group(1), m.group(2)) not in seen:
            seen.add((m.group(1), m.group(2)))
            looks.append(p)
    x = 8
    for p in looks:
        e = Image.open(p).convert("RGBA")
        y = 70 - e.size[1]
        if photo:
            contact_shadow(bg, e, x, y)
        bg.alpha_composite(e, (x, y))
        x += e.size[0] + 6
    return bg


def boss(root, photo):
    bg = Image.open(os.path.join(root, "environment", "background-1.png")).convert("RGBA").crop((900, 300, 1380, 470))
    opts = mock.options(root, "block", 1)
    if photo:
        mock.floor_shadow(bg, 0, 0, 480, 24)
    mock.draw_tiles(bg, opts, 0, 0, 480, 24, outline=not photo)
    for i, (sheet, frame) in enumerate((("vault_closed", 0), ("vault_walk_s", 1), ("vault_stand_e", 0))):
        im = Image.open(os.path.join(root, "boss", sheet + ".png")).convert("RGBA").crop((frame * 128, 0, frame * 128 + 128, 128))
        bg.alpha_composite(im, (20 + i * 150, 36))
    return bg


def pair(make, out, scale):
    a, b = make("orig", False), make("out", True)
    c = Image.new("RGBA", (a.size[0], a.size[1] * 2 + 4), (20, 20, 24, 255))
    c.alpha_composite(a, (0, 0))
    c.alpha_composite(b, (0, a.size[1] + 4))
    c.resize((c.size[0] * scale, c.size[1] * scale), Image.NEAREST).save(out)


if __name__ == "__main__":
    pair(enemies, "previews/enemies_showcase.png", 3)
    pair(boss, "previews/boss_showcase.png", 3)
