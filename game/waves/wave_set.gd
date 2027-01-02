class_name WaveSet
extends Resource

@export var display_name := "Standard"
@export var waves: Array[WaveDefinition] = []
@export var player_scaling: PlayerScaling
## Runs that skip waves (Boss Rush, Boss Test) price their shops as if the waves
## in between had been played.
var price_waves: Array[int] = []


func get_player_scaling() -> PlayerScaling:
	if player_scaling == null:
		player_scaling = PlayerScaling.new()
	return player_scaling


func wave_count() -> int:
	return waves.size()


func is_final_wave(index: int) -> bool:
	return index >= waves.size() - 1
