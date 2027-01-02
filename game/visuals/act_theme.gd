@tool
extends RefCounted

const ACT_THEMES: Array[String] = ["", "ocean", "junkyard", "robot"]

const ENEMY_LOOKS := {
	"junkyard": {
		"grunt": [
			[
				preload("res://assets/junkyard/enemies/grunt-1a.png"),
				preload("res://assets/junkyard/enemies/grunt-1b.png"),
				preload("res://assets/junkyard/enemies/grunt-1c.png"),
				preload("res://assets/junkyard/enemies/grunt-1d.png"),
			],
			[
				preload("res://assets/junkyard/enemies/grunt-2a.png"),
				preload("res://assets/junkyard/enemies/grunt-2b.png"),
				preload("res://assets/junkyard/enemies/grunt-2c.png"),
				preload("res://assets/junkyard/enemies/grunt-2d.png"),
			],
			[
				preload("res://assets/junkyard/enemies/grunt-3a.png"),
				preload("res://assets/junkyard/enemies/grunt-3b.png"),
				preload("res://assets/junkyard/enemies/grunt-3c.png"),
				preload("res://assets/junkyard/enemies/grunt-3d.png"),
			],
		],
		"swarmling": [
			[
				preload("res://assets/junkyard/enemies/swarmling-1a.png"),
			],
			[
				preload("res://assets/junkyard/enemies/swarmling-2a.png"),
			],
			[
				preload("res://assets/junkyard/enemies/swarmling-3a.png"),
			],
		],
		"runner": [
			[
				preload("res://assets/junkyard/enemies/runner-1a.png"),
				preload("res://assets/junkyard/enemies/runner-1b.png"),
				preload("res://assets/junkyard/enemies/runner-1c.png"),
				preload("res://assets/junkyard/enemies/runner-1d.png"),
			],
		],
		"brute": [
			[
				preload("res://assets/junkyard/enemies/brute-1a.png"),
				preload("res://assets/junkyard/enemies/brute-1b.png"),
				preload("res://assets/junkyard/enemies/brute-1c.png"),
				preload("res://assets/junkyard/enemies/brute-1d.png"),
			],
		],
		"charger": [
			[
				preload("res://assets/junkyard/enemies/charger-1a.png"),
				preload("res://assets/junkyard/enemies/charger-1b.png"),
				preload("res://assets/junkyard/enemies/charger-1c.png"),
				preload("res://assets/junkyard/enemies/charger-1d.png"),
			],
		],
		"bomber": [
			[
				preload("res://assets/junkyard/enemies/bomber-1a.png"),
				preload("res://assets/junkyard/enemies/bomber-1b.png"),
				preload("res://assets/junkyard/enemies/bomber-1c.png"),
				preload("res://assets/junkyard/enemies/bomber-1d.png"),
			],
		],
		"splitter": [
			[
				preload("res://assets/junkyard/enemies/splitter-1a.png"),
				preload("res://assets/junkyard/enemies/splitter-1b.png"),
			],
		],
		"shooter": [
			[
				preload("res://assets/junkyard/enemies/shooter-1a.png"),
				preload("res://assets/junkyard/enemies/shooter-1b.png"),
				preload("res://assets/junkyard/enemies/shooter-1c.png"),
				preload("res://assets/junkyard/enemies/shooter-1d.png"),
			],
		],
		"sprayer": [
			[
				preload("res://assets/junkyard/enemies/sprayer-1a.png"),
				preload("res://assets/junkyard/enemies/sprayer-1a.png"),
				preload("res://assets/junkyard/enemies/sprayer-1b.png"),
				preload("res://assets/junkyard/enemies/sprayer-1b.png"),
			],
		],
		"grenadier": [
			[
				preload("res://assets/junkyard/enemies/grenadier-1a.png"),
				preload("res://assets/junkyard/enemies/grenadier-1b.png"),
				preload("res://assets/junkyard/enemies/grenadier-1c.png"),
				preload("res://assets/junkyard/enemies/grenadier-1d.png"),
			],
		],
		"grenadier-throw": [preload("res://assets/junkyard/enemies/grenadier-throw-1.png")],
		"grenadier-shell": [
			[
				preload("res://assets/junkyard/enemies/grenadier-shell-1a.png"),
				preload("res://assets/junkyard/enemies/grenadier-shell-1b.png"),
				preload("res://assets/junkyard/enemies/grenadier-shell-1c.png"),
				preload("res://assets/junkyard/enemies/grenadier-shell-1d.png"),
			],
		],
	},
	"ocean": {
		"grunt": [
			[
				preload("res://assets/ocean/enemies/grunt-1a.png"),
				preload("res://assets/ocean/enemies/grunt-1b.png"),
				preload("res://assets/ocean/enemies/grunt-1a.png"),
				preload("res://assets/ocean/enemies/grunt-1c.png"),
			],
			[
				preload("res://assets/ocean/enemies/grunt-2a.png"),
				preload("res://assets/ocean/enemies/grunt-2b.png"),
				preload("res://assets/ocean/enemies/grunt-2a.png"),
				preload("res://assets/ocean/enemies/grunt-2c.png"),
			],
		],
		"runner": [
			[
				preload("res://assets/ocean/enemies/runner-1a.png"),
				preload("res://assets/ocean/enemies/runner-1b.png"),
				preload("res://assets/ocean/enemies/runner-1a.png"),
				preload("res://assets/ocean/enemies/runner-1c.png"),
			],
		],
		"swarmling": [
			preload("res://assets/ocean/enemies/swarmling-1.png"),
			preload("res://assets/ocean/enemies/swarmling-2.png"),
		],
		"brute": [
			[
				preload("res://assets/ocean/enemies/brute-1a.png"),
				preload("res://assets/ocean/enemies/brute-1b.png"),
				preload("res://assets/ocean/enemies/brute-1c.png"),
				preload("res://assets/ocean/enemies/brute-1d.png"),
				preload("res://assets/ocean/enemies/brute-1e.png"),
				preload("res://assets/ocean/enemies/brute-1f.png"),
				preload("res://assets/ocean/enemies/brute-1g.png"),
				preload("res://assets/ocean/enemies/brute-1h.png"),
			],
		],
		"charger": [
			[
				preload("res://assets/ocean/enemies/charger-1a.png"),
				preload("res://assets/ocean/enemies/charger-1b.png"),
				preload("res://assets/ocean/enemies/charger-1a.png"),
				preload("res://assets/ocean/enemies/charger-1c.png"),
			],
		],
		"bomber": [preload("res://assets/ocean/enemies/bomber-1.png")],
		"splitter": [preload("res://assets/ocean/enemies/splitter-1.png")],
		"shooter": [preload("res://assets/ocean/enemies/shooter-1.png")],
		"grenadier": [
			[
				preload("res://assets/ocean/enemies/grenadier-1a.png"),
				preload("res://assets/ocean/enemies/grenadier-1b.png"),
				preload("res://assets/ocean/enemies/grenadier-1c.png"),
				preload("res://assets/ocean/enemies/grenadier-1d.png"),
			],
		],
		"grenadier-throw": [preload("res://assets/ocean/enemies/grenadier-throw-1.png")],
		"grenadier-shell": [
			[
				preload("res://assets/ocean/enemies/grenadier-shell-1a.png"),
				preload("res://assets/ocean/enemies/grenadier-shell-1b.png"),
				preload("res://assets/ocean/enemies/grenadier-shell-1c.png"),
				preload("res://assets/ocean/enemies/grenadier-shell-1d.png"),
			],
		],
	},
	"robot": {
		"grunt": [
			[
				preload("res://assets/robot/enemies/grunt-1a.png"),
				preload("res://assets/robot/enemies/grunt-1b.png"),
				preload("res://assets/robot/enemies/grunt-1c.png"),
				preload("res://assets/robot/enemies/grunt-1d.png"),
			],
			[
				preload("res://assets/robot/enemies/grunt-2a.png"),
				preload("res://assets/robot/enemies/grunt-2b.png"),
			],
			[
				preload("res://assets/robot/enemies/grunt-3a.png"),
				preload("res://assets/robot/enemies/grunt-3b.png"),
				preload("res://assets/robot/enemies/grunt-3c.png"),
				preload("res://assets/robot/enemies/grunt-3d.png"),
			],
		],
		"runner": [
			[
				preload("res://assets/robot/enemies/runner-1a.png"),
				preload("res://assets/robot/enemies/runner-1a.png"),
				preload("res://assets/robot/enemies/runner-1b.png"),
				preload("res://assets/robot/enemies/runner-1b.png"),
			],
		],
		"swarmling": [
			[
				preload("res://assets/robot/enemies/swarmling-1a.png"),
				preload("res://assets/robot/enemies/swarmling-1b.png"),
				preload("res://assets/robot/enemies/swarmling-1c.png"),
				preload("res://assets/robot/enemies/swarmling-1d.png"),
			],
			[
				preload("res://assets/robot/enemies/swarmling-2a.png"),
				preload("res://assets/robot/enemies/swarmling-2b.png"),
				preload("res://assets/robot/enemies/swarmling-2c.png"),
				preload("res://assets/robot/enemies/swarmling-2d.png"),
			],
			[
				preload("res://assets/robot/enemies/swarmling-3a.png"),
				preload("res://assets/robot/enemies/swarmling-3b.png"),
				preload("res://assets/robot/enemies/swarmling-3c.png"),
				preload("res://assets/robot/enemies/swarmling-3d.png"),
			],
		],
		"brute": [
			[
				preload("res://assets/robot/enemies/brute-1a.png"),
				preload("res://assets/robot/enemies/brute-1b.png"),
				preload("res://assets/robot/enemies/brute-1c.png"),
				preload("res://assets/robot/enemies/brute-1d.png"),
			],
		],
		"charger": [
			[
				preload("res://assets/robot/enemies/charger-1a.png"),
				preload("res://assets/robot/enemies/charger-1b.png"),
				preload("res://assets/robot/enemies/charger-1c.png"),
				preload("res://assets/robot/enemies/charger-1d.png"),
			],
		],
		"bomber": [
			[
				preload("res://assets/robot/enemies/bomber-1a.png"),
				preload("res://assets/robot/enemies/bomber-1b.png"),
				preload("res://assets/robot/enemies/bomber-1c.png"),
				preload("res://assets/robot/enemies/bomber-1d.png"),
			],
		],
		"splitter": [
			[
				preload("res://assets/robot/enemies/splitter-1a.png"),
				preload("res://assets/robot/enemies/splitter-1b.png"),
				preload("res://assets/robot/enemies/splitter-1c.png"),
				preload("res://assets/robot/enemies/splitter-1d.png"),
			],
		],
		"shooter": [
			[
				preload("res://assets/robot/enemies/shooter-1a.png"),
				preload("res://assets/robot/enemies/shooter-1b.png"),
				preload("res://assets/robot/enemies/shooter-1c.png"),
				preload("res://assets/robot/enemies/shooter-1d.png"),
			],
		],
		"sprayer": [
			[
				preload("res://assets/robot/enemies/sprayer-1a.png"),
				preload("res://assets/robot/enemies/sprayer-1b.png"),
				preload("res://assets/robot/enemies/sprayer-1c.png"),
				preload("res://assets/robot/enemies/sprayer-1d.png"),
			],
		],
		"grenadier": [
			[
				preload("res://assets/robot/enemies/grenadier-1a.png"),
				preload("res://assets/robot/enemies/grenadier-1b.png"),
				preload("res://assets/robot/enemies/grenadier-1c.png"),
				preload("res://assets/robot/enemies/grenadier-1d.png"),
			],
		],
		"grenadier-throw": [preload("res://assets/robot/enemies/grenadier-throw-1.png")],
		"grenadier-shell": [
			[
				preload("res://assets/robot/enemies/grenadier-shell-1a.png"),
				preload("res://assets/robot/enemies/grenadier-shell-1b.png"),
				preload("res://assets/robot/enemies/grenadier-shell-1c.png"),
				preload("res://assets/robot/enemies/grenadier-shell-1d.png"),
			],
		],
	},
}

