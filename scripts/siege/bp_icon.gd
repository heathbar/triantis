extends "res://scripts/ui/resource_icon.gd"

const BP_TEXTURE := preload("res://assets/siege/build-points-1.png")
const BP_COLOR := Color(0.4, 1.0, 0.5)
const MARK := "{BP}"


func _init(width := 30.0) -> void:
	super(width)
	art = BP_TEXTURE
