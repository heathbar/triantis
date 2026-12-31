# Robot photo-real art pass (act 4)

Done 2026-12-04. This pass gave the robot act (act 4) the same photo-real
treatment as the junkyard ([`junkyard-art-pass.md`](junkyard-art-pass.md))
and the meadow ([`meadow-art-pass.md`](meadow-art-pass.md)), following the
brief in [`pixel-art/PHOTO_REAL_PASS.md`](../pixel-art/PHOTO_REAL_PASS.md).
It covers:
- every texture in `assets/robot/` (environment, enemies, the Vault's sheets,
  gate and keypad)
- the colours the game draws in code for this act (shop, doors, the Vault's
  wall, drones and laser posts)
- shadows drawn in the game (walls, enemies, the Vault's wall ring)

The user approved the palette, ground and strip mock-ups at the brief's
checkpoint ("Go ahead with the rest"). Everything after that was Claude's
call (listed under "Unconfirmed calls"). None of it has been playtested.

**Newer:** a [composition pass](#composition-pass-2026-12-27) on 2026-12-27
changed the light, every shadow, the outlines, the walls inside the lanes and
three props. Where it differs from the rest of this page, it is the current
one.

## How it came about

1. **"Apply PHOTO_REAL_PASS.md to the fourth act (robot)."** Claude built
   the palette, grade and ground first. Comparing with the user's original
   ground, it then added the original's bigger washered bolts, its steel rail
   across the floor (as bolted steel channels), softer, wider drip stains and
   finer (~70 px) clouding. It stopped at the checkpoint.
2. **"Go ahead with the rest."** Walls, grates, shop pieces, decals, enemies,
   the Vault and the game code followed.

## Rebuilding the art

All art source lives in [`pixel-art/robot/`](../pixel-art/robot/). It needs
Python 3 with numpy, scipy and Pillow, and has a `.gdignore`.

```bash
cd pixel-art/robot
python3 build.py --install             # everything, ~1-2 min; copies out/ into assets/robot/
python3 build.py --install --no-ground # skip the slow ground render (~50 s)
```

`orig/` holds the act's art from before this pass (environment, enemies,
boss). The build always starts from it. Only the Vault's sheets there are
finished art (see [below](#adding-or-changing-art)). Previews land in
`previews/`.

The generic modules are copies of the ocean's (`grade.py`, `pixr.py`,
`harmonize.py`, `build.py`, `mock.py`, `shop_mock.py`, `sheet.py`,
`view.py`). `upgrade.py`, `cast_shadows.py` and `tufts_hd.py` hold only the
robot act's own settings and shapes: their working parts are shared between the
acts, in `../upgrade_common.py`, `../shadows_common.py` and
`../tufts_common.py`.

| File | What it makes |
|---|---|
| `palette.py` | "Robot 32": ramps ink (`#12131c` blue-black), concrete (top `#e4e6e4`), steel, hazard, rust, red, green, cyan, violet, olive. Anchors for the grade, not a limit. `build.py` writes `palette.png`, `palette_swatch.png`, `palette.gpl`. |
| `grade.py` | The act's grade: the junkyard's formula with the robot's anchors and strengths (see below). |
| `ground.py` | `background-1.png`: 2560x1440, seamless, ~43k colours, seed 11 (see below). |
| `bricks_hd.py` | `block-1a..f`: the steel lids of machine housings (24px). `block-front-1`: the front of those housings. `wall-1a..e`: lane walls (64x16). |
| `cases_hd.py` | `block-2a..c`: the user's oscilloscope, power supply and hazard plate as solid cases lying on the floor. |
| `props_hd.py` | New props:<br>- `block-2d` robot arm, `2e` transformer (64x64)<br>- `block-3d` gear pile, `3e` crate stack (48x48) |
| `tufts_hd.py` | `tuft-1`: grit, chips of concrete, bolts, a cog and a spanner for the foot of walls. |
| `cast_shadows.py` | The props' shadows: `block-shadow-2a..e`, `block-shadow-3a..e`. Made from the finished pictures, so it runs after them. |
| `vault_hd.py` | Fits the Vault's sheets into the act (`boss/vault_*.png`) and makes their shadows (`boss/vault_*_shadow.png`). |
| `misc_hd.py` | `door-1`, `roof-1`, `store-mat-1`, `store-sign-1`. Also holds the shared helpers (`lin`, `noise`, `render`, `save`, `brushed`) that `bricks_hd.py` uses. |
| `fences_hd.py` | `fence-1` (192x32) and `fence-side-1` (32x192), modelled in 3D with the shared `../fence_common.py`. |
| `decals_hd.py` | `decal-1..5`. |
| `upgrade.py` | `photo_upgrade()` (props) and `actor_upgrade()` (enemies, boss; alpha always kept). Base dirt is the olive grime ramp. |
| `harmonize.py` | Per-file recipes for the user's upright props, the enemies, and the gate and keypad in the Vault's wall. |
| `mock.py` | Strip mock-up. Draws lane walls with the `wall` art (`draw_walls`, like `braid_block._draw_wall_tiles`) and the robot outline colour for "before" images (`photo=False`). |
| `shop_mock.py`, `showcase.py`, `sheet.py`, `view.py` | Preview tools. `showcase.py` makes the enemy and Vault before/afters. |
| `framecheck.py` | Frame stability: share of unmoved pixels (after the best whole-sprite shift) that change between animation frames. Works in any act's folder. |
| `godot_checks/` | Headless checks: grade parity (all four acts), enemy shadows, decals. |

## The colour grade

Same steps as the junkyard's (OKLab lightness S-curve with a soft floor and
ceiling, hue pull toward the palette's families, soft chroma knee, split
toning). Concrete is not a family (it's grey), so greys stay neutral.

| | hue pull | chroma scale | chroma knee | tone |
|---|---|---|---|---|
| junkyard | 0.35 | 0.92 | 0.10 | 0.55 |
| meadow | 0.25 | 0.95 | 0.12 | 0.45 |
| ocean | 0.25 | 0.95 | 0.12 | 0.50 |
| robot | 0.25 | 0.95 | 0.12 | 0.45 |

Shadows lean blue-violet (near the user's old wall outline, `#262854`),
and highlights lean slightly cyan, like fluorescent tubes. The Vault uses
the boss grade (knee 0.17, scale 1.0) so it stays the loudest thing.

**Two copies, kept in sync:** `pixel-art/robot/grade.py` and the `"robot"`
entry of `GRADES` in `game/visuals/act_theme.gd`. Parity was checked to within
0.05 of 255 per channel, and the other three acts still match theirs.

## What changed in the art

- **Ground:** the user's concrete slabs at photo-real detail. The original's
  subjects and mood are kept; its average brightness is within a few levels.
  - 11 rows of uneven poured slabs with recessed joints and chipped edges;
    about a third of the vertical joints are wavy cracks
  - cement grain, pores, small exposed stones, faint trowel marks, patch
    repairs, per-slab tone and faint cool/warm tints
  - ~70 px cloudy staining, drip streaks running down from each row joint,
    lime runs, tide marks at joints, faint scuffs
  - hairline cracks off the joints
  - washered bolt caps (some with rust runs), filled tie holes, small inset
    steel plates at joints
  - two row joints are bolted steel channels (the original's rail)
  - sparse oil and coolant stains with a sheen
- **Grates (`block-1a..f`):** the user's black grid tile as heavy steel floor
  grates over a dark service void, a bevelled gunmetal frame round each
  tile so any mix lines up, faint pipes, cables, a status LED and dust specks
  below (the user's specks). Five are bar grates running the same way (a mix
  of directions looked like a patchwork); `e` is a diamond-tread hatch, `f`
  is rusty with one bar bent. No outline; much darker than the floor. (Since
  2026-12-27 they're the steel lids of machine housings instead.)
- **Lane walls (`wall-1a..e`):** gunmetal beams (lit top bevel, brushed body,
  grime at the foot, a plate seam at each tile's ends) keeping each
  original's detail: a small plate and seam, plain with bolts, a rusty inset
  hatch, a slot and bolts, a vent bracket. Soft dark edges replace the
  original's black lines.
- **The user's props** (oscilloscope, power panel, hazard plate, server
  tower, monitor, CPU cooler): `photo_upgrade()` with a fine metal grain.
  Canvas sizes unchanged.
- **Shop and doors:**
  - `door-1`: a steel blast door in the user's two-leaf layout, recessed
    panels, pale grab handles at the gap
  - `roof-1`: the user's blue-violet tiles as anodised steel roof panels
    (16px, staggered, riveted, a few faded or bare), a ridge cap with vent
    grilles (now 128x328, was a 24x24 tile)
  - `store-mat-1`: a rubber anti-fatigue mat with drainage holes and a worn
    path (now 48x96, was 24x24)
  - `store-sign-1`: dark brushed steel plate (new; the act used the shared
    `assets/misc/store-sign.png`)
  - `fence-1`, `fence-side-1` (redone 2026-12-26: the user's worry was that
    the laser fence looked like a trap): machine guarding, worn yellow posts
    on a steel kerb with welded mesh panels and a small warning plate. Nothing
    on it glows, so beams of light only ever mean the Vault's lasers. The side
    view is for fences running up and down. The mesh's wires are an odd 5 px
    apart so they still show evenly at the fences' half zoom.
- **Decals 1-5** (same roles as the junkyard's):

  | Variant | Junkyard | Robot |
  |---|---|---|
  | 1 | weeds | loose cables with a plug |
  | 2 | flowers | coolant puddle (see-through, the colour accent) |
  | 3 | oil stain | oil stain with a track smear |
  | 4 | scrap bits | nuts, washers, a bolt, a circuit board shard (pixr, 3D) |
  | 5 | dry grass | spalled crack with grit and rust flakes |

  The existing decal nodes in the strips draw these; none were moved or added.
- **Enemies:** `actor_upgrade()`: METAL (brute, golem, bomber, dome walker,
  triangle walker), PAINT (apple walker, pineapple rocket, red robot) and
  SMALL (swarm bugs, drone, sprayer nozzle). Alpha is identical to the
  originals, so hitboxes are unchanged.
- **The Vault:** every sheet (`vault_closed`, `vault_rise`, `vault_walk_*`,
  `vault_stand_*`) run through `actor_upgrade()` cell by cell (128x128),
  boss grade, frame layouts and sizes unchanged. (The soft shadow drawn into
  the sheets was kept until 2026-12-27.) The gate and keypad get the actor and
  photo passes.

## What changed in the game code

**`game/visuals/act_theme.gd`:**
- `GRADES["robot"]`: the robot grade with its strengths and `"ink"`
  (`#12131c`).
- `PHOTO_THEMES` includes `"robot"`. Variant-1 walls drop the robot
  outline (`ROBOT_OUTLINE` in `braid_block.gd` is now unused in practice)
  and cast the floor shadow; enemies get a `ContactShadow` in the ink.
  (`PHOTO_THEMES`, `ROBOT_OUTLINE`, `FLOOR_SHADOW` and the grade's `"ink"` are
  gone since 2026-12-27.)

**`game/bosses/vault.gd`:**
- `WALL_SHADOW` (the Campaign walls' `FLOOR_SHADOW` from `braid_block.gd`).
- `paint_wall()`: in a photo-real act the wall ring casts that floor shadow
  (fading in as it rises) and loses its outline.
- The shield drones' steel goes through `ActTheme.grade()`.
- The shadow under airborne players uses the act's ink in a photo-real act.

**`game/bosses/vault_lasers.gd`:** the laser posts go through
`ActTheme.grade()`; the beams and warnings are light and stay as they were.

The shop building and lane doors already grade their code colours, so they
picked up the robot grade automatically.

## How it was checked

Headless, in a scratch copy of the project:
- **Tests:** 63 passed, 0 failed.
- **Grade parity:** meadow, ocean, junkyard and robot all within 0.05/255.
- **Walls:** every act's walls cast a floor shadow; the robot's is `#12131c`.
  The robot has 6 block-1 and 5 wall options; its store sign and 128x328
  roof load.
- **Enemies:** every enemy kind in act 4 gets a contact shadow in the robot
  ink; hitboxes match the opaque pixels. Every enemy and boss image keeps
  its original alpha.
- **Decals:** in built 1- and 3-lane levels the robot draws exactly its
  variants 1-5, all from `assets/robot/`.
- **Frame stability** (`framecheck.py`): median 3.6% of unmoved pixels
  change between frames, worst ~9% (the triangle walker). The approved
  junkyard measures 3.9% on the same check.
- **Art:** the ground tiles seamlessly; block, prop, enemy and sheet sizes
  are unchanged (the roof and mat grow on purpose).

The look was judged from mock-ups in `pixel-art/robot/previews/`
(`strip_*.png` and `checkpoint_*.png` before/after, `shop_before_after.png`,
`enemies_showcase.png`, `boss_showcase.png`, `props_before_after.png`,
`hd_bricks.png`, `hd_misc.png`, `hd_decals.png`, `ground_*.png`), not from
the running game.

## Unconfirmed calls (Claude's)

- the grade strengths and the cyan highlight tint
- the ground's extra layers beyond the original (wavy-crack joints, patch
  repairs, trowel marks, coolant stains) and their amounts
- turning the black grid blocks into steel grates, all running one way
- the wall, door, roof, mat, sign and fence designs
- the decal subjects
- the per-robot enemy settings

## Known gaps and caveats

- **Not upgraded:** turrets, favour (airstrike) plates, the shared effects
  in `assets/misc/`, and the Vault's warning effects and on-screen UI
  colours (signals, not world colours).
- **Level warning (not from this pass):** 3-lane builds report
  "crossing3: Vent3/Vent4 is past seal_x" in both the junkyard and the
  robot acts.
- **Editor:** the Godot editor can save stale copies of `act_theme.gd`,
  `vault.gd` or `vault_lasers.gd` over these edits; check they still hold
  the robot entries before committing.

## Composition pass (2026-12-27)

The same review the other acts had
([`meadow-art-pass.md`](meadow-art-pass.md#composition-pass-2026-12-26)):
whole scenes instead of single assets, to see whether the light, the shadows,
the colour and the outlines agree. The user asked for it with "Proceed with
acts 3 and 4".

The same staged scene, drawn by the game before and after:
`previews/composition_before.png` and `previews/composition_after.png`.

### What the review found

| | Before | Now |
|---|---|---|
| **Light** | Enemies are mirrored to face left, which put their light on the right. The walls inside the lanes were grates over black, so they looked like holes in the floor. Three of the user's machines were drawn from the front, so they looked like posters lying on it. | One sun, at the top left, a little cold. Enemies are lit mostly from above, so mirroring can't move it. The grates are the steel lids of low machine housings, lit along the top, with a front. The three machines are solid cases. |
| **Shadows** | Enemies' could hardly be seen, and players had none. The Vault's fell straight down, and its wall, drones and wreck had none that matched. | One direction and one colour, longer the taller the caster. |
| **Colour** | The floor and the lane walls hold up. These didn't fit: the black in the grates, a screen of text that was the brightest, greenest thing in the act, stray white pixels on some machines, and elites that were nearly black. | Grey steel, a dustier screen, no stray pixels, and elites light enough to see. |
| **Outlines** | A near-black navy line round enemies and the Vault, and thick black lines on the cooler. | Each outline is a dark version of the colour just inside it. Grit, chips and loose bolts lie along the foot of walls. |

### How it works in the game

Every act is lit this way now (`ActTheme.SUNLIT` in `game/visuals/act_theme.gd`).
The meadow's page describes what that does. The robot act's own parts:

- **Walls have a front:** `block-front-1.png`, drawn along a wall's open bottom
  edge (`BraidBlock.paint_stone()`). The other acts shade their stones instead.
- **The Vault** (`game/bosses/vault.gd`, `vault_art.gd`):
  - Its shadow is a sheet of its own for each of its sheets, frame for frame.
    It's drawn on the ground, under the players.
  - Its ring of wall is drawn and lit by the same code as a level's walls, and
    casts the same shadow.
  - Its drones hover, so their shadows fall away from them.
  - Each piece it blows into throws its own outline as a shadow, far off while
    it's in the air.
- **The hovering drone** (`runner-1`) is in `ActTheme.FLOATS`.
- **Fences** get nothing from the game: their shadow is in their pictures.

### Adding or changing art

- **A new `block-2` or `block-3` picture needs a shadow:** run
  `cast_shadows.py` after drawing it. `tests/test_sun_shadows.gd` names any
  picture without one.
- **To change the Vault, edit `orig/boss/vault_*.png`** and run `vault_hd.py`.
  Those are the finished sheets, not the raw ones: the walking ones hold
  corrections made by hand (the top of the box), which no script makes. The raw
  sheets are still in `../vault-boss/out/`.
- **If the Vault's shape changes,** its shadow follows the numbers in
  `../vault-boss/build.py`. `vault_hd.py` stops if the shadow no longer fits its
  cell (`CELL`, which `vault_art.gd` has too, as `SHADOW_CELL`).
- **After changing `../upgrade_common.py`, `../shadows_common.py` or
  `../tufts_common.py`,** rebuild every act that uses it and compare.

### How it was checked

In scratch copies of the project:
- **Tests:** 246 passed, 0 failed.
- **Other acts:** no pixel changed in 56 pictures of acts 1 and 2 (staged
  fights, both bosses, a walk through a level each).
- **Hitboxes:** the shape (transparency) of every enemy picture is unchanged.
  The Vault's sheets lost the shadow drawn into them, but its hitbox comes from
  code.
- **Speed:** no real change. Drawing a busy screen takes about 0.5 ms, as
  before (Radeon RX 6650 XT).
- **Loading:** building an act 4 level takes 20-70 ms longer, once, when the
  act starts.
- **Rebuild:** `build.py` makes the installed pictures again, byte for byte,
  the ground included.

Staged scenes, a walk through a real level, the half-zoom view, the siege map
and the Vault fight were compared by eye. It has not been playtested.

### Unconfirmed calls (Claude's)

- the grates turned into steel lids with a front
- the oscilloscope, power supply and hazard plate as solid cases, with a few
  rows of their pictures left out to make room for the front
- the length and darkness of the shadows, the Vault's above all
- the dustier text screen
- the grit and loose parts along walls, and how many

Left as they were: the floor, the lane walls, the shop, the fences (the user
likes them), the decals, the tide, the players' black outlines and the turrets.
