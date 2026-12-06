extends RefCounted
## Explicit keyboard / controller focus order for a menu laid out in rows, so
## navigation doesn't depend on Godot guessing from positions (which wanders
## between grids of different widths, and off into whatever is behind an
## overlay).
##
## link(rows): each row is an Array of Controls, left to right, or
## {"controls": Array, "columns": int} for a row of a grid (a short last row
## then lines up with the columns above it). Hidden controls are skipped.
##   Up / down    - to the nearest control in the row above / below, by
##                  horizontal place; stays put at the top and bottom.
##   Left / right - along the row; stays put at either end.
##   Tab / Shift+Tab - every control in reading order, wrapping round inside
##                  the menu.
## Call it again whenever controls are shown or hidden.


static func link(rows: Array) -> void:
	var grid: Array = []  # of Array of [Control, place 0..1]
	for row in rows:
		var controls: Array = row["controls"] if row is Dictionary else row
		var columns: int = row.get("columns", 0) if row is Dictionary else 0
		var shown: Array = controls.filter(func(c: Control) -> bool: return c.visible)
		if shown.is_empty():
			continue
		var count: int = columns if columns > 0 else shown.size()
		var entries: Array = []
		for i in shown.size():
			var place := 0.5 if count <= 1 else float(i) / float(count - 1)
			entries.append([shown[i], place])
		grid.append(entries)

	var order: Array[Control] = []
	for r in grid.size():
		var entries: Array = grid[r]
		for i in entries.size():
			var c: Control = entries[i][0]
			var place: float = entries[i][1]
			order.append(c)
			c.focus_neighbor_left = _path(c, entries[maxi(i - 1, 0)][0])
			c.focus_neighbor_right = _path(c, entries[mini(i + 1, entries.size() - 1)][0])
			c.focus_neighbor_top = _path(c, _nearest(grid[r - 1], place) if r > 0 else c)
			c.focus_neighbor_bottom = _path(c, _nearest(grid[r + 1], place) \
				if r < grid.size() - 1 else c)
	for i in order.size():
		order[i].focus_next = _path(order[i], order[(i + 1) % order.size()])
		order[i].focus_previous = _path(order[i], order[(i - 1 + order.size()) % order.size()])


## The control in `entries` whose place is closest to `place`.
static func _nearest(entries: Array, place: float) -> Control:
	var best: Array = entries[0]
	for e in entries:
		if absf(e[1] - place) < absf(best[1] - place):
			best = e
	return best[0]


static func _path(from: Control, to: Control) -> NodePath:
	return from.get_path_to(to)
