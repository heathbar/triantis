"""Mock-up of a Campaign strip in ocean art, drawn the way the game does.

Reads a strip scene (levels/braid/strips/<name>.tscn), lays the floor
(world-aligned tiling of background-1.png), the outer walls (wall-1 art) and blocks
(braid_block.gd rules: variant 1 tiled on the world grid with lettered tiles
mixed per 24px cell + a 1px outline; variants 2/3 laid out as pictures from
the block's top-left), decals (braid_decal.gd: centred on their position) and
a few enemies + a player for contrast. Only for looking at art: the hashes
aren't Godot's, so the per-cell picks differ from the game.

python3 mock.py <art root> <strip> <out.png> [scale]
  art root: a folder holding environment/ and enemies/ (orig/ or out/)
"""
import glob, os, re, sys
from PIL import Image, ImageDraw
from palette import INK, hex_rgb
INK_RGB = hex_rgb(INK)

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
BAND = 360
WALL = 16
OUTLINE = (0x24, 0x21, 0x29, 255)


def options(root, role, variant):
    lettered = sorted(glob.glob(os.path.join(root, "environment", "%s-%d[a-z].png" % (role, variant))))
    if lettered:
        return [Image.open(p).convert("RGBA") for p in lettered]
    plain = os.path.join(root, "environment", "%s-%d.png" % (role, variant))
    return [Image.open(plain).convert("RGBA")] if os.path.exists(plain) else []


def parse(path):
    text = open(path).read()
    nodes = []
    for chunk in re.split(r"\n(?=\[node )", text):
        m = re.match(r'\[node name="([^"]+)"', chunk)
        if not m:
            continue
        node = {"name": m.group(1), "script": None}
        s = re.search(r'script = ExtResource\("([^"]+)"\)', chunk)
        if s:
            node["script"] = s.group(1)
        for key in ("position", "size"):
            v = re.search(r"\n%s = Vector2\(([-\d.]+), ([-\d.]+)\)" % key, chunk)
            if v:
                node[key] = (float(v.group(1)), float(v.group(2)))
        for key in ("variant", "length"):
            v = re.search(r"\n%s = ([\d.]+)" % key, chunk)
            if v:
                node[key] = float(v.group(1))
        v = re.search(r'\nstyle = "(\w+)"', chunk)
        if v:
            node["style"] = v.group(1)
        v = re.search(r"\nflip_h = true", chunk)
        node["flip_h"] = bool(v)
        nodes.append(node)
    ids = dict(re.findall(r'path="res://scripts/braid/(\w+)\.gd" id="([^"]+)"', text))
    kinds = {v: k for k, v in ids.items()}
    for n in nodes:
        n["kind"] = kinds.get(n["script"], "")
    return nodes


FLOOR_SHADOW = [((1, 1), 0.16), ((2, 3), 0.14), ((4, 5), 0.11), ((6, 8), 0.07)]


def floor_shadow(canvas, x, y, w, h):
    """braid_block.gd's floor shadow (photo-real acts): the block's rect at
    each offset, see-through INK."""
    layer = Image.new("RGBA", canvas.size)
    for (dx, dy), a in FLOOR_SHADOW:
        over = Image.new("RGBA", canvas.size)
        ImageDraw.Draw(over).rectangle((x + dx, y + dy, x + dx + w - 1, y + dy + h - 1), fill=INK_RGB + (int(a * 255),))
        layer.alpha_composite(over)
    canvas.alpha_composite(layer)


