extends Node2D
## An explosion (game/visuals/explosion_art.gd), its fireball `radius` across.
## Purely visual (the damage is dealt by Deployable.explode in
## game/equipment/deployable.gd, a bomber, the hot potato, a Class Mod
## burst...). A small one (ExplosionArt.is_small) also plays the small blast
## sound; big ones' owners play their own.

const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const Self := preload("res://game/equipment/blast.gd")

var radius := 60.0
var _age := 0.0


## Adds a blast of `radius` to `world` at world position `at`.
static func spawn(world: Node2D, at: Vector2, blast_radius: float) -> void:
	var blast := Self.new()
	blast.radius = blast_radius
	blast.position = world.to_local(at)  # before add_child
	world.add_child(blast)


func _ready() -> void:
	add_to_group("deployables")  # Cleared with the rest when the wave ends.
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
