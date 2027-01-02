"""The order matters: later steps work from earlier ones' pictures. Always
builds from orig/, never from assets/, so it can run again without grading
twice. The pictures in tuned/ were finished by hand and are copied over
out/ as they are: change them there.

python3 build.py [--no-ground] [--install]
"""
import glob, os, shutil, sys
from PIL import Image, ImageDraw

import harmonize, grass_tufts, ground, bricks_hd, walls_hd, misc_hd, tufts_hd, props_hd, decals_hd, tide_hd
import grenadier_hd, mole_hd, cast_shadows
from palette import RAMPS, PALETTE, PALETTE_NAME, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
TUNED = os.path.join(HERE, "tuned")


def copy_art(src_root, dst_root):
    for src in sorted(glob.glob(os.path.join(src_root, "**", "*.png"), recursive=True)):
        dst = os.path.join(dst_root, os.path.relpath(src, src_root))
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)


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
    harmonize.main()
    grass_tufts.main()  # After harmonize: on its graded pictures.
    if "--no-ground" not in sys.argv:
        sys.argv = [a for a in sys.argv if a not in ("--install", "--no-ground")]
        ground.main()
    bricks_hd.main()
    walls_hd.main()
    misc_hd.main()
    tufts_hd.main()
    props_hd.main()
    decals_hd.main()
    tide_hd.build()  # After ground.py: the ash is the ground burnt.
    grenadier_hd.build()
    mole_hd.build()
    copy_art(TUNED, harmonize.OUT)
    cast_shadows.main()  # After everything it casts a shadow of.
    palette_files()
    if install:
        copy_art(harmonize.OUT, harmonize.ASSETS)
        print("installed into", harmonize.ASSETS)
