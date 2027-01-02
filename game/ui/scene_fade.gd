extends CanvasLayer
## Without the background load, beginning would freeze on character select for
## most of a second. The new scene builds itself and draws its first, slow frames
## behind the black.

const FADE_OUT := 0.2
const FADE_IN := 0.3
## The first ones compile shaders and upload textures.
const SETTLE_FRAMES := 3

var _black: ColorRect
## Loaded ones are kept, so the next game starts just as fast.
var _scenes := {}
var _busy := false


func _ready() -> void:
	layer = 128  # Above every menu and HUD.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 0.0
	_black.visible = false
	add_child(_black)


func preload_scene(path: String) -> void:
	if _scenes.has(path):
		return
	if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
		_scenes[path] = null
	else:
		push_warning("SceneFade: couldn't start loading %s in the background" % path)


func is_busy() -> bool:
	return _busy


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	var tree := get_tree()
	# The old scene stops taking input (and moving) while it fades out.
	var old := tree.current_scene
	if old:
		old.process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().gui_release_focus()
	_black.mouse_filter = Control.MOUSE_FILTER_STOP
	_black.visible = true
	await _fade_to(1.0, FADE_OUT)

	var packed := await _get_scene(path)
	if packed:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(path)  # Shows the real error.
	await tree.scene_changed
	for i in SETTLE_FRAMES:
		await tree.process_frame

	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	await _fade_to(0.0, FADE_IN)
	if not _busy:
		_black.visible = false


func _fade_to(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", alpha, seconds)
	await tween.finished


func _get_scene(path: String) -> PackedScene:
	preload_scene(path)
	var packed: PackedScene = _scenes.get(path)
	if packed:
		return packed
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		packed = ResourceLoader.load_threaded_get(path) as PackedScene
	_scenes[path] = packed
	if packed == null:
		_scenes.erase(path)  # Try again next time.
	return packed
