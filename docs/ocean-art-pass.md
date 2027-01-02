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

**Newer:** a [composition pass](#composition-pass-2026-12-26) on 2026-12-26
changed the light, every shadow, the outlines and the colour of the walls,
the reef and the shop. Where it differs from the rest of this page, it is the
current one.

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
`harmonize.py`, `build.py`, `mock.py`, `shop_mock.py`, `sheet.py`,
`view.py`). `upgrade.py` and `cast_shadows.py` hold only the ocean's own
settings and shapes: their working parts are shared with the meadow, in
`../upgrade_common.py` and `../shadows_common.py`.

| File | What it makes |
|---|---|
| `palette.py` | "Ocean 32": ramps ink (`#0f1726` navy-black), water, teal, sand, kelp, coral, gold, violet, stone (top: sea foam `#e8f0ee`), wood. Anchors for the grade, not a limit. `build.py` writes `palette.png`, `palette_swatch.png`, `palette.gpl`. |
| `grade.py` | The act's grade: the junkyard's formula with the ocean's anchors and strengths (see below). |
| `ground.py` | `background-1.png`: 2560x1440, seamless, ~25k colours (see below). `--size=WxH` for quick test renders. |
| `water.py` | `veil()`: the ground's water over art that lies on the floor (decals), and a thinner layer of it over nearly everything else. |
| `bricks_hd.py` | `block-1a..f`: 24px wet cobble wall tiles. |
| `walls_hd.py` | `wall-1a..e`: the lane walls' coral reef. `wall-edge-1a..e`: its top edge, where it meets open ground. |
| `misc_hd.py` | `door-1`, `roof-1`, `store-mat-1`, `store-sign-1`. |
| `fences_hd.py` | `fence-1` (192x32) and `fence-side-1` (32x192), modelled in 3D with the shared `../fence_common.py`. |
| `props2_hd.py` | `block-2a` red staghorn thicket, `2b` tiers of gold plate coral, `2c` sunken galleon (64x64, filled edge to edge: blocks collide as their whole square). Coral colonies are grown by `grow()` to fill a box, then baked into a distance grid. |
| `decals_hd.py` | `decal-1..5`. |
| `seagrass.py` | Seagrass round the foot of the props that end in a cut edge (`block-2d`, `block-3a`, `block-3c`). |
| `tufts_hd.py` | `tuft-1`: ten 16x12 plants for the foot of walls: seagrass, a greener weed, a coral sprig, an anemone. |
| `cast_shadows.py` | The shadows of the props, the reef and the Lighthouse: `block-shadow-2a..f`, `block-shadow-3a..e`, `wall-shadow-1`, `boss/lighthouse-shadow`. Made from the finished pictures, so it runs last. |
| `upgrade.py` | `photo_upgrade()` (props) and `actor_upgrade()` (enemies, boss; alpha always kept). Base dirt is sand-coloured silt. |
| `harmonize.py` | Per-file recipes for the user's art: props, enemies tuned per creature, the Lighthouse. |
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
entry of `GRADES` in `game/visuals/act_theme.gd` (with `"ink": #0f1726`). Parity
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
- **The user's props** (basalt and lilac and grey rocks): `photo_upgrade()`
  with a grain per material. Canvas sizes unchanged.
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
  - `fence-1`, `fence-side-1` (redone 2026-12-26; the user found the
    coral strip clip-art-like and left the subject open): the piles of a
    drowned jetty with a fishing net on tarred rope between them, glass
    floats, corks, snagged kelp, seagrass and stones at the feet. The side
    view is for fences running up and down. Their shadow is baked in, in the
    sea floor's shade (`cast_shadows.SHADE`).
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

**`game/visuals/act_theme.gd`:** `GRADES["ocean"]` (constants printed from
`grade.py`, plus `"ink"`), and `"ocean"` added to `PHOTO_THEMES`. That gives
ocean walls their floor shadow and every enemy kind a `ContactShadow`, in
the ocean's ink. (`PHOTO_THEMES` and the grade's `"ink"` are gone since 2026-12-27.)

**`game/bosses/lighthouse.gd`:**
- `paint_shadow()`: the lighthouse's own outline in the act's ink, offset
  (4, 5), two soft layers at alpha 0.3, under the art; fades as it dies.
  Drawn in the fight and in the intro preview, only in photo-real acts.
  The art never turns, so the shadow always falls bottom-right. (Since the
  composition pass it draws `lighthouse-shadow.png`, a longer one, instead.)
- Graded through `ActTheme.grade()`: the dark lamp glass, the cracks, the
  steam and the flying glass. The beam, glow, flash and sparks stay
  ungraded so they still glow.

**`game/bosses/lighthouse_fence.gd`:** the foam round the rising logs is
graded.

**`game/braid/braid_block.gd`:** the smeared-wall fix, below.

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
`boss_mock.png`, `enemies_props_cmp.png`, `fence_cmp.png`,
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

