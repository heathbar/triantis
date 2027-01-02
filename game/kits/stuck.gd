extends Node2D

const ART := {
	"knife": preload("res://assets/weapons/knife_stuck.png"),
	"bolt": preload("res://assets/weapons/bolt_stuck.png"),
}
const DEPTH := 0.45

var by: Node
var art := "knife"
var _items: Array[Dictionary] = []


static func stick(enemy: Node2D, thrower: Node, kind: String, at: Vector2, direction: Vector2,
		secs: float) -> void:
	if not ART.has(kind):
		return
	var node := _on(enemy, thrower, kind)
	if node == null:
		node = new()
		node.by = thrower
		node.art = kind
		enemy.add_child(node)
	var half := Deployable.half_extent(enemy, -direction)
	var spot := -direction * half * DEPTH
	if half > 20.0:
		# A boss: on the side it was hit, not in its middle.
		spot = (at - enemy.global_position).limit_length(half * 0.9)
	spot += Vector2(randf_range(-4, 4), randf_range(-4, 4))
	node._items.append({"at": spot.rotated(-enemy.global_rotation) / enemy.global_scale.abs().max(Vector2(0.01, 0.01)),
		"turn": direction.angle() - enemy.global_rotation + randf_range(-0.25, 0.25), "left": secs})
	node.queue_redraw()


static func _on(enemy: Node, thrower: Node, kind: String) -> Node:
	for child in enemy.get_children():
		if child.get_script() == load("res://game/kits/stuck.gd") and child.by == thrower \
				and child.art == kind and not child.is_queued_for_deletion():
			return child
	return null


static func take(enemy: Node, thrower: Node) -> int:
	var node := _on(enemy, thrower, "knife")
	if node == null:
		return 0
	var count: int = node._items.size()
	node.queue_free()
	return count


func _ready() -> void:
	z_index = 2


func _physics_process(delta: float) -> void:
	var before := _items.size()
	for item: Dictionary in _items:
		item["left"] -= delta
	_items = _items.filter(func(i: Dictionary) -> bool: return i["left"] > 0.0)
	if _items.is_empty():
		queue_free()
	elif _items.size() != before:
		queue_redraw()


func _draw() -> void:
	var texture: Texture2D = ART[art]
	var shrink := Vector2.ONE / global_scale.abs().max(Vector2(0.01, 0.01))
	for item: Dictionary in _items:
		draw_set_transform(item["at"], item["turn"], shrink)
		draw_texture(texture, Vector2(-texture.get_width(), -texture.get_height() / 2.0).round())
	draw_set_transform(Vector2.ZERO, 0.0)
