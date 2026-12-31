# Meadow photo-real art pass (act 1)

Done 2026-12-04. This pass gave the meadow act (act 1, the game's default
art) the same photo-real treatment as the junkyard
([`junkyard-art-pass.md`](junkyard-art-pass.md)), following the brief in
[`pixel-art/PHOTO_REAL_PASS.md`](../pixel-art/PHOTO_REAL_PASS.md). It covers:
- every texture in `assets/meadow/`
- the colours the game draws in code for this act
- shadows drawn in the game
- new colour decals in every Campaign strip, and decals on the menu screens

The user approved the palette, chose the grass look through several
rounds, and asked for the colour decals and the menu decals. The other look
choices were Claude's (listed under "Unconfirmed calls"). None of it has
been playtested.

**Newer:** a [composition pass](#composition-pass-2026-12-26) on 2026-12-26
changed the outlines, every shadow, the walls' colour and some props. Where
it differs from the rest of this page, it is the current one.

## How it came about

The user's requests and feedback, in order:

1. **"Apply the photo-real pass to the meadow."** Claude built the palette,
   grade and ground first and stopped at the brief's checkpoint.
2. **"The color palette looks great"**, but the grass "looks like dense
   tree tops". The meadow grade was also to apply everywhere no act is set
   (option (a), see below).
3. **The grass, three tries:**
   - The first (v1) looked like treetops.
   - v2, combed one way with flattened light: "matted down and bland and
	 not the right proportions for the rest of the scene".
   - v3, scale-accurate 1-4 px blades in tufts: "just looks like static".
   - The user then asked to go back to v1 and thin it out.
4. **"The dense areas still read as a uniform blob ... The sparse areas look
   good. Don't let the dirt areas get too sparse. They look better with lots
   of little patches of grass."** Claude then did the rest of the pass.
5. **More of the sparse look, less of the dense carpet** (with screenshots
   of each), and **"add more color with flower and rock decals"**.
6. **"Scatter some decals around the menu screens."**
7. **The green beetles were hard to see on the grass: "Replace them with a
   copy that is red and another copy that is blue."**

The lasting lesson: the user likes v1's chunky, lit blades, but sparse, with
soil showing between the tufts. Fine, accurate grass reads as static, and
combed grass reads as matted.

## Rebuilding the art

All art source lives in [`pixel-art/meadow/`](../pixel-art/meadow/). It
needs Python 3 with numpy, scipy and Pillow, and has a `.gdignore`.

```bash
cd pixel-art/meadow
python3 build.py --install             # everything, ~4 min; copies out/ into assets/meadow/
python3 build.py --install --no-ground # skip the ground (~3 min)
```

`orig/` holds the act's art from before this pass (environment, enemies,
boss). The build always starts from it. Previews land in `previews/`.

`tuned/` holds three pictures finished by hand after their build step: the
boulders (`block-2b`), the golden sunflowers (`block-2d`) and the woodpile
(`block-2g`). `build.py` copies them over `out/` as they are, so edit them
there.

Generic modules are copies of the junkyard's (`pixr.py`, `upgrade.py`,
`harmonize.py`, `build.py`, `mock.py`, `shop_mock.py`, `sheet.py`,
`grade.py`); `pixel-art/junkyard/` was not changed.

