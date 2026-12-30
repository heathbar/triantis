extends CanvasLayer
## End-of-wave (or chapter) summary: what each player did during the wave, and
## on a second tab the challenges they earned in it, with what each was for
## (show_summary).
## Also the end-of-run screen, victory or game over (show_final), flipped with
## Left / Right or LB / RB between a scoreboard page (one row per player, their
## unspent resources counting down into their score), a player stats page, a
## damage page (what each player's damage came from: DamageStats) and the
## challenges each player earned in the whole run, the latest first.
## In a squads game every squad gets all four pages, ours first. Runs while
## the game is paused.
##
## Emits `continued` when any player presses A / Enter / Space / Start or
## B / Escape (only B / Escape if `back_only`), after a short delay so nobody
## skips it by accident, then removes itself.
##
## The prompt shows controller buttons as icons ({A} / {B}, see
## scripts/ui/button_prompts.gd).
##
## Mouse: click the prompt to continue (only the prompt, so a held fire button
## can't skip the screen); click a tab to flip pages.
##
## End of the run with `high_scores` given: continuing opens the high score
## screen (high_score_screen.gd) first, and `continued` waits for that. Its B
## comes back here (so its A goes on: a {B} in the run's prompt shows as {A}).
##
## show_replay: character select's {VIEW} shows the last run's end-of-run
## screen again (Global.last_run), counted out already, until B / View.

signal continued

