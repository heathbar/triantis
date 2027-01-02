extends Node2D
## Purely visual: the damage is dealt by whoever spawns it.

const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const Self := preload("res://game/equipment/blast.gd")

var radius := 60.0
var _age := 0.0


static func spawn(world: Node2D, at: Vector2, blast_radius: float) -> void:
	var blast := Self.new()
	blast.radius = blast_radius
	blast.position = world.to_local(at)
	world.add_child(blast)


func _ready() -> void:
	add_to_group("deployables")
	z_index = 20
	if ExplosionArt.is_small(radius):
		ExplosionArt.play_small_sound()


func _process(delta: float) -> void:
	_age += delta
	if _age >= ExplosionArt.DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	ExplosionArt.draw(self, Vector2.ZERO, _age, radius)
