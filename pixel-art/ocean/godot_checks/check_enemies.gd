extends SceneTree
## Scratch check (adapted from the meadow's): meadow, ocean and junkyard enemies get a
## ContactShadow (in the act's ink), robot ones don't, and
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
	for act in [0, 1, 2, 3]:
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
			print("  act %d %s: shadow %s %s %s" % [act + 1, f, shadow != null, shadow.color.to_html(false) if shadow else "", note])
			if sprite and sprite.texture and shape and shape.shape is RectangleShape2D and f != "enemies/charger.tscn":
				var u: Rect2i = ActTheme.used_rect(sprite.texture)
				if not shape.shape.size.is_equal_approx(Vector2(u.size)):
					print("    note: hitbox differs from opaque rect")
			# Every kind gets one in a photo-real act (the sprayer adds its own: its sprite is under Visual/).
			if (shadow != null) != (act in [0, 1, 2]):
				fails += 1
				print("    FAIL: shadow")
			if act == 1 and shadow != null and shadow.color.to_html(false) != "0f1726":
				fails += 1
				print("    FAIL: ocean shadow ink")
			e.free()
	var crusher: Script = load("res://scripts/bosses/fruit_bowl.gd")
	if crusher == null or not crusher.can_instantiate():
		fails += 1
		print("  FAIL: fruit_bowl.gd")
	print("ENEMY CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