const MenuInput := preload("res://scripts/ui/menu_input.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const PlayerStats := preload("res://scripts/ui/player_stats.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const HighScoreScreen := preload("res://scripts/ui/high_score_screen.gd")
const ChallengeService := preload("res://scripts/challenges/challenge_service.gd")
const ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
const SiegeProgressPage := preload("res://scripts/siege/siege_progress_page.gd")

## Seconds before input is accepted.
const INPUT_DELAY := 1.0
## Shorter, when the screen opens on purpose: show_replay, or back from the
## high scores.
const REPLAY_INPUT_DELAY := 0.3
## Room between the prompt and the replay's "{B} back".
const PROMPT_GAP := 96
## Resource cash-in animation (end of the run): pause before it starts, and
## seconds per resource counted, capped at CASH_IN_MAX_TIME.
const CASH_IN_PAUSE := 0.6
const CASH_IN_TIME_PER_RESOURCE := 0.04
const CASH_IN_MAX_TIME := 2.5
const ResourceIcon := preload("res://scripts/ui/resource_icon.gd")
const BpIcon := preload("res://scripts/siege/bp_icon.gd")
const RESOURCE_COLOR := ResourceIcon.COLOR
const POINTS_COLOR := Color(1, 0.85, 0.3)
const HEADING_COLOR := Color(0.7, 0.7, 0.7)
const TEXT_COLOR := Color(0.85, 0.85, 0.85)
const DEATHS_COLOR := Color(1.0, 0.55, 0.5)
const COLUMNS := ["", "Kills", "Deaths", "Points", "Resources", "Hearts"]
const FINAL_COLUMNS := ["Player", "Kills", "Deaths", "Resources", "Score"]
## Fixed column widths on the end-of-run table, so the numbers don't shift
## while they count and every squad's page lines up.
## The Player column fits a full-length name (ProfileService.MAX_NAME_LENGTH).
const FINAL_COLUMN_WIDTHS := [640, 220, 220, 320, 320]
## End-of-run page area height (fits the stats cards), so flipping between
## pages never moves the title.
## Room between the stone box's edge and the screen inside it.
const BOX_MARGIN := 64
const FINAL_PAGE_HEIGHT := 1000
## Tab bar: the open tab on its colour (the squad's, else the title's), the
## rest dim.
const TAB_BG := Color(0.12, 0.15, 0.12)
const TAB_MUTED := Color(0.55, 0.55, 0.55)
const TAB_FONT_SIZE := 48
const TAB_NAMES := {Page.SCOREBOARD: "SCOREBOARD", Page.STATS: "STATS", Page.DAMAGE: "DAMAGE",
	Page.CHALLENGES: "CHALLENGES", Page.DEFENSES: "DEFENSES"}
## Instead, when a squads game has so many that they don't fit even at
## TAB_MIN_FONT_SIZE.
const TAB_SHORT_NAMES := {Page.SCOREBOARD: "SCORE"}
## Widest the tab bar may get (inside the box on the narrowest screen, 2880
## wide): past it (a squads game of three or four squads, four tabs each)
## the tabs' text shrinks, down to TAB_MIN_FONT_SIZE.
const TAB_BAR_MAX_WIDTH := 2600.0
const TAB_MIN_FONT_SIZE := 28
## Room left and right of a tab's name, as a share of its font size.
const TAB_MARGIN := 0.66
## Between tabs, and between one squad's tabs and the next squad's.
const TAB_SEPARATION := 12
const TAB_SQUAD_GAP := 28
## The DAMAGE page: each kind's colour (its column heading's, and its part of
## each player's bar), the column widths, and the bars' height.
const DAMAGE_COLORS := {
	DamageStats.GUN: Color(1.0, 0.75, 0.35),
	DamageStats.MELEE: Color(0.6, 0.85, 1.0),
	DamageStats.EQUIPMENT: Color(0.55, 0.9, 0.5),
	DamageStats.CLASS_MOD: Color(0.85, 0.6, 1.0),
}
const DAMAGE_NAME_WIDTH := 600
const DAMAGE_COLUMN_WIDTH := 330
const DAMAGE_COLUMN_GAP := 40
const DAMAGE_BAR_HEIGHT := 14
const DAMAGE_BAR_TRACK := Color(0, 0, 0, 0.35)
const ZERO_COLOR := Color(0.5, 0.5, 0.5)
## The CHALLENGES tab: how many columns of challenges a player gets, by the
## number of players side by side, and a column's width. More than
## CHALLENGE_ROWS in a column and the text is smaller; more than
## CHALLENGE_ROWS_SMALL and the last says how many more there are.
const CHALLENGE_COLUMNS := [3, 2, 1, 1]
const CHALLENGE_WIDTH := 600.0
const CHALLENGE_ROWS := 4
const CHALLENGE_ROWS_SMALL := 6
## With more players than that: the most names on a player's line.
const CHALLENGE_NAMES := 4

## True: only B / Escape continues. Set before show_summary() / show_final().
var back_only := false
## Player -> the challenges (ChallengeList entries) they earned since the last
## summary (ChallengeTracker.take_earned). Set before show_summary().
var earned := {}
## An icon to go before show_summary's subtitle (Siege's build points), or
## null. Set it first.
var subtitle_icon: Control
## Siege: heads a column with each row's "bp". Set it first.
var bp_icon: Control
## Siege: what the DEFENSES tab shows (SiegeProgress.row), one per player.
## None: no tab. Set it first (at the end of the run it's in the results).
var defenses: Array = []

var _prompt: HBoxContainer
var _accepting := false
## show_replay: the last run's screen seen again from character select.
var _replay := false

# Pages: the end-of-run screen's (show_final), and show_summary's.
enum Page { SCOREBOARD, STATS, DAMAGE, CHALLENGES, DEFENSES }
## One per squad (just one outside a squads game), ours first:
## {"squad": int, "name": String, "color": Color, "results": Dictionary}.
## `results` is {} until that squad's arrive (see game.gd _cash_in_resources).
## A Campaign squad (team) of several games is one page: "squads" lists its
## games and "have" those whose results are in (merged into `results`, each
## game's slots moved up by its squad number times Global.MAX_PLAYERS so
## they stay apart: see merge_results).
var _squads: Array[Dictionary] = []
## Every page in order: [squad index into _squads, Page].
var _pages: Array = []
## The tabs have their TAB_SHORT_NAMES (see _tab_font_size).
var _short_tabs := false
## show_summary's pages, in tab order.
var _summary_pages: Array[Control] = []
## Whether each has something new in it, so its tab is never dim.
var _new_in_tab: Array[bool] = []
## The page showing: an index into _pages or _summary_pages.
var _page := 0
## Index into _squads -> how far its scoreboard's cash-in count got (0..1).
var _progress := {}
var _points_per_resource := 0.0
var _bonus := 0
## Squads game: whose pages are showing (the squad's name, in its colour).
var _page_header: Label
## One per page, in _pages (or _summary_pages) order.
var _tabs: Array[PanelContainer] = []
## The open tab's colour outside a squads game (the title's).
var _tab_color := Color.WHITE
var _table_holder: VBoxContainer
var _tween: Tween
var _menu := MenuInput.new()
## False for the first INPUT_DELAY: movement still held from the game (stick,
## D-pad, keys) mustn't flip it off page 1.
var _can_flip := false
## End of the run: the high score screen to show on continuing, as
## {"subtitle", "table", "new_ids"} (see HighScoreScreen.show_table), and
## the prompt it shows (the one the run passed in). Empty: none.
var _high_scores := {}
var _high_score_prompt := ""


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


## Between waves. `rows`: one per player, {"player": Node, "kills": int,
## "deaths": int (knock-outs this wave), "points": int, "resources": int,
## "health": int (half hearts)}. `bonus` resources were given to everyone on
## top, and `bonus_hearts` extra max hearts.
func show_summary(title: String, title_color: Color, subtitle: String,
		rows: Array[Dictionary], bonus: int, prompt: String, bonus_hearts := 0) -> void:
	var frame := _build_frame(title, title_color, subtitle, 40)
	_tab_color = title_color
	var count := 0
	for entries: Array in earned.values():
		count += entries.size()
	var tab_bar := _build_tab_bar(frame)
	# How many new ones each has, in gold: seen from the other tabs.
	var tabs := [["SUMMARY", 0], ["CHALLENGES", count]]
	if not defenses.is_empty():
		tabs.insert(1, ["DEFENSES", SiegeProgressPage.new_count(defenses)])
	for i in tabs.size():
		var new: int = tabs[i][1]
		_new_in_tab.append(new > 0)
		_add_tab(tab_bar, "%s (%d)" % tabs[i] if new > 0 else tabs[i][0],
			_show_summary_page.bind(i), TAB_FONT_SIZE, POINTS_COLOR if new > 0 else Color.WHITE)
	_end_tab_bar(tab_bar)
	# Every page in the same place, so the box fits any and flipping never
	# moves anything (_show_summary_page).
	var holder := MarginContainer.new()
	frame.add_child(holder)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 40)
	var earned_rows := rows.map(func(row: Dictionary) -> Dictionary:
		return challenge_row(row["player"], earned.get(row["player"], [])))
	var pages: Array[Control] = [vbox, _build_challenges(earned_rows, "No new challenges this time")]
	if not defenses.is_empty():
		pages.insert(1, SiegeProgressPage.new(defenses))
	for page in pages:
		page.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		holder.add_child(page)
		_summary_pages.append(page)

	var grid := GridContainer.new()
	grid.columns = COLUMNS.size() + (1 if bp_icon else 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 100)
	grid.add_theme_constant_override("v_separation", 20)
	vbox.add_child(grid)

	for heading in COLUMNS:
		grid.add_child(_label(heading, HEADING_COLOR, 56, 10))
	if bp_icon:
		bp_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_child(bp_icon)
	# Most points this wave first (then most points overall, then slot).
	var sorted_rows := rows.duplicate()
	sorted_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["points"] != b["points"]:
			return a["points"] > b["points"]
		if a["player"].points != b["player"].points:
			return a["player"].points > b["player"].points
		return a["player"].player_index < b["player"].player_index)
	for row in sorted_rows:
		var player: Node = row["player"]
		var name_label := _label(player.display_name(), player.color, 88, 16)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(name_label)
		grid.add_child(_label(str(row["kills"]), Color.WHITE, 88, 16))
		grid.add_child(_label(str(row.get("deaths", 0)), DEATHS_COLOR, 88, 16))
		grid.add_child(_label("+%d" % row["points"], Color.WHITE, 88, 16))
		grid.add_child(_label("+%d" % row["resources"], RESOURCE_COLOR, 88, 16))
		grid.add_child(_label("%s / %s" % [CharacterClasses.hearts_text(row["health"]),
				CharacterClasses.hearts_text(player.max_health)], Color(1.0, 0.4, 0.45), 88, 16))
		if bp_icon:
			grid.add_child(_label("+%d" % row["bp"], BpIcon.BP_COLOR, 88, 16))

	if bonus > 0:
		vbox.add_child(_label("Wave bonus: +%d resources each" % bonus, RESOURCE_COLOR, 64, 12))
	if bonus_hearts > 0:
		vbox.add_child(_label("Wave bonus: +%d max heart%s each" % [bonus_hearts,
				"" if bonus_hearts == 1 else "s"], Color(1.0, 0.4, 0.45), 64, 12))
	for row: Dictionary in defenses:
		for item: Dictionary in SiegeProgressPage.new_defenses(row):
			vbox.add_child(_label("%s can now build: %s" % [row["label"], item["name"]], POINTS_COLOR, 64, 12))

	_add_prompt(frame, prompt)
	_show_summary_page(0)
	await get_tree().create_timer(INPUT_DELAY, true).timeout
	_can_flip = true
	_accept_input()
	# A dummy squad (scripts/net/dummy_squad.gd) has nobody to press on.
	if Global.dummy_squad:
		_continue()


