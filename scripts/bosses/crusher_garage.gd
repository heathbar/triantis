extends Node2D
## The Crusher's garage (scripts/bosses/crusher.gd) and the two propane tanks
## beside it. The truck starts the fight parked inside, and the first time
## it drops to 2/3 of its health, and again at 1/3, it drives back in, the
## roller door comes down and it mends (it can't be hurt in there). Blowing
## up a propane tank blasts it back out. A tank can only be hurt while the
## truck's inside; the second time, only the tank that's left is there.
##
## The garage is drawn in three layers so the truck can drive in under its
## roof (art: pixel-art/junkyard/garage_hd.py):
##   garage-back: the dark inside seen through the doorway and the concrete
##     apron, under the truck (the crusher draws it, draw_back, on its own
##     canvas at the hazards' depth). The garage's and the tanks' shadows go
##     over it (garage-shadow, propane-tank-shadow-1 and -3:
##     pixel-art/junkyard/cast_shadows.py).
##   garage-door: the roller door, rolled up from the bottom (`door`: 0 open,
##     1 down), over the truck.
##   garage-front: the shed with its doorway empty, over the truck: this
##     node, drawn above the players' depth.
## Everything is placed from `door_at`: the middle of the door's bottom edge,
## on the ground (our coordinates). The door faces down the screen.
##
## Players can't walk into the shed or the tanks (keep_out); enemies are kept
## out by a barricade-layer body (shots fly over: it's a roof). The truck
## treats all of it as a wall (blocked(): it crashes into it like the
## arena's edge).

const BossBody := preload("res://scripts/bosses/boss_body.gd")
const CrusherFire := preload("res://scripts/bosses/crusher_fire.gd")
const ActThemeArt := preload("res://scripts/act_theme.gd")

const BACK := preload("res://assets/junkyard/boss/garage-back.png")
const FRONT := preload("res://assets/junkyard/boss/garage-front.png")
const DOOR := preload("res://assets/junkyard/boss/garage-door.png")
const TANK_ART: Array[Texture2D] = [
	preload("res://assets/junkyard/boss/propane-tank-1.png"),
	preload("res://assets/junkyard/boss/propane-tank-2.png"),
	preload("res://assets/junkyard/boss/propane-tank-3.png"),
]

## What the shed and the tanks cast on the ground, each from the same corner as
## its picture. White: drawn in the act's shade (ActTheme.shadow_ink()).
const SHADOW := preload("res://assets/junkyard/boss/garage-shadow.png")
const TANK_SHADOW := preload("res://assets/junkyard/boss/propane-tank-shadow-1.png")
const BLOWN_SHADOW := preload("res://assets/junkyard/boss/propane-tank-shadow-3.png")

## Where `door_at` is in the garage pictures, and the doorway (the door
## picture's spot) from there.
const ANCHOR := Vector2(52, 104)
const DOORWAY := Rect2(-29, -24, 58, 24)
## The shed, from `door_at` (its picture's opaque part).
const SHED := Rect2(-41, -97, 82, 97)
## Everything drawn (the shed, both tanks and the apron), from `door_at`.
const OUTLINE := Rect2(-93, -97, 189, 109)
## Each tank's footprint middle from `door_at`, and where that is in its
## picture.
const TANK_SPOTS: Array[Vector2] = [Vector2(-68, -8), Vector2(68, -8)]
const TANK_ANCHOR := Vector2(28, 30)
## A tank's solid box (around its BossBody, from its footprint middle).
const TANK_BOX := Vector2(46, 26)
const TANK_BOX_OFFSET := Vector2(0, -10)
## Where the truck's centre sits parked inside (facing in), and where it
## lines up to drive in, from `door_at`.
const PARK := Vector2(0, -40)
const APPROACH := Vector2(0, 72)
## How far the truck's centre keeps from the shed and tanks (its half length
## and a little).
const TRUCK_CLEAR := 40.0
## How far below the shed's and tanks' fronts a player's middle stays (a
## player stands about this tall above their middle).
const FRONT_MARGIN := 14.0
## Enemies don't steer round things, and one walking within 15 degrees of
## straight into a wall doesn't slide along it, so one after somebody on the
## far side would just push on the garage. ease_round turns it along the
## side it's against once its edge is within ROUND_REACH and it's heading
## in at least ROUND_PRESSING of its pace (within about 60 degrees of
## straight in). (Leaning on the side as it goes caught big enemies on the
## tanks' corners.)
const ROUND_REACH := 3.0
const ROUND_PRESSING := 0.5
## Seconds for the door to come all the way down, and to fly up.
const DOOR_CLOSE := 0.7
const DOOR_OPEN := 0.3
## The picture swaps to the dented tank below this much of its health.
const DENTED_BELOW := 0.5
## Hissing gas below this much.
const HISS_BELOW := 0.3

