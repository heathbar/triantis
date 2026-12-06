# Ocean photo-real art pass (act 2)

Done 2026-12-04. This pass gave the ocean act (act 2) the same photo-real
treatment as the junkyard and the meadow
([`junkyard-art-pass.md`](junkyard-art-pass.md),
[`meadow-art-pass.md`](meadow-art-pass.md)), following the brief in
[`pixel-art/PHOTO_REAL_PASS.md`](../pixel-art/PHOTO_REAL_PASS.md). It covers:
- every texture in `assets/ocean/`
- the Lighthouse's code-drawn colours and a new ground shadow for it
- a fix for smeared wall tiles in every act (found during this pass)

The user approved the palette, ground and strip mocks at the brief's
checkpoint ("Proceed with the rest") and reported the smeared walls. The
other look choices were Claude's (listed under "Unconfirmed calls"). None of
it has been playtested.

## How it came about

1. **"Use pixel-art/PHOTO_REAL_PASS.md and apply it to the second act
   (ocean)."** Claude built the palette, grade and ground, graded the
   rest of the original art for a strip mock, and stopped at the checkpoint.
2. **"Proceed with the rest."** Walls, shop pieces, decals, props,
   enemies, the Lighthouse, game code and checks.
3. **"Have a look at these smeared textures in a vertical section (seed
   1613995432)."** A renderer problem in `braid_block.gd`, fixed for every
   act (see "The smeared walls").

## Rebuilding the art

All art source lives in [`pixel-art/ocean/`](../pixel-art/ocean/). It needs
Python 3 with numpy, scipy and Pillow, and has a `.gdignore`.

```bash
cd pixel-art/ocean
python3 build.py --install             # everything, ~1.5 min; copies out/ into assets/ocean/
python3 build.py --install --no-ground # skip the slow ground render (~70 s)
```

`orig/` holds the act's art from before this pass (environment, enemies,
boss; PNGs only). The build always starts from it. Previews land in
`previews/`.

Generic modules are copies of the meadow's (`grade.py`, `pixr.py`,
`upgrade.py`, `harmonize.py`, `build.py`, `mock.py`, `shop_mock.py`,
`sheet.py`, `view.py`); `pixel-art/junkyard/` and `pixel-art/meadow/` were
not changed.

| File | What it makes |
|---|---|
| `palette.py` | "Ocean 32": ramps ink (`#0f1726` navy-black), water, teal, sand, kelp, coral, gold, violet, stone (top: sea foam `#e8f0ee`), wood. Anchors for the grade, not a limit. `build.py` writes `palette.png`, `palette_swatch.png`, `palette.gpl`. |
| `grade.py` | The act's grade: the junkyard's formula with the ocean's anchors and strengths (see below). |
| `ground.py` | `background-1.png`: 2560x1440, seamless, ~25k colours (see below). `--size=WxH` for quick test renders. |
| `water.py` | `veil()`: the ground's water over art that lies on the floor (decals). |
| `bricks_hd.py` | `block-1a..f`: 24px wet cobble wall tiles. |
| `misc_hd.py` | `door-1`, `roof-1`, `store-mat-1`, `store-sign-1`. |
| `decals_hd.py` | `decal-1..5`. |
| `upgrade.py` | `photo_upgrade()` (props, window) and `actor_upgrade()` (enemies, boss; alpha always kept). Base dirt is sand-coloured silt. |
| `harmonize.py` | Per-file recipes for the user's art: props, window, enemies tuned per creature, the Lighthouse. |
| `mock.py`, `shop_mock.py`, `sheet.py`, `view.py` | Preview tools. `mock.py` picks one look per enemy kind (several ocean enemies are single images); `shop_mock.py out.png before.png` also draws the old shop. |
| `godot_checks/` | Headless checks: grade parity, enemy shadows, decals. |

## The colour grade

Same steps as the junkyard's (OKLab lightness S-curve with a soft floor and
ceiling, hue pull toward the palette's families, soft chroma knee, split
toning), with ocean strengths:

| | hue pull | chroma scale | chroma knee | tone |
|---|---|---|---|---|
| junkyard | 0.35 | 0.92 | 0.10 | 0.55 |
| meadow | 0.25 | 0.95 | 0.12 | 0.45 |
| ocean | 0.25 | 0.95 | 0.12 | 0.50 |

