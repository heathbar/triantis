extends Node2D

const ModArt := preload("res://game/class_mods/mod_art.gd")
const RADIUS := 13.0
const MIDDLE := Vector2(15, 16)
const FRAME_TIME := 0.09

var left := 2.0
var life := 2.0
var dps := 0.5
var burn_secs := 2.5
var stacks := 3
var told_at := -INF

var _phase := randf() * 10.0


func _ready() -> void:
	z_index = -7


func _physics_process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade := clampf(left / maxf(life * 0.4, 0.01), 0.0, 1.0)
	var picture := ModArt.frame_at("scorch", Time.get_ticks_msec() / 1000.0 + _phase, FRAME_TIME)
	if picture:
		draw_texture(picture, -MIDDLE, Color(1, 1, 1, fade))
