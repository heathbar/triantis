extends "res://tests/test_case.gd"
## Every squad's game must build the same level from the same seed, or the lanes
## won't line up between them.

const BraidGenerator := preload("res://game/braid/braid_generator.gd")


func test_same_seed_same_layout() -> void:
	for lanes in [1, 2, 4]:
		for act in 3:
			var a := BraidGenerator.act_layout(12345, act, 3, lanes)
			var b := BraidGenerator.act_layout(12345, act, 3, lanes)
			check(not a.is_empty(), "%d lanes, act %d: a layout" % [lanes, act + 1])
			check(a == b, "%d lanes, act %d: the same layout twice" % [lanes, act + 1])


func test_seeds_differ() -> void:
	var layouts := {}
	for layout_seed in 8:
		layouts[var_to_str(BraidGenerator.act_layout(layout_seed * 7777, 0, 3, 2))] = true
	check(layouts.size() > 1, "different seeds give different layouts")


func test_catalog_is_sorted() -> void:
	var names: Array[String] = []
	for strip in BraidGenerator.catalog():
		names.append(strip["name"])
	check(not names.is_empty(), "there are strips")
	var sorted := names.duplicate()
	sorted.sort()
	check(names == sorted, "strips are listed by name, the same on every machine")


func test_no_chapter_is_short() -> void:
	const BraidTuning := preload("res://game/braid/braid_tuning.gd")
	for lanes in [1, 2, 3, 4]:
		for layout_seed in 25:
			for act in 4:
				var layout := BraidGenerator.act_layout(layout_seed * 6151 + 3, act, BraidTuning.SEGMENTS_PER_ACT, lanes)
				var grounds := []
				for seg: Dictionary in layout["segments"]:
					var ground := 0.0
					for slot: Dictionary in seg["slots"]:
						if slot.has("corner"):
							ground += (lanes - 1) * BraidTuning.BAND_HEIGHT + BraidTuning.BAND_HEIGHT * PI / 4.0
						elif not slot.get("opener", false):
							ground += slot["length"]
					grounds.append(ground)
				check(grounds.min() >= BraidTuning.SEGMENT_MIN_GROUND,
					"%d lanes, seed %d, act %d: chapters of %s px" % [lanes, layout_seed, act + 1, grounds])


func test_every_lane_gets_turrets() -> void:
	const BraidTuning := preload("res://game/braid/braid_tuning.gd")
	for lanes in [1, 2, 3, 4]:
		for layout_seed in 6:
			for act in 4:
				var layout := BraidGenerator.act_layout(layout_seed * 4243 + 11, act, BraidTuning.SEGMENTS_PER_ACT, lanes)
				var seg_index := 0
				for seg: Dictionary in layout["segments"]:
					var per_lane := {}
					for slot: Dictionary in seg["slots"]:
						for t: Dictionary in slot.get("turrets", []):
							per_lane[t["lane"]] = per_lane.get(t["lane"], 0) + 1
							check(absi(int(t["lane"]) - int(t["target"])) == 1,
								"a turret fires into a neighbouring lane")
							check(BraidGenerator.has_plain_wall(slot, mini(t["lane"], t["target"])),
								"a turret's wall has plain wall")
					# A chapter with no plain wall for a turret goes without.
					for lane in lanes:
						var n: int = per_lane.get(lane, 0)
						var want_min := BraidTuning.TURRET_PER_LANE_MIN if lanes > 1 else 0
						var want_max := BraidTuning.TURRET_PER_LANE_MAX if lanes > 1 else 0
						var room := not BraidGenerator._turret_spots(seg["slots"], lane, lanes).is_empty() \
							or n > 0
						check(n <= want_max and (n >= want_min or not room),
							"%d lanes, seed %d, act %d, chapter %d, lane %d: %d turrets"
							% [lanes, layout_seed, act + 1, seg_index + 1, lane + 1, n])
					seg_index += 1


func test_fences_all_along() -> void:
	const BraidTuning := preload("res://game/braid/braid_tuning.gd")
	for lanes in [2, 3, 4]:
		for layout_seed in 6:
			for act in 4:
				var layout := BraidGenerator.act_layout(layout_seed * 977 + 5, act, BraidTuning.SEGMENTS_PER_ACT, lanes)
				for seg: Dictionary in layout["segments"]:
					for slot: Dictionary in seg["slots"]:
						# Openers alternate whole fences and plain wall.
						if slot.has("corner") or slot.get("slice", false) or slot.get("opener", false):
							continue
						for pair in lanes - 1:
							var seam: String = slot["seams"][pair]
							if seam == "junction":
								continue
							check(seam == "fence", "%d lanes, seed %d: a fence in every wall"
								% [lanes, layout_seed])
							check(slot.get("fence_half", {}).has(pair),
								"%d lanes, seed %d: a fence over half the slot" % [lanes, layout_seed])


func _solid_columns(art: Texture2D) -> int:
	var image := art.get_image()
	if image.is_compressed():
		image.decompress()
	var count := 0
	for x in image.get_width():
		var solid := 0
		for y in image.get_height():
			solid += int(image.get_pixel(x, y).a > 0.3)
		count += int(solid * 3 >= image.get_height())
	return count


func test_fences_draw_in_every_act() -> void:
	const ActTheme := preload("res://game/visuals/act_theme.gd")
	const BraidBlock := preload("res://game/braid/braid_block.gd")
	for act in 4:
		ActTheme.set_act(act)
		for look: Array in [["fence", Vector2(192, 32)], ["fence", Vector2(32, 192)], ["fence", Vector2(96, 24)],
				["fence", Vector2(16, 184)], ["fence", Vector2(40, 32)], ["seal", Vector2(16, 328)]]:
			var block := BraidBlock.new()
			block.style = look[0]
			block.size = look[1]
			add_child(block)
		await get_tree().process_frame
		await get_tree().process_frame
		check(ActTheme.optional_environment("fence") != null, "act %d: fence art" % (act + 1))
		var side := ActTheme.optional_environment("fence-side")
		check(side != null and side.get_width() == 32, "act %d: art for fences running up and down" % (act + 1))
		# It has to look about as wide as it is to bump into.
		var wide := 0
		for role in ["fence-side", "fence-bed"]:
			var art := ActTheme.optional_environment(role)
			if art:
				wide = maxi(wide, _solid_columns(art))
		check(wide >= 18, "act %d: fences running up and down fill their 32 px (%d)" % [act + 1, wide])
		for block in get_children():
			block.free()
	ActTheme.reset()