const THEMES := [
	{"id": "meadow", "name": "Meadow"},
	{"id": "junkyard", "name": "Junkyard"},
	{"id": "ocean", "name": "Ocean"},
	{"id": "robot", "name": "Robot"},
]

## These numbers come from pixel-art/<theme>/grade.py, which every art file went
## through, so colours drawn in code match. Keep them in step.
const GRADES := {
	"junkyard": {
		"hues": [1.24371, 0.81717, 0.45046, 1.50347, 2.13546, -2.15247, -0.74098],
		"l_ink": 0.21134, "l_top": 0.93414,
		"shadow_tint": Vector2(0.02113, -0.00239), "highlight_tint": Vector2(0.00118, 0.05637),
	},
	"": {
		"hues": [2.34584, 2.79170, 1.23432, 0.94041, 1.50240, -1.68725, 0.38069, -0.85042],
		"l_ink": 0.23486, "l_top": 0.92474,
		"shadow_tint": Vector2(-0.02087, 0.02063), "highlight_tint": Vector2(-0.00964, 0.11942),
		"hue_pull": 0.25, "chroma_scale": 0.95, "chroma_knee": 0.12, "tone": 0.45,
	},
	"ocean": {
		"hues": [-1.80354, -2.87669, 1.51716, 2.40589, 0.55709, 1.38001, -0.92228, 0.97711],
		"l_ink": 0.20493, "l_top": 0.94854,
		"shadow_tint": Vector2(-0.00969, -0.05001), "highlight_tint": Vector2(-0.08082, 0.00051),
		"hue_pull": 0.25, "chroma_scale": 0.95, "chroma_knee": 0.12, "tone": 0.5,
	},
	"robot": {
		"hues": [-1.68660, 1.51165, 0.80797, 0.38690, 2.59280, -2.40626, -1.04468, 1.67234],
		"l_ink": 0.19011, "l_top": 0.92284,
		"shadow_tint": Vector2(0.00233, -0.02671), "highlight_tint": Vector2(-0.07469, -0.04121),
		"hue_pull": 0.25, "chroma_scale": 0.95, "chroma_knee": 0.12, "tone": 0.45,
	},
}