| File | What it makes |
|---|---|
| `palette.py` | "Meadow 32": ramps ink (`#1a2019` moss-black), grass, sage, earth, stone (top: cream `#ebe7cf`), bark, sun, sky, rose, violet. Anchors for the grade, not a limit. `build.py` writes `palette.png`, `palette_swatch.png`, `palette.gpl`. |
| `grade.py` | The act's grade: the junkyard's formula with the meadow's anchors and strengths (see below). |
| `ground.py` | `background-1.png`: 2560x1440, seamless, ~54k colours (see below). `--thin=` sets the thinning (0 gives the original v1 grass). |
| `bricks_hd.py` | `block-1a..f`: 24px granite wall stones. |
| `misc_hd.py` | `door-1`, `roof-1`, `store-mat-1`, `store-sign-1`, `fence-1`, `fence-side-1`, `fence-bed-1`. |
| `decals_hd.py` | `decal-1..5` and the colour decals `decal-6a..d`, `decal-7a..c`. |
| `upgrade.py` | `photo_upgrade()` (props; new `grain` option for bark and leaves) and `actor_upgrade()` (enemies, boss; alpha always kept). The working parts are in `../upgrade_common.py`, shared with the ocean. |
| `harmonize.py` | Per-file recipes for the user's art: props, enemies tuned per creature, the Fruit Bowl. |
| `walls_hd.py` | `wall-1a..e`: the lane walls' hedgerow, and `wall-edge-1a..e`: its top edge where it meets open ground. |
| `tufts_hd.py` | `tuft-1`: ten 16x12 grass tufts for the foot of walls and fences. |
| `cast_shadows.py` | The shadows of the props, the fence and the hedges: `block-shadow-2a..g`, `block-shadow-3a..d`, `fence-shadow-1`, `fence-side-shadow-1`, `wall-shadow-1`. Made from the finished pictures, so it runs last. |
| `scatter_colour.py` | Added the colour decal nodes to the strips (see below). |
| `mock.py`, `shop_mock.py`, `sheet.py`, `view.py` | Preview tools. `mock.py` takes `photo=False` to draw the old look for "before" images. |
| `godot_checks/` | Headless checks: grade parity, enemy shadows, decals, menu decals. |

Later passes added more scripts (new props, the mole, the tide and so on):
the top of `build.py` lists them all, in build order.

## The colour grade

Same steps as the junkyard's (OKLab lightness S-curve with a soft floor and
ceiling, hue pull toward the palette's families, soft chroma knee, split
toning), with meadow strengths:

| | hue pull | chroma scale | chroma knee | tone |
|---|---|---|---|---|
| junkyard | 0.35 | 0.92 | 0.10 | 0.55 |
| meadow | 0.25 | 0.95 | 0.12 | 0.45 |

Shadows lean moss-green and highlights lean toward sunlight. The boss and
the colour decals use a softer knee (0.16-0.17, scale 1.0) so they keep
more colour.

**Two copies, kept in sync:** `pixel-art/meadow/grade.py` and the `""`
entry of `GRADES` in `game/visuals/act_theme.gd`. Parity was checked to within
0.05 of 255 per channel, and the junkyard's entry still matches its Python.

**The `""` key:** in game the meadow has no theme name (`ActTheme.current`
is `""`). At the user's choice, the meadow grade and photo look apply
whenever no act is set: the title menu, tests, an arena with no theme, and
meadow art used as a fallback in other acts (Ocean's frog sprayer, the spray
water every act shares).

## What changed in the art

- **Ground:** the v1 layers (soil, bare dirt blotches, a dark thatch of
  stems, ~600k combed blades, tussocks, clover, pebbles and cracks in the
  dirt, daisies, buttercups, clover heads, poppies), lit as a height field.
  On top:
  - **Sparse is the base look** (about 57% of the ground): fewer, shorter
	blades with soil showing between them. It uses its own random stream,
	so `--thin=0` reproduces v1 exactly.
  - **Dense grass** only in small patches (~15%) and in the islands of grass
	in the dirt.
  - **Lots of little grass islands** inside the dirt blotches.
- **Walls (`block-1a..f`):** granite in the user's stone layout (one tall
  stone, two squares, a long stone, three squares), with recessed joints,
  bevels, grain and chips. Variants: plain, moss, damp stain, lichen,
  crack, ivy. No outline; darker than the floor.
- **The user's props** (bush, boulders, trees, sunflowers, rocks):
  `photo_upgrade()`, plus bark grain on the trees and leaf texture on the
  bush. Canvas sizes unchanged.