## What the CHALLENGES tab shows of one player, as plain data (it's sent to
## the other squads at the end of the run): who, and the ids of `entries`
## (ChallengeList entries), in the order to list them.
static func challenge_row(player: Node, entries: Array) -> Dictionary:
	return {
		"label": player.display_name(),
		"slot": player.player_index,
		"color": player.color,
		"guest": Global.challenges.is_guest(ChallengeService.who_for_player(player)),
		"challenges": entries.map(func(entry: Dictionary) -> String: return str(entry.get("id", ""))),
	}


## The CHALLENGES tab: the players of `rows` (challenge_row) side by side,
## with the challenges they earned and what each was for. `none`: what it says
## if nobody earned any. `ours`: guests are told how to keep theirs.
func _build_challenges(rows: Array, none: String, ours := true) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 40)
	var most := _most_challenges(rows)
	if most == 0:
		page.add_child(_label(none, HEADING_COLOR, 56, 12))
		return page
	rows = rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	if rows.size() > CHALLENGE_COLUMNS.size():
		page.add_child(_build_challenge_names(rows))
	else:
		page.add_child(_build_challenge_columns(rows, most))
	var guests: PackedStringArray = []
	for row: Dictionary in rows:
		if row.get("guest", false) and not _challenges_in(row).is_empty():
			guests.append(str(row.get("label", "")))
	if ours and not guests.is_empty():
		var note := "Sign in with a profile to keep your challenges"
		if rows.size() > 1 and rows.size() <= CHALLENGE_COLUMNS.size():
			note = "%s: sign in with a profile to keep your challenges" % ", ".join(guests)
		page.add_child(_label(note, HEADING_COLOR, 40, 8))
	return page


## Up to four players side by side, their challenges in full.
func _build_challenge_columns(rows: Array, most: int) -> Control:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 70)
	var columns: int = CHALLENGE_COLUMNS[rows.size() - 1]
	var small := most > columns * CHALLENGE_ROWS
	for row: Dictionary in rows:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 24)
		line.add_child(box)
		box.add_child(_label(str(row.get("label", "")), row.get("color", Color.WHITE), 72, 14))
		var entries := _challenges_in(row)
		if entries.is_empty():
			var nothing := _label("None", ZERO_COLOR, 48, 10)
			nothing.custom_minimum_size.x = CHALLENGE_WIDTH
			box.add_child(nothing)
			continue
		var grid := GridContainer.new()
		grid.columns = mini(columns, entries.size())
		grid.add_theme_constant_override("h_separation", 50)
		grid.add_theme_constant_override("v_separation", 16 if small else 26)
		box.add_child(grid)
		var room := columns * CHALLENGE_ROWS_SMALL
		var shown := entries if entries.size() <= room else entries.slice(0, room - 1)
		for entry: Dictionary in shown:
			grid.add_child(_challenge_cell(entry, small))
		if entries.size() > shown.size():
			grid.add_child(_label("and %d more" % (entries.size() - shown.size()), HEADING_COLOR, 40, 8))
	return line