## One sun at the top left, as the art is painted. "shade" is of the ground's hue
## rather than the act's ink, which turned the sea floor grey.
## pixel-art/<theme>/cast_shadows.py has the same numbers for the art's own
## shadows; keep them in step.
const SUNLIT := {
	"": {"sun": Color(1.0, 0.95, 0.76), "shade": Color8(0x1a, 0x20, 0x19), "course": 8.0, "fence_foot": 26.0},
	"ocean": {"sun": Color(0.62, 0.88, 1.0), "shade": Color8(0x05, 0x15, 0x35), "course": 1.0},
	"junkyard": {"sun": Color(1.0, 0.87, 0.64), "shade": Color8(0x14, 0x0d, 0x0e), "course": 6.0,
		"stone": {"top": 0.5, "cap": 0.24, "left": 0.3, "right": 0.3, "front": 12.0, "front_shade": 0.34, "foot": 0.2}},
	"robot": {"sun": Color(0.84, 0.93, 1.0), "shade": Color8(0x12, 0x13, 0x1c), "course": 24.0,
		"stone": {"top": 0.45, "left": 0.28, "right": 0.3}},
}
const SunShadows := preload("res://game/visuals/sun_shadows.gd")

const FLOATS := {"meadow/swarmling-1": 7.0, "meadow/bomber-1": 4.0, "robot/runner-1": 5.0}
const SWIMS := {
	"ocean/grunt-1": 7.0, "ocean/grunt-2": 7.0, "ocean/runner-1": 8.0, "ocean/charger-1": 9.0,
	"ocean/swarmling-1": 5.0, "ocean/swarmling-2": 5.0, "ocean/shooter-1": 6.0, "ocean/bomber-1": 8.0,
}

