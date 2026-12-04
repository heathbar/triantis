"""Scatters floor decals (scripts/braid/braid_decal.gd) into the Campaign's
strips and junctions, as a starting point to move round by hand.

Only touches pieces with no decals yet, so it never undoes hand placement:
run it again after adding new strips. Decals go on open floor (clear of
blocks, the outer walls and each other); plants prefer the foot of a wall.
Pieces are shared by every act, but only acts with decal art draw them.

python3 scatter_decals.py          -> lists what it would add
python3 scatter_decals.py --write  -> writes them into the .tscn files
"""
import glob, os, random, re, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
ART = os.path.join(HERE, "out", "environment")
SCRIPT = "res://scripts/braid/braid_decal.gd"
BAND, WALL = 360, 16
# variant -> (weight, is a plant)
VARIANTS = {1: (3, True), 2: (2, True), 3: (2, False), 4: (2, False), 5: (2, True)}
AREA_PER_DECAL = 50000  # px of floor per decal
SPACING = 56            # px between decal centres, at least


def blocks(text):
    out = []
    for chunk in re.split(r"\n(?=\[node )", text):
        if 'ExtResource("2_block")' not in chunk and "braid_block" not in chunk:
            continue
        if "StaticBody2D" not in chunk:
            continue
        pos = re.search(r"\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)", chunk)
        size = re.search(r"\nsize = Vector2\(([-\d.]+), ([-\d.]+)\)", chunk)
        x, y = (float(v) for v in pos.groups()) if pos else (0.0, 0.0)
        w, h = (float(v) for v in size.groups()) if size else (64.0, 64.0)
        out.append((x, y, x + w, y + h))
    return out


def overlaps(r, rects, grow=0):
    return any(r[0] < b[2] + grow and r[2] > b[0] - grow and r[1] < b[3] + grow and r[3] > b[1] - grow for b in rects)


def scatter(path, rng):
    text = open(path).read()
    if SCRIPT in text:
        return None
    junction = "braid_junction.gd" in text
    m = re.search(r"\nlength = ([\d.]+)", text)
    length = float(m.group(1)) if m else 1280.0
    height = BAND * (2 if junction else 1)
    walls = blocks(text) + [(0, 0, length, WALL), (0, height - WALL, length, height)]
    count = round(length * (height - 2 * WALL) / AREA_PER_DECAL)
    sizes = {v: Image.open(os.path.join(ART, "decal-%d.png" % v)).size for v in VARIANTS}
    pool = [v for v, (w, _) in VARIANTS.items() for _ in range(w)]
    placed = []
    tries = 0
    while len(placed) < count and tries < 4000:
        tries += 1
        v = rng.choice(pool)
        w, h = sizes[v]
        x = rng.uniform(w / 2 + 2, length - w / 2 - 2)
        y = rng.uniform(WALL + h / 2 + 2, height - WALL - h / 2 - 2)
        x, y = round(x), round(y)
        r = (x - w / 2, y - h / 2, x + w / 2, y + h / 2)
        if overlaps(r, walls, 2):
            continue
        if any((x - px) ** 2 + (y - py) ** 2 < SPACING ** 2 for px, py, _, _ in placed):
            continue
        # Plants like the foot of a wall: most of them must be close to one.
        if VARIANTS[v][1] and rng.random() < 0.6 and not overlaps(r, walls, 14):
            continue
        placed.append((x, y, v, rng.random() < 0.5))
    return placed


def write(path, placed):
    text = open(path).read().rstrip("\n") + "\n"
    ext = '[ext_resource type="Script" path="%s" id="9_decal"]\n' % SCRIPT
    last_ext = list(re.finditer(r"^\[ext_resource .*\]\n", text, re.M))[-1]
    text = text[:last_ext.end()] + ext + text[last_ext.end():]
    for i, (x, y, v, flip) in enumerate(sorted(placed, key=lambda p: (p[0], p[1])), 1):
        text += '\n[node name="Decal%d" type="Node2D" parent="."]\n' % i
        text += "position = Vector2(%d, %d)\n" % (x, y)
        text += 'script = ExtResource("9_decal")\n'
        if v != 1:
            text += "variant = %d\n" % v
        if flip:
            text += "flip_h = true\n"
    open(path, "w").write(text)


def main():
    files = sorted(glob.glob(os.path.join(PROJECT, "levels", "braid", "strips", "*.tscn")) +
                   glob.glob(os.path.join(PROJECT, "levels", "braid", "junctions", "*.tscn")))
    for path in files:
        name = os.path.splitext(os.path.basename(path))[0]
        placed = scatter(path, random.Random(name))
        if placed is None:
            print("%-14s has decals already, left alone" % name)
            continue
        print("%-14s %d decals" % (name, len(placed)))
        if "--write" in sys.argv:
            write(path, placed)


if __name__ == "__main__":
    main()