## More players than that (a Campaign squad of several games): a line each,
## with just the challenges' names.
func _build_challenge_names(rows: Array) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 10)
	for row: Dictionary in rows:
		var who := _label(str(row.get("label", "")), row.get("color", Color.WHITE), 44, 10)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(who)
		var entries := _challenges_in(row)
		var names: Array = entries.map(func(entry: Dictionary) -> String: return str(entry["name"]))
		if names.size() > CHALLENGE_NAMES:
			names = names.slice(0, CHALLENGE_NAMES) + ["and %d more" % (names.size() - CHALLENGE_NAMES)]
		var list := _label("None" if names.is_empty() else ", ".join(names),
			ZERO_COLOR if names.is_empty() else POINTS_COLOR, 38, 8)
		list.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(list)
	return grid


## The ChallengeList entries of a challenge_row (without any this build
## doesn't know, in a squads game).
func _challenges_in(row: Dictionary) -> Array:
	return (row.get("challenges", []) as Array).map(func(id: Variant) -> Dictionary:
		return ChallengeList.find(str(id))).filter(func(entry: Dictionary) -> bool:
			return not entry.is_empty())


## The most challenges any one player of `rows` earned.
func _most_challenges(rows: Array) -> int:
	var most := 0
	for row: Dictionary in rows:
		most = maxi(most, _challenges_in(row).size())
	return most


## One challenge on the CHALLENGES tab: its name, and what it was for.
func _challenge_cell(entry: Dictionary, small: bool) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.add_child(_wrapped(str(entry.get("name", "")), POINTS_COLOR, 44 if small else 54))
	cell.add_child(_wrapped(str(entry.get("text", "")), TEXT_COLOR, 32 if small else 38))
	return cell


## A centred label CHALLENGE_WIDTH wide that wraps its text.
func _wrapped(text: String, color: Color, font_size: int) -> Label:
	var label := _label(text, color, font_size, 10 if font_size > 40 else 8)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = CHALLENGE_WIDTH
	label.size.x = CHALLENGE_WIDTH  # now, so it knows how tall it is at once
	return label


## Shows tab `index` of show_summary's. The other stays in place unseen (it
## still counts for the box's size).
func _show_summary_page(index: int) -> void:
	_page = index
	for i in _summary_pages.size():
		_summary_pages[i].modulate.a = 1.0 if i == index else 0.0
		_color_tab(i, _tab_color, i == index, TAB_BG)
		if _new_in_tab[i]:
			_tabs[i].modulate.a = 1.0


## End of the run (won or lost). `squads`: one per squad, ours first, as
## described at _squads (one with squad -1 outside a squads game). Each
## player's unspent resources count down to 0 while their score counts up by
## `points_per_resource` each. Other squads' results can arrive later
## (add_results); their pages say they're waiting until then.
## `high_scores` (optional, see _high_scores): continuing shows that table
## next, with `prompt`; this screen's prompt then just leads to it.
func show_final(title: String, title_color: Color, subtitle: String, bonus: int,
		prompt: String, points_per_resource: float, squads: Array[Dictionary],
		high_scores := {}) -> void:
	_high_scores = high_scores
	var back_prompt := ""
	if _replay:
		prompt = "" if _high_scores.is_empty() else "{A} high scores"
		back_prompt = "{B} back"
	elif not _high_scores.is_empty():
		# B on the high score screen comes back here, so A goes on there.
		_high_score_prompt = prompt.replace("{B}", "{A}")
		prompt = "Press %s for high scores" % ("{B}" if back_only else "{A}")
	_points_per_resource = points_per_resource
	_squads = squads
	for squad in _squads:
		_sort_results(squad["results"])
	for i in _squads.size():
		_pages.append([i, Page.SCOREBOARD])
		_pages.append([i, Page.STATS])
		_pages.append([i, Page.DAMAGE])
		_pages.append([i, Page.CHALLENGES])
		if not _squads[i]["results"].get("defenses", []).is_empty():
			_pages.append([i, Page.DEFENSES])
		if _replay:
			_progress[i] = 1.0  # every count already finished
	_bonus = bonus
	_tab_color = title_color
	var vbox := _build_frame(title, title_color, subtitle, 24)

	# A squads game has a set of tabs per squad, each set a little apart.
	var tab_bar := _build_tab_bar(vbox)
	var tab_font := _tab_font_size()
	for i in _pages.size():
		if i > 0 and _pages[i][0] != _pages[i - 1][0]:
			var gap := Control.new()
			gap.custom_minimum_size.x = TAB_SQUAD_GAP
			tab_bar.add_child(gap)
		_add_tab(tab_bar, _tab_name(_pages[i][1]), _show_page.bind(i), tab_font)
	_end_tab_bar(tab_bar)
	_page_header = _label("", Color.WHITE, 64, 12)
	_page_header.visible = _squads.size() > 1 or _squads[0]["squad"] >= 0
	vbox.add_child(_page_header)

	# Top-aligned (not centred) so short pages sit just under the header.
	_table_holder = VBoxContainer.new()
	_table_holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	_table_holder.custom_minimum_size.y = FINAL_PAGE_HEIGHT
	vbox.add_child(_table_holder)

	_add_prompt(vbox, prompt, back_prompt)
	_show_page(0)
	if _replay:
		_can_flip = true
		await get_tree().create_timer(REPLAY_INPUT_DELAY, true).timeout
		_accept_input()
		return
	get_tree().create_timer(INPUT_DELAY, true).timeout.connect(_allow_flip)

	# Let our scoreboard's count finish before anyone can skip it.
	var wait := maxf(INPUT_DELAY, CASH_IN_PAUSE + _cash_in_duration(_squads[0]["results"]))
	await get_tree().create_timer(wait, true).timeout
	_accept_input()


