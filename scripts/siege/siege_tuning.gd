extends RefCounted
## Siege mode's numbers (scripts/siege/siege_game.gd). All first drafts,
## unplaytested (2026-12-12): tune here.
##
## Distances are world pixels (the 640x360 pixel-art view). The map is a
## shared hub with the crystal at (0, 0) and a lane per squad (at least 2)
## running out of it: see siege_map.gd.

# --- Run ----------------------------------------------------------------------

## Waves in a run (the standard run's 20; its boss slots become big waves).
const WAVES := 20
## Waves per act. After each act: a Class Mod pick, the crystal heals to
## full, every lane grows a piece and the build cap rises.
const WAVES_PER_ACT := 5
## A boss slot of the standard run (no bosses in Siege yet) becomes a big
## wave: the wave before's enemies, this many times over.
const BIG_WAVE_COUNT := 1.35
## Seconds of build phase before each wave (the first is longer).
const BUILD_TIME := 45.0
const FIRST_BUILD_TIME := 90.0
## Seconds a player holds Y (Enter on the keyboard) to say they're ready.
const READY_HOLD := 0.6
## The local game's lanes (one squad): east and west.
const LOCAL_LANES := 2
## Enemy count is multiplied by this per lane beyond the first (a squad that
## holds two lanes faces a bit more than one arena wave, split between them).
const EXTRA_LANE_COUNT := 0.35

# --- Crystal and gates ------------------------------------------------------------

const CRYSTAL_HP := 1500
const CRYSTAL_RADIUS := 20.0
## The share of its max health the crystal heals after a normal wave (it
## heals fully at the end of an act).
const CRYSTAL_WAVE_HEAL := 0.25
const GATE_HP := 500
## A gate under this share of its health flashes on the HUD.
const GATE_WARN := 0.5

# --- Build points and the build cap -------------------------------------------------

const START_BP := 120
## Every wave's income: BP_PER_WAVE + BP_PER_WAVE_STEP x the wave's number.
const BP_PER_WAVE := 40
const BP_PER_WAVE_STEP := 10
## BP for every enemy killed in your lane (an elite or brute: BIG_KILL_BP).
const KILL_BP := 1
const BIG_KILL_BP := 3
## Defense units: the build cap, per squad.
const DU_START := 30
const DU_PER_ACT := 10
## Selling refunds everything spent if the defense was placed or upgraded in
## this build phase, else this share.
const SELL_SHARE := 0.6
## Rebuilding a destroyed defense from its rubble costs this share of what
## was spent on it.
const REBUILD_SHARE := 0.5

# --- Repairs ------------------------------------------------------------------

## Holding X beside a damaged defense or gate during a wave mends this share
## of its max health a second, for REPAIR_BP_PER_SECOND (Engineers twice as
## fast: same price per health).
const REPAIR_RATE := 0.10
const REPAIR_BP_PER_SECOND := 1.0
const ENGINEER_REPAIR_MULT := 2.0
## Reach (centre to edge) for repairing and rebuilding.
const REPAIR_REACH := 26.0
## Holding X over rubble this long rebuilds it.
const REBUILD_HOLD := 1.0

# --- Building -----------------------------------------------------------------

## Every defense fills a square this big, snapped to GRID.
const FOOTPRINT := 32.0
const GRID := 16.0
## The build cursor sits this far out along the player's aim (controllers).
const CURSOR_REACH := 30.0
## The keyboard player's mouse cursor is kept within this of them.
const MOUSE_REACH := 90.0
## Nothing can be built this close to the crystal's centre, a gate or a
## lane's spawn area.
const CRYSTAL_CLEAR := 44.0
const GATE_CLEAR := 48.0

# --- Enemies ------------------------------------------------------------------

## Enemy damage to defenses, the crystal and gates (contact, bullets,
## blasts) grows with the wave: x 1 + this x (enemy health multiplier - 1).
const ENEMY_DAMAGE_SCALING := 0.6
## Touching enemies wear structures down every CONTACT_TICK seconds by their
## contact_damage x STRUCTURE_DAMAGE (enemies that only hurt by contact with
## their attacks count as 1).
const CONTACT_TICK := 0.5
const STRUCTURE_DAMAGE := 2.0
## Enemies re-pick what they're after this often (seconds, staggered).
const RETARGET := 0.3
## An enemy that hasn't come nearer the crystal (or what it's after) for
## this long, with nothing to fight, is nudged onto the flow.
const STUCK_TIME := 6.0
## Waves end when every enemy is dead. If spawning finished this long ago
## and nothing died since, the stragglers are pulled to their lane's gate.
const STRAGGLER_TIME := 40.0

# --- Flow field ---------------------------------------------------------------

const FLOW_CELL := 16.0
## Step costs: open floor, a cell beside a wall (keeps paths off walls), a
## cell a blocking defense or gate fills (enemies go round if they can).
const STEP_COST := 2
const WALL_SIDE_COST := 3
const BLOCKER_COST := 90
## Seconds between flow rebuilds when defenses change.
const FLOW_REBUILD_DELAY := 0.15
