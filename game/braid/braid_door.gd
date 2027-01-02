@tool
extends Node2D

const BraidTuning := preload("res://game/braid/braid_tuning.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")

const FRAME := Color(0.2, 0.18, 0.22)
const SHUT := Color(0.42, 0.33, 0.24)
const SHUT_LINE := Color(0.3, 0.23, 0.16)
const DARK := Color.BLACK

var lane := 0
var face := 1
var s := 0.0

var _open := 0.0
var _warn_left := 0.0
var _tween: Tween


func _ready() -> void:
	z_index = 1


func exit_point() -> Vector2:
	return global_position + inward() * BraidTuning.DOOR_EXIT_DEPTH


func inward() -> Vector2:
	return global_transform.basis_xform(Vector2(0.0, face)).normalized()


func across() -> Vector2:
	return global_transform.basis_xform(Vector2.RIGHT).normalized()


func is_busy() -> bool:
	return _open > 0.0 or _warn_left > 0.0


## `extra` keeps it open while a big group comes through.
func open(warning: float, extra := 0.0) -> void:
	if _tween:
		_tween.kill()
	_warn_left = warning
	set_process(true)
	_tween = create_tween()
	_tween.tween_property(self, "_open", 1.0, warning)
	_tween.tween_interval(BraidTuning.DOOR_HOLD_OPEN + extra)
	_tween.tween_property(self, "_open", 0.0, 0.3)


func _process(delta: float) -> void:
	_warn_left = maxf(_warn_left - delta, 0.0)
	queue_redraw()
	if _open <= 0.0 and _warn_left <= 0.0 and not (_tween and _tween.is_running()):
		set_process(false)


func _draw() -> void:
	var w := BraidTuning.DOOR_WIDTH
	var depth := BraidTuning.OUTER_WALL
	var rect := Rect2(-w / 2.0, -depth if face > 0 else 0.0, w, depth)
	var art := ActTheme.optional_environment("door")
	if art == null:
		draw_rect(rect.grow(2.0), ActTheme.grade(FRAME))
	draw_rect(rect, ActTheme.grade(DARK))
	var leaf := (w / 2.0) * (1.0 - _open)
	if art != null:
		# The art's halves are scaled to the doorway, should it be drawn at
		# another size.
		if leaf > 0.0:
			var art_size := art.get_size()
			var src_w := art_size.x / 2.0 * leaf / (w / 2.0)
			draw_texture_rect_region(art, Rect2(rect.position, Vector2(leaf, depth)),
				Rect2(art_size.x / 2.0 - src_w, 0.0, src_w, art_size.y))
			draw_texture_rect_region(art, Rect2(rect.end.x - leaf, rect.position.y, leaf, depth),
				Rect2(art_size.x / 2.0, 0.0, src_w, art_size.y))
	elif leaf > 0.5:
		draw_rect(Rect2(rect.position, Vector2(leaf, depth)), ActTheme.grade(SHUT))
		draw_rect(Rect2(rect.end.x - leaf, rect.position.y, leaf, depth), ActTheme.grade(SHUT))
		draw_line(Vector2(rect.position.x + leaf, rect.position.y),
			Vector2(rect.position.x + leaf, rect.end.y), ActTheme.grade(SHUT_LINE), 1.0)
		draw_line(Vector2(rect.end.x - leaf, rect.position.y),
			Vector2(rect.end.x - leaf, rect.end.y), ActTheme.grade(SHUT_LINE), 1.0)
