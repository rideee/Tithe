class_name GameCamera
extends Camera3D
## Fixed-angle camera that follows the local player.

const YAW := PI / 4.0
const PITCH := deg_to_rad(52.0)

var target: Player
var distance := 15.0

var _shake := 0.0


func _ready() -> void:
	fov = 45.0
	rotation = Vector3(-PITCH, YAW, 0)
	make_current()
	# Run after the players, so the camera uses this frame's position.
	process_priority = 10


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	# Locked to the hero: any lag would make the hero shake on screen.
	global_position = target.visual_position() + Vector3.UP + global_basis.z * distance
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
