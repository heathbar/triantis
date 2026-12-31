extends Node2D
## Another squad's player, shown on our map while they're in a strip our maps
## share (game/net/squad_link.gd moves it). It's only a picture: it doesn't
## collide with anything or collect pickups. Our enemies chase it while it's
## alive and on our map (group "remote_players"); whether they hurt it is up to
## its own game.

const PLAYER_SCENE := preload("res://game/player/player.tscn")
const DeathMarker := preload("res://game/visuals/death_marker.gd")
const NetFollow := preload("res://game/net/net_follow.gd")
const MeleeSwing := preload("res://game/weapons/melee_swing.gd")

## Drawn this far past our map's edge, so it slides out of view instead of
## vanishing while still partly on the grass.
const VISIBLE_MARGIN := 20.0

## Our map. The player can't be chased while off it, and isn't drawn far off it.
var map_bounds := Rect2()
## When we last heard about this player (squad_link.gd's clock), so the link
## can drop players it stops hearing about.
var heard_at := 0.0
## As their game last said (for a team mate's HUD panel and the campfire):
## their name, look, and hearts (half hearts).
var player_name := ""
var color := Color.WHITE
var skin := 0
var health := 0
var max_health := 0
## Their art (PlayerSprite), for effects that copy it (ModArt.dash).
var sprite: Sprite2D:
	get:
		return _sprite
## Their held gun (PlayerGun), as Player.gun_sprite: a swing that is the gun
## too (a bayonet, the Mage's Staff) hides it meanwhile (MeleeSwing).
var gun_sprite: Sprite2D:
	get:
		return _gun

var _body: ColorRect
var _sprite: Sprite2D
var _gun: Sprite2D
var _gun_id := ""
var _color := Color.WHITE
var _alive := true
var _marker: Node2D
var _follow := NetFollow.new()


func _init() -> void:
	# Borrow the player scene's look (square, art and gun) without its script.
	var template := PLAYER_SCENE.instantiate()
	_body = template.get_node("ColorRect")
	_sprite = template.get_node("Sprite")
	_gun = template.get_node("Gun")
	for part: Node in [_body, _sprite, _gun]:
		template.remove_child(part)
		part.owner = null
		add_child(part)
	template.free()
	# Rotate the square around the player's centre, like the real thing.
	_body.pivot_offset = -_body.position


func setup(armor: Color, skin_index: int) -> void:
	_color = armor
	color = armor
	skin = skin_index
	_body.color = armor
	_sprite.armor_color = armor
	_sprite.skin = skin_index
	preload("res://game/visuals/act_theme.gd").add_player_shadow(self, _sprite)


## Their hearts (half hearts), as their game last said.
func set_health(now: int, most: int) -> void:
	health = now
	max_health = most


## They were hurt: they flash, as our own players do.
func flash_hurt() -> void:
	_sprite.flash(Player.FLASH_COLOR, Player.FLASH_HOLD, Player.FLASH_FADE)


## Their gun's firing sound (once per trigger pull).
func play_shot() -> void:
	_gun.play_shot()


## They swung their melee weapon: the same swing, just for show (it hits
## nothing here; their own game settles what it hit). `swing` is
## [angle, reach, inner, arc, interval, speed, weapon type, clockwise,
## bayonet], as Player.swing_started's swing said (see braid_link.gd): reach
## and inner already allow for a bayonet's gun.
## `sound`: whoosh too.
func show_swing(swing: Array, sound: bool) -> void:
	if swing.size() < 9 or not _alive:
		return
	var node := MeleeSwing.new()
	node.cosmetic = true
	node.rotation = float(swing[0])
	node.reach = float(swing[1])
	node.inner = float(swing[2])
	node.arc = float(swing[3])
	node.interval = maxf(float(swing[4]), 0.01)
	node.speed = maxf(float(swing[5]), 0.01)
	node.weapon_type = str(swing[6])
	node.clockwise = bool(swing[7])
	node.attacker = self
	if bool(swing[8]):
		node.gun = _gun.texture
	add_child(node)
	if sound:
		_whoosh(node.interval)


## A whoosh like the swinger hears (a quick or slow one).
func _whoosh(interval: float) -> void:
	var sounds: Array[AudioStream] = Player.QUICK_SWING_SOUNDS if interval < Player.QUICK_SWING_INTERVAL \
		else Player.SLOW_SWING_SOUNDS
	if sounds.is_empty():
		return
	Global.play_sfx(sounds.pick_random(), Player.SWING_VOLUME)


## The latest state from the player's own game (position in our coordinates).
## `gun_id`: the gun they hold ("" leaves the one shown).
func apply(pos: Vector2, aim: float, alive: bool, gun_id := "") -> void:
	if _follow.report(pos):
		position = pos
	_body.rotation = aim
	_sprite.face(aim)
	_gun.aim(aim)
	if gun_id != _gun_id:
		_gun_id = gun_id
		if gun_id != "":
			_gun.show_gun_id(gun_id)
	if alive != _alive:
		_set_alive(alive)


## Which way they face (their aim while they aim, else their walk), radians.
func aim_angle() -> float:
	return _body.rotation


func is_alive() -> bool:
	return _alive


func _physics_process(delta: float) -> void:
	position = _follow.step(position, delta)
	visible = map_bounds.grow(VISIBLE_MARGIN).has_point(position)
	var chaseable := _alive and map_bounds.has_point(position)
	if chaseable != is_in_group("remote_players"):
		if chaseable:
			add_to_group("remote_players")
		else:
			remove_from_group("remote_players")


## Knocked out (dim, with an X like our own players) or back on their feet.
func _set_alive(alive: bool) -> void:
	_alive = alive
	_sprite.dimmed = not alive
	_gun.set_dimmed(not alive)
	if is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	if not alive:
		_marker = DeathMarker.new()
		_marker.color = _color
		add_child(_marker)
