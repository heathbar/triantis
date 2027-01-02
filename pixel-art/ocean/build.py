"""The order matters: later steps work from earlier ones' pictures, and
cast_shadows.py comes last. Always builds from orig/, never from assets/,
so it can run again without grading twice.

python3 build.py [--no-ground] [--install]
"""
import glob, os, shutil, sys
from PIL import Image, ImageDraw

import brute_frames, harmonize, seagrass, ground, bricks_hd, walls_hd, tufts_hd, misc_hd, fences_hd, props_hd
import props2_hd, decals_hd, tide_hd, grenadier_hd, shark_hd, cast_shadows
from palette import RAMPS, PALETTE, PALETTE_NAME, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))


def palette_files():
    strip = Image.new("RGB", (len(PALETTE), 1))
    for i, c in enumerate(PALETTE):
        strip.putpixel((i, 0), hex_rgb(c))
    strip.save(os.path.join(HERE, "palette.png"))
    cell, label = 40, 70
    w = label + cell * max(len(r) for r in RAMPS.values())
    sw = Image.new("RGB", (w, cell * len(RAMPS)), (40, 34, 36))
    d = ImageDraw.Draw(sw)
    for row, (name, ramp) in enumerate(RAMPS.items()):
        d.text((6, row * cell + 14), name, fill=(230, 225, 210))
        for i, c in enumerate(ramp):
            x = label + i * cell
            d.rectangle((x, row * cell, x + cell - 2, row * cell + cell - 2), fill=hex_rgb(c))
    sw.save(os.path.join(HERE, "palette_swatch.png"))
    with open(os.path.join(HERE, "palette.gpl"), "w") as f:
        f.write("GIMP Palette\nName: %s\nColumns: 8\n#\n" % PALETTE_NAME)
        for name, ramp in RAMPS.items():
            for i, c in enumerate(ramp):
                r, g, b = hex_rgb(c)
                f.write("%3d %3d %3d\t%s %d\n" % (r, g, b, name, i + 1))


if __name__ == "__main__":
    install = "--install" in sys.argv
    brute_frames.build()
    harmonize.main()
    seagrass.main()
    if "--no-ground" not in sys.argv:
        sys.argv = [a for a in sys.argv if a not in ("--install", "--no-ground")]
        ground.main()
    bricks_hd.main()
    walls_hd.main()
    tufts_hd.main()
    misc_hd.main()
    fences_hd.main()
    props_hd.main()
    props2_hd.main()
    decals_hd.main()
    tide_hd.build()
    grenadier_hd.build()
    shark_hd.build()
    cast_shadows.main()
    palette_files()
    if install:
        for src in sorted(glob.glob(os.path.join(harmonize.OUT, "**", "*.png"), recursive=True)):
            rel = os.path.relpath(src, harmonize.OUT)
            dst = os.path.join(harmonize.ASSETS, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
        print("installed into", harmonize.ASSETS)
