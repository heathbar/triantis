class_name EndingNote
extends CanvasLayer
## It belongs to the game, not the boss, which is freed when the wave ends. It
## keeps going while the game's paused, because the wave ends under it, and stays
## under the summaries (layer 50).

signal closed

const GROUP := "ending_note"
const FRONT := preload("res://assets/ui/thank_you_note.png")
const BACK := preload("res://assets/ui/thank_you_note_back.png")
const ButtonPrompts := preload("res://game/ui/button_prompts.gd")

const FLY_TIME := 2.4
const PROMPT_AFTER := 1.0
const CLOSE_TIME := 0.45
const FULL_HEIGHT := 0.84
const SETTLE_TILT := -0.03
const START_HEIGHT := 9.0
const THROW_HEIGHT := 0.4
const THROW_SIDE := 0.18
const FLIPS := 4
const BACKDROP := Color(0.02, 0.02, 0.04, 0.85)
const SHADOW := Color(0, 0, 0, 0.4)
const PROMPT_COLOR := Color(0.95, 0.93, 0.88)

var _from := Vector2.ZERO
var _from_height := 40.0
var _t := 0.0
var _closing := -1.0
var _canvas: Control
var _prompt: Control
var _accepting := false


## A copy that heard late picks it up part way.
static func launch(game: Node, world_at: Vector2, age := 0.0) -> void:
	if not game.get_tree().get_nodes_in_group(GROUP).is_empty():
		return
	var note := EndingNote.new()
	var to_ui: Transform2D = game.world_to_ui()
	note._from = to_ui * world_at
	note._from_height = START_HEIGHT * to_ui.get_scale().y
	note._t = age
	game.add_child(note)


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


func pose(t: float, screen: Vector2) -> Dictionary:
	var u := clampf(t / FLY_TIME, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - u, 3.0)
	var centre := screen / 2.0 + Vector2(0, -screen.y * 0.02)
	# Off to the side too, towards the middle, so it's seen to fly even if the
	# Vault's near the top of the screen.
	var side := signf(centre.x - _from.x) if absf(centre.x - _from.x) > screen.x * 0.05 else 1.0
	var high := Vector2(_from.x + side * screen.x * THROW_SIDE, _from.y - screen.y * THROW_HEIGHT)
	high.y = maxf(high.y, screen.y * 0.04)
	var a := _from.lerp(high, ease_out)
	var b := high.lerp(centre, ease_out)
	var at := a.lerp(b, ease_out)
	at.x += sin(t * 5.5) * screen.y * 0.04 * (1.0 - u)
	var full := screen.y * FULL_HEIGHT
	var grow := 0.3 * smoothstep(0.0, 0.35, u) + 0.7 * smoothstep(0.3, 1.0, u)
	var height := _from_height * pow(full / _from_height, grow)
	var flip := cos(FLIPS * TAU * ease_out)
	var angle := lerpf(-2.4, SETTLE_TILT, ease_out) + sin(t * 7.0) * 0.3 * (1.0 - u)
	if u >= 1.0:
		var idle := t - FLY_TIME
		at.y += sin(idle * 1.4) * screen.y * 0.003
		angle += sin(idle * 0.9) * 0.006
	return {"at": at, "height": height, "flip": flip, "angle": angle}


func _draw_note() -> void:
	var screen := _canvas.size
	var p := pose(_t, screen)
	var gone := clampf(_closing / CLOSE_TIME, 0.0, 1.0) if _closing >= 0.0 else 0.0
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
	var lift := Vector2(0.012, 0.018) * height
	_canvas.draw_set_transform(at + lift, p["angle"], Vector2(absf(flip), 1.0))
	_canvas.draw_texture_rect(tex, Rect2(-size / 2.0, size), false, Color(SHADOW, SHADOW.a * fade))
	_canvas.draw_set_transform(at, p["angle"], Vector2(maxf(absf(flip), 0.02), 1.0))
	var light := lerpf(0.75, 1.0, absf(flip))
	_canvas.draw_texture_rect(tex, Rect2(-size / 2.0, size), false, Color(light, light, light, fade))
	_canvas.draw_set_transform(Vector2.ZERO)
