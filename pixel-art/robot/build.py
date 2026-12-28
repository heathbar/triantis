"""Rebuilds every robot art file from source, in order:

  grade.py      the act's colour grade every file goes through (full colour)
  harmonize.py  grades the original art (orig/) into the act's look, with
                the photo-real passes (upgrade.py) for the user's upright
                props, enemies, and the lock and keypad of the Vault's wall
  vault_hd.py   fits the Vault's sheets into the act, and works out their
                shadows (boss/vault_*.png)
  ground.py     draws the photo-real concrete floor (background-1.png, ~50 s)
  bricks_hd.py  draws the machine housings, from above and in front
                (block-1a..f, block-front-1), and lane walls (wall-1a..e)
  misc_hd.py    draws the lane door, shop roof, mat, sign board
  fences_hd.py  renders the fences between lanes (fence-1, fence-side-1)
  cases_hd.py   turns the user's machines that lie on the floor into solid
                cases (block-2a..c)
  props_hd.py   renders the new props (block-2d..e, block-3d..e) with pixr.py
  tufts_hd.py   draws the grit and loose parts along the walls' foot (tuft-1)
  cast_shadows.py  works out the shadow every block picture casts
  decals_hd.py  draws the floor decals (decal-1..5)
  tide_hd.py    draws the tide's art (scripts/braid/tide_looks/)
  palette files palette.png (1px per colour), palette_swatch.png (labelled),
                palette.gpl (GIMP/Aseprite/Krita palette)

Always builds from orig/ (the art as it was before this pass), never from
assets/, so it can run again without grading twice.

python3 build.py            -> out/, palette files (--no-ground skips the ground)
python3 build.py --install  -> also copies out/ into assets/robot/
"""
import glob, os, shutil, sys
from PIL import Image, ImageDraw

import harmonize, vault_hd, ground, bricks_hd, misc_hd, fences_hd, cases_hd, props_hd, tufts_hd, cast_shadows, decals_hd, tide_hd, grenadier_hd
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
    harmonize.main()
    vault_hd.main()
    if "--no-ground" not in sys.argv:
        sys.argv = [a for a in sys.argv if a not in ("--install", "--no-ground")]
        ground.main()
    bricks_hd.main()
    misc_hd.main()
    fences_hd.main()
    cases_hd.main()
    props_hd.main()
    tufts_hd.main()
    cast_shadows.main()
    decals_hd.main()
    tide_hd.build()
    grenadier_hd.build()  # the Grenadier (drawn from scratch, not in orig/)
    palette_files()
    if install:
        for src in sorted(glob.glob(os.path.join(harmonize.OUT, "**", "*.png"), recursive=True)):
            rel = os.path.relpath(src, harmonize.OUT)
            dst = os.path.join(harmonize.ASSETS, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
        print("installed into", harmonize.ASSETS)
