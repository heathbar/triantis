# Photo-real art pass: brief for an act

Apply the junkyard act's photo-real art pass to the **<ACT>** act (one of
`meadow`, `ocean`, `robot`). The junkyard pass (act 3) is finished and
approved by the user. It is your reference implementation, so copy its
process, not its content. <ACT> should look like a photo-real version of
*itself* (its own subjects, colours and mood), not like the junkyard.

Do one act per run. Each act's look needs the user's eye.

**All four acts are done**, and each has since had a second, "composition"
pass over whole scenes: one sun, cast shadows, tinted outlines. The outlines,
shadows and `PHOTO_THEMES` described below are the older way. The current one
is in [`docs/meadow-art-pass.md`](../docs/meadow-art-pass.md#composition-pass-2026-12-26),
and what's special to an act is on that act's page.

---

## 1. What the user wants

These come from four rounds of the user's feedback on the junkyard:

- **Photo-real, high-detail pixel art.** Thousands of colours are fine *as
  long as they are cohesive and consistent across every asset in the act*.
  Cohesion comes from **one shared colour grade per act**, never from
  quantizing to a small palette or blurring texture away. Both were tried
  and rejected.
- **Rejected looks:**
  - flat 2-3 shade fills ("detail way too low")
  - a plain or blurred ground ("far too plain")
  - washed-out, low-contrast bricks
  - **bold black outlines on environment pieces** ("feel really out of
    place")
- **Everything in the act gets the grade:** art files *and* colours drawn
  in code (doors, the shop building, the store mat...). The user had to ask
  for the doors, store and mat separately last time, so don't miss any.
- **Keep the user's designs.** Upgrade their sprites, props, enemies and
  boss; don't swap them for different subjects. Fully procedural rebuilds
  were accepted only for the ground and the variant-1 bricks.
- **Show, don't tell.** Every round ended with before/after images on the
  real ground. Make the same: side-by-sides at 2-6x nearest-neighbour, and
  mock-ups of a strip with enemies.

The memory files `junkyard-art-pass.md` and `art-high-detail.md` (in the
project memory folder) hold the history.

---

## 2. The reference implementation (junkyard)

### Art source: `pixel-art/junkyard/`

The folder has a `.gdignore`, so Godot skips it. It needs Python 3 with
numpy, scipy and Pillow.

| File | What it does |
|---|---|
| `palette.py` | 32 anchor colours in ramps (ink, earth, steel, rust, red, mustard, olive, blue, plum). These are anchors for the grade, **not a limit**. |
| `grade.py` | **The act's grade**, in OKLab. A mild lightness S-curve with a *soft* floor near INK and a soft ceiling near bone white. Hues are pulled 35% toward the palette's ramp families. Chroma is scaled with a soft knee. Split toning: plum-brown shadows, warm-bone highlights. `grade(rgb, hue_pull, chroma_scale, chroma_knee, tone)`; constants are derived from `palette.py`. |
| `ground.py` | `background-1.png`: 2560x1440, seamless tiling, ~33k colours, ~1 min to build. Wrapping noise layers make a height field (soil, sand, damp/cracked mud, concrete, clods, tyre ruts, rust/oil stains, 3 gravel sizes, debris, sprouts). It is lit with normals, a 13-step cast shadow (np.roll, so it wraps), AO and specular, then graded. |
| `bricks_hd.py` | `block-1a..f`: 24px tiling photo-real bricks. Clay colours, recessed mortar, bevel, grain, pits, chips, grime; per-variant crack, soot, efflorescence, weed and rust run. **No outline.** Darker than the floor. |
| `pixr.py` | An SDF ray-marcher for new props. It does soft shadows, AO, supersampling and a ground plane for cast shadows (`render(..., ground=True)`). `to_photo()` uses linear albedo x light^contrast, soft darkened edges instead of outlines, a see-through contact shadow falling bottom-right, then the grade. |
| `props_hd.py` | New block-2 (64x64) and block-3 (48x48) props, built from `pixr` scenes and finished with `finish()`. |
| `upgrade.py` | `photo_upgrade()` for the user's props and `actor_upgrade()` for enemies; see §4.6. |
| `harmonize.py` | Runs every original PNG through a recipe (glob → options) using `upgrade.py`, then the grade. The `skip` recipe marks files drawn by other scripts. |
| `misc_hd.py` | Shop and door pieces: `door-1` 28x16, `roof-1` 128x328, `store-mat-1` 48x96, `store-sign-1` 24x24. |
| `fences_hd.py` | `fence-1` 192x32 and `fence-side-1` 32x192 (see-through), modelled in 3D with the shared `../fence_common.py`. |
| `decals_hd.py` | `decal-1..5`: outline-free floor pictures, ~40-50 x 26-32 px. |
| `boss_hd.py` | The Crusher rebuilt as a lit height field, coloured from the user's art. |
| `build.py` | Runs everything. `python3 build.py [--no-ground] [--install]`; `--install` copies `out/` into `assets/junkyard/`. |
| `mock.py`, `shop_mock.py`, `sheet.py` | Preview tools: a strip drawn the way the game draws it (floor, floor shadows, decals, enemies with contact shadows), a mock of the store, and contact sheets. |
| `scatter_decals.py` | Placed decal nodes into the strips (§4.5). |
| `godot_checks/` | Headless Godot check scripts (grade parity, decals, enemy shadows and hitboxes). They are junkyard-specific; adapt them. |
| `orig/` | **Untouched copies of the act's original art.** The build always starts from these. |

### Game code (Godot 4.7.2, GDScript)

- **`scripts/act_theme.gd`**
  - **`GRADES`**: a per-theme dictionary (`hues`, `l_ink`, `l_top`,
    `shadow_tint`, `highlight_tint`), a GDScript copy of the theme's
    `grade.py` constants.
  - **`grade(c)`**: grades a colour drawn in code. It is cached, and returns
    the colour unchanged for acts without a grade.
  - **`PHOTO_THEMES`** and **`photo_real()`**: in a photo-real act, walls
    drop their outline and cast a floor shadow, and enemies get a contact
    shadow.
  - **`ContactShadow`** and **`add_contact_shadow(enemy, sprite)`**.
  - **`theme_environment_options()`**.
- **`scripts/braid/braid_block.gd`**: when `photo_real()`, variant-1
  `"wall"` blocks skip the outline and get a `FloorShadow` child (4 offset
  INK rects, z -1105).
- **`scripts/braid/braid_decal.gd`** (`BraidDecal`): an @tool Node2D that
  draws `decal-<variant>.png` centred, with optional `flip_h`.
  - It sits at absolute z -1110, just above the floor (-1111).
  - It has no body, so it never collides.
  - Acts with no decal art draw nothing.
- **`scripts/braid/braid_shop_building.gd`, `scripts/braid/braid_door.gd`**:
  colours drawn in code go through `ActTheme.grade()`. Neon and LEDs are
  deliberately left ungraded so they still glow.
- **Enemies get a contact shadow:**
  - `scripts/enemyai/chasesplayer.gd` (`Enemy._ready`) calls
    `add_contact_shadow` via an inline `preload`, because the subclasses
    declare their own `ActTheme` const.
  - `shooter.gd` and `sprayer.gd` call it themselves, because their sprite
    is made later or lives under `Visual/`.
- **`scripts/bosses/crusher.gd`**: the boss shadow is drawn in code in two
  soft graded layers, offset by `SHADOW_OFFSET.rotated(-rotation)` so it
  always falls bottom-right on screen.

---

## 3. The acts

**Theme ids and fallbacks:**
- In game, `ActTheme.current` is `""` for **meadow** (act 1, the default
  art). Only the asset folder and `THEMES` call it `"meadow"`.
  - `GRADES` and `PHOTO_THEMES` are keyed by `current`.
  - So meadow needs a `""` key or a mapping. That also changes everything
    that runs with no theme set (tests, menus, a custom arena with no
    theme). Decide this deliberately.
- **Meadow art is everyone's fallback.**
  - `environment()` falls back to meadow's file for a role the act lacks.
  - Enemy kinds missing from an act's `ENEMY_LOOKS` use the meadow art each
    enemy script preloads. Ocean has no sprayer, for example.
- **`Global.MENU_GRASS`** is meadow's `background-1.png`. It is the title
  menu's ground and the shop screen's fallback background.

| Act | Theme | Boss (art / code) | Notes |
|---|---|---|---|
| 1 | meadow (`""`) | Great Mole: `assets/meadow/boss/mole-*` (drawn by `mole_hd.py`) / `scripts/bosses/mole.gd` | **Meadow-only:** block-1a..e, 2a..e, 3a..b; animated enemies from the user's sheet (beetle, rabbit, wasp, golem, ram, puffball, frog, mole, scarecrow); sprayer spray frames; charger dust; bomber cloud and fuse. **Shared:** its files are the fallback for every act and the title menu's ground (see above), so changes reach the menu and other acts. |
| 2 | ocean | Lighthouse: `assets/ocean/boss/lighthouse.png`, `fence-log.png` / `lighthouse.gd` (lamp, beam, code colours), `lighthouse_fence.gd` | Several enemies are single images. No sprayer art. The tide (`scripts/braid/braid_tide.gd`) is drawn in code. |
| 4 | robot | Vault: many sheets (`vault_closed`, `vault_rise`, `vault_walk_*`, `vault_stand_*`, `gate`, `keypad`) / `vault.gd` (~48 code colours), `vault_lasers.gd` | Has its own source pipeline: `pixel-art/vault-boss/`. Has the `"wall"` role (`wall-1a..e`, 64x16 lane walls) and `ROBOT_OUTLINE` (dropped automatically once photo-real). Only one block-1 tile. |

**Before you design anything, look at every PNG the act has** (contact
sheets help). The act's subjects, materials and dominant hues decide its
palette, ground and props.

---

## 4. The process

Work in `pixel-art/<ACT>/`.
- **Copy, don't edit:** start from copies of the junkyard's generic modules
  (`grade.py`, `pixr.py`, `upgrade.py`, `harmonize.py`, `build.py`,
  `mock.py`, `shop_mock.py`, `sheet.py`). Write act-specific ones
  (`palette.py`, `ground.py`, `bricks_hd.py`, `props_hd.py` if needed,
  `decals_hd.py`, `misc_hd.py`, `boss_hd.py`).
- **Leave `pixel-art/junkyard/` alone:** its output is installed and
  approved. If you factor shared code out, rebuild the junkyard and confirm
  its `out/` is **byte-identical**.

First, snapshot the act's current art into `pixel-art/<ACT>/orig/`
(environment/, enemies/, boss/). The build must always process from
`orig/`, never from `assets/`, so it can run again without grading twice.

### 4.1 Palette and grade

1. **Palette:** about 32 anchor colours in 6-9 ramps that fit the act.
   - Base them on the act's existing art and identity.
   - Include a dark INK (not pure black; it sets the grade's floor), a
     SHADOW and a light top.
   - Write `palette.png`, `palette_swatch.png` and `palette.gpl`.
2. **Grade:** copy `grade.py`. Its constants derive from `palette.py`.
   - Tune the strengths for the act: hue pull, chroma scale and knee, tone.
   - Keep the *soft* floor and ceiling. Mapping lightness linearly into
     INK..top lifted the darks and washed everything out.
   - Keep the S-curve mild.
3. **Mirror it in GDScript:** print the derived constants from Python
   (`FAMILY_HUES`, `L_INK`, `L_TOP`, `SHADOW_TINT`, `HIGHLIGHT_TINT`) and
   add a `GRADES` entry for the theme.
   - If you changed the grade's *formula* (not just its strengths), change
     `_apply_grade` to match **for this theme only**. The junkyard must not
     change.
   - Verify with an adapted `godot_checks/check_grade.gd`: Python and
     GDScript must agree within ~0.07 per channel on a spread of colours.

### 4.2 Ground (`background-1.png`)

This sets the act's look, so get it right first.
- **Size:** 2560x1440, **seamless** (every noise layer must wrap). Check by
  tiling it 2x2 and looking at the seams.
- **Build:** procedural layers of the act's own materials into a height
  field, then normals, cast shadows (wrapping), AO, specular and the grade.
  Aim for tens of thousands of colours.
  - Meadow ideas: grass blades and clumps, clover, bare dirt paths,
    pebbles, roots.
  - Ocean ideas: wet and dry sand, ripples, tide-pool water, shells,
    seaweed, foam lines.
  - Robot: whatever its current ground is, at photo-real detail (plating,
    seams, grates, oil, scuffs).
- **Balance:** busy enough to look real, but enemies and players must
  still pop off it, so keep high-contrast detail small and sparse.
- **Mood:** the user's original ground shows the intended mood; keep it.

**Checkpoint:** show the user the palette swatch, the ground next to their
original, and a strip mock *before* doing the rest, unless they told you to
go straight through.

### 4.3 Blocks

- **Variant 1:** `block-1<letter>.png`, 24px tiles mixed per 24px cell.
  - Rebuild them photo-real like `bricks_hd.py`: the act's material, no
    outline, recessed joints, grain, wear.
  - Make them darker or heavier than the floor.
  - Make several lettered variants so repetition doesn't show.
  - Robot also has `wall-1a..e` (64x16) lane walls; same treatment.
- **Variants 2 (64x64) and 3 (48x48):** pictures.
  - Run the user's own props through `photo_upgrade()`.
  - Build any new props with `pixr` (`props_hd.py` shows the pattern).
  - **Keep the canvas sizes exactly.**
  - A baked contact shadow is fine here: block collision is the node's
    `size` rect, not the pixels.
- **Walls in game:** adding the theme to `PHOTO_THEMES` makes variant-1
  walls drop the outline and cast the floor shadow automatically. Check it
  in a mock.

### 4.4 Shop and doors

- **Art:**
  - `roof-1` 128x328 (a ridge cap at the middle)
  - `store-mat-1` 48x96
  - `store-sign-1` 24x24 (fallback is `assets/misc/store-sign.png`)
  - `fence-1` 192x32 (the panes between lanes; see-through) and
    `fence-side-1` 32x192 (the same fence running up and down; without it
    the game turns `fence-1` on its side)
  - `door-1` 28x16
- **Building them:** rebuild them in the act's materials like `misc_hd.py`,
  or upgrade the user's versions.
- **Code colours:** the shop building and lane doors already go through
  `ActTheme.grade()`, so they pick up the act's `GRADES` entry. Check them
  in a mock against the graded art. Leave emissive colours (neon, LEDs)
  ungraded.

### 4.5 Decals

- **Five outline-free floor pictures,** `decal-1..5`, sized about 40-50 x
  26-32. They must melt into the ground: no outline, soft see-through INK
  shadows, the act's materials, graded.
- **The strips are shared by every act.** The 318 decal nodes already in
  `levels/braid/strips/` and `levels/braid/junctions/` will show the act's
  `decal-N` at the same spots, with the same `flip_h`.
- **Keep each variant's role:**

  | Variant | Junkyard | Kind | Weight |
  |---|---|---|---|
  | 1 | weeds | plant | 3 |
  | 2 | flowers | plant | 2 |
  | 3 | oil stain | flat | 2 |
  | 4 | scrap bits | flat | 2 |
  | 5 | dry grass | plant | 2 |

  - Plants were placed preferring the foot of walls.
  - Each act's art for a variant should suit those spots.
- **Placement:** don't re-scatter or move nodes unless the user asks.
  `scatter_decals.py` only fills pieces that have none.

### 4.6 Enemies

- **Treatment:** use the `actor_upgrade()` recipe in `harmonize.py`:
  - a dark rim instead of the black outline (kept for readability on the
    busy ground)
  - silhouette volume and per-part domes
  - occlusion and a light rim on the top-left edges
  - relief and metal glints
  - grime and texture **keyed to each pixel's original colour**, so
    animation frames don't shimmer
  - base dirt, then the grade
- **Tune per act:** the rim, volume and glints suit metal junk. Fur, fish
  scales, slime or chrome robots may need different strengths or extra
  material cues (wet sheen for ocean, panel lines for robot). Change these
  via parameters, not by editing the junkyard's defaults.
- **Never bake a shadow into an enemy sprite, and never change its alpha:**
  - Hitboxes come from each texture's opaque rect
    (`ActTheme.used_rect` / `get_used_rect`).
  - Sprites flip as enemies turn.
  - Assert per file that the output alpha equals the original alpha.
- **Shadows are drawn in code:** adding the theme to `PHOTO_THEMES` gives
  every enemy a `ContactShadow`. Check every kind the act uses, including
  meadow-fallback kinds (Ocean's sprayer is meadow art, so ungraded there).
  Report those gaps; ask before copying graded fallbacks into the act.
  Adapt `godot_checks/check_enemies.gd`.
- **Frame stability:** unmoved pixels between consecutive frames should
  change by only ~1-2%.
- **Readability:** check in a mock that every enemy reads instantly on the
  new ground.
- **States:** the red hit flash, elite crown and ice-cube freeze must still
  read.

### 4.7 Boss

- **Upgrade or rebuild in the user's design.** `boss_hd.py` read the
  Crusher's parts from their colours and positions, rebuilt it as a lit
  height field, added material cues, and turned the outline into a dark
  rim.
- **Use the boss grade:** the boss stays the act's most saturated thing
  (`chroma_knee=0.17, chroma_scale=1.0`).
- **Robot's vault:** it has its own pipeline (`pixel-art/vault-boss/`).
  Either post-process its `out/` through an upgrade and the robot grade, or
  build the upgrade into that pipeline. Keep every sheet's frame layout and
  size identical.
- **Code-drawn boss parts** (lighthouse beam and lamp, vault lasers, keypad,
  gate, fence) go through `ActTheme.grade()`. Leave emissive light and
  laser colours ungraded.
- **The boss's shadow is drawn in code,** falling bottom-right on screen
  however the boss turns (see `crusher.gd`).
  - First check where the boss's hitbox comes from; don't bake a shadow if
    it's taken from the pixels.
  - Baked lighting rotates with a rotating boss; that's accepted.

### 4.8 Easy to forget

- **Code colours:** grep the act's scripts and the shared Braid scripts for
  `Color(`, `Color8(` and `Color.html`.
  - Candidates: `braid_favour.gd` (favour / airstrike plates),
    `braid_turret.gd`, `braid_tide.gd`, `braid_spawn.gd`, `braid_strip.gd`,
    `braid_junction.gd`, `boss_intro.gd`, `boss_rampage.gd`, and
    braid_block's fence/seal styles.
  - Grade world colours, not UI or HUD colours.
  - The junkyard pass left the turrets and favour plates untouched. If you
    do them, ask whether the junkyard should get the same.
- **Shared art in `assets/misc/`** is used by every act: explosions,
  fireballs, ice cubes, fire trails and scorch, target marker, mounted
  turret, bonfire, the store-sign fallback.
  - Don't grade it in place for one act.
  - If it clashes, ask the user: per-act copies through an `ActTheme` role,
    or leave it.
- **The arena** (`scripts/game.gd`) uses the same themes (no decals there);
  check it looks right.
- **Out of scope unless asked:** player skins, UI, pickups, projectiles.
  - Players got no contact shadow in the junkyard. If they now look like
    they float next to shadowed enemies, say so in your report; don't
    change it unasked.
- **New PNGs need `.import` files.** Let Godot make them (`--import` in the
  scratch copy), then copy them back. Never copy a sibling's `.import`
  file: duplicate UIDs.

---

## 5. Pitfalls already hit (don't repeat them)

- **Name shadowing:** a local helper named `grade()` in `harmonize.py`
  shadowed the imported act grade, so nothing was graded. Grep that the act
  grade is really applied, and spot-check output colours.
- **Quantizing or blurring:** rejected outright. Keep full colour depth.
- **Wash-out:**
  - from compressing lightness linearly into INK..top (use the soft
    floor/ceiling)
  - from `pixr` photo mode's linear lighting lifting shadows (use
    `light ** contrast`)
- **Cast shadows running off the canvas:** steepen `SHADOW_LIGHT` and fade
  shadows with distance.
- **Pillow `ImageDraw` on RGBA replaces pixels instead of blending:** draw
  onto a separate layer and `alpha_composite` it.
- **Grading twice:** always build from `orig/`.
- **GDScript:**
  - The `Enemy` base can't declare `const ActTheme` (subclasses do); use an
    inline `preload`.
  - A local variable named `sign` shadows a builtin.
  - Inner classes can't see the outer script's consts; pass values in.
  - Type-infer carefully (`var x: float = ...`).
- **Two copies of the grade:** `grade.py` and `ActTheme.GRADES` must stay in
  sync. Re-run the parity check after any change.

---

## 6. Verifying

The user usually has the Godot editor open, and it can save stale copies of
scripts over your edits.
- **Before you finish:** grep that your earlier script edits are still there.
- **Run Godot only in a scratch copy:**

```bash
SC=<your scratchpad>/proj
mkdir -p $SC && rsync -a --delete --exclude .git --exclude build \
  --exclude .godot/editor --exclude pixel-art /mnt/nfs/ezra/gameinprogress/ $SC/
# Give the copy its own user dir (in project.godot under [application]) so it
# never touches the user's saves/settings:
#   config/use_custom_user_dir=true
#   config/custom_user_dir_name="photo_real_scratch"
# Later syncs: add --exclude project.godot --exclude <your checks folder>
cd $SC
~/apps/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --import
~/apps/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://tests/run_tests.gd
```

All tests must pass (63 at the end of the junkyard pass). Also check:
- **Parity:** the grade parity check passes for the act, and the junkyard's
  is unchanged.
- **Enemies:** every enemy kind gets a `ContactShadow` in this act only.
  Hitboxes are unchanged. Output alpha matches `orig/` exactly.
- **Decals:** they resolve to the act's art in a built level (adapt
  `check_decals.gd`).
- **Art:** the ground tiles seamlessly; block, prop and sheet sizes are
  unchanged.
- **Mocks** of a strip, the shop, an enemy showcase and the boss, each
  before/after on the new ground.

---

## 7. Finishing

- **Install:** `python3 build.py --install` copies `out/` into
  `assets/<ACT>/`.
- **Commits and branches:** don't commit unless the user asks. Leave the
  user's unrelated working-tree changes alone.
- **Memory:** record what you built and your unconfirmed calls in a memory
  file, like `junkyard-art-pass.md`, and link it from `MEMORY.md`.
- **Report to the user:**
  - the before/after images (absolute paths)
  - what changed
  - what you checked and the results
  - your design calls they haven't confirmed (palette, ground layers, grade
    strengths, redrawn pieces)
  - anything left untouched (shared misc art, turrets, favour plates,
    meadow fallbacks), with a reason
