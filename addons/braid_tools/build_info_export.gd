@tool
extends EditorExportPlugin
## Puts a fresh scripts/build_info.gd (the commit, for the version number:
## scripts/version.gd) in every export, from git at export time, so a build
## made with uncommitted changes says -dirty even though the git hooks last
## wrote the file at a clean commit. Added by plugin.gd.

const Version := preload("res://scripts/version.gd")


func _get_name() -> String:
	return "BuildInfo"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var commit := Version.git_commit(ProjectSettings.globalize_path("res://"))
	if commit == "":
		commit = "unknown"
		push_warning("Export: couldn't ask git for the commit; the version will say \"unknown\".")
	add_file(Version.BUILD_INFO, Version.build_info_source(commit).to_utf8_buffer(), false)


## The copy on disk is left out: _export_begin added a fresh one.
func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if path == Version.BUILD_INFO:
		skip()
