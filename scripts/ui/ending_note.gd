class_name EndingNote
extends CanvasLayer
## The note in the Vault: beaten, the Vault blows apart
## (scripts/bosses/vault_wreck.gd) and a hand-written note flies out of it
## with the blast, flipping over and over as it's thrown up into the air,
## then sweeps in towards the camera, growing until it fills the screen
## (FULL_HEIGHT of it, tilted SETTLE_TILT) over a darkened backdrop. It reads
## "Thank you for playing our game!" (the art:
## pixel-art/ending-note/thank_you_note.py). After FLY_TIME + PROMPT_AFTER a
## prompt shows; A (Enter / Space / Esc, or a click) puts it away, and only
## then does the game go on to its summary (game.gd and braid_game.gd wait
## for it: wait_for).
##
## It's on the UI layer, under the summaries (layer 50), and keeps going
## while the game's paused (the wave ends under it). It belongs to the game,
## not the boss, which is freed when the wave ends. In a squads game every
## machine shows its own and its players put it away themselves.

signal closed

const GROUP := "ending_note"
const FRONT := preload("res://assets/ui/thank_you_note.png")
const BACK := preload("res://assets/ui/thank_you_note_back.png")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")

## Seconds from the blast until it's settled full screen.
const FLY_TIME := 2.4
## Seconds after that before it can be put away (the prompt shows).
const PROMPT_AFTER := 1.0
## Seconds it takes to go once put away.
const CLOSE_TIME := 0.45
## Settled: its height as a fraction of the screen's, and its tilt (radians).
const FULL_HEIGHT := 0.84
const SETTLE_TILT := -0.03
## How tall it is (world px) as it comes out of the Vault.
const START_HEIGHT := 9.0
## How high and how far sideways (fractions of the screen's height and
## width) the blast throws it before it sweeps in, and how many times it
## flips over on the way.
const THROW_HEIGHT := 0.4
const THROW_SIDE := 0.18
const FLIPS := 4
const BACKDROP := Color(0.02, 0.02, 0.04, 0.85)
const SHADOW := Color(0, 0, 0, 0.4)
const PROMPT_COLOR := Color(0.95, 0.93, 0.88)

## Where it came out (UI coords) and how tall it was then (UI px).
var _from := Vector2.ZERO
var _from_height := 40.0
## Seconds since the blast.
var _t := 0.0
## Seconds since it was put away (-1: it hasn't been).
var _closing := -1.0
var _canvas: Control
var _prompt: Control
var _accepting := false


## Starts a note flying out of the Vault at `world_at` (world coords) on
## `game`'s screen, `age` seconds after the blast (a copy that heard late
## picks it up part way). Only one at a time.
static func launch(game: Node, world_at: Vector2, age := 0.0) -> void:
	if not game.get_tree().get_nodes_in_group(GROUP).is_empty():
		return
	var note := EndingNote.new()
	var to_ui: Transform2D = game.world_to_ui()
	note._from = to_ui * world_at
	note._from_height = START_HEIGHT * to_ui.get_scale().y
	note._t = age
	game.add_child(note)


## Waits until every note that's up has been put away (none: at once).
static func wait_for(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		var note := node as EndingNote
		if note and note._closing < 0.0:
			await note.closed


func _init() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)


func _ready() -> void:
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canvas.draw.connect(_draw_note)
	add_child(_canvas)
	_prompt = ButtonPrompts.label("Press {A} to continue", PROMPT_COLOR, 64, 12)
	_prompt.modulate.a = 0.0
	add_child(_prompt)


func _process(delta: float) -> void:
	_t += delta
	if _closing >= 0.0:
		_closing += delta
		if _closing >= CLOSE_TIME:
			closed.emit()
			queue_free()
			return
	elif not _accepting and _t >= FLY_TIME + PROMPT_AFTER:
		_accepting = true
		create_tween().tween_property(_prompt, "modulate:a", 1.0, 0.3)
	var screen := _canvas.size
	_prompt.position = Vector2((screen.x - _prompt.size.x) / 2.0, screen.y * 0.955 - _prompt.size.y)
	if _closing >= 0.0:
		_prompt.modulate.a = 1.0 - _closing / CLOSE_TIME
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _accepting or _closing >= 0.0:
		return
	var click := event is InputEventMouseButton and event.is_pressed() \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("ui_accept") or event.is_action_pressed("menu_start") \
			or event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		_closing = 0.0


