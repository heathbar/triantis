extends RefCounted
## Art for Class Mod effects (assets/class_mods/, drawn by
## pixel-art/class-mod-fx/build.py): the blade of wind and shockwave, the
## burning line, spike traps, poison / fire / bleed on
## enemies, Flak shrapnel and bursts, and dash trails. Also the
## Flamethrower's puffs ("flame"), the Arcane Staff's orb and its pop
## ("arcane_orb", "arcane_pop"), Frost's shatter ("ice_shatter") and
## Afterburner III's ring of fire ("fire_vent"), drawn by
## pixel-art/mage-flamethrower/build.py.
##
## frames() loads and caches an animation; frame_at() picks the frame for a
## time. play() shows a one-off animation (a Flak burst, dash dust) that frees
## itself, and dash() leaves a dash's trail.

const DIR := "res://assets/class_mods/%s-%d.png"

## Seconds per frame for the looping effects.
const LOOP_FRAME := 0.07
## Blades of wind / shockwaves: the art heights there are, by kind.
const WAVE_HEIGHTS := {"wind_blade": [16, 28], "shockwave": [24, 40]}

## Dash trails: how long the streak and afterimages last, how many
## afterimages, and their tint (washed over the player's art).
const DASH_LIFE := 0.28
const DASH_GHOSTS := 3
const DASH_TINT := Color(0.75, 0.95, 1.0)

## One-off animations that make a sound as they start (wherever they play:
## a team-mate's game too): name -> [sound, volume (of the Effects volume)].
## arcane_orb_pop.wav and flamethrower_vent.wav are placeholders until the
## user's own files replace them.
const ANIM_SOUNDS := {
	"arcane_pop": [preload("res://assets/weapons/guns/arcane_orb_pop.wav"), 0.18],
	"fire_vent": [preload("res://assets/weapons/guns/flamethrower_vent.wav"), 0.3],
}

static var _cache := {}
## Campaign Squads: while set, called with ("play", [name, at, frame_time,
## angle, flip]) or ("dash", [player, from, to]) for each animation started,
## so braid_link.gd can show our players' Class Mod art in their team-mates'
## games. (A dash's own dust isn't sent: the dash brings it.)
static var echo := Callable()
static var _in_dash := false


## Every frame of animation `name` (e.g. "dot_burn"), loaded once.
static func frames(name: String) -> Array[Texture2D]:
	if _cache.has(name):
		return _cache[name]
	var out: Array[Texture2D] = []
	var i := 1
	while ResourceLoader.exists(DIR % [name, i]):
		out.append(load(DIR % [name, i]))
		i += 1
	_cache[name] = out
	return out


## The frame of looping animation `name` at `t` seconds.
static func frame_at(name: String, t: float, frame_time := LOOP_FRAME) -> Texture2D:
	var f := frames(name)
	if f.is_empty():
		return null
	return f[int(floorf(t / frame_time)) % f.size()]


## The art for a blade of wind ("wind_blade") or shockwave ("shockwave")
## `height` px tall: the closest size there is.
static func wave_name(kind: String, height: float) -> String:
	var best := 0
	for h: int in WAVE_HEIGHTS[kind]:
		if best == 0 or absf(h - height) < absf(best - height):
			best = h
	return "%s_%d" % [kind, best]


## Plays animation `name` once at `at` (in `parent`), turned `angle`,
## mirrored with `flip`, then frees it.
static func play(parent: Node, name: String, at: Vector2, frame_time := 0.06, angle := 0.0,
		flip := false) -> void:
	if frames(name).is_empty() or not is_instance_valid(parent):
		return
	if echo.is_valid() and not _in_dash:
		echo.call("play", [name, at, frame_time, angle, flip])
	var fx := OneShot.new()
	fx.anim = name
	fx.frame_time = frame_time
	fx.position = at
	fx.rotation = angle
	fx.flip = flip
	parent.add_child(fx)
	if ANIM_SOUNDS.has(name):
		Global.play_sfx(ANIM_SOUNDS[name][0], float(ANIM_SOUNDS[name][1]))