## Character select's {VIEW}: `run` (Global.last_run, see
## GameBase._show_final_summary) shown again, every count finished.
## B / Escape / View closes it (`continued`); A / Start opens the run's high
## scores, if it had them (their B comes back here).
func show_replay(run: Dictionary) -> void:
	_replay = true
	var squads: Array[Dictionary] = []
	squads.assign((run.get("squads", []) as Array).duplicate(true))
	show_final(str(run.get("title", "")), run.get("title_color", Color.WHITE),
		str(run.get("subtitle", "")), int(run.get("bonus", 0)), "",
		float(run.get("points_per_resource", 0.0)), squads, run.get("high_scores", {}))


## Squads game: `squad`'s end-of-run results arrived (its team's page gets
## them, with any of its team mates' already in).
func add_results(squad: int, results: Dictionary) -> void:
	var i := add_results_to(_squads, squad, results)
	if i < 0:
		return
	_sort_results(_squads[i]["results"])
	if _pages[_page][0] == i and is_inside_tree():
		_show_page(_page)


## Puts game `squad`'s `results` on its team's page in `pages` (show_final's
## `squads`), unless that has them already. Returns the page's index, or -1
## if nothing changed.
static func add_results_to(pages: Array, squad: int, results: Dictionary) -> int:
	for i in pages.size():
		var page: Dictionary = pages[i]
		var members: Array = page.get("squads", [page["squad"]])
		if squad not in members:
			continue
		var have: Array = page.get("have", [])
		if squad in have or (not page.has("squads") and not page["results"].is_empty()):
			return -1
		have.append(squad)
		page["have"] = have
		page["results"] = merge_results(page["results"], results, squad) if page.has("squads") \
			else results
		return i
	return -1


## `into` (one team's results so far, {} for none) with game `squad`'s
## `results` added: their rows, stats cards, damage and challenge rows, slots moved up by
## squad * Global.MAX_PLAYERS (a slot only orders rows and cards here).
static func merge_results(into: Dictionary, results: Dictionary, squad: int) -> Dictionary:
	var out := into.duplicate(true)
	for key in ["players", "stats", "damage", "challenges"]:
		var rows: Array = out.get(key, [])
		for row: Variant in results.get(key, []):
			if row is Dictionary:
				var copy: Dictionary = row.duplicate(true)
				copy["slot"] = int(copy.get("slot", 0)) + squad * Global.MAX_PLAYERS
				rows.append(copy)
		out[key] = rows
	return out


func _input(event: InputEvent) -> void:
	if not _tabs.is_empty():
		var intent: String = _menu.read(event).get("intent", "")
		if intent in ["left", "prev_tab", "right", "next_tab"]:
			get_viewport().set_input_as_handled()
			# Still read while blocked, so a stick held from the game has to
			# be let go and pushed again to count.
			if _can_flip:
				_flip(-1 if intent in ["left", "prev_tab"] else 1)
			return
	if not _accepting:
		return
	if _replay:
		if event.is_action_pressed("escape") or event.is_action_pressed("stats_menu"):
			get_viewport().set_input_as_handled()
			_close()
		elif event.is_action_pressed("ui_accept") or event.is_action_pressed("menu_start"):
			get_viewport().set_input_as_handled()
			_continue()
		return
	var pressed: bool = event.is_action_pressed("escape") or (not back_only and (
		event.is_action_pressed("ui_accept") or event.is_action_pressed("menu_start")))
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	_continue()


## On from this screen: to the high scores if there are any (staying here if
## their B comes back), then `continued`. The replay only opens its high
## scores (_close closes it).
func _continue() -> void:
	if not _accepting:
		return
	if _replay:
		if not _high_scores.is_empty():
			_show_high_scores()
		return
	_accepting = false
	if not _high_scores.is_empty():
		var came_back: bool = await _show_high_scores()
		if came_back:
			return
	continued.emit()
	queue_free()


## The replay's B: closed, back to character select.
func _close() -> void:
	if not _accepting:
		return
	_accepting = false
	continued.emit()
	queue_free()


## Swaps this screen for the high score table until that's left. True if its
## B came back here (this screen shows again), false if it went on.
func _show_high_scores() -> bool:
	_accepting = false
	visible = false
	set_process_input(false)
	if _tween:
		_tween.kill()
		_tween = null
	var screen := HighScoreScreen.new()
	screen.can_go_back = true
	add_sibling(screen)
	screen.show_table(_high_scores["subtitle"], _high_scores["table"],
		_high_scores["new_ids"], "" if _replay else _high_score_prompt)
	await screen.continued
	if not screen.went_back or not is_inside_tree():
		return false
	visible = true
	set_process_input(true)
	_show_page(_page)  # a count the high scores cut short picks up again
	get_tree().create_timer(REPLAY_INPUT_DELAY, true).timeout.connect(_accept_input)
	return true


func _allow_flip() -> void:
	_can_flip = true