static var current := ""
static var _graded := {}
static var _env_cache := {}
## Reading an image back is far too slow to do for every enemy that spawns.
static var _used_rects := {}


static func set_act(act: int) -> void:
	current = ACT_THEMES[act] if act >= 0 and act < ACT_THEMES.size() else ""


static func act_theme(act: int) -> String:
	var name: String = ACT_THEMES[clampi(act, 0, ACT_THEMES.size() - 1)]
	return name if name != "" else "meadow"


static func set_theme(id: String) -> void:
	current = id if id != "meadow" and THEMES.any(func(t: Dictionary) -> bool: return t["id"] == id) else ""


static func reset() -> void:
	current = ""


static func frame_at(frames: Array, t: float, frame_time: float) -> Texture2D:
	return frames[int(t / frame_time) % frames.size()]


static func enemy_looks(kind: String) -> Array:
	return ENEMY_LOOKS.get(current, {}).get(kind, [])


static func enemy_look(kind: String) -> Texture2D:
	var frames := enemy_frames(kind)
	return frames[0] if not frames.is_empty() else null


static func enemy_frames(kind: String) -> Array:
	var looks := enemy_looks(kind)
	if looks.is_empty():
		return []
	var look: Variant = looks.pick_random()
	return look if look is Array else [look]


