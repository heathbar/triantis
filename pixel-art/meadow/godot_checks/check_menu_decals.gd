extends SceneTree
## Scratch check (not part of the project): the title screen, character
## select and the modifiers page each get a Decals layer over their grass,
## sized to it, with the meadow's decal art, about 8 decals a screen.

var _frames := 0
var _menus: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		root.size = Vector2i(1280, 720)
		for path in ["res://scenenodethings/title_screen.tscn", "res://scenenodethings/character_select.tscn"]:
			var m: Control = load(path).instantiate()
			root.add_child(m)
			_menus.append(m)
		var mods: Control = load("res://scripts/ui/modifiers_menu.gd").new()
		mods.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(mods)
		_menus.append(mods)
		return false
	if _frames < 4:
		return false
	var fails := 0
	for m: Control in _menus:
		var layers := m.find_children("Decals", "Control", true, false)
		if layers.size() != 1:
			fails += 1
			print("FAIL %s: %d decal layers" % [m.name, layers.size()])
			continue
		var d: Control = layers[0]
		var grass := d.get_parent() as Control
		var placed := 0
		var rng := RandomNumberGenerator.new()
		for cy in range(0, ceili(d.size.y / d.CELL)):
			for cx in range(0, ceili(d.size.x / d.CELL)):
				rng.seed = hash([cx, cy, d.layout_seed])
				if rng.randf() <= d.CHANCE:
					placed += 1
		var screens := (d.size.x * d.size.y) / (640.0 * 360.0)
		print("%s: grass %s (scale %s), decal layer %s, pool %d, %d decals = %.1f per screen" % [m.name,
			grass.size, grass.scale, d.size, d._pool.size(), placed, placed / maxf(screens, 0.01)])
		if d.size != grass.size or d._pool.size() != 16 or placed == 0:
			fails += 1
			print("  FAIL")
	print("MENU DECALS CHECK: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
	return true
