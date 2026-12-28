extends "res://tests/test_case.gd"
## Every act's one sun: wall shadows merged into one, which wall edges are open
## ground, actors' and bosses' shadows, and the art they need
## (scripts/sun_shadows.gd, braid_block.gd, act_theme.gd).

const ActTheme := preload("res://scripts/act_theme.gd")
const SunShadows := preload("res://scripts/sun_shadows.gd")
const BraidBlock := preload("res://scripts/braid/braid_block.gd")
const BraidLevel := preload("res://scripts/braid/braid_level.gd")
const BraidGenerator := preload("res://scripts/braid/braid_generator.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")

const VaultArt := preload("res://scripts/bosses/vault_art.gd")
const CrusherGarage := preload("res://scripts/bosses/crusher_garage.gd")

const ACTS := 4
## The art each act's walls and fences are lit with, besides a shadow for every
## picture. (All of it's optional in the game: what's missing isn't drawn.)
const LIT_WITH := [["tuft", "wall-shadow", "fence-shadow", "fence-side-shadow"], ["tuft", "wall-shadow"],
	["tuft", "wall-shadow"], ["tuft", "block-front"]]


## How many of `shades`' rectangles with this alpha cover each pixel: Vector2i
## -> count.
func _covered(shades: Array, alpha: float) -> Dictionary:
	var out := {}
	for shade in shades:
		for r: Array in shade.rects:
			if not is_equal_approx(r[1], alpha):
				continue
			var box := Rect2i(r[0])
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					out[Vector2i(x, y)] = out.get(Vector2i(x, y), 0) + 1
	return out


## True if pixel (x, y) is in one of `casters`' shadows, each `reaches` long:
## some step of 0..reach px down and right puts the caster over it.
func _shaded(casters: Array, reaches: Array, x: int, y: int) -> bool:
	for i in casters.size():
		var c := Rect2i(casters[i][0])
		var from := maxi(0, maxi(x - c.end.x, y - c.end.y) + 1)
		var to := mini(reaches[i], mini(x - c.position.x, y - c.position.y))
		if from <= to:
			return true
	return false


func test_wall_shadows_are_one_shadow() -> void:
	# Walls that touch, stand close and cross the 512 px squares (and zero).
	var casters := [[Rect2(-40, -30, 64, 16), 11], [Rect2(24, -30, 16, 40), 13], [Rect2(-20, 0, 24, 24), 11],
		[Rect2(-40, -14, 8, 30), 11]]
	var beyond := [Rect2(30, 4, 40, 12), Rect2(-60, 20, 30, 40)]
	var shades := SunShadows.wall_shadows(casters, Color.BLACK, -5, beyond)
	for layer: Array in SunShadows.WALL_LAYERS:
		var reaches := []
		for c: Array in casters:
			reaches.append(SunShadows.FOOT if layer[0] == SunShadows.AT_FOOT else c[1] - layer[0])
		var got := _covered(shades, layer[2])
		var wrong := 0
		for y in range(-50, 60):
			for x in range(-70, 80):
				var want := true
				for dx in range(-layer[1], layer[1] + 1):
					want = want and _shaded(casters, reaches, x + dx, y)
				for hole: Rect2 in beyond:
					want = want and not Rect2i(hole).has_point(Vector2i(x, y))
				if got.get(Vector2i(x, y), 0) != (1 if want else 0):
					wrong += 1
		check_eq(wrong, 0, "alpha %s: shadow exactly where a wall casts it, never twice" % layer[2])
	for shade in shades:
		shade.free()