static func environment(role: String, fallback: Texture2D, variant := 1, pick := 0) -> Texture2D:
	var options := environment_options(role, fallback, variant)
	return options[posmod(pick, options.size())]


static func environment_options(role: String, fallback: Texture2D, variant := 1) -> Array:
	var options := _env_textures(current, role, variant) if current != "" else []
	if options.is_empty() and variant != 1:
		options = _env_textures("meadow", role, variant)
	if options.is_empty() and current == "" and variant == 1:
		options = _env_textures("meadow", role, 1)
	return options if not options.is_empty() else [fallback]


static func optional_environment(role: String) -> Texture2D:
	return _env_texture(current if current != "" else "meadow", role, 1)


static func optional_environment_options(role: String, variant := 1) -> Array:
	return _env_textures(current if current != "" else "meadow", role, variant)


static func theme_environment_options(theme: String, role: String, variant := 1) -> Array:
	return _env_textures(theme if theme != "" else "meadow", role, variant)


static func _env_texture(theme: String, role: String, variant: int, pick := 0) -> Texture2D:
	var options := _env_textures(theme, role, variant)
	return options[posmod(pick, options.size())] if not options.is_empty() else null


static func _env_textures(theme: String, role: String, variant: int) -> Array:
	var key := "%s/%s-%d" % [theme, role, variant]
	if not _env_cache.has(key):
		var options := _lettered_textures(theme, role, variant)
		var plain := "res://assets/%s/environment/%s-%d.png" % [theme, role, variant]
		if options.is_empty() and ResourceLoader.exists(plain):
			options = [load(plain)]
		_env_cache[key] = options
	return _env_cache[key]


static func _lettered_textures(theme: String, role: String, variant: int) -> Array:
	var key := "%s/%s-%d/lettered" % [theme, role, variant]
	if not _env_cache.has(key):
		var options := []
		for code in range("a".unicode_at(0), "z".unicode_at(0) + 1):
			var path := "res://assets/%s/environment/%s-%d%s.png" % [theme, role, variant, String.chr(code)]
			if ResourceLoader.exists(path):
				options.append(load(path))
		_env_cache[key] = options
	return _env_cache[key]


static func companion(art: Texture2D, role: String) -> Texture2D:
	var key := role + ":" + art.resource_path
	if not _env_cache.has(key):
		var which := art.resource_path.get_file().rsplit("-", true, 1)[-1]
		var path := art.resource_path.get_base_dir().path_join("%s-%s" % [role, which])
		_env_cache[key] = [load(path) if ResourceLoader.exists(path) else null]
	return _env_cache[key][0]


