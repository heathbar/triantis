class_name WaveEnemyGroup
extends Resource

@export var enemy_scene: PackedScene = preload("res://game/enemies/enemy.tscn")
@export_range(0, 1000, 1) var count := 10
@export_range(0.1, 20.0, 0.05) var health_multiplier := 1.0
@export_range(0.1, 5.0, 0.05) var speed_multiplier := 1.0
@export_range(1, 50, 1) var cluster := 1
@export var allow_elite := true
