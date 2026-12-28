extends "res://scripts/tutorial/lessons/next_door.gd"
## Gun ports: a turret each, looking into the lane next door.


func _init() -> void:
	title = "Turrets"
	picture = "turret"
	text = ["Gun ports in the walls hold turrets: {X} gets on, {RS} aims across the next lane, {X} or {B} gets off.",
		"They never run out of ammo."]
	task = "Get on a turret with {X} and shoot 3 enemies"
	keyboard = "E gets on, E or Q gets off"
	goal = 3
	starts = 4780.0
	row = 200.0
	beat_from = 4720.0
	beat_to = 5120.0
	enemies_from = 4620.0
	enemies_to = 5230.0


func counts(_player: Player, _enemy: Enemy) -> bool:
	var shot := HitContext.by() if HitContext.kind() == &"shot" else null
	return shot != null and str(shot.get("source_kind")) == "gun_port"


func end() -> void:
	super()
	for turret in game.level.turrets:
		if is_instance_valid(turret.gunner):
			turret.gunner.set_mount(null)


func draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if running and not game.all_players.all(func(p: Player) -> bool: return p.is_mounted() or has_finished(p)):
		for turret: Node2D in game.level.turrets:
			if turret.lane == game.OURS and turret.gunner == null and not anyone_near(turret.seat(), 24.0):
				draw_pointer(canvas, turret.seat() - Vector2(0, 10))