Shadows lean navy (deep water) and highlights aqua (light through the
surface). The Lighthouse and the anemone decal use a softer knee (0.16-0.17,
scale 1.0) so they keep more colour.

**Two copies, kept in sync:** `pixel-art/ocean/grade.py` and the `"ocean"`
entry of `GRADES` in `scripts/act_theme.gd` (with `"ink": #0f1726`). Parity
was checked to within 0.05 of 255 per channel; the meadow's and junkyard's
entries still match their Python.

## What changed in the art

- **Ground:** the user's original was deep blue water with soft lighter
  patches and streaks of light. The new one keeps that mood but puts a sea
  floor under the water, seen from above:
  - sand (pale and dark, silt, big soft dunes)
  - chunky sand ripples about 16 px apart, bent by a slow warp. Their wave
    vectors are whole numbers of waves across the texture, so they tile.
  - rubble patches: warm-grey and lilac stones and bleached coral bits, half
    buried, some with an algae film
  - seagrass tufts (2 px ribbon blades leaning with the current) in patches
  - the odd shell, cockle, starfish and sea-urchin shell
  - the water: a caustic net of light (warped cell edges at two scales),
    lighter light-shaft patches and darker deep patches, red light absorbed,
    blue scattered light
  - an OKLab chroma boost (x1.38, hue +5°) before the grade, so its colour
    matches the original's (OKLab chroma ~0.115 vs the original's ~0.13,
    same hue, similar lightness)

  Every noise and cell pattern wraps; Worley cell sizes must divide both
  2560 and 1440 (the code asserts it).
- **Walls (`block-1a..f`):** wet rounded cobbles in the user's style. All six
  tiles share one wrapping layout of 13 cobbles, so any tile fits next to
  any other on the 24 px grid. Each has its own wear: plain, algae,
  barnacles, pink coralline crust, a tube worm, a periwinkle. No outline,
  darker than the floor (OKLab L ~0.31 vs the floor's ~0.38). The four
  original tiles became six.
- **The user's props** (corals, tube sponge, shipwreck, basalt and lilac and
  grey rocks): `photo_upgrade()` with a grain per material. Canvas sizes
  unchanged.
- **Shop and doors:**
  - `door-1`: the user's steel hatch: two leaves in a navy frame, steel
    panels, rivets, rust, barnacles along the foot
  - `roof-1`: the user's mossy green stones as big water-worn stones under
    moss and algae, with a row of capstones along the ridge (now 128x328;
    the original was a 24x24 tile)
  - `store-mat-1`: the user's seaweed as a mat of kelp fronds inside tarred
    rope (now 48x96; the original was a 24x24 tile)
  - `store-sign-1`: dark, weathered driftwood planks (new: the ocean used
    the shared `assets/misc/store-sign.png`). Kept dark so the white SHOP
    lettering reads.
  - `window-1`: the user's 192x32 coral and kelp strip, through
    `photo_upgrade()`; still see-through