static func sunlight() -> Dictionary:
	return SUNLIT[current]


## The enemy's child, so it follows it, but not part of its picture, so the
## hitbox (sized from the picture's opaque pixels) doesn't change.
class ContactShadow extends Node2D:
	var feet := Rect2()
	var color := Color.BLACK
	var cast: Array = []
	var height := 0.0
	var swimmer: Sprite2D

	func _draw() -> void:
		# Something off the ground has its shadow under it, away from the sun.
		var away := Vector2(height * 0.5, height).round()
		if swimmer:
			SunShadows.draw_swimmer(self, swimmer, feet, away, color)
			return
		var stands := Vector2(feet.get_center().x, feet.end.y - 2.0).round()
		draw_texture(cast[0], stands + cast[1] + away, color)


## Call it after the look is set.
static func add_contact_shadow(enemy: Node2D, sprite: Sprite2D = null) -> void:
	if enemy.has_node("ContactShadow"):
		return
	if sprite == null:
		sprite = enemy.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	var rect := sprite.get_rect()
	var used := used_rect(sprite.texture)
	var opaque := Rect2(rect.position + Vector2(used.position), Vector2(used.size))
	var to_enemy := sprite.get_relative_transform_to_parent(enemy)
	var a := to_enemy * opaque.position
	var b := to_enemy * opaque.end
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow.feet = Rect2(a.min(b), (b - a).abs())
	shadow.color = shadow_ink()
	var look := _look_of(sprite.texture)
	if SWIMS.has(look):
		shadow.swimmer = sprite
		shadow.height = SWIMS[look]
		sprite.draw.connect(shadow.queue_redraw)
	else:
		shadow.cast = SunShadows.actor_shadow(Vector2i(shadow.feet.size.round()))
		shadow.height = FLOATS.get(look, 0.0)
	shadow.z_index = -1
	enemy.add_child(shadow)


static func _look_of(texture: Texture2D) -> String:
	var path := texture.resource_path
	return "%s/%s" % [path.get_slice("/", 3), path.get_file().get_basename().rstrip("abcdefghijklmnopqrstuvwxyz")]


## Players outlive acts, so it takes each act's colour by itself.
class PlayerShadow extends ContactShadow:
	## An inner class can't see ActTheme.shadow_ink by itself.
	var ink: Callable

	func _process(_delta: float) -> void:
		var now: Color = ink.call()
		if now != color:
			color = now
			queue_redraw()


## It stays on the ground while they're thrown through the air (Player.toss).
static func add_player_shadow(player: Node2D, sprite: Sprite2D) -> void:
	var shadow := player.get_node_or_null("PlayerShadow") as PlayerShadow
	if shadow == null:
		shadow = PlayerShadow.new()
		shadow.name = "PlayerShadow"
		shadow.z_index = -1
		shadow.z_as_relative = false
		shadow.ink = shadow_ink
		shadow.color = shadow_ink()
		player.add_child(shadow)
	var used := used_rect(sprite.texture)
	shadow.feet = Rect2(sprite.position + sprite.offset + Vector2(used.position), Vector2(used.size))
	shadow.cast = SunShadows.actor_shadow(used.size)
	shadow.queue_redraw()


static func shadow_ink() -> Color:
	return sunlight()["shade"]


## The tints were picked for flat, bright art; over the acts' darker, fully
## shaded art the deep ones multiply out to a black shape, so those let some
## light through.
const ELITE_LIGHT := 0.9
const ELITE_WHITE := 0.22
static func elite_tint(c: Color) -> Color:
	var most := maxf(c.r, maxf(c.g, c.b))
	if most >= ELITE_LIGHT or most <= 0.0:
		return c
	var lit := Color(c.r, c.g, c.b) * (ELITE_LIGHT / most)
	return Color(lit.lerp(Color.WHITE, ELITE_WHITE), c.a)