- **Blue enemies** (hermit crab, sea mine, shrimp) are close to the floor's
  colour. The composition pass gave the mine and the shrimp a darker outline
  and a brighter lit side.
- **Ocean's sprayer** borrows the meadow frog, which has the meadow grade.
- **Not upgraded:** turrets, favour (airstrike) plates and the shared effects
  in `assets/misc/`.
- **New files** (`block-1e/f`, `decal-1..5`, `store-sign-1`) have Godot-made
  `.import` files copied from the scratch copy (no duplicate UIDs).
- Nothing is committed.

## Composition pass (2026-12-26)

The same review the meadow had
([`meadow-art-pass.md`](meadow-art-pass.md#composition-pass-2026-12-26)):
whole scenes instead of single assets, to see whether the light, the shadows,
the colour and the outlines agree. The user asked for it with "Proceed with
act 2".

The same staged scene, drawn by the game before and after:
`previews/composition_before.png` and `previews/composition_after.png`. (The
fences in it were redrawn the same day, separately: see `fences_hd.py`.)

### What the review found

| | Before | Now |
|---|---|---|
| **Light** | Enemies are mirrored to face left, which put their light on the right. Walls and the reef had no lit or shaded side. | One sun, at the top left, turned aqua by the water. Enemies are lit mostly from above, so mirroring can't move it. Walls and the reef have a lit edge and a shaded front. |
| **Shadows** | Walls' faded out within 8 px, props' were 3 px and the Lighthouse's 5 px. Enemies' could hardly be seen, players and the Lighthouse's logs had none, and fish looked stuck to the floor. | One direction and one colour, longer the taller the caster. Fish swim clear of theirs. |
| **Colour** | The floor is strongly blue. The cobbles, the reef and the shop's roof and mat had none of that blue, so they looked cut out. The elite hermit crab, swordfish, urchin and sea mine were almost black. | Everything has some of the water in it: most on the walls and the shop, less on the props, least on enemies, so those still stand out. The elites are light enough to see. |
| **Outlines** | A near-black line round most creatures, and a thick black one round the basalt. The reef and the walls ended in a ruled line. | Each outline is a dark version of the colour just inside it. The reef ends in corals, and seagrass grows along the foot of walls. |

### How it works in the game

The ocean's settings are in `ActTheme.SUNLIT` (`game/visuals/act_theme.gd`), next to
the other acts'. The meadow's page describes what they do. The ocean's own
parts:

- **Shadow colour:** `#051535` (`"shade"` in `SUNLIT`), not the act's ink.
  It's as dark but bluer: the ink turned the shaded floor grey. `SHADE` in
  `cast_shadows.py` has to be the same, and a test compares them.
- **Fish:** `ActTheme.SWIMS` says how far off the floor each one swims. Its
  shadow is its own picture, flat and soft (`SunShadows.draw_swimmer()`), so
  it turns and flicks its tail with it. The crab, the urchin, the octopus and
  the frog stand on the floor.
- **The Lighthouse** has a shadow as long as it is tall, which fades as it
  sinks. Each log has one too, fainter the lower the log is.
- **Fences** get no shadow or seagrass from the game, as theirs are in their
  pictures. (The meadow's do: its `"fence_foot"` in `SUNLIT` turns that on.)

### Adding or changing art

- **A new `block-2` or `block-3` picture needs a shadow:** run
  `cast_shadows.py` after drawing it. `tests/test_sun_shadows.gd` names any
  picture without one.
- **A new fish goes in `ActTheme.SWIMS`.** Otherwise it gets the shadow of
  something that stands on the floor.
- **After changing `../upgrade_common.py` or `../shadows_common.py`,** rebuild
  the other acts as well and compare: all four use them.

### How it was checked

In scratch copies of the project:
- **Tests:** 236 passed, 0 failed (with the new fences in).
- **Other acts:** no pixel changed in the blocks, walls, fences, seals, shop
  and enemies of acts 1, 3 and 4.
- **Hitboxes:** the shape (transparency) of every enemy and boss picture is
  unchanged.
- **Speed:** no real change. Drawing a busy screen takes about 0.5 ms, as
  before (Radeon RX 6650 XT).
- **Loading:** building an act 2 level takes 15-70 ms longer, once, when the
  act starts.
- **Rebuild:** `build.py` makes the installed pictures again, byte for byte
  (all but the ground, which didn't change and wasn't rebuilt).

Staged scenes, a walk through a real level, closed junction exits, the siege
map and the Lighthouse fight were compared by eye. It has not been
playtested.

### Unconfirmed calls (Claude's)

- how much of the water is in each thing: enemies 10%, props 12-20%, cobbles
  and reef 35%, the shop's roof 40%, its mat 34%, its sign 25%, doors 20%
- the length, darkness and blue of the shadows
- how high each fish swims, and how soft its shadow is
- the reef redrawn with fewer, bigger corals
- seagrass, weed, coral sprigs and anemones along walls, and how many

Left as they were: the ground, the decals, the tide, the players' black
outlines, the turrets, the borrowed frog, and the shop's brown doors and trim.