- **Decals 1-5** (same roles as the junkyard's), under the water's veil
  (`water.py`) so they melt into the floor:
  1. seagrass with a kelp frond (plant)
  2. sea anemones (pink, green, violet) and an orange sponge (the colour
     accent: lighter veil, softer knee)
  3. a flat, dark patch of algae on silt with worm casts and burrow holes
  4. shells and pebbles (rendered in 3D) and a starfish
  5. olive-brown bladder wrack

  The strips' existing decal nodes show these. Variants 6 and 7 are
  meadow-only, so those nodes draw nothing in the ocean.
- **Enemies:** `actor_upgrade()` tuned per creature in `harmonize.py`: wet
  sheen on the fish (clownfish, tang, tuna, swordfish), a shell sheen on the
  hermit crab, metal on the sea mine, spines on the urchin, a lighter touch
  on the shrimp and seahorse. Alpha is identical to the originals, so
  hitboxes are unchanged.
- **Lighthouse:** `actor_upgrade()` and the boss grade; the fence log too.

## What changed in the game code

**`scripts/act_theme.gd`:** `GRADES["ocean"]` (constants printed from
`grade.py`, plus `"ink"`), and `"ocean"` added to `PHOTO_THEMES`. That gives
ocean walls their floor shadow and every enemy kind a `ContactShadow`, in
the ocean's ink.

**`scripts/bosses/lighthouse.gd`:**
- `paint_shadow()`: the lighthouse's own outline in the act's ink, offset
  (4, 5), two soft layers at alpha 0.3, under the art; fades as it dies.
  Drawn in the fight and in the intro preview, only in photo-real acts.
  The art never turns, so the shadow always falls bottom-right.
- Graded through `ActTheme.grade()`: the dark lamp glass, the cracks, the
  steam and the flying glass. The beam, glow, flash and sparks stay
  ungraded so they still glow.

**`scripts/bosses/lighthouse_fence.gd`:** the foam round the rising logs is
graded.

**`scripts/braid/braid_block.gd`:** the smeared-wall fix, below.

## The smeared walls

In an ocean vertical section (seed 1613995432) some wall cells were drawn
as horizontal streaks, each row one stretched colour.

- **Cause:** `_draw_tiles()` read each 24 px cell's texture at its world
  coordinates (thousands of texels outside the 24 px texture), relying on
  texture repeat to wrap. The project's renderer (`mobile`) got some of
  those far-out reads wrong and clamped or shifted them. Which cells broke
  depended on the tile picked and how draws were batched, not on position
  alone. Vertical sections showed it most because their walls sit far out
  at off-grid offsets. The single-tile path (robot walls) had a smaller
  version of the same problem.
- **Fix:** both paths wrap the source offset back into the texture
  (`fposmod`) before drawing. Tiles land exactly where they did before, so
  walls look the same wherever they weren't broken. This applies to every
  act.
- **Checked:** rendered through a SubViewport in a scratch copy (headless
  Godot doesn't render): every tall wall of that seed's level at 1 and 3
  lanes before and after, and single blocks near and far from the origin,
  on and off the grid, for the ocean and robot. The heavily smeared frames
  are gone.

Any new code that draws a world-aligned repeating texture should wrap its
source offset the same way.

## How it was checked

Headless, in a scratch copy of the project with its own user folder:
- **Tests:** 63 passed, 0 failed (also after the smear fix).
- **Grade parity:** ocean, meadow and junkyard within 0.05/255; robot
  colours unchanged.
- **Walls and shadows:** floor shadows in acts 1-3 (each in its own ink),
  none in the robot act. Every enemy kind gets a contact shadow in the
  ocean, in the ocean's ink; none in the robot act.
- **Hitboxes and alpha:** every enemy and boss image keeps its original
  alpha; hitboxes match the opaque pixels. Sizes unchanged except the roof
  and mat.
- **Decals:** in a built level the ocean draws exactly its variants 1-5.
- **Shop art:** the ocean picks its own `store-sign-1` and its 128x328 roof.
- **Art:** the ground tiles without seams (2x2 tiling preview); the wall
  tiles join on the grid.

The look was judged from mock-ups in `pixel-art/ocean/previews/`
(`cmp_*.png` strips before/after, `ground_cmp.png`, `shop_cmp.png`,
`boss_mock.png`, `enemies_props_cmp.png`, `window_cmp.png`,
`hd_decals.png`, `hd_bricks*.png`, `smear_fix_cmp.png`) and the renders
above, not from playing.

## Unconfirmed calls (Claude's)

- the ground as a sea floor seen through water (the user approved the
  checkpoint mocks), the 16 px ripples, the strong blue of the rubble
  stones, the seagrass look
- the grade strengths
- the cobble wear variants and darkness
- the door, roof, mat and sign designs, and resizing the roof and mat
- the decal subjects and how strongly the water veil tints each
- the per-creature enemy settings
- the Lighthouse shadow's offset and strength

## Known gaps and caveats

- **Blue enemies** (hermit crab, sea mine, shrimp) are still low-contrast
  on the blue floor, as before the pass.
- **The tide** is still the code-drawn purple: it's a hazard, and grading it
  would also change it in the meadow and junkyard.
- **Ocean's sprayer** borrows the meadow frog, which has the meadow grade.
- **Players** have no contact shadow, so they may look like they float next
  to the shadowed enemies.
- **Not upgraded:** turrets, favour (airstrike) plates and the shared effects
  in `assets/misc/`.
- **New files** (`block-1e/f`, `decal-1..5`, `store-sign-1`) have Godot-made
  `.import` files copied from the scratch copy (no duplicate UIDs).
- Nothing is committed.
