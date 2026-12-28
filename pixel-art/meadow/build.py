"""Rebuilds every meadow art file from source, in order:

  grade.py      the act's colour grade every file goes through (full colour)
  harmonize.py  grades the original art (orig/) into the act's look, with
                the photo-real passes (upgrade.py) for the user's props
                and enemies
  grass_tufts.py  grows grass round the foot of the dead trees and the
                sandstone
  ground.py     draws the photo-real ground (background-1.png, ~50 s)
  bricks_hd.py  draws the wall stones (block-1a..f)
  walls_hd.py   draws the lane walls' hedgerow (wall-1a..e)
  misc_hd.py    draws the lane door, shop roof, doormat, sign board and
                the fence, across and up and down (fence-1, fence-side-1,
                fence-bed-1)
  tufts_hd.py   draws the grass tufts the game grows along walls (tuft-1)
  props_hd.py   renders the new props (block-2f..g, block-3c..d) with pixr.py
  decals_hd.py  draws the floor decals (decal-1..5)
  tide_hd.py    draws the tide's wildfire: flames, smoke, embers, burnt ground
  grenadier_hd.py, mole_hd.py  the Grenadier squirrel and the Great Mole boss
  tuned/        pictures finished by hand after all that, copied over out/ as
                they are: the boulders (block-2b), the golden sunflowers
                (block-2d) and the woodpile (block-2g). Change them there.
  cast_shadows.py  the shadows of the props, the fence and the hedges
                (block-shadow-2a..g, block-shadow-3a..d, fence-shadow-1,
                fence-side-shadow-1, wall-shadow-1): made from the finished pictures, so it's last
  palette files palette.png (1px per colour), palette_swatch.png (labelled),
                palette.gpl (GIMP/Aseprite/Krita palette)

Always builds from orig/ (the art as it was before this pass), never from
assets/, so it can run again without grading twice.

python3 build.py            -> out/, palette files (--no-ground skips the ground)
python3 build.py --install  -> also copies out/ into assets/meadow/
"""
import glob, os, shutil, sys
from PIL import Image, ImageDraw

import harmonize, grass_tufts, ground, bricks_hd, walls_hd, misc_hd, tufts_hd, props_hd, decals_hd, tide_hd
import grenadier_hd, mole_hd, cast_shadows
from palette import RAMPS, PALETTE, PALETTE_NAME, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
TUNED = os.path.join(HERE, "tuned")


def copy_art(src_root, dst_root):
    """Copies every picture under src_root to the same place under dst_root."""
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
    grass_tufts.main()  # after harmonize: on its graded pictures
    if "--no-ground" not in sys.argv:
        sys.argv = [a for a in sys.argv if a not in ("--install", "--no-ground")]
        ground.main()
    bricks_hd.main()
    walls_hd.main()
    misc_hd.main()
    tufts_hd.main()
    props_hd.main()
    decals_hd.main()
    tide_hd.build()  # after ground.py: the ash is the ground burnt
    grenadier_hd.build()  # the Grenadier (drawn from scratch, not in orig/)
    mole_hd.build()  # the Great Mole boss (drawn from scratch)
    copy_art(TUNED, harmonize.OUT)
    cast_shadows.main()  # after everything it casts a shadow of
    palette_files()
    if install:
        copy_art(harmonize.OUT, harmonize.ASSETS)
        print("installed into", harmonize.ASSETS)
