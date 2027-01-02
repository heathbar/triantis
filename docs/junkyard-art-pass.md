# Junkyard photo-real art pass (act 3)

Done 2026-12-03 to 2026-12-04. This pass took the junkyard act's art from a
mixed set of flat-shaded pixel art to one cohesive, photo-real look:
- every texture in `assets/junkyard/`
- the colours the game draws in code for this act
- shadows drawn in the game

Every look choice below was Claude's, and the user has only approved the
look as a whole. None of it has been playtested.

**Newer:** a [composition pass](#composition-pass-2026-12-27) on 2026-12-27
changed the light, every shadow, the outlines, the lane walls and some of the
ground. Where it differs from the rest of this page, it is the current one.

To apply the same process to another act, see
[`pixel-art/PHOTO_REAL_PASS.md`](../pixel-art/PHOTO_REAL_PASS.md). It is a
brief written for an agent, and it covers each act's special cases and the
pitfalls listed below.

## How it came about

The user's requests and feedback, in order:

1. **The original ask:**
   - give the act a palette
   - make its art cohesive
   - add 3 more block-2 (64x64) and 3 more block-3 (48x48) objects
   - add a way to paint non-colliding items into strips
   - make 5 outline-free decal textures
2. **"The detail in those new assets is way too low."** The props and
   decals were redone as 3D renders.
3. **"The background is far too plain. Photo-real pixel art."**
   - Thousands of colours are fine if they are cohesive.
   - The 32-colour quantized ground was replaced with a procedural ground,
	 and cohesion now comes from a shared colour grade.
4. **"Run through everything else."**
   - The bricks were washed out and their bold black outlines were out of
	 place.
   - The doors, store and store mat needed the grade.
5. **"Give the enemies and the boss the photo-real upgrade."**

The lasting rules, also kept in Claude's memory: high detail; never quantize
or blur; one cohesive grade per act; no black outlines on environment art.

## Rebuilding the art

All art source lives in [`pixel-art/junkyard/`](../pixel-art/junkyard/):
- It needs Python 3 with numpy, scipy and Pillow.
- It has a `.gdignore`, so Godot skips it.

```bash
cd pixel-art/junkyard
python3 build.py --install             # everything, ~1-2 min; copies out/ into assets/junkyard/
python3 build.py --install --no-ground # skip the slow ground render
```

`orig/` holds the act's art from before this pass. The build always starts
from it, so rebuilding never grades anything twice. Previews and contact
sheets land in `previews/`.

| File | What it makes |
|---|---|
| `palette.py` | 32 anchor colours in ramps: ink, earth, steel, rust, red, mustard, olive, blue, plum. INK is `#1e1619`. These are anchors for the grade, not a limit on colours. Also writes `palette.png`, `palette_swatch.png` and `palette.gpl`. |
| `grade.py` | The act's colour grade (see below). |
| `ground.py` | `background-1.png`: 2560x1440, tiles seamlessly, ~33-36k colours (see below). |
| `bricks_hd.py` | `block-1a..f`: 24px tiling clay bricks (see below). |
| `walls_hd.py` | `wall-1a..g`: the lane walls' corrugated sheets (64x16). `wall-edge-1a..g`: their cut top edges, where they meet open ground. |
| `pixr.py` | A small SDF ray-marcher for rendering 3D props: soft shadows, AO, supersampling, cast shadows on the ground. Its photo mode replaces outlines with soft darkened edges. |
| `props_hd.py` | New props:<br>- `block-2c` tyre stacks, `2e` scrap bales, `2g` junk heap (64x64)<br>- `block-3e` cable spool, `3f` car seat (48x48) |
| `props2_hd.py` | More of them:<br>- `block-2a` boiler, `2b` pallet stacks (64x64)<br>- `block-3d` gas pump, `3g` stacked cinder blocks filling the whole square, `3h` wheelbarrow (48x48) |
| `tufts_hd.py` | `tuft-1`: ten 16x12 weeds and bits of rubble for the foot of walls, and two rarer flowers. |
| `cast_shadows.py` | The shadows of the props, the lane walls, and the Crusher's garage and tanks: `block-shadow-2a..g`, `block-shadow-3a..h`, `wall-shadow-1`, `boss/garage-shadow`, `boss/propane-tank-shadow-1`, `-3`. Made from the finished pictures, so it runs last. |
| `upgrade.py` | `photo_upgrade()` for the user's props and `actor_upgrade()` for enemies: the junkyard's own settings. The working part is every act's, in `../upgrade_common.py`. |
| `harmonize.py` | Runs every original PNG through its recipe, then the grade. |
| `misc_hd.py` | Shop and door art (see below). |
| `fences_hd.py` | `fence-1` (192x32) and `fence-side-1` (32x192), modelled in 3D with the shared `../fence_common.py`. |
| `decals_hd.py` | `decal-1..5` floor decals (see below). |
| `boss_hd.py` | The Crusher, rebuilt (see below). |
| `scatter_decals.py` | Places decal nodes into strips and junctions (see below). |
| `mock.py`, `shop_mock.py`, `sheet.py` | Preview tools: a strip drawn the way the game draws it, a mock of the store, and contact sheets. |
| `godot_checks/` | Headless Godot check scripts: grade parity, decals, enemy shadows and hitboxes. |

## The colour grade

Every pixel in the act goes through one grade, in OKLab:
- **Lightness:** a mild S-curve, with a *soft* floor near INK and a soft
  ceiling near bone white. An earlier version squeezed all lightness into
  INK..bone and washed everything out.
- **Hue:** pulled 35% toward the palette's colour families, less for greys.
- **Chroma:** scaled by 0.92, with a soft knee above 0.10. The boss uses
  0.17 and 1.0, so it stays the most saturated thing in the act.
- **Split toning:** shadows lean plum-brown and highlights lean warm bone.

**The grade exists twice and the two must be kept in sync:**
- `pixel-art/junkyard/grade.py`, which grades the art files.
- The `"junkyard"` entry of `GRADES` in `game/visuals/act_theme.gd`.
  `ActTheme.grade(color)` applies it to colours drawn in code, and returns
  the colour unchanged in acts that have no grade.

The GDScript copy was checked against the Python one to within 0.07 per
channel. If you change the grade, print the new constants from `grade.py`
and re-run `../robot/godot_checks/check_grade.gd`, which checks all four acts.
(The copies in the other acts' folders are as they were when that act was done.)

## What changed in the art

- **Ground:** built procedurally from layers:
  - soil, sand, damp and cracked mud, broken concrete, clods
  - three wrapping tyre ruts, rust and oil stains, three sizes of gravel
  - debris and sprouts

  It is lit as a height field (normals, wrapping cast shadows, AO,
  specular), then graded. It replaces the user's ground, which is kept in
  `orig/`.
- **Bricks (`block-1a..f`):** redrawn photo-real:
  - red clay, recessed mortar, grain, pits, chips and grime
  - one feature each: crack, soot, efflorescence, weed, rust run
  - no outline, and darker than the floor
- **The user's props (`block-2a..d`, `3a..d`)** went through
  `photo_upgrade()`:
  - the outline ring becomes a darkened version of the colour inside it
  - relief embossed from their own shading
  - grime, dirt at the base
  - a baked contact shadow (safe here: block collision is the node's size,
	not its pixels)
- **New props (`2e`, `2g`, `3e-h`; since 2026-12-25 also `2a-c` and `3d`, where
  the user put them in place of the car piles and the bin bag):** 3D renders.
- **Shop and doors:**
  - `door-1`: ribbed steel with a hazard stripe
  - `roof-1`: 128x328 corrugated sheet with a ridge cap and rust runs
  - `store-mat-1`: diamond plate
  - `store-sign-1`: a new role, a dark riveted panel
  - `fence-1`, `fence-side-1` (redone 2026-12-26: the user asked for
    fenceposts): chain-link on galvanised posts with a top rail, clamp bands,
    concrete footings and weeds. The side view is for fences running up and
    down.
- **Decals (`decal-1..5`):** no outline, with see-through shadows:
  - `decal-1` weeds
  - `decal-2` wildflowers
  - `decal-3` oil stain
  - `decal-4` scrap bits (3D-rendered)
  - `decal-5` dry grass
- **Enemies:** every frame went through `actor_upgrade()`:
  - the black outline becomes a dark rim (kept for readability)
  - rounded volume for the body and for each part, shading at the base, a
	light rim on lit edges
  - relief and metal glints
  - grime keyed to each pixel's *original colour*, so it moves with the
    body (unmoved pixels change about 1-2% between frames: no shimmer)

  Alpha is untouched, so hitboxes are unchanged.
- **The Crusher:** rebuilt from the user's design as a lit height field:
  - tread tyres and rounded body panels
  - a hood crease
  - cabin glass that reflects the sky
  - clear-coat highlights and the bed at the back

## What changed in the game code

**`game/visuals/act_theme.gd`:**
- `GRADES` and `grade()`: the grade for colours drawn in code.
- `PHOTO_THEMES` (`["junkyard"]`) and `photo_real()`: what turns on the
  photo-real behaviour below. (Both are gone since 2026-12-27: every act has it.)
- `ContactShadow` and `add_contact_shadow()`: a soft shadow at an enemy's
  feet, four stacked INK ellipses falling down-right.
  - It's drawn in code because a shadow baked into the sprite would grow
	the hitbox and flip with the enemy.
  - Only photo-real acts get it.
- `theme_environment_options()`: used for editor previews.
- New roles: `"decal"` and `"store-sign"`.

**`game/braid/braid_block.gd`:** in photo-real acts, variant-1 walls
skip the outline and get a `FloorShadow` child (four offset INK rects at z
-1105). (Replaced on 2026-12-27 by one shadow for all of a level's walls.)

**`game/braid/braid_decal.gd`** (`BraidDecal`) is a new node for
painting items into the floor:
- It's a Node2D with no body, so it never collides with characters or
  enemies.
- It draws `decal-<variant>.png` centred on its position. `flip_h` mirrors
  it.
- It sits at absolute z -1110, just above the floor (-1111).
- Acts without decal art draw nothing. In the editor it borrows another
  act's art so it can be seen and placed.

**`braid_shop_building.gd` and `braid_door.gd`:** colours drawn in code go
through `ActTheme.grade()`. Neon and LEDs are left ungraded so they still
glow. The shop's sign uses the `store-sign` role.

**Enemies get their contact shadow from:**
- `Enemy._ready` (`game/enemies/enemy_base.gd`), via an inline
  preload because the subclasses declare their own `ActTheme`
- `shooter.gd` and `sprayer.gd`, which call it themselves

**`game/bosses/crusher.gd`:** the truck's shadow is two soft graded
layers, always offset bottom-right on screen however the truck turns.

**Levels:** `scatter_decals.py` placed 318 decals (`Decal1..N`) in all 27
strips and 7 junctions:
- They go on open floor, one per ~50,000 px², at least 56 px apart.
- Plants (variants 1, 2, 5) prefer the foot of walls.
- The strips are shared by every act, so any act with `decal-N` art shows
  its own decals at these spots.
- Re-running the script only fills pieces that have no decals, so hand
  placement is safe.

## How it was checked

All Godot checks ran headless in a scratch copy of the project, since the
editor was open:
- **Tests:** 63 passed, 0 failed.
- **Grade parity:** GDScript matches Python.
- **Walls:** floor shadows appear only in the junkyard.
- **Store sign:** the role resolves.
- **Decals:** they resolve in a built level.
- **Enemy shadows:** every enemy type gets one in the junkyard and in no
  other act.
- **Hitboxes:** unchanged.

The look was judged from mock-ups (`mock.py`, `shop_mock.py`, showcases in
`previews/`), not from the running game.

## Known gaps and caveats

- **Not upgraded:**
  - The turrets and favour (airstrike) plates.
  - The shared effects in `assets/misc/` (explosions, fireballs, ice
	cubes). Every act uses them.
- **Lighting that turns:** the Crusher's lighting is baked into its image,
  so the light turns as the truck turns, the same as with the original art.
- **The arena** has no decals.
- **Editor:** a strip scene left open in the Godot editor from before the
  decals were added would drop them when saved. Restart the editor if
  decals show as markers.

## Pitfalls hit along the way

- **The grade was never applied.** A local helper in `harmonize.py` named
  `grade()` shadowed the imported act grade, so the originals went
  ungraded. It's now called `hsv_nudge`.
- **Wash-out came from two places:**
  - compressing lightness linearly in the grade
  - linear lighting in `pixr`'s photo mode (fixed with
    `light ** contrast`)
- **Cast shadows ran off small canvases:** fixed with a steeper light and
  shadows that fade with distance.
- **Pillow's `ImageDraw` on RGBA replaces pixels instead of blending:**
  draw onto a separate layer and `alpha_composite` it.
- **GDScript:**
  - The `Enemy` base can't declare `const ActTheme`, since its subclasses
    already do.
  - A local variable named `sign` shadows a builtin.

## Composition pass (2026-12-27)

The same review the meadow and the ocean had
([`meadow-art-pass.md`](meadow-art-pass.md#composition-pass-2026-12-26)):
whole scenes instead of single assets, to see whether the light, the shadows,
the colour and the outlines agree. The user asked for it with "Proceed with
acts 3 and 4".

The same staged scene, drawn by the game before and after:
`previews/composition_before.png` and `previews/composition_after.png`.

### What the review found

| | Before | Now |
|---|---|---|
| **Light** | Enemies are mirrored to face left, which put their light on the right. Brick walls had no lit or shaded side, so from above they looked like darker ground. | One sun, at the top left, low and warm. Enemies are lit mostly from above, so mirroring can't move it. Brick walls have a sunlit top course and a shaded front. |
| **Shadows** | Hardly any under walls, props, the garage and its tanks, and none under players. But the ground had dark, smooth patches (old oil, damp earth) that looked like the shadows of things that weren't there. | One direction and one colour, longer the taller the caster. The oil shines and has a rainbow rim. The damp earth is paler and crumbles at its edges. |
| **Colour** | The lane walls were the brightest thing on screen: a striped ribbon of red, blue, cream and white round every scene. The dumpster was lime green, and the fridge the whitest thing in the act. | The sheets are sun-bleached and rusty under the yard's own dust, and two plainer kinds break up the stripes. The dumpster is a faded olive and the fridge is dusty. |
| **Outlines** | A thick black line round the user's props and a near-black one round enemies. Walls ended in a ruled line. | Each outline is a dark version of the colour just inside it. Every sheet stands at its own height, and weeds and rubble lie along the foot of walls. |

### How it works in the game

Every act is lit this way now (`ActTheme.SUNLIT` in `game/visuals/act_theme.gd`).
The meadow's page describes what that does. The junkyard's own parts:

- **Shadow colour:** `#140d0e` (`"shade"` in `SUNLIT`), a little darker and
  browner than the act's ink. `SHADE` in `cast_shadows.py` has to be the same,
  and a test compares them.
- **Brick walls:** `"stone"` in `SUNLIT` lights the whole top course (`"cap"`)
  and shades the two at the bottom.
- **The Crusher** is seen from straight above, so its shadow is its own outline
  (`SunShadows.from_above()`), always down and to the right however it turns.
  Its garage and tanks have shadow pictures. Those are white: the game colours
  them for whichever act it's fought in.
- **Its wreck:** the pieces lie on the ground, on soft scorched earth
  (`ExplosionArt.draw_scorch()`, which the Vault's wreck uses too).
- **Fences** get nothing from the game: their shadow and weeds are in their
  pictures.

### Adding or changing art

- **A new `block-2` or `block-3` picture needs a shadow:** run
  `cast_shadows.py` after drawing it. `tests/test_sun_shadows.gd` names any
  picture without one.
- **How dark the bricks are is the user's own choice.** They darkened the
  finished tiles on 2026-12-25; `DARKER` in `bricks_hd.py` does the same, so a
  rebuild keeps it.
- **After changing `../upgrade_common.py`, `../shadows_common.py` or
  `../tufts_common.py`,** rebuild every act that uses it and compare.

### How it was checked

In scratch copies of the project:
- **Tests:** 246 passed, 0 failed.
- **Other acts:** no pixel changed in 56 pictures of acts 1 and 2 (staged
  fights, both bosses, a walk through a level each).
- **Hitboxes:** the shape (transparency) of every enemy and boss picture is
  unchanged.
- **Speed:** no real change. Drawing a busy screen takes about 0.6 ms, as
  before (Radeon RX 6650 XT).
- **Loading:** building an act 3 level takes 20-80 ms longer, once, when the
  act starts.
- **Rebuild:** `build.py` makes the installed pictures again, byte for byte,
  the ground included. (The wreck's aren't in it: `crusher_wreck_hd.py` makes
  those.)

Staged scenes, a walk through a real level, the half-zoom view, the siege map
and the Crusher fight were compared by eye. It has not been playtested.

### Unconfirmed calls (Claude's)

- the length and darkness of the shadows, and how warm the sun is
- how dusty and rusty the lane walls are, and their two new kinds of sheet
- the shine and the rainbow rim on the oil
- the weeds and rubble along walls, and how many
- the olive dumpster, the dustier fridge and the lighter TV

Left as they were: the fences (the user likes them), the decals, the tide, the
players' black outlines, the turrets, and the shop's brown doors and trim.