static func grade(c: Color) -> Color:
	var g: Dictionary = GRADES.get(current, {})
	if g.is_empty():
		return c
	var key := "%s/%d" % [current, c.to_rgba64()]
	if not _graded.has(key):
		_graded[key] = _apply_grade(c, g)
	return _graded[key]


## The same steps as grade.py's grade(), in OKLab; keep them in step.
static func _apply_grade(c: Color, g: Dictionary) -> Color:
	var lab := _to_oklab(c)
	var chroma := Vector2(lab.y, lab.z).length()
	var hue := atan2(lab.z, lab.y)
	var t := clampf(lab.x, 0.0, 1.0)
	t -= 0.025 * sin(TAU * t)
	var floor_l: float = g["l_ink"] * 0.92
	var top_l: float = g["l_top"]
	var light := (t + floor_l + sqrt((t - floor_l) * (t - floor_l) + 0.0064)) / 2.0
	light = (light + top_l - sqrt((light - top_l) * (light - top_l) + 0.0036)) / 2.0
	var nearest := 10.0
	for family: float in g["hues"]:
		var d := wrapf(family - hue, -PI, PI)
		if absf(d) < absf(nearest):
			nearest = d
	hue += nearest * float(g.get("hue_pull", 0.35)) * clampf(chroma / 0.04, 0.0, 1.0)
	chroma *= float(g.get("chroma_scale", 0.92))
	var knee := float(g.get("chroma_knee", 0.1))
	if chroma > knee:
		chroma = knee + (chroma - knee) * 0.6
	var ab := Vector2(cos(hue), sin(hue)) * chroma
	var w := float(g.get("tone", 0.55)) * clampf(1.0 - chroma / 0.12, 0.2, 1.0)
	var shadow_w := clampf((0.55 - light) / 0.35, 0.0, 1.0) * w * 0.5
	var light_w := clampf((light - 0.6) / 0.3, 0.0, 1.0) * w * 0.4
	ab += (g["shadow_tint"] - ab) * shadow_w * 0.5 + (g["highlight_tint"] - ab) * light_w * 0.5
	return _from_oklab(Vector3(light, ab.x, ab.y), c.a)


static func _to_oklab(c: Color) -> Vector3:
	var lin := c.srgb_to_linear()
	var l := pow(0.4122214708 * lin.r + 0.5363325363 * lin.g + 0.0514459929 * lin.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * lin.r + 0.6806995451 * lin.g + 0.1073969566 * lin.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * lin.r + 0.2817188376 * lin.g + 0.6299787005 * lin.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


static func _from_oklab(v: Vector3, alpha: float) -> Color:
	var l := v.x + 0.3963377774 * v.y + 0.2158037573 * v.z
	var m := v.x - 0.1055613458 * v.y - 0.0638541728 * v.z
	var s := v.x - 0.0894841775 * v.y - 1.2914855480 * v.z
	l = l * l * l
	m = m * m * m
	s = s * s * s
	var lin := Color(
		clampf(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, 0.0, 1.0),
		clampf(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, 0.0, 1.0),
		clampf(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s, 0.0, 1.0))
	var out := lin.linear_to_srgb()
	out.a = alpha
	return out


static func used_rect(texture: Texture2D) -> Rect2i:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		var used := image.get_used_rect() if image else Rect2i()
		if used.size == Vector2i.ZERO:
			used = Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
		_used_rects[texture] = used
	return _used_rects[texture]


static func apply_look(enemy: Node2D, texture: Texture2D) -> void:
	var sprite := enemy.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		return
	var used := used_rect(texture)
	var size := Vector2(used.size)
	var offset := -Vector2(used.position) - (size / 2.0).floor()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = offset
	sprite.scale = Vector2.ONE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node:
		var rect := RectangleShape2D.new()  # Own copy: the scene's is shared.
		rect.size = size
		shape_node.shape = rect
		shape_node.position = offset + Vector2(used.position) + size / 2.0
