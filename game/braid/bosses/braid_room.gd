extends RefCounted
## All squads share one world in Braid, so there are no squad maps to stitch
## together and positions need no converting.


static func arena(boss: Node) -> Rect2:
	return boss.game.level.arena


static func outer_point(boss: Node, u: Vector2) -> Vector2:
	var rect := arena(boss)
	return rect.position + rect.size * u


static func near_our_mouth(boss: Node) -> Rect2:
	var room := arena(boss)
	var band: Rect2 = boss.game.level.band_rect(boss.game.my_lane())
	var top := maxf(band.position.y, room.position.y)
	var bottom := minf(band.end.y, room.end.y)
	return Rect2(room.position.x, top, room.size.x / 3.0, bottom - top)