func _flip(step: int) -> void:
	var index := posmod(_page + step, _tabs.size())
	if _summary_pages.is_empty():
		_show_page(index)
	else:
		_show_summary_page(index)


## LB  [SCOREBOARD]  [STATS]  [DAMAGE]  [CHALLENGES]  RB, like the shop's tab bar: this,
## then _add_tab for each, then _end_tab_bar.
func _build_tab_bar(parent: Node) -> HBoxContainer:
	var tab_bar := HBoxContainer.new()
	tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_bar.add_theme_constant_override("separation", TAB_SEPARATION)
	parent.add_child(tab_bar)
	tab_bar.add_child(ButtonPrompts.label("{LB}", TAB_MUTED, 52))
	return tab_bar


func _end_tab_bar(tab_bar: HBoxContainer) -> void:
	tab_bar.add_child(ButtonPrompts.label("{RB}", TAB_MUTED, 52))


## Adds a tab (to `_tabs` too); clicking it calls `on_click`.
func _add_tab(tab_bar: HBoxContainer, text: String, on_click: Callable, font_size := TAB_FONT_SIZE,
		color := Color.WHITE) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(10)
	style.content_margin_left = roundi(font_size * TAB_MARGIN)
	style.content_margin_right = roundi(font_size * TAB_MARGIN)
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	var tab := PanelContainer.new()
	tab.add_theme_stylebox_override("panel", style)
	tab.add_child(_label(text, color, font_size, 8))
	tab_bar.add_child(_clickable(tab, on_click))
	_tabs.append(tab)


## Colours tab `index`: `color` if it's the open one, else dim on `idle`.
func _color_tab(index: int, color: Color, active: bool, idle: Color) -> void:
	var style := _tabs[index].get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = color.darkened(0.45) if active else idle
	_tabs[index].modulate = Color.WHITE if active else Color(1, 1, 1, 0.55)


## Makes `label` respond to a left click by calling `on_click`.
func _clickable(label: Control, on_click: Callable):
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT:
			label.accept_event()
			on_click.call())
	return label


## Dim backdrop and a centred column holding the title and subtitle.
func _build_frame(title: String, title_color: Color, subtitle: String, separation: int) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The whole screen sits in a dark stone box (the menus' board).
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", StonePanelStyle.floating(BOX_MARGIN))
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", separation)
	box.add_child(vbox)

	vbox.add_child(_label(title, title_color, 200, 28))
	if subtitle != "":
		var line := _label(subtitle, TEXT_COLOR, 72, 14)
		if subtitle_icon == null:
			vbox.add_child(line)
		else:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 16)
			row.add_child(subtitle_icon)
			row.add_child(line)
			vbox.add_child(row)
	return vbox


## Reserve the prompt's space now so the layout doesn't jump when it appears.
## `back_prompt` (the replay's "{B} back") goes after it; clicking either
## does what its button does.
func _add_prompt(parent: Node, prompt: String, back_prompt := "") -> void:
	_prompt = HBoxContainer.new()
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("separation", PROMPT_GAP)
	_prompt.modulate.a = 0.0
	for part: Array in [[prompt, _continue], [back_prompt, _close]]:
		if part[0] == "":
			continue
		var label := ButtonPrompts.label(part[0], TEXT_COLOR, 64, 12)
		label.add_theme_font_override("normal_font", UiFonts.BOLD)
		_prompt.add_child(_clickable(label, part[1]))
	parent.add_child(_prompt)


func _accept_input() -> void:
	# (Hidden: the high scores are up, and coming back from them waits anew.)
	if not is_inside_tree() or not visible:
		return
	_accepting = true
	create_tween().tween_property(_prompt, "modulate:a", 1.0, 0.3)


## Shows page `index` of the end-of-run screen. A scoreboard picks up its
## cash-in count where it left off (or starts it the first time it's seen).
func _show_page(index: int) -> void:
	_page = index
	if _tween:
		_tween.kill()
		_tween = null
	for child in _table_holder.get_children():
		_table_holder.remove_child(child)
		child.queue_free()

	var squad_i: int = _pages[index][0]
	var kind: Page = _pages[index][1]
	var squad: Dictionary = _squads[squad_i]
	if squad["squad"] >= 0:
		_page_header.text = "%s Squad" % squad["name"]
		_page_header.add_theme_color_override("font_color", squad["color"])
	for t in _tabs.size():
		var tab_squad: Dictionary = _squads[_pages[t][0]]
		var color: Color = tab_squad["color"] if tab_squad["squad"] >= 0 else _tab_color
		# Squads: every tab keeps a dark shade of its squad's colour, so the
		# pairs tell apart; otherwise the shop's dark row colour.
		_color_tab(t, color, t == index, color.darkened(0.8) if tab_squad["squad"] >= 0 else TAB_BG)
		# Gold with something in it, and ours is never dim (as on the summary
		# between rounds).
		if _pages[t][1] == Page.CHALLENGES \
				and _most_challenges(tab_squad["results"].get("challenges", [])) > 0:
			(_tabs[t].get_child(0) as Label).add_theme_color_override("font_color", POINTS_COLOR)
			if _pages[t][0] == 0:
				_tabs[t].modulate.a = 1.0
		if _pages[t][1] == Page.DEFENSES and SiegeProgressPage.new_count(tab_squad["results"]["defenses"]) > 0:
			(_tabs[t].get_child(0) as Label).add_theme_color_override("font_color", POINTS_COLOR)
			_tabs[t].modulate.a = 1.0

	var results: Dictionary = squad["results"]
	if results.is_empty():
		var text := "No results came from %s" if _replay else "Waiting for %s's results..."
		_table_holder.add_child(_label(text % squad["name"], TEXT_COLOR, 56, 12))
		return
	if kind == Page.STATS:
		_build_stats_cards(results)
		return
	if kind == Page.DAMAGE:
		_build_damage_table(results)
		return
	if kind == Page.DEFENSES:
		_table_holder.add_child(SiegeProgressPage.new(results["defenses"]))
		return
	if kind == Page.CHALLENGES:
		var none := "No challenges earned this run" if results.has("challenges") \
			else "No challenges from this game"  # (an older build, in a squads game)
		_table_holder.add_child(_build_challenges(results.get("challenges", []), none, squad_i == 0))
		return

	var views := _build_final_table(results)
	var from: float = _progress.get(squad_i, 0.0)
	_apply_cash_in(views, results, from)
	if from >= 1.0:
		return
	var duration := _cash_in_duration(results)
	if duration <= 0.0:
		_progress[squad_i] = 1.0
		return
	_tween = create_tween()
	if from == 0.0:
		_tween.tween_interval(CASH_IN_PAUSE)
	_tween.tween_method(func(t: float) -> void:
		_progress[squad_i] = t
		_apply_cash_in(views, results, t), from, 1.0, duration * (1.0 - from))
	_tween.tween_callback(_pop_scores.bind(views))


