extends "res://scripts/braid/braid_game.gd"
## The tutorial (title screen > Tutorial: Global.start_tutorial): a few strips
## of a Campaign lane, played for real by everyone who's signed in.
##
## It's a run of lessons (LESSONS, each a script in scripts/tutorial/lessons/).
## When everyone has walked to where the next one starts, the game pauses and
## a card explains something (lesson_card.gd); once they've all pressed A it
## carries on, and every player has to do it, with the tally at the top of
## the screen (tutorial_hud.gd), before the barrier at the far end of the
## lesson's stretch opens and they go on to the next. scripts/tutorial/
## lesson.gd is the course of one.
##
## The lane is this mode's own (_act_layout): three short chapters with a
## shop at the end of each, and beside it a second lane, the "squad next
## door"'s, for the fences, pads and turrets to look into.
##   chapter 1  moving, shooting, swinging, resources, equipment, the shop
##   chapter 2  reviving, fences, airstrike pads, turrets, Class Mods
##   chapter 3  the tide: a chapter played as in a real run
## Only that last one has the Campaign's own spawns and tide: before it the
## lessons bring what they need (practice_enemies.gd; add_extra for practice
## players), and nothing hurries anyone.
##
## Nobody can lose: whoever's knocked out gets back up after DOWN_TIME, with
## every heart. And it isn't a run: no high scores or challenges (but Read
## the Manual, for finishing it), and it ends back on the title screen.

const Lesson := preload("res://scripts/tutorial/lesson.gd")
const LessonCard := preload("res://scripts/tutorial/lesson_card.gd")
const TutorialHud := preload("res://scripts/tutorial/tutorial_hud.gd")
const PracticeBot := preload("res://scripts/tutorial/practice_bot.gd")
const LESSONS := [
	preload("res://scripts/tutorial/lessons/move.gd"),
	preload("res://scripts/tutorial/lessons/shoot.gd"),
	preload("res://scripts/tutorial/lessons/swing.gd"),
	preload("res://scripts/tutorial/lessons/resources.gd"),
	preload("res://scripts/tutorial/lessons/equipment.gd"),
	preload("res://scripts/tutorial/lessons/checkpoint.gd"),
	preload("res://scripts/tutorial/lessons/shop.gd"),
	preload("res://scripts/tutorial/lessons/revive.gd"),
	preload("res://scripts/tutorial/lessons/fences.gd"),
	preload("res://scripts/tutorial/lessons/airstrike.gd"),
	preload("res://scripts/tutorial/lessons/turrets.gd"),
	preload("res://scripts/tutorial/lessons/class_mods.gd"),
	preload("res://scripts/tutorial/lessons/tide.gd"),
]

## Our lane, and the one next door.
const OURS := 0
const NEXT_DOOR := 1
## Seconds before the first card, so everyone sees where they are first.
const OPENING := 0.7
## Seconds "NICE!" stays before the way on opens.
const PRAISE_TIME := 1.2
## Seconds a player stays down.
const DOWN_TIME := 2.0
## Knocked out by the tide, they get up this far ahead of it (px)...
const TIDE_CLEARANCE := 220.0
## ...and nothing hurts them for this long (seconds).
const GRACE := 1.5
const TICK := preload("res://assets/misc/tone.wav")

## One physics frame of play has gone by (none do while the game's paused).
signal ticked

var lessons: Array[Lesson] = []
## The lesson going on (from walking to it to its end).
var lesson: Lesson
var tutorial_hud: TutorialHud
## Practice players (add_extra): on our side, but nobody's.
var extras: Array[Node] = []
## The shop's mat works (between lessons it's just a mat).
var mat_on := false
## Chapter 3: the chapter runs as in the real game, spawns, tide and all.
var tide_on := false
## Enemies drop resources (from the lesson on them on).
var drops_on := false
## Seconds played.
var time := 0.0
## Player -> seconds they've been down.
var _down := {}


func _init() -> void:
	acts = 1
	for script: Script in LESSONS:
		var made: Lesson = script.new()
		made.game = self
		made.number = lessons.size()
		lessons.append(made)


func _ready() -> void:
	super()
	tutorial_hud = TutorialHud.new()
	tutorial_hud.game = self
	add_child(tutorial_hud)
	pause_menu.lesson_skipped.connect(func() -> void:
		if lesson:
			lesson.skipped = true)
	_teach()