- **Shop and doors:**
  - `door-1`: grey-painted timber leaves with inset panels, flaking paint
  - `roof-1`: terracotta pantiles in the user's roof colour, ridge cap,
	a little moss and lichen (now 128x328, like the junkyard's)
  - `store-mat-1`: a coir doormat (now 48x96)
  - `store-sign-1`: dark stained planks (new for the meadow)
  - `fence-1`: the user's pointed wooden fence, see-through
  - `fence-side-1` (32x192, added 2026-12-26, asked): the same fence running
	up and down: pointed posts standing up along a slim rail, with their
	grass tufts painted in. Before, the game turned `fence-1` on its side.
  - `fence-bed-1` (32x192, same day): what that one stands on, a strip of
	earth edged with fieldstones. On its own the fence was hard to make out,
	and players bumped into empty ground beside it: it is under 10 px wide
	and its block is 32 (16 in some strips). The game draws the bed exactly
	as wide as the block (`_draw_fence_bed` in `braid_block.gd`).
- **Decals 1-5** (same roles as the junkyard's): tall grass with a nettle,
  wildflowers, a mud puddle, mossy stones, dry grass.
- **Colour decals (meadow only):**
  - `decal-6a..d` flower patches: poppies; bluebells and cornflowers;
	buttercups, oxeye daisies and marigolds; lupins and red clover
  - `decal-7a..c` rocks: sandstone with orange lichen, coloured pebbles,
	a granite slab with lichen, moss and primroses
- **Enemies:** `actor_upgrade()` tuned per creature in `harmonize.py`:
  matte fur and cloth (rabbit, ram, mole, scarecrow), shiny beetle and
  frog, a lighter touch on the wasp, a glowing puffball. Effects (spray,
  spore cloud, dust, darts) are only graded. Alpha is identical to the
  originals, so hitboxes are unchanged. Unmoved pixels change 0-2.4%
  between frames (no shimmer).
- **Beetle (grunt):** no longer green. `harmonize.py`'s `COPIES` makes
  two recoloured copies of the original frames: red `grunt-1a..f` and
  blue `grunt-2a..f`. The shell's green hues move to the new hue, and the
  legs and outline stay as they were. Both use the boss's "loud" grade so
  they keep their colour against the grass. `grunt.gd` picks red or blue
  at random for each beetle.
- **Fruit Bowl:** fruit through `actor_upgrade()` and the boss grade; the
  bowl gets a smooth glaze (little grime).

## What changed in the game code

**`game/visuals/act_theme.gd`:**
- `GRADES[""]`: the meadow grade. Entries can now carry their own strengths
  (`hue_pull`, `chroma_scale`, `chroma_knee`, `tone`; the junkyard's are the
  defaults) and an `"ink"` colour. `_apply_grade` reads them.
- `PHOTO_THEMES` includes `""`.
- `shadow_ink()`: the act's darkest colour (`DEFAULT_INK` is the junkyard's).
  Enemy `ContactShadow`s use it.
- `environment_options()`: with no theme set, it now uses the meadow's own
  files for a role (so the meadow's `store-sign-1` loads).

**`game/braid/braid_block.gd`:** the wall floor shadow uses
`ActTheme.shadow_ink()` (the junkyard's colour is unchanged).

**`game/bosses/fruit_bowl.gd`:** `paint_texture_shadow()` draws the
bowl's and the landed fruit's shadows (their outlines in the act's ink,
offset 3,4, two soft layers). The flying-fruit shadow uses the ink too.

**`game/ui/menu_decals.gd`** (new): `MenuDecals.attach(grass, seed)`
scatters the meadow decals over a menu's grass, in the grass's own texels
(the in-game pixel size). It uses a jittered 128-texel grid (60% chance per
square, about 10 a screen), weighted toward the colour decals, so the layout
never changes on resize or pan. Attached in `title_screen.gd` (seed 0),
`character_select.gd` (1) and `modifiers_menu.gd` (2).

**Levels:** `scatter_colour.py` appended 394 decal nodes (variants 6 and 7,
about 2 flowers to 1 rock) to all 34 strips and junctions in
`levels/braid/`:
- one per ~40,000 px² of floor, at least 44 px from any decal
- the existing 318 decals were not moved
- re-running it does nothing (pieces with colour decals are skipped)
- acts without art for variants 6 and 7 (the junkyard) draw nothing there

## How it was checked

Headless, in a scratch copy of the project:
- **Tests:** 63 passed, 0 failed.
- **Grade parity:** meadow and junkyard within 0.05/255; ocean and robot
  colours unchanged (at the time).
- **Walls and shadows:** floor shadows and enemy contact shadows in the
  meadow (meadow ink) and junkyard (junkyard ink) only, every enemy kind.
- **Hitboxes and alpha:** every enemy and boss image keeps its original
  alpha; sizes unchanged except the roof and mat.
- **Decals:** all meadow decals have art in a built level; the junkyard
  draws exactly its variants 1-5; ocean draws none.
- **Menus:** each of the three screens gets one decal layer sized to its
  grass with all the decal art.

The look was judged from mock-ups in `pixel-art/meadow/previews/`
(`cmp_*.png` strips before/after, `shop_mock.png`, `boss_mock.png`,
`enemies_cmp.png`, `props_cmp.png`, `decals_colour.png`,
`menu_decals_mock.png`), not from the running game. The menus could not be
rendered (no off-screen display).

## Unconfirmed calls (Claude's)

- the grade strengths
- the wall stone variants and their darkness
- the door, roof, mat, sign and fence designs
- the decal subjects, the colour decals' extra vividness, their density and
  the 2:1 flower/rock mix
- how much of the ground stays dense
- the per-creature enemy settings
- the beetle's exact red and blue, the 50/50 split, and its loud grade
- the menu decal density and mix

## Known gaps and caveats

- **Green enemies** (golem, frog) still partly blend into the grass. The
  beetle is now red or blue.
- **Shared fallbacks:** the spray water is shared by every act's sprayer and
  now carries the meadow grade everywhere.
- **Not upgraded:** turrets, favour (airstrike) plates, the shared effects
  in `assets/misc/`, and the shop screen (it shows the current act's
  ground, so it has no menu decals).
- **Editor:** a strip open in the Godot editor from before the scatter would
  drop the new decals if saved. Reload strips before saving.

## Composition pass (2026-12-26)

The user asked for a review of the meadow as whole scenes instead of single
assets: "Is the lighting consistent? Are shadows in the right places? Is the
color grade holding up? Do the dark outlines on the blocks and enemies need
to be softened or tinted so they fit into the works rather than standing out
from it?"

The same staged scene, drawn by the game before and after:
`previews/composition_before.png` and `previews/composition_after.png`.

### What the review found

| | Before | Now |
|---|---|---|
| **Light** | Enemies were lit from the top left like everything else, but they are mirrored to face left, which put their light on the right. Walls had no lit or shaded side. | One sun, at the top left. Enemies are lit mostly from above, so mirroring can't move it. Walls have a lit edge and a shaded front. |
| **Shadows** | Five kinds. Walls' faded out within 8 px, props' were 3 px, the shop had its own, enemies' could hardly be seen, and fences and players had none. | One direction and one colour, longer the taller the caster. |
| **Colour** | The ground holds up. These didn't fit: blue wall stones with near-black joints, an orange fence, mauve dead trees, pink sandstone, and an elite golem, ram and mole that were almost black. | Warm granite, weathered wood, brown trees, sandy sandstone. Those elites keep their purple, blue and green, but light enough to see. |
| **Outlines** | The same near-black line round most creatures. Pale specks along the edges of the frog, scarecrow and mole, left from cutting the art out. | Still there, but each is a dark version of the colour just inside it, with about twice the colour in it. The specks are cleaned up. |

### How it works in the game

Every act is lit this way, each with its own settings in `SUNLIT`
(`game/visuals/act_theme.gd`): the
[ocean](ocean-art-pass.md#composition-pass-2026-12-26) since later the same
day, the [junkyard](junkyard-art-pass.md#composition-pass-2026-12-27) and the
[robot act](robot-art-pass.md#composition-pass-2026-12-27) since 2026-12-27.
What's below goes for all four; what's special to one is on its own page.
(`PHOTO_THEMES`, `photo_real()`, `DEFAULT_INK` and the grades' `"ink"`, which
this page mentions further up, are gone.)

- **Walls, hedges and shops:** `SunShadows.light_walls()`
  (`game/visuals/sun_shadows.gd`) casts one shadow for all of a level's walls, so
  two that touch don't darken the same ground twice. It also works out which
  edges have open ground beside them.
  - `braid_level.gd` and `siege_map.gd` call it once the walls are built.
    Call it again after adding a wall.
- **Along open edges** (`braid_block.gd`): sunlight on the top and left, shade
  on the front and the right, and grass tufts at the foot. Two walls less than
  2 px apart count as touching, so nothing is lit or grows in the crack.
- **Stones** now start at each wall's own corner, so its courses aren't cut.
- **Props and fences:** each block picture has its shadow in a file of the
  same number and letter (`block-2a.png`, `block-shadow-2a.png`), drawn under
  it. It can't be baked in, because a block picture has to fill its canvas.
- **Players and enemies:** `SunShadows.actor_shadow()` draws a soft shape that
  runs down and right from the feet. Wasps and spores float, so theirs falls
  a few px below them.
- **Elites:** `ActTheme.elite_tint()` lifts the darkest tints.
- **Siege, in every act:** the floor now reaches the hub's side walls. There
  was an 8 px black strip along both.

### Adding or changing art

- **A new `block-2` or `block-3` picture needs a shadow.** Run
  `cast_shadows.py` after drawing it. `tests/test_sun_shadows.gd` names any
  picture without one.
- **A new act needs an entry in `SUNLIT`**, where the settings are explained.
  The extra art (`tuft`, `wall-edge`, `block-front`, `block-shadow`,
  `fence-shadow`, `fence-side-shadow`, `wall-shadow`) is optional: what's
  missing isn't drawn. The act's own art has to be lit from the top left.
- **An enemy that flies or swims** goes in `ActTheme.FLOATS` or `SWIMS`.
- **The slant is in two places:** `SLANT` in `game/visuals/sun_shadows.gd` and in
  `pixel-art/shadows_common.py`. Keep them the same.
- **Every act uses `pixel-art/upgrade_common.py` and `shadows_common.py`.**
  After changing one, rebuild all four and compare.

### How it was checked

In scratch copies of the project:
- **Tests:** 217 passed, 0 failed (10 of them new).
- **Other acts:** no pixel changed in the blocks, walls, fences, seals, shop
  and enemies drawn from acts 2-4's own art.
- **Hitboxes:** the shape (transparency) of every enemy and boss picture is
  unchanged.
- **Speed:** no real change. Drawing a busy screen takes 0.53 ms, as before
  (Radeon RX 6650 XT, processor and graphics card together); one full of
  props takes 0.45 ms instead of 0.36. The new shadows and grass add draw
  calls, but drawing each wall's tiles one picture at a time and each enemy's
  shadow as one picture saves more: 104 in the busy screen, was 346.
- **Loading:** building an act 1 level takes 20-90 ms longer, once, when the
  act starts.
- **Rebuild:** `build.py` makes the installed pictures again, byte for byte
  (all but the ground, which didn't change and wasn't rebuilt).

Staged scenes, a walk through a real level and the siege map were compared
by eye. It has not been playtested.

### Unconfirmed calls (Claude's)

- the length and darkness of the shadows
- players casting one at all
- the granite, fence, dead tree and sandstone colours
- how much grass grows along walls
- how far the outlines and the dark elites were lightened

### Left alone

- **The ground:** approved, though it is the busiest thing on screen.
- **Players' black outlines:** they help players stand out in a crowd.
- **The purple slate, the shop's roof and the grey steel lane doors.**
- **The bright pebble decals:** the loudest small things on the ground.
