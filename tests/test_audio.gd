extends "res://tests/test_case.gd"
## Global's music cross-fades, the sounds of a run's last hit, and the cap on
## turret and drone shot sounds.

const MEADOW := "res://assets/meadow/environment/background.ogg"
const OCEAN := "res://assets/ocean/environment/background.ogg"
const HURT := preload("res://assets/player/hurt-1.wav")
const Turret := preload("res://game/equipment/turret.gd")
const EquipmentData := preload("res://game/equipment/equipment.gd")


## Each test ends with this (not _exit_tree: the runner frees a test late,
## in the middle of the next one).
func _done() -> void:
	get_tree().paused = false
	Global.play_music("")  # Silence (no such file), no fade left running.


func test_hard_cut_by_default() -> void:
	Global.play_music(MEADOW)
	Global.play_music(OCEAN)
	check_eq(Global._music.stream.resource_path, OCEAN, "the new track plays")
	check(not Global._music_out.playing, "nothing fades out after a hard cut")
	check_near(Global._music.volume_linear, 1.0, "at full volume")
	_done()


func test_cross_fade_runs_while_paused() -> void:
	Global.play_music(MEADOW)
	Global.play_music(OCEAN, 0.4)
	check_eq(Global._music.stream.resource_path, OCEAN, "the new track is the one playing")
	check_eq(Global._music_out.stream.resource_path, MEADOW, "the old one fades out under it")
	check(Global._music_out.playing, "the old track keeps playing")
	check_near(Global._music.volume_linear, 0.0, "the new track starts silent")
	check_near(Global._music_out.volume_linear, 1.0, "the old track starts at full")
	# The shop pauses the game; the fade carries on.
	get_tree().paused = true
	await get_tree().create_timer(0.2, true).timeout
	check(Global._music.volume_linear > 0.3 and Global._music.volume_linear < 0.95,
		"halfway, the new track is coming in (%s)" % Global._music.volume_linear)
	check(Global._music_out.volume_linear > 0.3 and Global._music_out.volume_linear < 0.95,
		"halfway, the old track is going (%s)" % Global._music_out.volume_linear)
	await get_tree().create_timer(0.35, true).timeout
	check(not Global._music_out.playing, "the old track stops once faded out")
	check(Global._music_out.stream == null, "and lets go of its stream")
	check_near(Global._music.volume_linear, 1.0, "the new track ends at full volume")
	check(Global._music.playing, "the new track plays on")
	_done()


func test_same_track_mid_fade_carries_on() -> void:
	Global.play_music(MEADOW)
	Global.play_music(OCEAN, 0.4)
	Global.play_music(OCEAN, 0.4)
	check(Global._music_out.playing, "the fade isn't restarted or cut short")
	_done()


func test_hard_cut_mid_fade_ends_it() -> void:
	Global.play_music(MEADOW)
	Global.play_music(OCEAN, 0.4)
	Global.play_music(MEADOW)
	check_eq(Global._music.stream.resource_path, MEADOW, "the hard cut's track plays")
	check(not Global._music_out.playing, "the fading track is gone")
	check_near(Global._music.volume_linear, 1.0, "at full volume")
	_done()


func test_last_hit_sounds_play_through_the_end_of_run_pause() -> void:
	Global.play_sfx(HURT)
	var sounds := get_tree().get_nodes_in_group(Global.SFX_GROUP)
	check(not sounds.is_empty(), "play_sfx's player is in the group")
	if sounds.is_empty():
		_done()
		return
	var sfx: Node = sounds[-1]
	get_tree().paused = true
	check(not sfx.can_process(), "an ordinary sound pauses with the game")
	get_tree().paused = false
	Global.finish_sfx_while_paused()
	get_tree().paused = true
	check(sfx.can_process(), "once let finish, it plays on while paused")
	get_tree().paused = false
	sfx.queue_free()
	_done()


func test_turrets_and_drones_share_a_few_shot_sounds() -> void:
	var t := 1_000_000
	Turret._heard.clear()
	var heard := 0
	for i in 8:
		heard += int(Turret.may_sound(t))
	check_eq(heard, 1, "eight drones firing in step sound like one")
	Turret._heard.clear()
	heard = 0
	for ms in range(0, Turret.SHARED_WINDOW_MS, 10):
		heard += int(Turret.may_sound(t + ms))
	check_eq(heard, Turret.SHARED_SHOTS, "a shot every 10 ms: only SHARED_SHOTS heard in a window")
	check(Turret.may_sound(t + Turret.SHARED_WINDOW_MS), "the first one's window over, the next is heard")
	# One drone at its fastest (Engineering +100) is heard every shot.
	Turret._heard.clear()
	var drone: Dictionary = {}
	for item: Dictionary in EquipmentData.LIST:
		if item["id"] == "drone":
			drone = item
	var every := int(1000.0 * float(drone["interval"]) / EquipmentData.ENGINEERING_POWER_MAX)
	heard = 0
	for i in 20:
		heard += int(Turret.may_sound(t + 10_000 + i * every))
	check_eq(heard, 20, "a lone drone at its fastest is always heard")
	Turret._heard.clear()