func test_open_edges() -> void:
	ActTheme.set_act(0)
	var level := Node2D.new()
	add_child(level)
	var blocks: Array[BraidBlock] = []
	# A wall with another against part of its right side (but for a crack 1 px
	# wide), and one off by itself.
	for r: Rect2 in [Rect2(-32, 0, 64, 16), Rect2(33, -8, 16, 48), Rect2(-200, -100, 24, 24)]:
		var block := BraidBlock.new()
		block.position = r.position
		block.size = r.size
		level.add_child(block)
		blocks.append(block)
	var beyond := [Rect2(-64, -20, 64, 20)]
	for time in 2:  # (the second time replaces the first's shadow)
		SunShadows.light_walls(level, blocks, [], Color.BLACK, -5, beyond)
	check_eq(blocks[0].open_edges[SIDE_RIGHT], [] as Array[Vector2], "covered by the other wall")
	check_eq(blocks[0].open_edges[SIDE_TOP], [Vector2(32, 64)] as Array[Vector2], "no ground past its left half")
	check_eq(blocks[0].open_edges[SIDE_BOTTOM], [Vector2(0, 64)] as Array[Vector2], "all of it")
	check_eq(blocks[1].open_edges[SIDE_LEFT], [Vector2(0, 8), Vector2(24, 48)] as Array[Vector2], "above and below it")
	check_eq(blocks[2].open_edges[SIDE_LEFT], [Vector2(0, 24)] as Array[Vector2], "all round")
	for block in blocks:
		check(not block.own_shadow, "the level casts it")
	var shades := level.get_children(true).filter(func(n: Node) -> bool: return n is SunShadows.Shade)
	var seen := {}
	for shade: Node in shades:
		var where := Vector2i((shade.rects[0][0].position / SunShadows.CHUNK).floor())
		check(not seen.has(where), "one shadow for each square")
		seen[where] = true
	level.free()
	ActTheme.reset()


func test_outside_is_what_the_ground_leaves() -> void:
	var area := Rect2(-20, -10, 100, 60)
	var ground := [Rect2(-10, 0, 40, 20), Rect2(30, 10, 60, 20), Rect2(0, 5, 10, 60)]
	var rects := SunShadows.outside(area, ground)
	var wrong := 0
	for y in range(-10, 50):
		for x in range(-20, 80):
			var p := Vector2(x + 0.5, y + 0.5)
			var on_ground := ground.any(func(r: Rect2) -> bool: return r.has_point(p))
			if rects.filter(func(r: Rect2) -> bool: return r.has_point(p)).size() != (0 if on_ground else 1):
				wrong += 1
	check_eq(wrong, 0, "every pixel off the ground once, and none on it")
	check_eq(SunShadows.outside(area, []), [area] as Array[Rect2], "no ground: all of it")


func test_nothing_grows_or_falls_past_the_edge_of_a_level() -> void:
	ActTheme.set_act(0)
	for lanes in [1, 3]:
		var level := BraidLevel.new()
		add_child(level)
		level.build(BraidGenerator.act_layout(77, 0, BraidTuning.SEGMENTS_PER_ACT, lanes), true)
		var ground := level.pieces.map(func(p: Dictionary) -> Rect2: return p["rect"])
		var astray := 0
		var open := 0
		for block: BraidBlock in level._blocks():
			var r := level._rect_of(block)
			for side: Side in block.open_edges:
				for s: Vector2 in block.open_edges[side]:
					open += 1
					var along := (s.x + s.y) / 2.0
					var beside: Vector2 = {
						SIDE_TOP: Vector2(r.position.x + along, r.position.y - 0.5),
						SIDE_BOTTOM: Vector2(r.position.x + along, r.end.y + 0.5),
						SIDE_LEFT: Vector2(r.position.x - 0.5, r.position.y + along),
						SIDE_RIGHT: Vector2(r.end.x + 0.5, r.position.y + along),
					}[side]
					if not ground.any(func(g: Rect2) -> bool: return g.has_point(beside)):
						astray += 1
		check(open > 100, "%d lanes: there are open edges" % lanes)
		check_eq(astray, 0, "%d lanes: none of them faces the void" % lanes)
		var in_void := 0
		var void_rects := SunShadows.outside(level.bounds.grow(64.0), ground)
		for shade: Node in level.get_children(true).filter(func(n: Node) -> bool: return n is SunShadows.Shade):
			for r: Array in shade.rects:
				in_void += void_rects.filter(func(v: Rect2) -> bool: return v.intersects(r[0])).size()
		check_eq(in_void, 0, "%d lanes: no shadow falls in the void" % lanes)
		level.free()
	ActTheme.reset()