def draw_tiles(canvas, opts, x, y, w, h, outline=False):
    tile = 24
    for cy in range(y // tile, -(-(y + h) // tile)):
        for cx in range(x // tile, -(-(x + w) // tile)):
            t = opts[hash((cx, cy, 7)) % len(opts)]
            x0, y0 = max(cx * tile, x), max(cy * tile, y)
            x1, y1 = min((cx + 1) * tile, x + w), min((cy + 1) * tile, y + h)
            if x1 <= x0 or y1 <= y0:
                continue
            canvas.alpha_composite(t.crop((x0 - cx * tile, y0 - cy * tile, x1 - cx * tile, y1 - cy * tile)), (x0, y0))
    if outline:
        ImageDraw.Draw(canvas).rectangle((x, y, x + w - 1, y + h - 1), outline=OUTLINE)


def draw_walls(canvas, opts, x, y, w, h):
    """braid_block._draw_wall_tiles for a horizontal lane wall: 64x16 art in
    rows from the top edge, columns on the world grid, one pick per tile."""
    aw, ah = opts[0].size
    for row in range(-(-h // ah)):
        for col in range(x // aw, -(-(x + w) // aw)):
            t = opts[hash((col, row, y)) % len(opts)]
            x0, x1 = max(col * aw, x), min((col + 1) * aw, x + w)
            th = min(ah, h - row * ah)
            canvas.alpha_composite(t.crop((x0 - col * aw, 0, x1 - col * aw, th)), (x0, y + row * ah))


def draw_pictures(canvas, opts, x, y, w, h):
    cw = max(o.size[0] for o in opts)
    ch = max(o.size[1] for o in opts)
    layer = Image.new("RGBA", (w, h))
    for cy in range(-(-h // ch)):
        for cx in range(-(-w // cw)):
            t = opts[hash((x, y, cx, cy)) % len(opts)]
            ax = cx * cw + (cw - t.size[0]) // 2
            ay = cy * ch + (ch - t.size[1]) // 2
            layer.alpha_composite(t, (ax, ay))
    canvas.alpha_composite(layer, (x, y))


def render(root, strip, out, scale=2, enemies=True, crop=None, photo=True):
    """photo=False draws the game's non-photo look: 1px outlines, no floor shadows."""
    nodes = parse(os.path.join(PROJECT, "levels", "braid", "strips", strip + ".tscn"))
    length = int(next((n["length"] for n in nodes if "length" in n), 1280))
    bg = Image.open(os.path.join(root, "environment", "background-1.png")).convert("RGBA")
    canvas = Image.new("RGBA", (length, BAND))
    for x in range(0, length, bg.size[0]):
        canvas.alpha_composite(bg.crop((0, 0, min(bg.size[0], length - x), BAND)), (x, 0))
    # Decals sit on the floor, under everything else.
    for n in nodes:
        if n["kind"] != "braid_decal":
            continue
        opts = options(root, "decal", int(n.get("variant", 1)))
        if not opts:
            continue
        px, py = n.get("position", (0, 0))
        t = opts[hash((px, py)) % len(opts)]
        if n["flip_h"]:
            t = t.transpose(Image.FLIP_LEFT_RIGHT)
        canvas.alpha_composite(t, (int(px) - t.size[0] // 2, int(py) - t.size[1] // 2))
    block1 = options(root, "block", 1)
    if photo:
        floor_shadow(canvas, 0, 0, length, WALL)
    for n in nodes:
        if photo and n["kind"] == "braid_block" and int(n.get("variant", 1)) == 1:
            x, y = (int(v) for v in n.get("position", (0, 0)))
            w, h = (int(v) for v in n.get("size", (64, 64)))
            floor_shadow(canvas, x, y, w, h)
    walls = options(root, "wall", 1)
    for wy in (0, BAND - WALL):
        if walls:
            draw_walls(canvas, walls, 0, wy, length, WALL)
        else:
            draw_tiles(canvas, block1, 0, wy, length, WALL, outline=not photo)
    for n in nodes:
        if n["kind"] != "braid_block":
            continue
        x, y = (int(v) for v in n.get("position", (0, 0)))
        w, h = (int(v) for v in n.get("size", (64, 64)))
        variant = int(n.get("variant", 1))
        opts = options(root, "block", variant) or block1
        if variant == 1:
            draw_tiles(canvas, opts, x, y, w, h, outline=not photo)
        else:
            draw_pictures(canvas, opts, x, y, w, h)
    if enemies:
        # One look per kind and variation (ocean: some are single images, some
        # animated: grunt-1a.png), skipping projectiles and effects.
        looks, seen = [], set()
        for p in sorted(glob.glob(os.path.join(root, "enemies", "*.png"))):
            m = re.match(r"([a-z]+)-(\d+)[a-z]?\.png$", os.path.basename(p))
            if m and (m.group(1), m.group(2)) not in seen:
                seen.add((m.group(1), m.group(2)))
                looks.append(p)
        spots = [(90 + i * 97 % (length - 140), 60 + (i * 131) % 240) for i in range(len(looks))]
        for p, (ex, ey) in zip(looks, spots):
            e = Image.open(p).convert("RGBA")
            # ActTheme.ContactShadow: stacked ellipses at the feet, down-right.
            bbox = e.getbbox() or (0, 0, e.size[0], e.size[1])
            width = max((bbox[2] - bbox[0]) * 0.95, 6.0)
            depth = max(width * 0.3, 3.0)
            cx = ex + (bbox[0] + bbox[2]) / 2 + 2
            cy = ey + bbox[3] - depth * 0.2 + 1
            sh = Image.new("RGBA", canvas.size)
            for i in range(4 if photo else 0):
                k = 1 - i * 0.2
                layer = Image.new("RGBA", canvas.size)
                ImageDraw.Draw(layer).ellipse((cx - width / 2 * k, cy - depth / 2 * k, cx + width / 2 * k,
                                               cy + depth / 2 * k), fill=INK_RGB + (28,))
                sh.alpha_composite(layer)
            canvas.alpha_composite(sh)
            canvas.alpha_composite(e, (ex, ey))
        player = Image.open(os.path.join(PROJECT, "assets", "player", "girl.png")).convert("RGBA")
        canvas.alpha_composite(player.crop((0, 0, min(player.size[0], 32), min(player.size[1], 32))), (150, 170))
    if crop:
        canvas = canvas.crop(crop)
    canvas = canvas.resize((canvas.size[0] * scale, canvas.size[1] * scale), Image.NEAREST)
    canvas.save(out)


if __name__ == "__main__":
    render(sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 2)