func _exit_tree() -> void:
	super()
	for l in lessons:
		if is_instance_valid(l) and l.get_parent() == null:
			l.free()  # (never got to it)


func _teach() -> void:
	await wait(OPENING)
	for l in lessons:
		lesson = l
		add_child(l)
		pause_menu.location = "TUTORIAL   Lesson %d / %d: %s" % [l.number + 1, lessons.size(), l.title]
		await l.run()
		if l.skipped:
			_skip_ahead(l.number + 1)
		l.queue_free()
	lesson = null
	await _finish()


## `l` was skipped: everyone goes straight to where the next lesson starts,
## if it's further along the same chapter.
func _skip_ahead(next: int) -> void:
	if state != State.RUNNING or next >= lessons.size():
		return
	var s := lessons[next].starts + BraidTuning.FLOW_CELL
	if s > level.segment_start(segment) and s < level.gate_x(segment) and not everyone_past(lessons[next].starts):
		_place_players(s)


func _finish() -> void:
	var card := LessonCard.new()
	add_child(card)
	card.open_last(all_players)
	await card.closed
	for player in all_players:
		Global.challenges.unlock(Global.challenges.who_for_player(player), "read_the_manual")
	Global.go_to_title()


# --- For the lessons ------------------------------------------------------------------

## Returns after `seconds` of play.
func wait(seconds: float) -> void:
	var until := time + seconds
	while time < until:
		await ticked


## True once all our players are up and at least at progress `s`.
func everyone_past(s: float) -> bool:
	return all_players.all(func(player: Node2D) -> bool:
		return not player.is_dead() and level.progress(player.global_position) >= s)


## Stops the game for `l`'s card until every player has pressed A.
## `resume` false: leaves it stopped (the card is over the shop).
func show_card(l: Lesson, resume := true) -> void:
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	var card := LessonCard.new()
	add_child(card)
	card.open(l, lessons.size(), all_players)
	await card.closed
	if resume:
		get_tree().paused = false
		pause_menu.enabled = true


## Everyone's done it: "NICE!", and everyone's hearts are back.
func well_done() -> void:
	tutorial_hud.praise()
	play_tick(1.25)
	for player in all_players:
		player.restore_all_lives()
	await wait(PRAISE_TIME)


## A short note as a player gets something done, higher the nearer to 1 (all
## of it) `share` is.
func play_tick(share: float) -> void:
	var note := AudioStreamPlayer.new()
	note.stream = TICK
	note.bus = Global.SFX_BUS
	note.volume_linear = 0.35
	note.pitch_scale = 1.2 + 0.8 * share
	note.finished.connect(note.queue_free)
	add_child(note)
	note.play()


## Returns once our squad's in the shop at the end of the chapter, the game
## paused: when someone steps on its mat, or as soon as `l` is skipped.
func into_shop(l: Lesson) -> void:
	mat_on = true
	while state == State.RUNNING and not l.skipped:
		await ticked
	_end_segment()


## On to the next chapter, from the shop.
func next_chapter() -> void:
	_open_and_start()


## Starts this chapter over as the Campaign plays one: enemies from its waves,
## the tide behind the squad, and the mat at its end.
func start_tide() -> void:
	tide_on = true
	_start_segment(segment)


## Another player at `at`, played by the tutorial (PracticeBot): character
## `character` (Global.CHARACTERS), called `called`. Nothing hurts them, and
## enemies leave them alone unless they're sent after them. Not one of
## all_players: no HUD panel, no shop, no share of anything.
func add_extra(character: int, at: Vector2, called: String) -> Player:
	var extra: Player = PLAYER_SCENE.instantiate()
	extra.game = self
	extra.move_bounds = level.bounds
	extra.player_index = Global.MAX_PLAYERS + extras.size()
	extra.player_name = called
	extra.device = PlayerBot.device_for(extra.player_index)
	extra.bot = PracticeBot.new()
	extra.add_child(extra.bot)
	extra.color = Global.CHARACTERS[character]["color"]
	extra.skin = posmod(7 + extras.size() * 5, Global.PlayerSkins.count())
	extra.class_id = Global.CHARACTERS[character]["class"]
	var loadout := Global.loadout_for_character(character)
	extra.attributes = loadout["attributes"]
	extra.gun_id = loadout["gun"]
	extra.melee_id = loadout["melee"]
	extra.equipment_id = loadout["equipment"]
	extra.position = level.nearest_open(at)
	extra.safe = true
	_prepare_player(extra)
	extra.revived.connect(_set_apart.bind(extra))
	players_root.add_child(extra)
	_set_apart(extra)
	extras.append(extra)
	return extra


