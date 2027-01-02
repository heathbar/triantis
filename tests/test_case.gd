extends Node
## The check helpers record failures instead of stopping, so one run reports
## everything that's wrong.

var failures: PackedStringArray = []
var _expected_errors: PackedStringArray = []

## One count for every file: the runner frees a test at the end of a frame, which
## can be in the middle of the next file's tests, so only the last one out may
## put the real ones back.
static var _profile_users := 0
static var _real_profiles_path := ""
static var _real_session: Array[Dictionary] = []


func use_test_profiles(path: String) -> void:
	var profiles: Node = Global.profiles
	if _profile_users == 0:
		_real_profiles_path = profiles.save_path
		_real_session = profiles.session.duplicate(true)
	_profile_users += 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	profiles.save_path = path
	profiles.load_profiles()


func release_test_profiles(path: String) -> bool:
	_profile_users -= 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _profile_users > 0:
		return false
	var profiles: Node = Global.profiles
	profiles.save_path = _real_profiles_path
	profiles.load_profiles()
	for i in profiles.session.size():
		profiles.session[i] = _real_session[i]
	return true


func expect_error(part: String) -> void:
	_expected_errors.append(part)


func expected_error(error: String) -> bool:
	for part in _expected_errors:
		if part in error:
			return true
	return false


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(got: Variant, want: Variant, message: String) -> void:
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: got %s, want %s" % [message, var_to_str(got), var_to_str(want)])


func check_near(got: float, want: float, message: String, tolerance := 0.0001) -> void:
	if absf(got - want) > tolerance:
		failures.append("%s: got %s, want %s" % [message, got, want])
