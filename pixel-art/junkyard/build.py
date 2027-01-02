"""The order matters: later steps work from earlier ones' pictures.

python3 build.py [--no-ground] [--install]
"""
import os, sys
from PIL import Image, ImageDraw

import harmonize, ground, bricks_hd, walls_hd, props_hd, props2_hd, decals_hd, misc_hd, fences_hd, boss_hd, tide_hd, grenadier_hd, garage_hd, acid_hd, tufts_hd, cast_shadows
from palette import RAMPS, PALETTE, hex_rgb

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
        f.write("GIMP Palette\nName: Junkyard 32\nColumns: 8\n#\n")
        for name, ramp in RAMPS.items():
            for i, c in enumerate(ramp):
                r, g, b = hex_rgb(c)
                f.write("%3d %3d %3d\t%s %d\n" % (r, g, b, name, i + 1))


if __name__ == "__main__":
    install = "--install" in sys.argv
    sys.argv = [a for a in sys.argv if a != "--install"]
    harmonize.main()
    if "--no-ground" not in sys.argv:
        ground.main()
    bricks_hd.main()
    walls_hd.main()
    misc_hd.main()
    fences_hd.main()
    boss_hd.main()
    for make in props_hd.PROPS.values():
        make()
    props2_hd.main()
    decals_hd.preview([decals_hd.decal_weeds(), decals_hd.decal_flowers(), decals_hd.decal_oil(),
                       decals_hd.decal_scrap(), decals_hd.decal_dry_grass()])
    tide_hd.build()
    grenadier_hd.build()
    garage_hd.build()
    acid_hd.build()  # After tide_hd: same colours.
    tufts_hd.main()
    cast_shadows.main()  # Last: works from the finished pictures.
    palette_files()
    if install:
        sys.argv.append("--install")
        import glob, shutil
        for src in sorted(glob.glob(os.path.join(harmonize.OUT, "**", "*.png"), recursive=True)):
            rel = os.path.relpath(src, harmonize.OUT)
            shutil.copyfile(src, os.path.join(harmonize.ASSETS, rel))
        print("installed into", harmonize.ASSETS)