## A dash from `from` to `to` by `player` (in `parent`): a speed streak
## along the path, fading afterimages of the player, and dust where it
## started.
static func dash(parent: Node, player: Node2D, from: Vector2, to: Vector2) -> void:
	if not is_instance_valid(parent) or from.distance_to(to) < 4.0:
		return
	if echo.is_valid():
		echo.call("dash", [player, from, to])
	var trail := DashTrail.new()
	trail.position = from
	trail.to = to - from
	parent.add_child(trail)
	var sprite: Sprite2D = player.get("sprite")
	if sprite and sprite.texture:
		for k in DASH_GHOSTS:
			trail.add_ghost(sprite, from.lerp(to, float(k) / DASH_GHOSTS) - from, float(k) / DASH_GHOSTS,
				sprite.get("armor_color") if sprite.get("armor_color") is Color else Color.WHITE)
	_in_dash = true
	play(parent, "dash_dust", from, 0.06, 0.0, (to - from).x < 0.0)
	_in_dash = false


## A one-off animation that frees itself after its last frame.
class OneShot extends Node2D:
	const ModArt := preload("res://scripts/class_mods/mod_art.gd")
	var anim := ""
	var frame_time := 0.06
	var flip := false
	var _t := 0.0

	func _ready() -> void:
		z_index = 20

	func _process(delta: float) -> void:
		_t += delta
		if _t >= frame_time * ModArt.frames(anim).size():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := ModArt.frames(anim)
		var i := mini(int(_t / frame_time), f.size() - 1)
		var tex := f[i]
		var size := tex.get_size()
		draw_texture_rect(tex, Rect2(Vector2(size.x if flip else 0.0, 0.0) - size / 2.0,
			Vector2(-size.x if flip else size.x, size.y)), false)


## A dash's speed streak and afterimages, fading over DASH_LIFE.
class DashTrail extends Node2D:
	const ModArt := preload("res://scripts/class_mods/mod_art.gd")
	const PlayerSprite := preload("res://scripts/player/player_sprite.gd")
	## The end of the dash, relative to its start.
	var to := Vector2.ZERO
	var _t := 0.0
	## [{"node": Sprite2D, "delay": 0..1}]: older afterimages fade first.
	var _ghosts: Array = []

	func _ready() -> void:
		z_index = 4

	func add_ghost(source: Sprite2D, at: Vector2, age: float, armor: Color) -> void:
		var g := Sprite2D.new()
		g.texture = source.texture
		g.hframes = source.hframes
		g.vframes = source.vframes
		g.frame = source.frame
		g.flip_h = source.flip_h
		g.centered = source.centered
		g.offset = source.offset
		g.scale = source.scale
		g.texture_filter = source.texture_filter
		var m := PlayerSprite.make_material(armor)
		m.set_shader_parameter("flash_color", ModArt.DASH_TINT)
		m.set_shader_parameter("flash_amount", 0.7)
		g.material = m
		g.position = at + source.position
		add_child(g)
		_ghosts.append({"node": g, "age": age})

	func _process(delta: float) -> void:
		_t += delta
		var k := _t / ModArt.DASH_LIFE
		if k >= 1.0:
			queue_free()
			return
		for g: Dictionary in _ghosts:
			# The first afterimage (furthest back) fades soonest.
			var a: float = clampf(0.55 * (1.0 - k) * (0.4 + 0.6 * g["age"]), 0.0, 1.0)
			g["node"].modulate = Color(1, 1, 1, a)
		queue_redraw()

	func _draw() -> void:
		var tex := ModArt.frame_at("dash_streak", _t, 0.06)
		if tex == null:
			return
		var k := _t / ModArt.DASH_LIFE
		var length := to.length()
		var h := tex.get_height()
		# The streak runs from the start to the end, its head at the end,
		# and shrinks toward the end as it fades.
		draw_set_transform(Vector2.ZERO, to.angle(), Vector2.ONE)
		var tail := length * k
		draw_texture_rect(tex, Rect2(tail, -h / 2.0, maxf(length - tail, 1.0), h), false,
			Color(1, 1, 1, 1.0 - k))
