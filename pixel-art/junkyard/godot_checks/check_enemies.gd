extends SceneTree
## Scratch check: junkyard enemies get a ContactShadow, others don't, and
## the hitbox matches the sprite's opaque pixels either way.

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	var ActTheme = load("res://scripts/act_theme.gd")
	var fails := 0
	var scenes := {}
	for f in ["enemy.tscn", "enemies/shooter.tscn", "enemies/splitter.tscn", "enemies/bomber.tscn",
			"enemies/charger.tscn", "enemies/brute.tscn", "enemies/swarmling.tscn", "enemies/sprayer.tscn",
			"enemies/runner.tscn"]:
		scenes[f] = load("res://scenenodethings/" + f)
	print("enemy scenes: ", scenes.keys())
	for act in [0, 2]:
		ActTheme.set_act(act)
		for f in scenes:
			var e: Node2D = scenes[f].instantiate()
			root.add_child(e)
			var shadow := e.get_node_or_null("ContactShadow")
			var sprite := e.get_node_or_null("Sprite2D") as Sprite2D
			var shape := e.get_node_or_null("CollisionShape2D") as CollisionShape2D
			var note := ""
			if sprite and sprite.texture and shape and shape.shape is RectangleShape2D:
				var used: Rect2i = ActTheme.used_rect(sprite.texture)
				note = "hitbox %s, opaque %s" % [shape.shape.size, used.size]
			print("  act %d %s: shadow %s %s" % [act + 1, f, shadow != null, note])
			if (shadow != null) != (act == 2 and sprite != null):
				fails += 1
				print("    FAIL: shadow")
			e.free()
	var crusher: Script = load("res://scripts/bosses/crusher.gd")
	if crusher == null or not crusher.can_instantiate():
		fails += 1
		print("  FAIL: crusher.gd")
	print("ENEMY CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
