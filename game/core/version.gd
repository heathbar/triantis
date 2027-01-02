@tool
extends RefCounted
## build_info.gd isn't in git: the git hooks write it after every commit,
## checkout, merge and rebase, and the export plugin puts a fresh one in every
## export. Run from the editor, git is asked directly, so edits since the last
## commit show as -dirty straight away.

const MAJOR := 0
const BUILD_INFO := "res://game/core/build_info.gd"
const SlabStyle := preload("res://game/ui/slab_style.gd")
const StonePanelStyle := preload("res://game/ui/stone_panel_style.gd")
const LABEL_FONT_SIZE := 64
const LABEL_MARGIN := 24.0

static var _full := ""


static func full() -> String:
	if _full == "":
		var info := _build_info()
		_full = "%d.%d.%s+%s" % [MAJOR, Squads.PROTOCOL_VERSION, info["date"], info["commit"]]
	return _full


static func label_text() -> String:
	return "v" + full()


static func make_label() -> Label:
	var label := Label.new()
	label.name = "VersionLabel"
	label.text = label_text()
	UiFonts.apply(label, LABEL_FONT_SIZE)
	SlabStyle.style_label(label)
	var tablet := StonePanelStyle.make(0)
	tablet.content_margin_left = 32
	tablet.content_margin_right = 32
	tablet.content_margin_top = 10
	tablet.content_margin_bottom = 10
	label.add_theme_stylebox_override("normal", tablet)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func place_label(label: Label) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -LABEL_MARGIN
	label.offset_bottom = -LABEL_MARGIN


static func _build_info() -> Dictionary:
	if OS.has_feature("editor"):
		var dir := ProjectSettings.globalize_path("res://")
		var live := git_commit(dir)
		if live != "":
			return {"commit": live, "date": git_date(dir)}
	if ResourceLoader.exists(BUILD_INFO):
		var info := load(BUILD_INFO) as Script
		if info:
			var map := info.get_script_constant_map()
			return {"commit": str(map.get("COMMIT", "unknown")),
				"date": str(map.get("DATE", "000000"))}
	return {"commit": "unknown", "date": "000000"}


## Same rule as githooks/write-build-info.
static func git_commit(dir: String) -> String:
	var out := []
	if OS.execute("git", ["-C", dir, "rev-parse", "--short", "HEAD"], out) != 0 or out.is_empty():
		return ""
	var commit := str(out[0]).strip_edges()
	if commit == "":
		return ""
	out.clear()
	if OS.execute("git", ["-C", dir, "status", "--porcelain", "--untracked-files=no"], out) == 0 \
			and not out.is_empty() and str(out[0]).strip_edges() != "":
		commit += "-dirty"
	return commit


## Same rule as githooks/write-build-info.
static func git_date(dir: String) -> String:
	var out := []
	if OS.execute("git", ["-C", dir, "log", "-1", "--format=%cd", "--date=format:%y%m%d"], out) != 0 \
			or out.is_empty():
		return "000000"
	var date := str(out[0]).strip_edges()
	return date if date.length() == 6 else "000000"


## githooks/write-build-info writes the same thing; keep them in step.
static func build_info_source(commit: String, date: String) -> String:
	return ("extends RefCounted\n"
		+ "## Written by githooks/write-build-info (or the export plugin); not in git,\n"
		+ "## don't edit. See game/core/version.gd.\n\n"
		+ "const COMMIT := \"%s\"\n"
		+ "const DATE := \"%s\"\n") % [commit, date]