func test_every_act_has_its_light() -> void:
	var shades := {}
	for act in ACTS:
		ActTheme.set_act(act)
		check(ActTheme.SUNLIT.has(ActTheme.current), "act %d: what's the light like?" % (act + 1))
		for key in ["sun", "shade", "course"]:
			check(ActTheme.sunlight().has(key), "act %d: no %s" % [act + 1, key])
		shades[ActTheme.shadow_ink()] = true
		check(ActTheme.shadow_ink().get_luminance() < 0.15, "act %d: its shade is dark" % (act + 1))
	check_eq(shades.size(), ACTS, "each has its own")
	ActTheme.reset()


func test_a_level_casts_its_walls_shadows() -> void:
	for act in ACTS:
		ActTheme.set_act(act)
		var level := BraidLevel.new()
		add_child(level)
		level.build(BraidGenerator.act_layout(4242, act, BraidTuning.SEGMENTS_PER_ACT, 2), true)
		var own := 0
		for block: BraidBlock in level._blocks():
			if block.style == "wall" and block.variant == 1:
				own += block.get_children(true).filter(func(n: Node) -> bool: return n is SunShadows.Shade).size()
		check_eq(own, 0, "act %d: no wall casts its own as well" % (act + 1))
		var shades := level.get_children(true).filter(func(n: Node) -> bool: return n is SunShadows.Shade)
		check(shades.size() > 0, "act %d: the level casts them" % (act + 1))
		level.free()
	ActTheme.reset()


func test_a_wall_by_itself_casts_one() -> void:
	for act in ACTS:
		ActTheme.set_act(act)
		var block := BraidBlock.new()
		add_child(block)
		block.size = Vector2(48, 32)
		block.size = Vector2(64, 32)
		var parts := block.get_children(true).filter(func(n: Node) -> bool:
			return not n is CollisionShape2D and not n.is_queued_for_deletion())
		check_eq(parts.size(), 1, "act %d: one shadow, however often it changed" % (act + 1))
		check(parts[0] is SunShadows.Shade, "act %d: the kind a level casts" % (act + 1))
		check_eq(parts[0].color, ActTheme.shadow_ink(), "act %d: in its ink" % (act + 1))
		block.free()
	ActTheme.reset()


func test_every_picture_has_its_shadow() -> void:
	for act in ACTS:
		ActTheme.set_act(act)
		var folder := "pixel-art/" + ActTheme.act_theme(act)
		for variant in [2, 3]:
			for art: Texture2D in ActTheme.optional_environment_options("block", variant):
				var shadow := ActTheme.companion(art, "block-shadow")
				var file := art.resource_path
				check(shadow != null, "%s: no shadow (make it with %s/cast_shadows.py)" % [file, folder])
				if shadow == null:
					continue
				check(shadow.get_width() >= art.get_width() and shadow.get_height() >= art.get_height(),
					"%s: its shadow is cut off" % file)
				check_eq(_colour_of(shadow), ActTheme.shadow_ink(), "%s: its shadow is the colour of the rest" % file)
		if "wall-shadow" in LIT_WITH[act]:  # (its walls end in leaves, or in loose sheets)
			for art: Texture2D in ActTheme.optional_environment_options("wall", 1):
				check(ActTheme.companion(art, "wall-edge") != null,
					"%s: no edge (make it with %s/walls_hd.py)" % [art.resource_path, folder])
		for role: String in LIT_WITH[act]:
			var art := ActTheme.optional_environment(role)
			check(art != null, "%s: no %s" % [folder, role])
			if art and role.ends_with("-shadow"):
				check_eq(_colour_of(art), ActTheme.shadow_ink(), "%s: %s is the colour of the rest" % [folder, role])
		check_eq(ActTheme.sunlight().has("fence_foot"), "fence-shadow" in LIT_WITH[act], "%s: fences on the ground" % folder)
		var front := ActTheme.optional_environment("block-front")
		if front:
			check_eq(front.get_width(), int(BraidBlock.TILE), "%s: a wall's front goes with its tiles" % folder)
			check(front.get_height() < BraidBlock.TILE / 2.0, "%s: and leaves some of them to see" % folder)
		check(ActTheme.companion(ActTheme.environment("block", null, 2), "nonsense") == null, "null when there's none")
	ActTheme.reset()