## Enemies, prices, pushing past each other...: they go by these groups.
func _set_apart(extra: Player) -> void:
	extra.remove_from_group("players")
	extra.remove_from_group("all_players")


## `extra` fades away, then goes, and with them what's theirs but not part of
## them: the X on them if they're down, and any shots still in the air (a shot
## has to have its shooter when it hits something).
func remove_extra(extra: Player, seconds := 0.4) -> void:
	extras.erase(extra)
	if not is_instance_valid(extra):
		return
	var going: Array[Node2D] = [extra]
	if is_instance_valid(extra._death_marker):
		going.append(extra._death_marker)
	var fade := extra.create_tween().set_parallel()
	for node in going:
		fade.tween_property(node, "modulate:a", 0.0, seconds)
	fade.chain().tween_callback(func() -> void:
		for shot in get_tree().get_nodes_in_group("projectiles"):
			if shot.shooter == extra:
				going.append(shot)
		for node in going:
			node.queue_free())


## The airstrike pads on our side of the fences.
func our_pads() -> Array:
	return level.favours.filter(func(pad: Node) -> bool: return pad.lane == OURS)


## Airstrike pad `pad` is there and works, or not (until the lesson on it).
func show_pad(pad: Node2D, on: bool) -> void:
	pad.visible = on
	pad.set_physics_process(on)


## Characters (Global.CHARACTERS indexes) nobody here is playing.
func spare_characters() -> Array:
	var taken := all_players.map(func(p: Player) -> String: return p.class_id)
	return range(Global.CHARACTERS.size()).filter(func(c: int) -> bool:
		return not Global.CHARACTERS[c].get("sandbox", false) and not Global.CHARACTERS[c]["class"] in taken)


# --- The lane -------------------------------------------------------------------------

func _act_layout(_a: int) -> Dictionary:
	return {"lanes": 2, "segments": [
		{"slots": [
			_slot(640.0, "start1", "", "solid", {"opener": true}),
			_slot(1280.0, "open"),
			_slot(640.0, "rest3"),
		]},
		{"slots": [
			_slot(640.0, "rest2", "start1"),
			_slot(640.0, "rest5", "start1", "fence"),
			_slot(640.0, "start1", "start1", "fence"),
			# A turret each.
			_slot(640.0, "rest5", "start1", "solid", {"turrets":
				range(Global.players.size()).map(func(_i: int) -> Dictionary:
					return {"lane": OURS, "target": NEXT_DOOR})}),
		]},
		{"slots": [
			_slot(1280.0, "open"),
			_slot(1280.0, "pillars"),
		]},
	]}


## One stretch of the lanes (BraidLevel.build's slots): strip `ours` in our
## lane, `theirs` next door ("": plain ground), and what's in the wall between.
static func _slot(length: float, ours: String, theirs := "", seam := "solid", more := {}) -> Dictionary:
	var slot := {"length": length, "strips": [ours, theirs], "seams": [seam], "junctions": {}}
	slot.merge(more)
	return slot


## Builds the lane, and the barriers the lessons ask for across ours.
func _build_act(a: int) -> void:
	_debug = {}  # (the editor's strip tests aren't for us, nor a run's modifiers)
	mods = []
	super(a)
	var with_barrier := lessons.filter(func(l: Lesson) -> bool: return l.barrier_at > 0.0)
	var bars := level.add_barriers(OURS, with_barrier.map(func(l: Lesson) -> float: return l.barrier_at),
		_squad_color(my_team))
	for i in bars.size():
		with_barrier[i].barrier = bars[i]
	for pad in level.favours:
		show_pad(pad, false)


## No boss at the end.
func _has_room() -> bool:
	return false


# --- Chapters ---------------------------------------------------------------------------

func _start_segment(i: int) -> void:
	super(i)
	mat_on = tide_on
	braid_hud.hide_banner()
	braid_hud.set_bar_visible(tide_on)
	tide.visible = tide_on
	_start_calm = 0.0
	if not tide_on:
		_schedule.clear()
	if lesson:
		pause_menu.location = "TUTORIAL   Lesson %d / %d: %s" % [
			lesson.number + 1, lessons.size(), lesson.title]


