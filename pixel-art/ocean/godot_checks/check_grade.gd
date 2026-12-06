extends SceneTree
## Scratch check (not part of the project; adapted from the meadow's):
## ActTheme.grade matches pixel-art/ocean/grade.py for the ocean (act 2) and
## still matches the meadow's and junkyard's grade.py; the robot is
## unchanged; walls cast floor shadows only in the photo-real acts, in the
## act's ink; the shop signs and roof pick the right art.

var _ran := false

const MEADOW := [[Color8(107, 84, 61), Vector3(105.1, 84.3, 62.2)], [Color8(92, 61, 36), Vector3(88.2, 59.5, 36.9)], [Color8(255, 255, 255), Vector3(228.8, 226.7, 218.9)], [Color8(0, 0, 0), Vector3(26.4, 27.3, 25.9)], [Color8(242, 56, 115), Vector3(231.5, 91.8, 118.8)], [Color8(84, 138, 56), Vector3(91.1, 141.1, 64.1)], [Color8(60, 90, 200), Vector3(64.7, 95.9, 186.5)], [Color8(200, 180, 40), Vector3(209.3, 184.9, 72.8)], [Color8(128, 128, 128), Vector3(132.8, 132.7, 132.3)], [Color8(30, 160, 120), Vector3(55.4, 164.6, 124.0)]]
const OCEAN := [[Color8(107, 84, 61), Vector3(105.7, 83.6, 63.9)], [Color8(92, 61, 36), Vector3(87.4, 59.4, 38.2)], [Color8(255, 255, 255), Vector3(228.1, 235.3, 233.5)], [Color8(0, 0, 0), Vector3(19.3, 21.1, 23.9)], [Color8(242, 56, 115), Vector3(232.0, 92.2, 113.9)], [Color8(84, 138, 56), Vector3(89.5, 141.3, 65.4)], [Color8(60, 90, 200), Vector3(60.9, 96.7, 186.4)], [Color8(200, 180, 40), Vector3(208.4, 185.6, 75.2)], [Color8(128, 128, 128), Vector3(132.4, 132.8, 132.7)], [Color8(30, 160, 120), Vector3(66.7, 164.0, 116.5)]]
const JUNKYARD := [[Color8(107, 84, 61), Vector3(104.6, 84.3, 63.3)], [Color8(92, 61, 36), Vector3(88.2, 58.8, 39.5)], [Color8(255, 255, 255), Vector3(231.0, 229.2, 224.8)], [Color8(0, 0, 0), Vector3(23.4, 21.7, 22.3)], [Color8(242, 56, 115), Vector3(227.1, 97.5, 115.4)], [Color8(84, 138, 56), Vector3(101.0, 138.5, 65.0)], [Color8(60, 90, 200), Vector3(45.7, 102.0, 179.2)], [Color8(200, 180, 40), Vector3(209.0, 184.5, 86.3)], [Color8(128, 128, 128), Vector3(132.7, 132.6, 132.4)], [Color8(30, 160, 120), Vector3(89.4, 161.0, 108.0)]]


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	var ActTheme = load("res://scripts/act_theme.gd")
	var fails := 0
	for pair_set in [[0, MEADOW], [1, OCEAN], [2, JUNKYARD]]:
		ActTheme.set_act(pair_set[0])
		print("theme '%s'" % ActTheme.current)
		var worst := 0.0
		for pair in pair_set[1]:
			var c: Color = ActTheme.grade(pair[0])
			var got := Vector3(c.r * 255.0, c.g * 255.0, c.b * 255.0)
			var off: float = maxf(maxf(absf(got.x - pair[1].x), absf(got.y - pair[1].y)), absf(got.z - pair[1].z))
			worst = maxf(worst, off)
			print("  %s -> %s (python %s) off %.2f" % [pair[0].to_html(false), got, pair[1], off])
			if off > 0.07 * 255.0:
				fails += 1
		print("  worst channel off %.2f / 255" % worst)
	# The robot has no grade: colours unchanged.
	for act in [3]:
		ActTheme.set_act(act)
		if ActTheme.grade(Color8(107, 84, 61)) != Color8(107, 84, 61):
			fails += 1
			print("  FAIL: act %d colours changed" % (act + 1))
	# No theme at all (menus, tests) is the meadow.
	ActTheme.reset()
	print("  no theme: current '%s', photo_real %s" % [ActTheme.current, ActTheme.photo_real()])
	if not ActTheme.photo_real():
		fails += 1
	# Floor shadows: meadow, ocean and junkyard walls get one, robot walls don't.
	var Block = load("res://scripts/braid/braid_block.gd")
	for act in [0, 1, 2, 3]:
		ActTheme.set_act(act)
		var b: StaticBody2D = Block.new()
		root.add_child(b)
		var shadows := b.get_children(true).filter(func(n: Node) -> bool: return not (n is CollisionShape2D))
		var ink := ""
		if not shadows.is_empty():
			ink = shadows[0].color.to_html(false)
		print("  act %d wall: %d floor shadow nodes %s" % [act + 1, shadows.size(), ink])
		if shadows.size() != (1 if act in [0, 1, 2] else 0):
			fails += 1
		if act == 0 and ink != "1a2019":
			fails += 1
			print("  FAIL: meadow floor shadow ink")
		if act == 1 and ink != "0f1726":
			fails += 1
			print("  FAIL: ocean floor shadow ink")
		if act == 2 and ink != "1e1619":
			fails += 1
			print("  FAIL: junkyard floor shadow ink changed")
		b.free()
	for path in ["res://scripts/braid/braid_shop_building.gd", "res://scripts/braid/braid_door.gd",
			"res://scripts/bosses/fruit_bowl.gd", "res://scripts/bosses/crusher.gd",
			"res://scripts/bosses/lighthouse.gd", "res://scripts/bosses/lighthouse_fence.gd"]:
		var s: Script = load(path)
		if s == null or not s.can_instantiate():
			fails += 1
			print("  FAIL: ", path)
	var misc_sign: Texture2D = load("res://assets/misc/store-sign.png")
	for act in [0, 1, 2, 3]:
		ActTheme.set_act(act)
		var sign: Texture2D = ActTheme.environment("store-sign", misc_sign)
		var roof: Texture2D = ActTheme.environment("roof", null)
		print("  act %d store-sign: %s, roof %s %s, block-1 options %d" % [act + 1, sign.resource_path,
			roof.resource_path if roof else "-", roof.get_size() if roof else "",
			ActTheme.environment_options("block", null, 1).size()])
		var want: String = {0: "res://assets/meadow/environment/store-sign-1.png",
			1: "res://assets/ocean/environment/store-sign-1.png", 2: "res://assets/junkyard/environment/store-sign-1.png",
			3: "res://assets/misc/store-sign.png"}[act]
		if sign.resource_path != want:
			fails += 1
			print("  FAIL: store-sign should be ", want)
		if act == 1 and (roof == null or roof.get_size() != Vector2(128, 328)):
			fails += 1
			print("  FAIL: ocean roof")
	print("GRADE CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