## Where it is, how big, which way up and how turned, `t` s after the blast:
## {"at" (its centre, UI coords), "height" (UI px), "flip" (-1..1: its width
## squashed by turning over, negative showing its back), "angle"}.
func pose(t: float, screen: Vector2) -> Dictionary:
	var u := clampf(t / FLY_TIME, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - u, 3.0)
	var centre := screen / 2.0 + Vector2(0, -screen.y * 0.02)
	# Up from the Vault (a curve through a point high above it), then in to
	# the middle.
	# (Off to the side too, towards the middle, so it's seen to fly even if
	# the Vault's near the top of the screen.)
	var side := signf(centre.x - _from.x) if absf(centre.x - _from.x) > screen.x * 0.05 else 1.0
	var high := Vector2(_from.x + side * screen.x * THROW_SIDE, _from.y - screen.y * THROW_HEIGHT)
	high.y = maxf(high.y, screen.y * 0.04)
	var a := _from.lerp(high, ease_out)
	var b := high.lerp(centre, ease_out)
	var at := a.lerp(b, ease_out)
	# Fluttering side to side, dying away as it settles.
	at.x += sin(t * 5.5) * screen.y * 0.04 * (1.0 - u)
	# Growing: a little while it's thrown up (enough to see it's a page),
	# then rushing at the camera.
	var full := screen.y * FULL_HEIGHT
	var grow := 0.3 * smoothstep(0.0, 0.35, u) + 0.7 * smoothstep(0.3, 1.0, u)
	var height := _from_height * pow(full / _from_height, grow)
	var flip := cos(FLIPS * TAU * ease_out)
	var angle := lerpf(-2.4, SETTLE_TILT, ease_out) + sin(t * 7.0) * 0.3 * (1.0 - u)
	if u >= 1.0:
		# Settled: just breathing.
		var idle := t - FLY_TIME
		at.y += sin(idle * 1.4) * screen.y * 0.003
		angle += sin(idle * 0.9) * 0.006
	return {"at": at, "height": height, "flip": flip, "angle": angle}


func _draw_note() -> void:
	var screen := _canvas.size
	var p := pose(_t, screen)
	var gone := clampf(_closing / CLOSE_TIME, 0.0, 1.0) if _closing >= 0.0 else 0.0
	# The backdrop darkens as it comes in.
	var u := clampf(_t / FLY_TIME, 0.0, 1.0)
	var dark := clampf((u - 0.3) / 0.6, 0.0, 1.0)
	_canvas.draw_rect(Rect2(Vector2.ZERO, screen),
		Color(BACKDROP, BACKDROP.a * dark * (1.0 - gone)))
	var at: Vector2 = p["at"] + Vector2(0, screen.y * 0.15 * gone * gone)
	var height: float = p["height"] * (1.0 - 0.1 * gone)
	var flip: float = p["flip"]
	var tex: Texture2D = FRONT if flip >= 0.0 else BACK
	var size := Vector2(height * tex.get_width() / float(tex.get_height()), height)
	var fade := 1.0 - gone
	# Its shadow, further off the bigger (nearer) it is.
	var lift := Vector2(0.012, 0.018) * height
	_canvas.draw_set_transform(at + lift, p["angle"], Vector2(absf(flip), 1.0))
	_canvas.draw_texture_rect(tex, Rect2(-size / 2.0, size), false, Color(SHADOW, SHADOW.a * fade))
	_canvas.draw_set_transform(at, p["angle"], Vector2(maxf(absf(flip), 0.02), 1.0))
	# Turned edge-on it catches less light.
	var light := lerpf(0.75, 1.0, absf(flip))
	_canvas.draw_texture_rect(tex, Rect2(-size / 2.0, size), false, Color(light, light, light, fade))
	_canvas.draw_set_transform(Vector2.ZERO)
