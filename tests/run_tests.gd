extends SceneTree
## godot --headless --path . -s res://tests/run_tests.gd [-- test_waves
## test_data]. Add --fixed-fps 60 before -s and it doesn't wait for the clock:
## minutes become seconds. An error logged while a test runs fails it, because a
## test that breaks partway otherwise just stops, with no failures to show. This
## script names no project classes itself: it's compiled before the autoloads
## (Global, Squads) exist, so it loads the tests once they do.

const TEST_DIR := "res://tests/"
const TEST_SCORES := "user://test_high_scores.cfg"

var _ran := false
var _errors := _ErrorCatcher.new()


func _process(_delta: float) -> bool:
	if not _ran:
		_ran = true
		# Not awaited: a test that waits (await process_frame) would make this
		# function return early with something truthy, which ends the run.
		_run_all()
	return false


func _run_all() -> void:
	OS.add_logger(_errors)
	# Runs that tests play to the end mustn't end up in the player's table.
	var high_scores: GDScript = load("res://game/core/high_scores.gd")
	high_scores.save_path = TEST_SCORES
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SCORES))
	var only := OS.get_cmdline_user_args()
	var failed := 0
	var passed := 0
	for file in DirAccess.get_files_at(TEST_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		if not only.is_empty() and file.get_basename() not in only:
			continue
		_errors.take()
		var script: GDScript = load(TEST_DIR + file)
		var load_errors := _errors.take()
		if script == null or not script.can_instantiate() or not load_errors.is_empty():
			# A script with a parse error still loads, with no methods.
			print("FAIL %s: doesn't compile" % file)
			for line in load_errors:
				print("         ", line)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var test: Node = script.new()
			_errors.take()  # Anything from before: the last test's leftovers.
			root.add_child(test)
			await test.call(name)
			for error in _errors.take():
				if not test.expected_error(error):
					test.failures.append("logged an error: " + error)
			if test.failures.is_empty():
				passed += 1
				print("  ok   %s.%s" % [file.get_basename(), name])
			else:
				failed += 1
				print("  FAIL %s.%s" % [file.get_basename(), name])
				for line in test.failures:
					print("         ", line)
			test.queue_free()
			# Or its clean-up would run in the middle of the next test.
			await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SCORES))
	print("%d passed, %d failed" % [passed, failed])
	OS.remove_logger(_errors)
	quit(1 if failed > 0 else 0)


class _ErrorCatcher extends Logger:
	var _errors := PackedStringArray()
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		_errors.append("%s (%s:%d, %s)" % [rationale if rationale != "" else code, file, line, function])
		_lock.unlock()

	func take() -> PackedStringArray:
		_lock.lock()
		var out := _errors
		_errors = PackedStringArray()
		_lock.unlock()
		return out
