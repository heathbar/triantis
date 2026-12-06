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
boss, including the Vault sheets). The build always starts from it.
Previews land in `previews/`.

The generic modules are copies of the ocean's (`grade.py`, `pixr.py`,
`upgrade.py`, `harmonize.py`, `build.py`, `mock.py`, `shop_mock.py`,
`sheet.py`, `view.py`). The other acts' folders were not changed.

| File | What it makes |
|---|---|
| `palette.py` | "Robot 32": ramps ink (`#12131c` blue-black), concrete (top `#e4e6e4`), steel, hazard, rust, red, green, cyan, violet, olive. Anchors for the grade, not a limit. `build.py` writes `palette.png`, `palette_swatch.png`, `palette.gpl`. |
| `grade.py` | The act's grade: the junkyard's formula with the robot's anchors and strengths (see below). |
| `ground.py` | `background-1.png`: 2560x1440, seamless, ~43k colours, seed 11 (see below). |
| `bricks_hd.py` | `block-1a..f` floor grates (24px) and `wall-1a..e` lane walls (64x16). |
| `misc_hd.py` | `door-1`, `roof-1`, `store-mat-1`, `store-sign-1`, `window-1`. Also holds the shared helpers (`lin`, `noise`, `render`, `save`, `brushed`) that `bricks_hd.py` uses. |
| `decals_hd.py` | `decal-1..5`. |
| `upgrade.py` | `photo_upgrade()` (props) and `actor_upgrade()` (enemies, boss; alpha always kept). Base dirt is the olive grime ramp. |
| `harmonize.py` | Per-file recipes for the user's art. New recipe options: `frames` (run the pass on each cell of a sprite sheet on its own) and `shadow_ink` (recolour semi-transparent pixels, the Vault's baked shadow, to INK). |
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
entry of `GRADES` in `scripts/act_theme.gd`. Parity was checked to within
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
  is rusty with one bar bent. No outline; much darker than the floor.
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
  - `window-1`: the user's laser fence in the same layout (posts, feet,
    three beams), posts as steel emitters with lenses; the beams are left
    ungraded so they still glow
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
  boss grade, frame layouts and sizes unchanged. The sheets' baked soft
  shadow is kept and recoloured to the act's ink (the Vault doesn't rotate,
  and its hitbox comes from code, not pixels). The gate and keypad get the
  actor and photo passes.

## What changed in the game code

**`scripts/act_theme.gd`:**
- `GRADES["robot"]`: the robot grade with its strengths and `"ink"`
  (`#12131c`).
- `PHOTO_THEMES` includes `"robot"`. Variant-1 walls drop the robot
  outline (`ROBOT_OUTLINE` in `braid_block.gd` is now unused in practice)
  and cast the floor shadow; enemies get a `ContactShadow` in the ink.

**`scripts/bosses/vault.gd`:**
- `WALL_SHADOW` (the Campaign walls' `FLOOR_SHADOW` from `braid_block.gd`).
- `paint_wall()`: in a photo-real act the wall ring casts that floor shadow
  (fading in as it rises) and loses its outline.
- The shield drones' steel goes through `ActTheme.grade()`.
- The shadow under airborne players uses the act's ink in a photo-real act.

**`scripts/bosses/vault_lasers.gd`:** the laser posts go through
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
- keeping the Vault's baked shadow instead of a code-drawn one

## Known gaps and caveats

- **Players** have no contact shadow, so they may look like they float next
  to the shadowed enemies.
- **Not upgraded:** turrets, favour (airstrike) plates, the shared effects
  in `assets/misc/`, and the Vault's warning effects and on-screen UI
  colours (signals, not world colours).
- **Level warning (not from this pass):** 3-lane builds report
  "crossing3: Vent3/Vent4 is past seal_x" in both the junkyard and the
  robot acts.
- **Editor:** the Godot editor can save stale copies of `act_theme.gd`,
  `vault.gd` or `vault_lasers.gd` over these edits; check they still hold
  the robot entries before committing.
