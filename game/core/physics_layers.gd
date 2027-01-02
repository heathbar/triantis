class_name PhysicsLayers
extends RefCounted
## Scenes (player.tscn, the enemy scenes, Braid strips) set these numbers
## directly, and Project Settings > Layer Names > 2D Physics names them; keep
## both in step if a layer moves.

const PLAYERS := 1 << 0
const ENEMIES := 1 << 1
const BARRICADES := 1 << 2
## Boss bodies and shootable structures are on ENEMIES too, but enemies can never
## walk through them, while enemies only bump into each other if Enemy.crowding
## is SOLID.
const ENEMY_SOLIDS := 1 << 3
const WALLS := 1 << 4
const FENCES := 1 << 5
