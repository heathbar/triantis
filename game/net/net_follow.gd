extends RefCounted

const UPDATE_INTERVAL := 0.05
const MAX_EXTRAPOLATION := 0.15
const SNAP_DISTANCE := 400.0
const EASE := 18.0

var _reported := Vector2.ZERO
var _velocity := Vector2.ZERO
var _since := 0.0
var _started := false


func report(pos: Vector2) -> bool:
	var first := not _started
	if _started:
		# Updates can bunch up; don't let two close together fake a huge speed.
		_velocity = (pos - _reported) / clampf(_since, UPDATE_INTERVAL * 0.8, 0.25)
	_reported = pos
	_since = 0.0
	_started = true
	return first


func step(current: Vector2, delta: float) -> Vector2:
	_since += delta
	var target := _reported + _velocity * minf(_since, MAX_EXTRAPOLATION)
	if current.distance_to(target) > SNAP_DISTANCE:
		return target
	return current.lerp(target, 1.0 - exp(-EASE * delta))
