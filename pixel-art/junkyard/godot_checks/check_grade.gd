extends SceneTree
## Scratch check: ActTheme.grade matches pixel-art/junkyard/grade.py; walls
## cast floor shadows only in the junkyard; shop and door scripts load.

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	var ActTheme = load("res://scripts/act_theme.gd")
	var fails := 0
	var expect := [[Color8(107, 84, 61), Vector3(104.6, 84.3, 63.3)], [Color8(92, 61, 36), Vector3(88.2, 58.8, 39.5)],
		[Color8(255, 255, 255), Vector3(231.0, 229.2, 224.8)], [Color8(0, 0, 0), Vector3(23.4, 21.7, 22.3)],
		[Color8(242, 56, 115), Vector3(227.1, 97.5, 115.4)]]
	ActTheme.set_act(2)
	print("theme ", ActTheme.current)
	for pair in expect:
		var c: Color = ActTheme.grade(pair[0])
		var got := Vector3(c.r * 255.0, c.g * 255.0, c.b * 255.0)
		var off: float = (got - pair[1]).length()
		print("  %s -> %s (python %s) off %.2f" % [pair[0].to_html(false), got, pair[1], off])
		if off > 1.5:
			fails += 1
	ActTheme.set_act(0)
	if ActTheme.grade(Color8(107, 84, 61)) != Color8(107, 84, 61):
		fails += 1
		print("  FAIL: meadow colours changed")
	# Floor shadows: junkyard walls get one, meadow walls don't.
	var Block = load("res://scripts/braid/braid_block.gd")
	for act in [0, 2]:
		ActTheme.set_act(act)
		var b: StaticBody2D = Block.new()
		root.add_child(b)
		var shadows := b.get_children(true).filter(func(n: Node) -> bool: return not (n is CollisionShape2D))
		print("  act %d wall: %d floor shadow nodes" % [act + 1, shadows.size()])
		if shadows.size() != (1 if act == 2 else 0):
			fails += 1
		b.free()
	for path in ["res://scripts/braid/braid_shop_building.gd", "res://scripts/braid/braid_door.gd"]:
		var s: Script = load(path)
		if s == null or not s.can_instantiate():
			fails += 1
			print("  FAIL: ", path)
	ActTheme.set_act(2)
	print("  store-sign: ", ActTheme.environment("store-sign", null).resource_path)
	print("GRADE CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
