@tool
extends RefCounted
## The game's version, "{MAJOR}.{protocol}.{date}+{commit}", e.g.
## "0.21.261219+a3f9c2e":
##   MAJOR    - bumped by hand for big milestones.
##   protocol - Squads.PROTOCOL_VERSION: games with the same first two numbers
##              can play Squads together.
##   date     - the date of that commit (committer date, in its own time
##              zone), as YYMMDD.
##   commit   - the git commit it was built from, with "-dirty" on the end
##              when the build has uncommitted changes (to files git tracks).
## Shown in the title screen's bottom-right corner and the pause menu.
##
## The commit and date come from scripts/build_info.gd, which isn't in git and is
## never edited by hand: the git hooks in githooks/ write it after every
## commit, checkout, merge and rebase (git config core.hooksPath githooks),
## and the export plugin (addons/braid_tools/build_info_export.gd) puts a
## fresh one in every export. Run from the editor, git is asked directly, so
## edits since the last commit show as -dirty straight away.
##
## Version is static only; nothing makes an instance.

const MAJOR := 0
const BUILD_INFO := "res://scripts/build_info.gd"
const SlabStyle := preload("res://scripts/ui/slab_style.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
## The on-screen version (make_label): text size, and its gap from the
## screen's corner (64 reads clearly at 1080p); the dark tablet behind
## it keeps it readable over the grass.
const LABEL_FONT_SIZE := 64
const LABEL_MARGIN := 24.0

static var _full := ""


## "0.21.261219+a3f9c2e" (worked out once, then remembered).
static func full() -> String:
	if _full == "":
		var info := _build_info()
		_full = "%d.%d.%s+%s" % [MAJOR, Squads.PROTOCOL_VERSION, info["date"], info["commit"]]
	return _full


## "v0.21.261219+a3f9c2e", for showing on screen.
static func label_text() -> String:
	return "v" + full()


## The version as a label in its parent's bottom-right corner: cream text
## with a dark outline (like the buttons) on the small dark stone tablet the
## controls hints sit on. Add it to a full-screen Control, then call
## place_label() on it.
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


## Pins make_label()'s `label` (already added to a full-screen parent) to
## the bottom-right corner, LABEL_MARGIN in.
static func place_label(label: Label) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -LABEL_MARGIN
	label.offset_bottom = -LABEL_MARGIN


## {"commit": "a3f9c2e", "date": "261219"}: from git when run from the
## editor, else from build_info.gd; "unknown" / "000000" when neither can say.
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


## The git commit checked out at `dir`, as "a3f9c2e", or "a3f9c2e-dirty" when
## files git tracks have uncommitted changes; "" when git can't say (no git,
## not a checkout). Same rule as githooks/write-build-info.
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


## The date of the commit checked out at `dir` as YYMMDD (its committer
## date), e.g. "261219"; "000000" when git can't say. Same rule as
## githooks/write-build-info.
static func git_date(dir: String) -> String:
	var out := []
	if OS.execute("git", ["-C", dir, "log", "-1", "--format=%cd", "--date=format:%y%m%d"], out) != 0 \
			or out.is_empty():
		return "000000"
	var date := str(out[0]).strip_edges()
	return date if date.length() == 6 else "000000"


## The source of a build_info.gd for `commit` made on `date` (YYMMDD)
## (githooks/write-build-info writes the same thing).
static func build_info_source(commit: String, date: String) -> String:
	return ("extends RefCounted\n"
		+ "## Written by githooks/write-build-info (or the export plugin); not in git,\n"
		+ "## don't edit. See scripts/version.gd.\n\n"
		+ "const COMMIT := \"%s\"\n"
		+ "const DATE := \"%s\"\n") % [commit, date]