## One PlayerStats card per player, side by side.
func _build_stats_cards(results: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_table_holder.add_child(row)
	for data: Dictionary in results.get("stats", []):
		var card := PlayerStats.new()
		row.add_child(card)
		card.show_stats(data)


## The DAMAGE page: what each player's damage came from (DamageStats), most
## damage first, each with a bar in the kinds' colours, as long as their
## share of the most anyone dealt:
##   Player   Gun      Melee   Equipment   Class Mods   Total
##   Heath    12,345   1,234   2,345       3,456        19,380
##   [=======gun=======|mel|=equip=|==mods==]
func _build_damage_table(results: Dictionary) -> void:
	var rows: Array = results.get("damage", []).duplicate()
	if rows.is_empty():
		# (Results from an older build, in a squads game.)
		_table_holder.add_child(_label("No damage stats from this game", TEXT_COLOR, 56, 12))
		return
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := DamageStats.total(a)
		var tb := DamageStats.total(b)
		if ta != tb:
			return ta > tb
		return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	var top := maxi(DamageStats.total(rows[0]), 1)
	# A Campaign team of several games can have more rows than fit at full size.
	var font_size := 72 if rows.size() <= Global.MAX_PLAYERS else 56

	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_theme_constant_override("separation", 22)
	_table_holder.add_child(table)

	var heading := _damage_line()
	heading.add_child(_damage_cell("Player", HEADING_COLOR, 48, DAMAGE_NAME_WIDTH,
		HORIZONTAL_ALIGNMENT_LEFT))
	for kind in DamageStats.KINDS:
		heading.add_child(_damage_cell(DamageStats.NAMES[kind], DAMAGE_COLORS[kind], 48))
	heading.add_child(_damage_cell("Total", HEADING_COLOR, 48))
	table.add_child(heading)

	for row: Dictionary in rows:
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 6)
		table.add_child(entry)
		var line := _damage_line()
		line.add_child(_damage_cell(str(row.get("label", "")), row.get("color", Color.WHITE), font_size,
			DAMAGE_NAME_WIDTH, HORIZONTAL_ALIGNMENT_LEFT))
		for kind in DamageStats.KINDS:
			var value := int(row.get(String(kind), 0))
			line.add_child(_damage_cell(damage_text(value), Color.WHITE if value > 0 else ZERO_COLOR,
				font_size))
		line.add_child(_damage_cell(damage_text(DamageStats.total(row)), POINTS_COLOR, font_size))
		entry.add_child(line)
		entry.add_child(_damage_bar(row, top))


func _damage_line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", DAMAGE_COLUMN_GAP)
	return line


