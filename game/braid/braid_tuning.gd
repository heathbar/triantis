@tool
extends RefCounted
## Nothing here changes the arena game.

const BAND_HEIGHT := 360.0
const OUTER_WALL := 16.0
const SCREEN_WIDTH := 640.0
const STRIP_LENGTH := 1280.0
## The same in every strip, so any strip can follow any other.
const DOOR_SLOT := Vector2(120.0, 240.0)
const DOOR_DEPTH := 32.0
## A player (26 px) gets 7 px either side, and enemy pathing (FLOW_CELL cells,
## walls padded FLOW_WALL_PAD) always finds a cell through a gap this wide. Big
## enemies (brutes, elites) may not fit: they steer round to another way or get
## stuck-nudged.
const MIN_CORRIDOR := 40.0

const WALL_LAYER := PhysicsLayers.WALLS
## Bodies can't pass fences, but shots can: they only stop at WALL_LAYER.
const FENCE_LAYER := PhysicsLayers.FENCES

const MAX_LANES := 4
const SEPARATOR := OUTER_WALL * 2.0
const SLOT_LENGTH := 1280.0
const FENCE_PANE := 192.0
const FENCE_POST := 32.0
const FENCE_INSET := 64.0
## So both lanes fit on screen.
const ZOOM_OUT := 0.5
const FAVOUR_HOLD := 1.0
const FAVOUR_CRUSH_SIZE := Vector2(240.0, 300.0)
const FAVOUR_WARNING := 0.9
const FAVOUR_COLUMNS := 4
const FAVOUR_ROWS := 3
const FAVOUR_COLUMN_GAP := 0.08
const FAVOUR_DAMAGE := 400
const FAVOUR_RECHARGE := 12.0

## Turret damage goes by the segment's enemy health multiplier, so it kills the
## same share of a lane at any wave.
const TURRET_PER_LANE_MIN := 1
const TURRET_PER_LANE_MAX := 2
const TURRET_PORT := 40.0
const TURRET_REACH := 22.0
const TURRET_EDGE_MARGIN := 0.1
const TURRET_DAMAGE := 6
const TURRET_INTERVAL := 0.08
const TURRET_SPREAD := 0.09
const TURRET_RANGE := 480.0
const TURRET_SHOT_SPEED := 640.0
const TURRET_KNOCKBACK := 4.0
const TURRET_SHOT_SIZE := Vector2(6, 2)

## Empty: Braid uses the shared numbers in equipment.gd, the same as the arena.
const EQUIPMENT_TUNING := {}

## So melee classes aren't punished for killing a splitter up close.
const SPLIT_GRACE := 1.2

## Players walk at 100, so squads have time to stop and fight instead of running.
const TIDE_SPEED := 40.0
const TIDE_START_GAP := 160.0
const TIDE_GATE_STOP := 56.0
## It ignores armour.
const TIDE_DAMAGE := 1
const TIDE_DAMAGE_INTERVAL := 1.0
const TIDE_PUSH_DEPTH := 6.0
const TIDE_SWALLOW_DEPTH := 12.0

const ACTS := 4
const SEGMENTS_PER_ACT := 4
const START_CALM_TIME := 5.0
const BOSS_WAVES: Array[int] = [4, 9, 14, 19]
const BRAID_BOSSES := {
	"crusher": "res://game/braid/bosses/braid_crusher.gd",
	"lighthouse": "res://game/braid/bosses/braid_lighthouse.gd",
	"mole": "res://game/braid/bosses/braid_mole.gd",
	"vault": "res://game/braid/bosses/braid_vault.gd",
}
const FALLBACK_BOSS := "crusher"
const BOSS_ADD_MULTIPLIER := {
	"crusher": 2.0,
}
const SEGMENT_LENGTHS: Array[float] = [2560.0, 3200.0]
## Openers and slow strips use up a chapter's tide time without making it any
## longer to fight through.
const SEGMENT_MIN_GROUND := 2560.0
const DIFFICULTY_FIRST := 1.5
const DIFFICULTY_LAST := 4.5
const CALM_CHANCE := 0.35
const STRIP_REPEATS := 2
const SEGMENT_WAVES: Array[int] = [0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13, 15, 16, 17, 18]
const ENEMY_DENSITY := 1.7
## Spread about so fights don't all happen facing right. Rolled in this order;
## one that can't happen right now (no room behind the squad, no door free) falls
## through to the vents ahead.
const BEHIND_SPAWN_SHARE := 0.3
const DOOR_SPAWN_SHARE := 0.3
const TIDE_SPAWN_SHARE := 0.25
const BEHIND_SPAWN_DEPTH := 160.0
const DOOR_SPOTS_TOP: Array[float] = [0.2, 0.7]
const DOOR_SPOTS_BOTTOM: Array[float] = [0.45, 0.95]
const DOOR_WIDTH := 28.0
const DOOR_EXIT_DEPTH := 8.0
## In rows, so they don't start piled on each other.
const DOOR_ROW := 2
const DOOR_ROW_TIME := 0.3
const DOOR_EMERGE_TIME := 0.3
const DOOR_WARNING := 0.9
const DOOR_HOLD_OPEN := 0.6
## Enemies shouldn't appear in or right by the tide.
const DOOR_TIDE_MARGIN := 160.0
const DOOR_MIN_PLAYER_DISTANCE := 96.0
const DOOR_AHEAD := 160.0
const SPAWN_SCREEN_MARGIN := 24.0
const SPAWN_AHEAD_MAX := 960.0
const SPAWN_GATE_MARGIN := 48.0

const ROOM_LENGTH := 1920.0
const ROOM_MIN_LANES := 2
## Room for squads to gather: the boss stays out of it.
const MOUTH_DEPTH := 192.0
const ROOM_ZOOM := 0.5

const FLOW_CELL := 16.0
const FLOW_INTERVAL := 0.2
const FLOW_BEHIND := 720.0
const FLOW_AHEAD := 1280.0
## So paths don't scrape walls.
const FLOW_WALL_PAD := 4.0

## With more lanes the corners' own arms already climb (lanes - 1) * BAND_HEIGHT,
## so slices get fewer strips to stay short.
const SLICE_STRIPS_BY_LANES: Array[int] = [1, 1, 0, 0]
## A little slower, since the screen shows about half as far ahead running up or
## down.
const VERTICAL_TIDE_FACTOR := 0.85
## The screen is only 360 tall, so this shows more of the lane ahead and behind.
const VERTICAL_ZOOM := 0.75
const VERTICAL_CAMERA_LEAD := 80.0

## At most 28, or two players against a lane's opposite walls would zoom the
## camera out.
const SCREEN_MARGIN := 24.0
