"""Draws Siege's defenses (scripts/siege/siege_defense.gd) into assets/siege/.

    python3 pixel-art/siege/defenses.py [name ...] [--sheet out.png]

Each is a scene in defense_walls.py, defense_towers.py, defense_posts.py or
defense_ground.py; defense_common.py says how the sheets are laid out. --sheet also draws the
named ones (or all) on a build plate, enlarged, to look at. Needs numpy,
Pillow and scipy.
"""
import sys
from multiprocessing import Pool

from PIL import Image

import defense_common as common
import defense_walls  # noqa: F401
import defense_towers  # noqa: F401
import defense_posts  # noqa: F401
import defense_ground  # noqa: F401


def _one(job):
    return job, common.frame(*job)


def contact(names, path, zoom=4, most=8):
    plates = [Image.open(common.os.path.join(common.OUT, f"build-plate-level-{level}.png")).convert("RGBA")
              for level in (1, 2, 3)]
    cells = []
    for i, name in enumerate(names):
        plate = plates[i % 3]
        it = common.PROPS[name]
        sheet = Image.open(common.os.path.join(common.OUT, name.replace("_", "-") + ".png")).convert("RGBA")
        w, h = sheet.width // it.frames, sheet.height // 2
        step = max(it.frames // most, 1)
        for k in range(0, it.frames, step):
            cell = Image.new("RGBA", (max(w, 40) + 4, max(h, 44) + 4), (104, 104, 98, 255))
            mid = (cell.width // 2, cell.height - 2 - common.BELOW)
            size = plate.width
            corner = (mid[0] - size // 2, mid[1] - size // 2)
            cell.alpha_composite(plate.crop((0, 0, size, size)), corner)
            shade = sheet.crop((k * w, h, (k + 1) * w, 2 * h))
            ink = Image.new("RGBA", shade.size, (14, 15, 24, 255))
            ink.putalpha(shade.getchannel("A"))
            at = (mid[0] - w // 2, mid[1] - (h - common.BELOW))
            cell.alpha_composite(ink, at)
            cell.alpha_composite(plate.crop((0, size, size, size * 2)), corner)
            cell.alpha_composite(sheet.crop((k * w, 0, (k + 1) * w, h)), at)
            cells.append(cell)
    wide = 1900 // zoom
    x = y = tall = 0
    spots = []
    for c in cells:
        if x + c.width > wide:
            x, y, tall = 0, y + tall + 2, 0
        spots.append((x, y))
        x += c.width + 2
        tall = max(tall, c.height)
    out = Image.new("RGBA", (wide, y + tall), (30, 30, 34, 255))
    for c, at in zip(cells, spots):
        out.paste(c, at)
    out.resize((out.width * zoom, out.height * zoom), Image.NEAREST).save(path)


def main(args):
    sheet = None
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet = args[i + 1]
        del args[i:i + 2]
    names = args or list(common.PROPS)
    jobs = [(name, k) for name in names for k in range(common.PROPS[name].frames)]
    with Pool() as pool:
        done = dict(pool.imap_unordered(_one, jobs))
    for name in names:
        common.save(name, [done[(name, k)] for k in range(common.PROPS[name].frames)])
    if sheet:
        contact(names, sheet)


if __name__ == "__main__":
    main(sys.argv[1:])
