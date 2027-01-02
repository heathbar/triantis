@tool
extends RefCounted
## The same seed and lane count always give the same layout, so every game in a
## run builds the same level without sending it. Slots are the same length in
## every lane so all lanes line up: one tide, one row of checkpoint gates.
## Junction pairs take turns from segment to segment so every squad gets to swap
## with its neighbours. Half fences alternate from wall to wall and slot to slot,
## so there's a fence somewhere all the way along and every wall keeps a plain
## half for gun ports and doors; an opener is too short for half a fence.
## Junctions stay out of vertical slices: BraidLevel needs the lanes running
## right for those. With two lanes every segment gets at least two normal slots,
## even past its length, as the junction takes a whole slot's wall: with only
## one, the segment's sole fence would be in its opener. Turrets use their own
## random sequence so they don't change the rest of the layout.

const BraidTuning := preload("res://game/braid/braid_tuning.gd")

const STRIP_DIR := "res://levels/braid/strips/"
const TURRETS_PER_WALL := 2
const JUNCTION_DIR := "res://levels/braid/junctions/"

static var _catalog: Array[Dictionary] = []
static var _junctions: Array[Dictionary] = []


## `refresh` is for the editor dock, as strips get edited.
static func catalog(refresh := false) -> Array[Dictionary]:
	if _catalog.is_empty() or refresh:
		_catalog = _read_dir(STRIP_DIR)
	return _catalog


static func junction_catalog(refresh := false) -> Array[Dictionary]:
	if _junctions.is_empty() or refresh:
		_junctions = _read_dir(JUNCTION_DIR)
	return _junctions


static func _read_dir(dir: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for file in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tscn"):
			continue
		var scene: PackedScene = load(dir + file)
		if scene == null:
			continue
		var strip := scene.instantiate()
		if strip.has_method("problems"):
			var speed: float = strip.tide_speed if strip.tide_speed > 0.0 else BraidTuning.TIDE_SPEED
			found.append({
				"name": file.get_basename(),
				"length": float(strip.length),
				"difficulty": int(strip.difficulty),
				"zone": String(strip.zone),
				"theme": String(strip.art_theme),
				"speed": speed,
				"seconds": strip.length / speed,
			})
		strip.free()
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["name"] < b["name"])
	return found


