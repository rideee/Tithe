class_name GameCamera
extends Camera3D
## Fixed-angle camera that follows the local player.

const YAW := PI / 4.0
const PITCH := deg_to_rad(52.0)

var target: Node3D
var distance := 15.0

var _focus := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	fov = 45.0
	rotation = Vector3(-PITCH, YAW, 0)
	make_current()


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var goal := target.global_position + Vector3.UP
	if _focus.distance_to(goal) > 8.0:
		_focus = goal
	else:
		_focus = _focus.lerp(goal, 1.0 - exp(-12.0 * delta))
	global_position = _focus + global_basis.z * distance
	_shake = maxf(_shake - delta, 0.0)
	h_offset = randf_range(-1, 1) * _shake * 0.5
	v_offset = randf_range(-1, 1) * _shake * 0.5


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		distance = maxf(distance - 1.0, 9.0)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		distance = minf(distance + 1.0, 20.0)