## One DAMAGE page cell: `width` wide, numbers lined up on the right.
func _damage_cell(text: String, color: Color, font_size: int, width := DAMAGE_COLUMN_WIDTH,
		align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var cell := _label(text, color, font_size, 10 if font_size < 60 else 14)
	cell.custom_minimum_size.x = width
	cell.horizontal_alignment = align
	return cell


## `row`'s damage as a bar across the table: a part per kind in its colour,
## the whole as long as its total's share of `top` (on a dark track).
func _damage_bar(row: Dictionary, top: int) -> Control:
	var track := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DAMAGE_BAR_TRACK
	track.add_theme_stylebox_override("panel", style)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.custom_minimum_size.y = DAMAGE_BAR_HEIGHT
	track.add_child(bar)
	for kind in DamageStats.KINDS:
		var value := int(row.get(String(kind), 0))
		if value <= 0:
			continue
		var part := ColorRect.new()
		part.color = DAMAGE_COLORS[kind]
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_stretch_ratio = value
		bar.add_child(part)
	var rest := top - DamageStats.total(row)
	if rest > 0:
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.size_flags_stretch_ratio = rest
		bar.add_child(gap)
	return track


## A damage figure with thousands separators ("12,345"), or in millions past
## a million ("1.23M"), so every column stays narrow.
static func damage_text(amount: int) -> String:
	if amount >= 1000000:
		return "%.2fM" % (amount / 1000000.0)
	var digits := str(maxi(amount, 0))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return digits + out


## The biggest tab text size (from TAB_FONT_SIZE down) that keeps the tab bar
## within TAB_BAR_MAX_WIDTH, with the short names if the full ones never do.
func _tab_font_size() -> int:
	_short_tabs = false
	_short_tabs = _tab_bar_width(TAB_MIN_FONT_SIZE) > TAB_BAR_MAX_WIDTH
	var font_size := TAB_FONT_SIZE
	while font_size > TAB_MIN_FONT_SIZE and _tab_bar_width(font_size) > TAB_BAR_MAX_WIDTH:
		font_size -= 4
	return font_size


func _tab_name(page: Page) -> String:
	return TAB_SHORT_NAMES.get(page, TAB_NAMES[page]) if _short_tabs else TAB_NAMES[page]


## About how wide the tab bar is with tab text `font_size` (the LB / RB
## icons counted as 80 each).
func _tab_bar_width(font_size: int) -> float:
	var width := 2.0 * (80.0 + TAB_SEPARATION)
	for page: Array in _pages:
		width += UiFonts.BOLD.get_string_size(_tab_name(page[1]), HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x + 2.0 * roundi(font_size * TAB_MARGIN) + TAB_SEPARATION
	return width + (_squads.size() - 1) * (TAB_SQUAD_GAP + TAB_SEPARATION)


## The end-of-run table:
##   Player   Kills   Deaths   Resources   Score
##   Heath    42      3        12          620
## (rows sorted by final score, see _sort_results)
## Returns one view per player: {"row" (the results row), "resources", "score" (Labels)}.
func _build_final_table(results: Dictionary) -> Array:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	_table_holder.add_child(vbox)
	if _bonus > 0:
		vbox.add_child(_label("Wave bonus: +%d resources each" % _bonus, RESOURCE_COLOR, 56, 12))

	var grid := GridContainer.new()
	grid.columns = FINAL_COLUMNS.size()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 16)
	vbox.add_child(grid)
	for i in FINAL_COLUMNS.size():
		var heading := _label(FINAL_COLUMNS[i], HEADING_COLOR, 56, 10)
		heading.custom_minimum_size.x = FINAL_COLUMN_WIDTHS[i]
		if i == 0:
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(heading)

	var views := []
	for row: Dictionary in results["players"]:
		var name_label := _label(row["label"], row["color"], 88, 16)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(name_label)
		grid.add_child(_label(str(row["kills"]), Color.WHITE, 88, 16))
		grid.add_child(_label(str(row.get("deaths", 0)), DEATHS_COLOR, 88, 16))
		var resources := _label("", RESOURCE_COLOR, 88, 16)
		grid.add_child(resources)
		var score := _label("", POINTS_COLOR, 88, 16)
		grid.add_child(score)
		views.append({"row": row, "resources": resources, "score": score})
	return views


## Orders `results`' scoreboard rows by final score, highest first (ties by
## slot), and its stats cards to match. In place.
func _sort_results(results: Dictionary) -> void:
	var players: Array = results.get("players", [])
	if players.is_empty():
		return
	players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := _final_score(a)
		var sb := _final_score(b)
		if sa != sb:
			return sa > sb
		return a.get("slot", 0) < b.get("slot", 0))
	# Stats cards follow the scoreboard order (results from an older build
	# without slots keep their own order).
	var stats: Array = results.get("stats", [])
	if stats.is_empty() or not players[0].has("slot") or not stats[0].has("slot"):
		return
	var order := {}
	for i in players.size():
		order[players[i]["slot"]] = i
	stats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return order.get(a["slot"], 99) < order.get(b["slot"], 99))


## A scoreboard row's score once its resources are cashed in.
func _final_score(row: Dictionary) -> int:
	return row["points_before"] + roundi(row["resources"] * _points_per_resource)


## Seconds the cash-in count takes for these results (0 if nothing to count).
func _cash_in_duration(results: Dictionary) -> float:
	return minf(_most_resources(results) * CASH_IN_TIME_PER_RESOURCE, CASH_IN_MAX_TIME)


func _most_resources(results: Dictionary) -> int:
	var most := 0
	for row: Dictionary in results.get("players", []):
		most = maxi(most, row["resources"])
	return most


## Shows the count `t` (0..1) of the way through: everyone counts at the same
## speed, so smaller piles just finish sooner.
func _apply_cash_in(views: Array, results: Dictionary, t: float) -> void:
	var most := _most_resources(results)
	for v in views:
		var total: int = v["row"]["resources"]
		var counted := mini(roundi(t * most), total)
		v["resources"].text = str(total - counted)
		v["score"].text = str(v["row"]["points_before"] + roundi(counted * _points_per_resource))


func _pop_scores(views: Array) -> void:
	for v in views:
		var score: Label = v["score"]
		score.pivot_offset = score.size / 2.0
		# Bound to the label, so flipping the page mid-pop just drops it.
		var pop := score.create_tween()
		pop.tween_property(score, "scale", Vector2(1.2, 1.2), 0.1)
		pop.tween_property(score, "scale", Vector2.ONE, 0.15)


func _label(text: String, color: Color, font_size: int, outline: int) -> Label:
	return UiFonts.label(text, color, font_size, outline, UiFonts.BOLD)  # bold reads better, like the shop
