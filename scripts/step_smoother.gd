class_name StepSmoother
extends RefCounted
## Physics moves bodies 60 times a second, but screens refresh more often.
## This blends between the last two physics steps so movement looks smooth.

const JUMP_DISTANCE := 2.0

var _previous := Vector3.ZERO
var _current := Vector3.ZERO


func reset(pos: Vector3) -> void:
	_previous = pos
	_current = pos


## Call once at the end of every physics step.
func step(pos: Vector3) -> void:
	_previous = _current
	_current = pos
	if _previous.distance_to(_current) > JUMP_DISTANCE:
		_previous = _current


## Position to draw in the current frame.
func sample() -> Vector3:
	return _previous.lerp(_current, Engine.get_physics_interpolation_fraction())
