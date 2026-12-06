extends SceneTree
## Scratch check (not part of the project; adapted from the junkyard's):
## decals in a built Braid level: every act draws its own (ocean, junkyard
## and robot only variants 1-5; 6-7 are the meadow's own).

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	var ActTheme = load("res://scripts/act_theme.gd")
	var Gen = load("res://scripts/braid/braid_generator.gd")
	var Level = load("res://scripts/braid/braid_level.gd")
	var Decal = load("res://scripts/braid/braid_decal.gd")
	var Tuning = load("res://scripts/braid/braid_tuning.gd")
	var fails := 0
	for lanes in [1, 3]:
		for act in [0, 1, 2, 3]:
			ActTheme.set_act(act)
			var layout: Dictionary = Gen.act_layout(4242, act, Tuning.SEGMENTS_PER_ACT, lanes)
			var level: Node2D = Level.new()
			root.add_child(level)
			var problems: PackedStringArray = level.build(layout)
			var decals := level.find_children("*", "Node2D", true, false).filter(
				func(n: Node) -> bool: return n.get_script() == Decal)
			var blocks: int = level.wall_rects().size()
			var with_art := 0
			var base_variants := 0  # variants 1-5 (every decal act); 6-7 are the meadow's own
			var outside := 0
			var z_ok := 0
			for d: Node2D in decals:
				if act == 3 and d.texture() != null and not d.texture().resource_path.begins_with("res://assets/robot/"):
					fails += 1
					print("  FAIL: robot decal from ", d.texture().resource_path)
				if d.texture() != null:
					with_art += 1
				if d.variant <= 5:
					base_variants += 1
				if d.z_index == -1110 and not d.z_as_relative:
					z_ok += 1
				if not level.bounds.has_point(d.get_relative_transform_to_parent(level).origin):
					outside += 1
			var body_like := level.find_children("*", "CollisionObject2D", true, false).filter(
				func(n: Node) -> bool: return n.get_script() == Decal).size()
			print("lanes %d act %d (%s): %d decals, %d with art, %d z ok, %d outside bounds, %d walls, %d problems, %d bodies"
				% [lanes, act + 1, ActTheme.act_theme(act), decals.size(), with_art, z_ok, outside, blocks,
				   problems.size(), body_like])
			if decals.is_empty():
				fails += 1; print("  FAIL: no decals placed")
			if act in [1, 2, 3] and with_art != base_variants:
				fails += 1; print("  FAIL: act %d should draw exactly its variants 1-5 (%d)" % [act + 1, base_variants])
			if act == 0 and with_art != decals.size():
				fails += 1; print("  FAIL: meadow decals missing art")
			if z_ok != decals.size() or outside > 0 or body_like > 0:
				fails += 1; print("  FAIL: z / bounds / body")
			for p in problems:
				print("  problem: ", p)
			level.queue_free()
	# Turned strips: a lane running up keeps its decals inside its pieces.
	print("DECAL CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