## Every chapter's enemies are the first one's.
func _segment_wave(_i: int, seconds: float) -> WaveDefinition:
	return super(0, seconds)


func _physics_process(delta: float) -> void:
	if tide_on:
		super(delta)
	else:
		_update_camera(1.0 - exp(-CAMERA_SPEED * delta))
		if state == State.RUNNING:
			_play_lesson(delta)
	if state == State.RUNNING:
		_help_up(delta)
	time += delta
	ticked.emit()


## Enemies find their way to the practice player next door too.
func _flow_sources() -> Array:
	return super() + extras.filter(_in_flow).map(func(e: Node2D) -> Vector2: return e.global_position)


func _in_flow(target: Node2D) -> bool:
	return super(target) or (target in extras and level.lane_of(target.global_position) == NEXT_DOOR)


## What a chapter's physics frame has left without its spawns and tide.
func _play_lesson(delta: float) -> void:
	_clock += delta
	if mat_on:
		_check_plate()
		if _unlock_timer >= 0.0:
			_unlock_timer -= delta
			if _unlock_timer < 0.0:
				_end_segment()
				return
	_flow_timer -= delta
	if _flow_timer <= 0.0:
		_flow_timer = BraidTuning.FLOW_INTERVAL
		_update_flow()


## The chapter's over: into the shop, the game paused. The lessons take it
## from there (into_shop).
func _end_segment() -> void:
	if state != State.RUNNING:
		return
	state = State.CHECKPOINT
	mat_on = false
	_clear_field()
	braid_hud.hide_banner()
	braid_hud.set_bar_visible(false)
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	_down.clear()
	for player in all_players:
		player.restore_all_lives()


# --- Nobody loses -----------------------------------------------------------------------

func _on_player_died(_hit_position: Vector2) -> void:
	pass


## Whoever's down gets back up after DOWN_TIME, clear of the tide.
func _help_up(delta: float) -> void:
	for player: Player in all_players:
		if not player.is_dead():
			_down.erase(player)
			continue
		_down[player] = float(_down.get(player, 0.0)) + delta
		if _down[player] < DOWN_TIME:
			continue
		_down.erase(player)
		if tide_on:
			var clear := tide.front + TIDE_CLEARANCE
			if level.progress(player.global_position) < clear:
				player.place_at(level.nearest_open(level.lane_point(OURS,
					clampf(_squad_s(), clear, maxf(level.gate_x(segment) - BraidTuning.SPAWN_GATE_MARGIN, clear)))))
		player.revive(player.max_health)
		player.extend_invulnerability(GRACE)
	tutorial_hud.show_down(not _down.is_empty())


func revivable_players() -> Array[Node]:
	return all_players + extras


func revive_player(player: Node, by: String, reviver: Node = null) -> void:
	super(player, by, reviver)
	if lesson and not player.is_dead():
		lesson.player_revived(player, reviver)


func _records_high_scores() -> bool:
	return false


# --- What the lessons listen to -----------------------------------------------------------

func _prepare_pause_menu() -> void:
	pause_menu.tutorial = true


## Nothing until the lesson on resources. An enemy knocked out in the lane
## next door drops them on our side, as in a Squads game.
func _drop_resources(at: Vector2, count: int) -> void:
	if drops_on:
		super(level.clamp_to_lane(at, OURS), count)


## An airstrike falls on the lane next door, on the enemies we put there.
func _on_favour(plate: Node2D, caller: Node2D) -> void:
	if state != State.RUNNING:
		return
	BraidFavour.show_crush(self, plate.crush_rect(), _bomb_column.bind(caller, {}))
	if lesson:
		lesson.airstrike_called(caller, plate)


## One column of an airstrike's bombs: each enemy it lands on is hit once.
func _bomb_column(column: Rect2, caller: Node2D, already_hit: Dictionary) -> void:
	if state != State.RUNNING:
		return
	var amount := roundi(BraidTuning.FAVOUR_DAMAGE * segment_wave.enemy_health_multiplier)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not already_hit.has(enemy) and column.has_point(enemy.global_position):
			already_hit[enemy] = true
			enemy.take_damage(amount, caller)