## The middle of the door's bottom edge (our coordinates).
var door_at := Vector2.ZERO
## 0 = rolled up, 1 = all the way down.
var door := 1.0
## Mending: the crusher sets it while it's inside (green crosses rise off the roof).
var healing := false
## Each tank's health as a fraction (for its picture), and whether it's blown.
var tank_frac: Array[float] = [1.0, 1.0]
var tank_dead: Array[bool] = [false, false]
## Whether each tank can be hurt now (the crusher sets it).
var tank_open: Array[bool] = [false, false]
## When each tank blew (elapsed seconds), for its wreck's flames.
var tank_blew_at: Array[float] = [-1.0, -1.0]
## The fight's clock (the crusher's elapsed), for animation.
var now := 0.0

var _solid: StaticBody2D


func setup(at: Vector2) -> void:
	door_at = at
	z_as_relative = false
	z_index = 1  # Over the truck and the players.
	_solid = StaticBody2D.new()
	_solid.collision_layer = PhysicsLayers.BARRICADES
	_solid.collision_mask = 0
	for rect in solid_rects():
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.get_center()
		_solid.add_child(shape)
	add_child(_solid)


# --- Where things are ---------------------------------------------------------------

## Where `door_at` goes for a garage somewhere random in the top half of
## `area` (our coordinates), its roof at least `top_gap` below the area's
## top and everything drawn inside the area across. If the top half is too
## short for that, as high as `top_gap` allows.
static func random_door(area: Rect2, top_gap: float, rng: RandomNumberGenerator) -> Vector2:
	var lo := area.position - OUTLINE.position + Vector2(0.0, top_gap)
	var hi := area.end - OUTLINE.end
	hi.y = maxf(lo.y, minf(hi.y, area.get_center().y))
	var x := area.get_center().x - OUTLINE.get_center().x
	if hi.x > lo.x:
		x = rng.randf_range(lo.x, hi.x)
	return Vector2(x, rng.randf_range(lo.y, hi.y)).round()


func shed_rect() -> Rect2:
	return Rect2(door_at + SHED.position, SHED.size)


func tank_spot(i: int) -> Vector2:
	return door_at + TANK_SPOTS[i]


## Where tank `i`'s body goes (the middle of its solid box).
func tank_body_spot(i: int) -> Vector2:
	return tank_spot(i) + TANK_BOX_OFFSET


func tank_rect(i: int) -> Rect2:
	return Rect2(tank_body_spot(i) - TANK_BOX / 2.0, TANK_BOX)


## The shed and both tanks (a blown tank's wreck still stands in the way).
func solid_rects() -> Array[Rect2]:
	return [shed_rect(), tank_rect(0), tank_rect(1)]


func park_spot() -> Vector2:
	return door_at + PARK


func approach_spot() -> Vector2:
	return door_at + APPROACH


## Where the truck's centre can't go: round the shed and tanks, TRUCK_CLEAR out.
func blocked() -> Rect2:
	var all := shed_rect().merge(tank_rect(0)).merge(tank_rect(1))
	return all.grow(TRUCK_CLEAR)


## Whether `at` is properly inside `rect` (on its edge doesn't count: that's
## where a truck that crashed into it stops).
static func inside(rect: Rect2, at: Vector2) -> bool:
	return rect.grow(-0.5).has_point(at)


## How far `from` can go along `dir` before entering `rect` (INF if it never
## does, or if it's already inside: it's on its way out).
static func ray_to_rect(from: Vector2, dir: Vector2, rect: Rect2) -> float:
	if inside(rect, from):
		return INF
	var t_in := -INF
	var t_out := INF
	for axis in 2:
		var lo := rect.position[axis]
		var hi := rect.end[axis]
		if absf(dir[axis]) < 0.00001:
			if from[axis] < lo or from[axis] > hi:
				return INF
			continue
		var t1 := (lo - from[axis]) / dir[axis]
		var t2 := (hi - from[axis]) / dir[axis]
		t_in = maxf(t_in, minf(t1, t2))
		t_out = minf(t_out, maxf(t1, t2))
	if t_in > t_out or t_out < 0.0:
		return INF
	return maxf(t_in, 0.0)