## The colour of the darkest part of a shadow picture, alpha aside.
func _colour_of(shadow: Texture2D) -> Color:
	var image := shadow.get_image()
	var best := Color(0, 0, 0, 0)
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > best.a:
				best = image.get_pixel(x, y)
	return Color(best, 1.0)


func test_bosses_shadows_fit_their_art() -> void:
	var sheets := {VaultArt.CLOSED_ART: VaultArt.CLOSED_SHADOW, VaultArt.RISE_ART: VaultArt.RISE_SHADOW}
	for i in 4:
		sheets[VaultArt.WALK_ART[i]] = VaultArt.WALK_SHADOW[i]
		sheets[VaultArt.STAND_ART[i]] = VaultArt.STAND_SHADOW[i]
	for art: Texture2D in sheets:
		var shadow: Texture2D = sheets[art]
		var frames := 1.0 if art == VaultArt.CLOSED_ART else art.get_width() / VaultArt.CELL
		check_eq(shadow.get_size(), Vector2(frames, 1) * VaultArt.SHADOW_CELL, "%s: one for each frame" % art.resource_path)
		check_eq(_colour_of(shadow), Color.WHITE, "%s: white, so it takes the act's colour" % shadow.resource_path)
		# (It had a flat one of its own, drawn in.)
		var bytes := art.get_image().get_data()
		var see_through := 0
		for i in range(3, bytes.size(), 4):
			if bytes[i] > 0 and bytes[i] < 255:
				see_through += 1
		check_eq(see_through, 0, "%s: no shadow in the picture as well" % art.resource_path)
	for shadow: Texture2D in [CrusherGarage.SHADOW, CrusherGarage.TANK_SHADOW, CrusherGarage.BLOWN_SHADOW]:
		check_eq(_colour_of(shadow), Color.WHITE, "%s: white" % shadow.resource_path)


func test_what_is_seen_from_above_throws_its_outline_down_and_right() -> void:
	var layers := SunShadows.from_above(10.0, Color.RED)
	check_eq(layers.size(), SunShadows.ABOVE_LAYERS.size(), "all of them")
	var last := Vector2.ZERO
	for layer: Array in layers:
		check(layer[0].x > last.x and layer[0].x == layer[0].y, "each farther down and right than the last")
		check_eq(Color(layer[1], 1.0), Color.RED, "in the act's shade")
		check(layer[1].a > 0.0 and layer[1].a < 0.6, "see-through")
		last = layer[0]
	check_eq(last, Vector2(10, 10), "as far as it's tall")


func test_the_vaults_wall_is_a_ring() -> void:
	var ring := VaultArt.wall_ring(Vector2i(5, 4))
	check_eq(ring.size(), 14, "just the outside")
	check(ring.has(Vector2i(0, 0)) and ring.has(Vector2i(4, 3)) and not ring.has(Vector2i(2, 1)), "corners, and no middle")


