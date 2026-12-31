extends "res://game/tutorial/lesson.gd"
## Equipment: everyone uses theirs, waits for it to recharge, and uses it
## again.

const Equipment := preload("res://game/equipment/equipment.gd")

## Enemies to use it on come in here (progress).
const FIELD_FROM := 1930.0
const FIELD_TO := 2540.0
## It recharges in this many seconds, for now.
const RECHARGE := 4.0


func _init() -> void:
	title = "Equipment"
	picture = "equipment"
	text = ["{LT} uses your equipment. Every class starts with its own.",
		"Then it recharges: the disc by your hearts fills up, and the wrench comes back when it's ready. The Engineering stat speeds that up."]
	task = "Use your equipment twice"
	keyboard = "F"
	goal = 2
	starts = 2060.0


func note_for(player: Player) -> String:
	var equipment := Equipment.find(player.equipment_id)
	var blurb: String = equipment.get("blurb", "")
	if game.all_players.size() > 2:
		blurb = blurb.get_slice(". ", 0)  # (their chips are narrow)
	return "%s: %s" % [equipment.get("name", ""), blurb]


func begin() -> void:
	for player: Player in game.all_players:
		player.recharge_equipment()
		player.equipment_used.connect(_on_used.bind(player))
	var enemies := send_enemies(game.OURS, FIELD_FROM, FIELD_TO, game.all_players.size() + 1)
	enemies.every = 1.5


func end() -> void:
	for player: Player in game.all_players:
		player.equipment_used.disconnect(_on_used.bind(player))


func _on_used(_deployed: Node, player: Player) -> void:
	player.equipment_cooldown = minf(player.equipment_cooldown, RECHARGE)
	player.equipment_cooldown_total = player.equipment_cooldown
	count(player)
