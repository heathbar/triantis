extends RefCounted

const WAVES := 20
const WAVES_PER_ACT := 5
# The standard run's waves are made for a squad's guns alone. Here defenses
# shoot too, so its counts were far too quiet.
const ENEMY_COUNT := 3.0
# On top of the wave's own multiplier, which towers' and equipment's damage
# grow with: raising that instead would mostly cancel itself out.
const ENEMY_HEALTH := 3.0
# Past this many at once the frame rate suffers, so the rest of the wave
# waits outside until there's room.
const MOST_ALIVE := 250
# For picking up what the last enemies dropped.
const LOOT_TIME := 4.0
const BIG_WAVE_COUNT := 1.35
const BUILD_TIME := 45.0
const FIRST_BUILD_TIME := 90.0
const READY_HOLD := 0.6

const CRYSTAL_HP := 1500
const CRYSTAL_RADIUS := 20.0
const CRYSTAL_WAVE_HEAL := 0.25

# Build points, as one player alone would get them. Everyone has their own:
# holding a wave pays all the same, and an enemy pays by who hurt it.
const START_BP := 120
const BP_PER_WAVE := 40
const BP_PER_WAVE_STEP := 6
const KILL_BP := 0.4
const BIG_KILL_BP := 1.2
# After each wave everyone gets this much of what they've earned less than
# the best earner. So a lead is worth having but never runs away: it settles
# at about four waves' worth of the difference, and halves in three waves
# once the others keep up.
const CATCH_UP := 0.2
# The plates are as many however many play, so a squad's total grows by only
# this much for each extra player.
const SQUAD_BP := 0.2
# Enough for the dearest pair anyone starts with.
const LEAST_START_BP := 75
const SELL_SHARE := 0.6

const REPAIR_RATE := 0.25
const ENGINEER_REPAIR_MULT := 2.0
const REBUILD_HOLD := 1.0

const FOOTPRINT := 32.0
const PLATE_REACH := 24.0
const TAP_TIME := 0.25

const ENEMY_DAMAGE_SCALING := 0.6
const CONTACT_TICK := 0.5
const STRUCTURE_DAMAGE := 2.0
const RETARGET := 0.3
# A crowd can wedge itself in a gap or on a corner for good; whoever gets
# nowhere steps aside.
const STUCK_TIME := 1.5
const STUCK_DISTANCE := 8.0
const NUDGE_TIME := 0.5
const STRAGGLER_TIME := 40.0

const FLOW_CELL := 16.0
const STEP_COST := 2
# High enough that big enemies keep off corners they would catch on.
const WALL_SIDE_COST := 7
const BLOCKER_COST := 90
const FLOW_REBUILD_DELAY := 0.15