static func act_layout(run_seed: int, act := 0, segments := BraidTuning.SEGMENTS_PER_ACT,
		lanes := 1) -> Dictionary:
	lanes = clampi(lanes, 1, BraidTuning.MAX_LANES)
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed * 7919 + act * 104729 + lanes * 15485863 + 1
	var strips := catalog()
	var themes: Array[String] = []
	for s in strips:
		if s["zone"] == "normal" and s["theme"] not in themes:
			themes.append(s["theme"])
	themes.sort()
	if themes.is_empty():
		push_error("Braid: no normal strips in %s" % STRIP_DIR)
		return {"lanes": lanes, "segments": []}
	var theme: String = themes[rng.randi_range(0, themes.size() - 1)]
	var normal := _of(strips, theme, "normal")
	var calm := _of(strips, theme, "calm")
	var start := _of(strips, theme, "start")
	var junctions := junction_catalog()

	var slice_in := {}
	var candidates := range(1, segments) if segments > 2 else range(segments)
	var going_up := rng.randf() < 0.5
	for k in mini(2, candidates.size()):
		var pick: int = candidates[rng.randi_range(0, candidates.size() - 1)]
		candidates.erase(pick)
		slice_in[pick] = going_up
		going_up = not going_up
	var out_segments := []
	var last := []
	for lane in lanes:
		last.append("")
	for i in segments:
		var t := float(i) / float(maxi(segments - 1, 1))
		var target := lerpf(BraidTuning.DIFFICULTY_FIRST, BraidTuning.DIFFICULTY_LAST, t)
		var want_len: float = BraidTuning.SEGMENT_LENGTHS[rng.randi_range(0, BraidTuning.SEGMENT_LENGTHS.size() - 1)]
		var want := want_len / BraidTuning.TIDE_SPEED
		var slots := []
		var used := []
		for lane in lanes:
			used.append([])
		var seconds := 0.0
		# Without the opener, where there's nothing to fight.
		var ground := 0.0
		var opener := {}
		if i == 0 and not start.is_empty():
			opener = start[rng.randi_range(0, start.size() - 1)]
		elif i > 0 and not calm.is_empty() and rng.randf() < BraidTuning.CALM_CHANCE:
			opener = calm[rng.randi_range(0, calm.size() - 1)]
		if not opener.is_empty():
			var names := []
			for lane in lanes:
				names.append(opener["name"])
				last[lane] = opener["name"]
			slots.append(_slot(opener["length"], names, lanes))
			slots[-1]["opener"] = true
			seconds += opener["seconds"]
		var first_normal := slots.size()
		# Normal slots are two screens, so this stops at the nearer whole slot.
		var screen := BraidTuning.SCREEN_WIDTH / BraidTuning.TIDE_SPEED
		while seconds < want - screen - 0.01 or ground < BraidTuning.SEGMENT_MIN_GROUND \
				or (lanes == 2 and _normal_count(slots) < 2):
			var names := []
			var slowest := INF
			# An ordinary strip always fits, or the last one would ignore what
			# the other lanes have.
			var room := maxf(want - seconds, BraidTuning.SLOT_LENGTH / BraidTuning.TIDE_SPEED)
			for lane in lanes:
				var pick := _pick(rng, normal, target, last[lane], used[lane], room, names)
				if pick.is_empty():
					break
				names.append(pick["name"])
				used[lane].append(pick["name"])
				last[lane] = pick["name"]
				slowest = minf(slowest, pick["speed"])
			if names.size() < lanes:
				break
			slots.append(_slot(BraidTuning.SLOT_LENGTH, names, lanes))
			seconds += BraidTuning.SLOT_LENGTH / slowest
			ground += BraidTuning.SLOT_LENGTH
			if slice_in.has(i) and slots.size() == first_normal + 1:
				var slice := _add_slice(rng, slots, slice_in[i], lanes, normal, target, last, used)
				seconds += slice / (BraidTuning.TIDE_SPEED * BraidTuning.VERTICAL_TIDE_FACTOR)
				ground += slice
		if lanes > 1:
			_add_braid(rng, slots, first_normal, lanes, i + act * segments, junctions)
		out_segments.append({"slots": slots})
	if lanes > 1:
		var turret_rng := RandomNumberGenerator.new()
		turret_rng.seed = rng.seed ^ 0x7E7E7
		_add_turrets(turret_rng, out_segments, lanes)
		# Its own sequence too, so the rest of the layout doesn't change.
		var fence_rng := RandomNumberGenerator.new()
		fence_rng.seed = rng.seed ^ 0xFE4CE
		for segment: Dictionary in out_segments:
			for slot: Dictionary in segment["slots"]:
				if slot.has("corner"):
					var seeds := []
					for pair in lanes - 1:
						seeds.append(fence_rng.randi())
					slot["fence_seeds"] = seeds
	return {"lanes": lanes, "segments": out_segments}


static func _add_turrets(rng: RandomNumberGenerator, segments: Array, lanes: int) -> void:
	for segment: Dictionary in segments:
		var slots: Array = segment["slots"]
		var order := range(lanes)
		for k in order.size():
			var swap := rng.randi_range(k, order.size() - 1)
			var t: int = order[k]
			order[k] = order[swap]
			order[swap] = t
		for lane: int in order:
			var want := rng.randi_range(BraidTuning.TURRET_PER_LANE_MIN, BraidTuning.TURRET_PER_LANE_MAX)
			var used_slots := []
			for n in want:
				# Slots it hasn't one in yet first, to spread them along the
				# segment.
				var spots := _turret_spots(slots, lane, lanes)
				var pool := spots.filter(func(sp: Array) -> bool: return sp[0] not in used_slots)
				if pool.is_empty():
					pool = spots
				if pool.is_empty():
					break
				var pick: Array = pool[rng.randi_range(0, pool.size() - 1)]
				var slot: Dictionary = slots[pick[0]]
				if not slot.has("turrets"):
					slot["turrets"] = []
				slot["turrets"].append({"lane": lane, "target": pick[1]})
				used_slots.append(pick[0])