## `at` pushed out of `rect` through its nearest side (unchanged if outside).
static func push_out(at: Vector2, rect: Rect2) -> Vector2:
	if not rect.has_point(at):
		return at
	var left := at.x - rect.position.x
	var right := rect.end.x - at.x
	var top := at.y - rect.position.y
	var bottom := rect.end.y - at.y
	var least := minf(minf(left, right), minf(top, bottom))
	if least == left:
		return Vector2(rect.position.x, at.y)
	if least == right:
		return Vector2(rect.end.x, at.y)
	if least == top:
		return Vector2(at.x, rect.position.y)
	return Vector2(at.x, rect.end.y)


## Pushes our players out of the shed and the tanks: `margin` past their
## sides and backs, and further (FRONT_MARGIN) past their fronts, so a player
## standing in front is never drawn under the front wall (it's drawn over
## the players).
func keep_out(players: Array, margin: float) -> void:
	for player in players:
		for rect in solid_rects():
			var out := push_out(player.global_position, rect.grow_individual(margin, margin, margin, FRONT_MARGIN))
			if out != player.global_position:
				player.global_position = out
				if player is Player:
					player.stay_in_bounds()


## Our enemies up against the shed or a tank and walking more or less
## straight into it (ROUND_PRESSING) walk along that side instead, the
## shorter way round to wherever they were heading (judged by where their
## walk would come out the far side), at their own pace. Never along into
## the other building (in the gap above a tank, beside the shed): the other
## way. Call every physics frame.
func ease_round(enemies: Array) -> void:
	var whole := shed_rect().merge(tank_rect(0)).merge(tank_rect(1))
	var solids := solid_rects()
	for node in enemies:
		var enemy := node as Enemy
		if enemy == null or enemy.is_mirror:
			continue
		var at := enemy.global_position
		if not whole.grow(enemy.half_extent() * 2.0 + ROUND_REACH).has_point(at):
			continue
		var half := box_half(enemy)
		var reach := half + Vector2.ONE * ROUND_REACH
		var walk := enemy.walk_velocity
		var pace := walk.length()
		for rect: Rect2 in solids:
			if not rect.grow_individual(reach.x, reach.y, reach.x, reach.y).has_point(at):
				continue
			var normal := face_normal(rect, at, half)
			if -walk.dot(normal) <= ROUND_PRESSING * pace:
				continue
			var along := round_way(whole, at, walk, normal)
			var ahead := at + along * (reach + Vector2.ONE * 2.0)
			for other: Rect2 in solids:
				if other != rect and other.grow_individual(reach.x, reach.y, reach.x, reach.y).has_point(ahead):
					along = -along
					break
			enemy.apply_pull(along * pace - walk)
			break


## Half the size of `enemy`'s collision box (or a square of its half_extent).
static func box_half(enemy: Enemy) -> Vector2:
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node and shape_node.shape is RectangleShape2D:
		return (shape_node.shape as RectangleShape2D).size / 2.0 * enemy.scale.abs()
	return Vector2.ONE * enemy.half_extent()


## The outward normal of the side of `rect` that a box `half` its size
## round `at` (outside it, or touching) is against: the side it's furthest
## clear of (so at a corner, the one it would slide along).
static func face_normal(rect: Rect2, at: Vector2, half: Vector2) -> Vector2:
	var clear_x := maxf(rect.position.x - at.x, at.x - rect.end.x) - half.x
	var clear_y := maxf(rect.position.y - at.y, at.y - rect.end.y) - half.y
	if clear_y >= clear_x:
		return Vector2(0.0, -1.0 if at.y < rect.get_center().y else 1.0)
	return Vector2(-1.0 if at.x < rect.get_center().x else 1.0, 0.0)


## Which way along a side with outward `normal` is the shorter way round
## `whole` for something at `at` walking `walk` into it: towards the end
## nearer the middle of where it is and where its walk would come out the
## far side of `whole`.
static func round_way(whole: Rect2, at: Vector2, walk: Vector2, normal: Vector2) -> Vector2:
	var axis := 0 if normal.y != 0.0 else 1  # The axis along the side.
	var deep := 1 - axis
	var far := whole.position[deep] if normal[deep] > 0.0 else whole.end[deep]
	var come_out := at[axis]
	if absf(walk[deep]) > 0.001:
		come_out += walk[axis] * (far - at[deep]) / walk[deep]
	come_out = clampf(come_out, whole.position[axis] - whole.size[axis], whole.end[axis] + whole.size[axis])
	var way := Vector2.ZERO
	way[axis] = -1.0 if (at[axis] + come_out) / 2.0 < whole.get_center()[axis] else 1.0
	return way


# --- Drawing ------------------------------------------------------------------------

func tick(delta: float, closed: bool, elapsed: float) -> void:
	now = elapsed
	door = move_toward(door, 1.0 if closed else 0.0, delta / (DOOR_CLOSE if closed else DOOR_OPEN))
	queue_redraw()


