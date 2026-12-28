"""Rebuilds every junkyard art file from source, in order:

  grade.py      the act's colour grade every file goes through (full colour)
  harmonize.py  grades the original art (orig/) into the act's look
  ground.py     draws the photo-real ground (background-1.png, ~1 min)
  bricks_hd.py  draws the wall bricks (block-1a..f)
  walls_hd.py   draws the lane walls' corrugated sheets (wall-1a..g) and
                their sunlit cut edges (wall-edge-1a..g)
  misc_hd.py    draws the lane door, shop roof, mat and sign board
  fences_hd.py  renders the fences between lanes (fence-1, fence-side-1)
  upgrade.py    the photo-real passes harmonize.py gives the hand-made props
                and the enemies (the code is ../upgrade_common.py)
  boss_hd.py    rebuilds the Crusher photo-real (a lit height field)
  props_hd.py   renders the new props (block-2c, 2e, 2g, 3e..g) with pixr.py
  props2_hd.py  renders more props (block-2a, 2b, 3d, 3h), scaled to fill
  tufts_hd.py   draws the weeds and rubble along the walls' foot (tuft-1)
  cast_shadows.py  works out the shadow every block picture and lane wall
                casts on the ground, and the Crusher's things
  decals_hd.py  draws the floor decals (decal-1..5)
  tide_hd.py    draws the tide's art (scripts/braid/tide_looks/)
  garage_hd.py  renders the Crusher's garage and propane tanks with pixr.py
  acid_hd.py    draws the Crusher's acid pools and their stains
  palette files palette.png (1px per colour), palette_swatch.png (labelled),
                palette.gpl (GIMP/Aseprite/Krita palette)

python3 build.py            -> out/, palette files (--no-ground skips the ground)
python3 build.py --install  -> also copies out/ into assets/junkyard/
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
    grenadier_hd.build()  # the Grenadier (drawn from scratch, not in orig/)
    garage_hd.build()     # the Crusher's garage and tanks (installed with the rest)
    acid_hd.build()       # the Crusher's acid trail (after tide_hd: same colours)
    tufts_hd.main()
    cast_shadows.main()   # last: works from the finished pictures
    palette_files()
    if install:
        sys.argv.append("--install")
        import glob, shutil
        for src in sorted(glob.glob(os.path.join(harmonize.OUT, "**", "*.png"), recursive=True)):
            rel = os.path.relpath(src, harmonize.OUT)
            shutil.copyfile(src, os.path.join(harmonize.ASSETS, rel))
        print("installed into", harmonize.ASSETS)