static func _turret_spots(slots: Array, lane: int, lanes: int) -> Array:
	var spots := []
	for k in slots.size():
		var slot: Dictionary = slots[k]
		if slot.has("corner") or String(slot["strips"][lane]).is_empty():
			continue
		for target in [lane - 1, lane + 1]:
			if target < 0 or target >= lanes:
				continue
			if String(slot["strips"][target]).is_empty() and not _in_junction(slot, target):
				continue
			if not has_plain_wall(slot, mini(lane, target)):
				continue
			var on_wall := 0
			for t: Dictionary in slot.get("turrets", []):
				if mini(t["lane"], t["target"]) == mini(lane, target):
					on_wall += 1
			var room := 1 if slot["seams"][mini(lane, target)] == "fence" else TURRETS_PER_WALL
			if on_wall < room:
				spots.append([k, target])
	return spots


static func _in_junction(slot: Dictionary, lane: int) -> bool:
	for pair in slot["junctions"]:
		if lane == int(pair) or lane == int(pair) + 1:
			return true
	return false


static func has_plain_wall(slot: Dictionary, pair: int) -> bool:
	var seam: String = slot["seams"][pair]
	return seam == "solid" or (seam == "fence" and slot.get("fence_half", {}).has(pair))


static func _add_slice(rng: RandomNumberGenerator, slots: Array, up: bool, lanes: int,
		normal: Array[Dictionary], target: float, last: Array, used: Array) -> float:
	var band := BraidTuning.BAND_HEIGHT
	slots.append(_corner("up" if up else "down", lanes))
	var count: int = BraidTuning.SLICE_STRIPS_BY_LANES[clampi(lanes - 1, 0, BraidTuning.SLICE_STRIPS_BY_LANES.size() - 1)]
	var length := 0.0
	for n in count:
		var names := []
		for lane in lanes:
			var pick := _pick(rng, normal, target, last[lane], used[lane], INF, names)
			if pick.is_empty():
				break
			names.append(pick["name"])
			used[lane].append(pick["name"])
			last[lane] = pick["name"]
		if names.size() < lanes:
			break
		var slot := _slot(BraidTuning.SLOT_LENGTH, names, lanes)
		slot["slice"] = true
		slots.append(slot)
		length += BraidTuning.SLOT_LENGTH
	slots.append(_corner("right", lanes))
	# Both corners: every lane's arms add up to 2 * (lanes - 1) bands, plus two
	# turning squares.
	length += 2.0 * (lanes - 1) * band + 2.0 * band * PI / 4.0
	return length


static func _corner(way: String, lanes: int) -> Dictionary:
	var slot := _slot(0.0, [], lanes)
	for lane in lanes:
		slot["strips"].append("")
	slot["corner"] = way
	slot["slice"] = true
	return slot


## Without vertical slices, so the junctions come sooner.
static func junction_test_layout(run_seed: int, junction: String, lanes: int) -> Dictionary:
	var layout := act_layout(run_seed, 0, BraidTuning.SEGMENTS_PER_ACT, maxi(lanes, 2))
	for segment: Dictionary in layout["segments"]:
		segment["slots"] = segment["slots"].filter(func(slot: Dictionary) -> bool:
			return not slot.get("slice", false))
		if junction.is_empty():
			continue
		for slot: Dictionary in segment["slots"]:
			for pair in slot["junctions"]:
				slot["junctions"][pair] = junction
	return layout


static func single_lane(segments_of_names: Array) -> Dictionary:
	var info := {}
	for s in catalog():
		info[s["name"]] = s
	var out := []
	for names in segments_of_names:
		var slots := []
		for n in names:
			slots.append(_slot(info.get(n, {}).get("length", BraidTuning.SLOT_LENGTH), [n], 1))
		out.append({"slots": slots})
	return {"lanes": 1, "segments": out}