## The inside, the apron and all the shadows: under the truck (on `c`, the
## crusher's canvas: the boss sits at the origin, so the same coordinates).
func draw_back(c: CanvasItem) -> void:
	c.draw_texture(BACK, door_at - ANCHOR)
	var ink := ActThemeArt.shadow_ink()
	c.draw_texture(SHADOW, door_at - ANCHOR, ink)
	for i in TANK_SPOTS.size():
		c.draw_texture(BLOWN_SHADOW if tank_dead[i] else TANK_SHADOW, tank_spot(i) - TANK_ANCHOR, ink)


func _draw() -> void:
	# The door, rolled up from the bottom: its bottom rows hang from the top
	# of the doorway.
	var rows := roundi(DOOR.get_height() * door)
	if rows > 0:
		var src := Rect2(0, DOOR.get_height() - rows, DOOR.get_width(), rows)
		draw_texture_rect_region(DOOR, Rect2(door_at + DOORWAY.position, Vector2(DOOR.get_width(), rows)), src)
	draw_texture(FRONT, door_at - ANCHOR)
	if healing:
		# Green crosses drifting up off the roof.
		for i in 6:
			var k := fmod(now * 0.7 + i / 6.0, 1.0)
			var x := door_at.x + (fmod(i * 37.0, 60.0) - 30.0)
			var p := Vector2(x, door_at.y - 70.0 - 40.0 * k).round()
			var col := Color(0.4, 1.0, 0.45, 0.9 * (1.0 - k))
			draw_rect(Rect2(p - Vector2(1, 3), Vector2(3, 7)), col)
			draw_rect(Rect2(p - Vector2(3, 1), Vector2(7, 3)), col)


## Paints tank `i` on its body `b` (b sits at tank_body_spot).
func paint_tank(b: Node2D, i: int) -> void:
	var at := TANK_BOX_OFFSET * -1.0 - TANK_ANCHOR
	var shake := Vector2.ZERO
	var frac := tank_frac[i]
	if tank_open[i] and not tank_dead[i] and frac < HISS_BELOW:
		shake = Vector2(roundf(sin(now * 60.0 + i) * 0.8), 0.0)
	var art := TANK_ART[2] if tank_dead[i] else (TANK_ART[1] if frac < DENTED_BELOW else TANK_ART[0])
	var tint := Color.WHITE
	if tank_open[i] and not tank_dead[i] and b.get("flash") > 0.0:
		tint = Color(1.0, 0.55, 0.5)
	b.draw_texture(art, at + shake, tint)
	var foot := -TANK_BOX_OFFSET
	if tank_dead[i]:
		# The wreck burns for a while.
		var t := now - tank_blew_at[i]
		var s := clampf(1.0 - (t - 8.0) / 4.0, 0.0, 1.0) if tank_blew_at[i] >= 0.0 else 0.0
		if s > 0.05:
			for f in 4:
				var base := foot + Vector2(-15.0 + f * 10.0, -4.0 - (f % 2) * 3.0)
				CrusherFire.draw_flame(b, base.round(), s * (0.8 + 0.2 * (f % 2)), now, f * 0.37 + i * 0.5)
		return
	if not tank_open[i]:
		return
	# Hissing gas from the valve once it's badly hurt.
	if frac < HISS_BELOW:
		for p in 4:
			var k := fmod(now * 2.5 + p * 0.25, 1.0)
			var puff := foot + Vector2(2.0 + 10.0 * k, -26.0 - 6.0 * k)
			b.draw_circle(puff, 1.5 + 3.0 * k, Color(0.92, 0.94, 0.96, 0.6 * (1.0 - k)))
	# Its health, over it, pulsing so it's plain it's the thing to shoot.
	var w := 34.0
	var top := foot + Vector2(-w / 2.0, -34.0)
	var pulse := 0.65 + 0.35 * sin(now * 7.0)
	b.draw_rect(Rect2(top - Vector2(1, 1), Vector2(w + 2, 5)), Color(0, 0, 0, 0.8))
	b.draw_rect(Rect2(top, Vector2(w * frac, 3)), Color(1.0, 0.55 + 0.3 * pulse, 0.15))
	var marker := ActThemeArt.grade(Color(1.0, 0.35, 0.2, 0.9 * pulse))
	for s: float in [-1.0, 1.0]:
		var x := foot.x + s * (TANK_BOX.x / 2.0 + 3.0)
		b.draw_polyline(PackedVector2Array([Vector2(x - s * 4.0, foot.y - 30.0), Vector2(x, foot.y - 30.0),
			Vector2(x, foot.y + 2.0), Vector2(x - s * 4.0, foot.y + 2.0)]), marker, 1.0)
