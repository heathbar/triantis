"""Adds the meadow's colour decals (flower patches, variant 6; coloured rocks,
variant 7) to the Campaign's strips and junctions, on top of the decals
already there (asked 2026-12-04: "add more color with flower and rock
decals"). Based on the junkyard's scatter_decals.py.

Never moves or removes a node: it only appends new decal nodes, on open
floor clear of blocks, the outer walls and every decal already placed. A
piece that already has a variant 6 or 7 decal is left alone, so running it
again does nothing. Only the meadow has art for variants 6 and 7; other acts
draw nothing at those nodes.

python3 scatter_colour.py          -> lists what it would add
python3 scatter_colour.py --write  -> writes them into the .tscn files
"""
import glob, os, random, re, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
ART = os.path.join(HERE, "out", "environment")
SCRIPT = "res://scripts/braid/braid_decal.gd"
BAND, WALL = 360, 16
VARIANTS = {6: 2, 7: 1}     # variant -> weight: flowers twice as often as rocks
AREA_PER_DECAL = 40000      # px of floor per new decal
SPACING = 44                # px between decal centres, at least (old ones too)


def blocks(text):
    out = []
    for chunk in re.split(r"\n(?=\[node )", text):
        if "StaticBody2D" not in chunk or ("braid_block" not in chunk and '"2_block"' not in chunk):
            continue
        pos = re.search(r"\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)", chunk)
        size = re.search(r"\nsize = Vector2\(([-\d.]+), ([-\d.]+)\)", chunk)
        x, y = (float(v) for v in pos.groups()) if pos else (0.0, 0.0)
        w, h = (float(v) for v in size.groups()) if size else (64.0, 64.0)
        out.append((x, y, x + w, y + h))
    return out


def decals(text, script_id):
    out = []
    for chunk in re.split(r"\n(?=\[node )", text):
        if 'ExtResource("%s")' % script_id not in chunk:
            continue
        pos = re.search(r"\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)", chunk)
        var = re.search(r"\nvariant = (\d+)", chunk)
        out.append((float(pos.group(1)), float(pos.group(2)), int(var.group(1)) if var else 1))
    return out


def overlaps(r, rects, grow=0):
    return any(r[0] < b[2] + grow and r[2] > b[0] - grow and r[1] < b[3] + grow and r[3] > b[1] - grow for b in rects)


def sizes():
    out = {}
    for v in VARIANTS:
        ims = [Image.open(p) for p in glob.glob(os.path.join(ART, "decal-%d[a-z].png" % v))]
        out[v] = (max(i.size[0] for i in ims), max(i.size[1] for i in ims))
    return out


def scatter(path, rng, size):
    text = open(path).read()
    m = re.search(r'\[ext_resource type="Script" path="%s" id="([^"]+)"\]' % re.escape(SCRIPT), text)
    if not m:
        return None
    script_id = m.group(1)
    old = decals(text, script_id)
    if any(v in VARIANTS for _, _, v in old):
        return None
    junction = "braid_junction.gd" in text
    lm = re.search(r"\nlength = ([\d.]+)", text)
    length = float(lm.group(1)) if lm else 1280.0
    height = BAND * (2 if junction else 1)
    walls = blocks(text) + [(0, 0, length, WALL), (0, height - WALL, length, height)]
    count = round(length * (height - 2 * WALL) / AREA_PER_DECAL)
    pool = [v for v, wt in VARIANTS.items() for _ in range(wt)]
    taken = [(x, y) for x, y, _ in old]
    placed = []
    tries = 0
    while len(placed) < count and tries < 5000:
        tries += 1
        v = rng.choice(pool)
        w, h = size[v]
        x = round(rng.uniform(w / 2 + 2, length - w / 2 - 2))
        y = round(rng.uniform(WALL + h / 2 + 2, height - WALL - h / 2 - 2))
        r = (x - w / 2, y - h / 2, x + w / 2, y + h / 2)
        if overlaps(r, walls, 2):
            continue
        if any((x - px) ** 2 + (y - py) ** 2 < SPACING ** 2 for px, py in taken):
            continue
        taken.append((x, y))
        placed.append((x, y, v, rng.random() < 0.5))
    return script_id, placed


def write(path, script_id, placed):
    text = open(path).read().rstrip("\n") + "\n"
    names = set(re.findall(r'\[node name="Decal(\d+)"', text))
    n = max((int(k) for k in names), default=0)
    for x, y, v, flip in sorted(placed, key=lambda p: (p[0], p[1])):
        n += 1
        text += '\n[node name="Decal%d" type="Node2D" parent="."]\n' % n
        text += "position = Vector2(%d, %d)\n" % (x, y)
        text += 'script = ExtResource("%s")\n' % script_id
        text += "variant = %d\n" % v
        if flip:
            text += "flip_h = true\n"
    open(path, "w").write(text)


def main():
    size = sizes()
    files = sorted(glob.glob(os.path.join(PROJECT, "levels", "braid", "strips", "*.tscn")) +
                   glob.glob(os.path.join(PROJECT, "levels", "braid", "junctions", "*.tscn")))
    total = 0
    for path in files:
        name = os.path.splitext(os.path.basename(path))[0]
        result = scatter(path, random.Random("colour-" + name), size)
        if result is None:
            print("%-14s skipped (no decals yet, or colour decals already)" % name)
            continue
        script_id, placed = result
        total += len(placed)
        print("%-14s +%d (%d flowers, %d rocks)" % (name, len(placed), sum(p[2] == 6 for p in placed),
                                                     sum(p[2] == 7 for p in placed)))
        if "--write" in sys.argv:
            write(path, script_id, placed)
    print("total +%d" % total)


if __name__ == "__main__":
    main()