static func strip_names(layout: Dictionary, seg: int) -> Array:
	var lanes := []
	for lane in int(layout["lanes"]):
		var names := []
		for slot in layout["segments"][seg]["slots"]:
			if slot.has("corner"):
				names.append("(turn %s)" % slot["corner"])
				continue
			var n: String = slot["strips"][lane]
			if n.is_empty():
				for pair in slot["junctions"]:
					if lane == pair or lane == pair + 1:
						n = "[%s]" % slot["junctions"][pair]
			names.append(n)
		lanes.append(names)
	return lanes


static func _slot(length: float, strips: Array, lanes: int) -> Dictionary:
	var seams := []
	for k in lanes - 1:
		seams.append("solid")
	return {"length": length, "strips": strips.duplicate(), "seams": seams, "junctions": {}}


static func _add_braid(rng: RandomNumberGenerator, slots: Array, first_normal: int,
		lanes: int, turn: int, junctions: Array[Dictionary]) -> void:
	var normal_slots := range(first_normal, slots.size()).filter(func(k: int) -> bool:
		return not slots[k].get("slice", false))
	var j_index := -1
	if not normal_slots.is_empty() and not junctions.is_empty():
		var even := turn % 2 == 0
		var junction_pairs: Array = []
		match lanes:
			2:
				junction_pairs = [0]
			3:
				junction_pairs = [0] if even else [1]
			_:
				junction_pairs = [0, 2] if even else [1]
		# The junction goes after the first normal slot when there's room, so
		# the squads have a stretch to themselves first.
		var choices: Array = normal_slots.slice(1) if normal_slots.size() > 1 else normal_slots
		j_index = choices[rng.randi_range(0, choices.size() - 1)]
		var piece: Dictionary = junctions[rng.randi_range(0, junctions.size() - 1)]
		var slot: Dictionary = slots[j_index]
		for pair in junction_pairs:
			slot["seams"][pair] = "junction"
			slot["junctions"][pair] = piece["name"]
			slot["strips"][pair] = ""
			slot["strips"][pair + 1] = ""
	var n := turn
	for k in slots.size():
		var slot: Dictionary = slots[k]
		if slot.has("corner"):
			continue
		var opener: bool = slot.get("opener", false)
		for pair in lanes - 1:
			if slot["seams"][pair] == "junction" or (opener and (n + pair) % 2 == 1):
				continue
			slot["seams"][pair] = "fence"
			if not opener:
				if not slot.has("fence_half"):
					slot["fence_half"] = {}
				slot["fence_half"][pair] = (n + pair) % 2
		n += 1


static func _normal_count(slots: Array) -> int:
	return slots.filter(func(s: Dictionary) -> bool:
		return not s.get("opener", false) and not s.get("slice", false) and not s.has("corner")).size()


static func _of(strips: Array[Dictionary], theme: String, zone: String) -> Array[Dictionary]:
	return strips.filter(func(s: Dictionary) -> bool: return s["theme"] == theme and s["zone"] == zone)


static func _pick(rng: RandomNumberGenerator, pool: Array[Dictionary], target: float,
		last: String, used: Array, room: float, avoid: Array = []) -> Dictionary:
	var options: Array[Dictionary] = []
	var weights: Array[float] = []
	for strict in [true, false]:
		for s in pool:
			if s["name"] == last or used.count(s["name"]) >= BraidTuning.STRIP_REPEATS:
				continue
			if strict and (s["name"] in avoid
					or s["seconds"] > room + BraidTuning.SCREEN_WIDTH / 2.0 / BraidTuning.TIDE_SPEED):
				continue
			options.append(s)
			var off := absf(float(s["difficulty"]) - target)
			weights.append(1.0 / pow(1.0 + off, 2.5))
		if not options.is_empty():
			break
	if options.is_empty():
		# A tiny pool: allow anything but a repeat of the last one.
		for s in pool:
			if s["name"] != last:
				options.append(s)
				weights.append(1.0)
	if options.is_empty():
		return pool[0] if not pool.is_empty() else {}
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	for k in options.size():
		roll -= weights[k]
		if roll <= 0.0:
			return options[k]
	return options[-1]
