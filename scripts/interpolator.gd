class_name Interpolator
extends RefCounted
## Smooths network positions by showing them slightly in the past.

const DELAY := 0.1
const TELEPORT_DISTANCE := 6.0

var position := Vector3.ZERO
var yaw := 0.0
var flag := false

## { time, pos, yaw, flag }
var _snapshots: Array[Dictionary] = []


func push(pos: Vector3, new_yaw: float, new_flag := false) -> void:
	_snapshots.append({"time": _now(), "pos": pos, "yaw": new_yaw, "flag": new_flag})
	if _snapshots.size() > 30:
		_snapshots.pop_front()


## Updates position, yaw and flag. Returns false until the first state arrives.
func sample() -> bool:
	if _snapshots.is_empty():
		return false
	var time := _now() - DELAY
	while _snapshots.size() > 1 and float(_snapshots[1].time) <= time:
		_snapshots.pop_front()
	var from: Dictionary = _snapshots[0]
	var to: Dictionary = _snapshots[1] if _snapshots.size() > 1 else from
	var from_pos: Vector3 = from.pos
	var to_pos: Vector3 = to.pos
	var weight := 1.0
	if to.time > from.time:
		weight = clampf((time - from.time) / (to.time - from.time), 0.0, 1.0)
	if from_pos.distance_to(to_pos) > TELEPORT_DISTANCE:
		weight = 1.0
	position = from_pos.lerp(to_pos, weight)
	yaw = lerp_angle(from.yaw, to.yaw, weight)
	flag = from.flag
	return true


static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0