func test_actor_shadows_of_any_size() -> void:
	for size in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(60, 4), Vector2i(200, 8), Vector2i(8, 90),
			Vector2i(16, 16), Vector2i(56, 60)]:
		var made := SunShadows.actor_shadow(size)
		var image: Image = made[0].get_image()
		var most := 0.0
		var edge := 0.0
		for y in image.get_height():
			for x in image.get_width():
				var a := image.get_pixel(x, y).a
				most = maxf(most, a)
				if x == 0 or y == 0 or x == image.get_width() - 1 or y == image.get_height() - 1:
					edge = maxf(edge, a)
		check(most > 0.3 and most < SunShadows.ACTOR_ALPHA + 0.01, "%s: as dark as it should be (%.2f)" % [size, most])
		check(edge < 0.1, "%s: not cut off (%.2f)" % [size, edge])
		var feet := image.get_pixelv(Vector2i(-made[1]))
		check(feet.a > 0.3, "%s: under the feet" % size)
		check_eq(Color(feet, 1.0), Color.WHITE, "%s: white, so each act can colour it" % size)
	check(SunShadows.actor_shadow(Vector2i(25, 27))[0] == SunShadows.actor_shadow(Vector2i(26, 28))[0],
		"a pixel's difference shares one")


## An enemy that shows `texture`, with its shadow for the act that's on.
func _enemy(texture: Texture2D) -> Node2D:
	var enemy := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = texture
	enemy.add_child(sprite)
	add_child(enemy)
	ActTheme.add_contact_shadow(enemy)
	return enemy


func test_fish_have_their_own_shape_for_a_shadow() -> void:
	ActTheme.set_act(1)
	var fish := _enemy(preload("res://assets/ocean/enemies/runner-1c.png"))
	var shadow: Node2D = fish.get_node("ContactShadow")
	check(shadow.swimmer == fish.get_node("Sprite2D"), "a tuna, whichever frame it's on")
	check(shadow.height > 0.0, "over the sea floor")
	var crab := _enemy(preload("res://assets/ocean/enemies/brute-1a.png"))
	shadow = crab.get_node("ContactShadow")
	check(shadow.swimmer == null and not shadow.cast.is_empty(), "a hermit crab stands on it")
	check_eq(shadow.height, 0.0, "right on it")
	check_eq(shadow.color, ActTheme.shadow_ink(), "in the act's shade")
	for enemy in [fish, crab]:
		enemy.free()
	ActTheme.reset()


func test_every_look_off_the_ground_exists() -> void:
	for looks: Dictionary in [ActTheme.FLOATS, ActTheme.SWIMS]:
		for look: String in looks:
			var file := "res://assets/%s/enemies/%s" % [look.get_slice("/", 0), look.get_slice("/", 1)]
			var still := ResourceLoader.exists(file + ".png")
			check(still or ResourceLoader.exists(file + "a.png"), look + ": no such enemy")
			var frame: Texture2D = load(file + (".png" if still else "a.png"))
			check_eq(ActTheme._look_of(frame), look, "found by its file")


func test_player_shadows_follow_the_act() -> void:
	ActTheme.set_act(3)
	var player := Node2D.new()
	add_child(player)
	var sprite := Sprite2D.new()
	sprite.texture = ActTheme.environment("block", null, 2)
	player.add_child(sprite)
	ActTheme.add_player_shadow(player, sprite)
	ActTheme.add_player_shadow(player, sprite)  # (a new skin)
	var shadows := player.get_children().filter(func(n: Node) -> bool: return n is ActTheme.PlayerShadow)
	check_eq(shadows.size(), 1, "one each, whatever they wear")
	var shadow: Node2D = shadows[0]
	check(not shadow.cast.is_empty(), "with something to draw")
	check_eq(shadow.color, ActTheme.shadow_ink(), "in the act's colour from the start")
	for act in ACTS:
		ActTheme.set_act(act)
		shadow._process(0.0)
		check_eq(shadow.color, ActTheme.shadow_ink(), "act %d: and in each act's after that" % (act + 1))
	player.free()
	ActTheme.reset()


func test_elite_tints_let_the_light_through() -> void:
	var golem := Color(0.35, 0.2, 0.6)
	var lit := ActTheme.elite_tint(golem)
	check(lit.b >= ActTheme.ELITE_LIGHT and lit.r > golem.r, "a deep one gets lighter")
	check(lit.b > lit.r and lit.r > lit.g, "the same hue")
	var bright := Color(1.0, 0.8, 0.3)
	check_eq(ActTheme.elite_tint(bright), bright, "a bright one stays")
