extends "res://scripts/tutorial/lessons/next_door.gd"
## Airstrike pads: everyone calls an airstrike on the lane next door, from the
## pad by the first fence.

const BraidFavour := preload("res://scripts/braid/braid_favour.gd")

## The pad recharges in this many seconds, for now.
const RECHARGE := 2.0
## Seconds from calling one until its last bombs have gone off.
const LANDING := BraidTuning.FAVOUR_WARNING + BraidTuning.FAVOUR_COLUMNS * BraidTuning.FAVOUR_COLUMN_GAP + 0.5
## The neighbour keeps this near the middle of where the bombs fall (px).
const BEAT := 60.0

var _pad: Node2D
var _last_call := -INF


func _init() -> void:
	title = "Airstrike Pads"
	picture = "airstrike"
	text = ["Stand on the glowing pad beside a fence and hold {X}: an airstrike carpets the lane on the other side. It only hurts enemies.",
		"Then the pad needs %d seconds to recharge." % int(BraidTuning.FAVOUR_RECHARGE)]
	task = "Hold {X} on the pad to call an airstrike"
	keyboard = "hold E"
	goal = 1
	starts = 3560.0
	barrier_at = 4592.0
	row = 110.0
	enemies_from = 3340.0
	enemies_to = 4000.0


func prepare() -> void:
	_pad = game.our_pads()[0]
	_pad.recharge_time = RECHARGE
	game.show_pad(_pad, true)
	var target := game.level.progress(_pad.crush_rect().get_center())
	beat_from = target - BEAT
	beat_to = target + BEAT
	super()


## Whoever else is on the pad holding the button called it too.
func airstrike_called(player: Player, pad: Node2D) -> void:
	_last_call = game.time
	count(player)
	for p: Player in game.all_players:
		if p != player and not p.is_dead() and p.interact_held() \
				and p.global_position.distance_to(pad.global_position) <= BraidFavour.RADIUS + 10.0:
			count(p)


## The last one's bombs land first.
func is_finished() -> bool:
	return skipped or (super() and game.time > _last_call + LANDING)


func draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if running and not _pad.used and not anyone_near(_pad.global_position, 24.0):
		draw_pointer(canvas, _pad.global_position - Vector2(0, 16))
