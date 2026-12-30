extends HBoxContainer
## The summaries' DEFENSES tab: each player's Siege rank with their class, and
## what they can build and when the rest comes. `rows`: SiegeProgress.row.

const SiegeProgress := preload("res://scripts/siege/siege_progress.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")

const WIDTH := 600.0
const BAR_HEIGHT := 26.0
const NEW_COLOR := Color(1, 0.85, 0.3)
const HAVE_COLOR := Color(0.9, 0.9, 0.9)
const LOCKED_COLOR := Color(0.5, 0.5, 0.5)
const DIM_COLOR := Color(0.7, 0.7, 0.7)
const BAR_COLOR := Color(0.4, 0.95, 0.45)
const BAR_BACK := Color(0, 0, 0, 0.45)


static func new_defenses(row: Dictionary) -> Array:
	var had := SiegeProgress.unlocked(row["class"], SiegeProgress.rank_at(row["xp_before"], row["class"])).size()
	return SiegeProgress.unlocked(row["class"], SiegeProgress.rank_at(row["xp"], row["class"])).slice(had)


static func new_count(rows: Array) -> int:
	return rows.reduce(func(sum: int, row: Dictionary) -> int: return sum + new_defenses(row).size(), 0)


func _init(rows: Array) -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 70)
	for row: Dictionary in rows:
		add_child(_column(row))


func _column(row: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 6)
	var xp: int = row["xp"]
	var rank := SiegeProgress.rank_at(xp, row["class"])
	var top := rank >= SiegeProgress.max_rank(row["class"])
	box.add_child(_label(row["label"], row["color"], 72))
	box.add_child(_label("%s rank %d" % [CharacterClasses.CLASSES[row["class"]]["name"], rank], Color.WHITE, 56))
	var from := SiegeProgress.xp_for_rank(rank)
	var need := SiegeProgress.xp_for_rank(rank + 1) - from
	box.add_child(_bar(1.0 if top else float(xp - from) / need))
	var gained := "+%d XP" % (xp - row["xp_before"])
	box.add_child(_label("%s     everything unlocked" % gained if top
		else "%s     %d / %d to rank %d" % [gained, xp - from, need, rank + 1], DIM_COLOR, 40))
	var all := SiegeProgress.order(row["class"])
	var have := SiegeProgress.unlocked(row["class"], rank).size()
	var fresh := new_defenses(row).size()
	for i in all.size():
		var line := HBoxContainer.new()
		var is_new := i < have and i >= have - fresh
		var color := NEW_COLOR if is_new else (HAVE_COLOR if i < have else LOCKED_COLOR)
		var item := _label(all[i]["name"], color, 44)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_child(item)
		if is_new:
			line.add_child(_label("NEW", color, 44))
		elif i >= have:
			line.add_child(_label("Rank %d" % (i - SiegeProgress.STARTERS + 2), color, 44))
		box.add_child(line)
	if row["guest"]:
		box.add_child(_label("Sign in with a profile to keep your rank", DIM_COLOR, 32))
	return box


func _bar(share: float) -> Control:
	var back := ColorRect.new()
	back.color = BAR_BACK
	back.custom_minimum_size = Vector2(WIDTH, BAR_HEIGHT)
	var fill := ColorRect.new()
	fill.color = BAR_COLOR
	fill.size = Vector2(roundf(WIDTH * share), BAR_HEIGHT)
	back.add_child(fill)
	return back


func _label(text: String, color: Color, font_size: int) -> Label:
	return UiFonts.label(text, color, font_size, 10, UiFonts.BOLD)
