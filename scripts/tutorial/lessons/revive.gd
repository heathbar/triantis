extends "res://scripts/tutorial/lesson.gd"
## Reviving: a practice teammate each lies knocked out ahead. Up again they
## hop for joy, and fall over again until everyone has brought one back.

## Where they lie: along the lane (progress), and across it.
const ALONG: Array[float] = [2850.0, 2960.0, 3070.0, 3180.0]
const ROWS: Array[float] = [250.0, 110.0, 250.0, 110.0]
## Seconds one stays up before falling again.
const UP_TIME := 2.2

var _mates: Array[Player] = []
## Teammate -> seconds they've been up.
var _up := {}


func _init() -> void:
	title = "Revive Fallen Teammates"
	picture = "revive"
	text = ["Stand over a knocked-out player and hold {X} until the ring fills: they're back with one full heart.",
		"It works on other squads' players too, but not through walls or fences."]
	task = "Hold {X} over a knocked-out teammate"
	keyboard = "hold E"
	goal = 1
	starts = 2760.0
	barrier_at = 3312.0


func prepare() -> void:
	var characters := game.spare_characters()
	for i in game.all_players.size():
		var mate := game.add_extra(characters[i],
			game.level.point_at(game.OURS, ALONG[i], ROWS[i]),
			CharacterClasses.class_name_of(Global.CHARACTERS[characters[i]]["class"]))
		_mates.append(mate)
		_knock_out(mate)


func _knock_out(mate: Player) -> void:
	_up.erase(mate)
	mate.safe = false
	mate.take_hit(mate.max_health)
	mate.safe = true


func _physics_process(delta: float) -> void:
	if not running:
		return
	for mate in _mates:
		if not mate.is_dead():
			_up[mate] = float(_up.get(mate, 0.0)) + delta
			if _up[mate] > UP_TIME:
				_knock_out(mate)


## (Anyone counts: a real one too, if they need it.)
func player_revived(player: Player, reviver: Node) -> void:
	if player in _mates:
		player.toss(player.global_position, 0.4, 12.0, 0.0)
	count(reviver)


func end() -> void:
	for mate in _mates:
		game.remove_extra(mate)
	_mates.clear()


func draw_over(canvas: CanvasItem) -> void:
	for mate in _mates:
		# (With someone over them, the X bubble shows there instead.)
		if mate.is_dead() and not anyone_near(mate.global_position, 24.0):
			draw_pointer(canvas, mate.global_position - Vector2(0, 14))
