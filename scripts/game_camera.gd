class_name GameCamera
extends Camera3D
## Camera that follows the local player. Dragging with the middle mouse button
## turns it; the angle is kept in Settings. Zooming in all the way
## lowers it to eye level, to admire the hero and the worn equipment.
## The views from behind (Settings.third_person) are turned by the mouse: over the
## shoulder, or with the hero in the middle and the crosshair above the head.

const YAW := PI / 4.0
const PITCH := deg_to_rad(48.8)
const MIN_PITCH := deg_to_rad(25.0)
const MAX_PITCH := deg_to_rad(80.0)
const DEFAULT_DISTANCE := 15.0
const CLOSE_PITCH := deg_to_rad(8.0)
const MAX_DISTANCE := 20.0
## Below this distance the camera starts to drop.
const DROP_DISTANCE := 9.0
const MIN_DISTANCE := 4.2
const HEIGHT := 1.0
const CLOSE_HEIGHT := 0.78
const FOV := 45.0
const BEHIND_FOV := 65.0
const BEHIND_PITCH := deg_to_rad(16.0)
const BEHIND_MIN_PITCH := deg_to_rad(-25.0)
const BEHIND_MAX_PITCH := deg_to_rad(65.0)
const BEHIND_HEIGHT := 1.55
const SHOULDER := 0.55
const MOUSE_SPEED := 0.0022

var target: Player
## Wanted distance; the camera glides towards it.
var distance := Settings.camera_distance
var behind_distance := 4.2
var behind_pitch := BEHIND_PITCH

var _current := distance
var _behind := 4.2
var _shake := 0.0
## Developer fitting camera, unlocked with /marvin: End detaches the camera.
var free_camera := false


func _ready() -> void:
	near = 0.1
	if Settings.third_person:
		Settings.behind_yaw = Settings.camera_yaw
	rotation = Vector3(-Settings.camera_pitch, Settings.camera_yaw, 0)
	make_current()
	# Run after the players, so the camera uses this frame's position.
	process_priority = 10


func _process(delta: float) -> void:
	if free_camera and not DevTools.unlocked:
		free_camera = false
	if free_camera:
		# WASD or arrows move, Space or Page Up rises, Ctrl or Page Down sinks.
		var move := Vector3(
			_held([KEY_D, KEY_RIGHT]) - _held([KEY_A, KEY_LEFT]),
			_held([KEY_SPACE, KEY_PAGEUP]) - _held([KEY_CTRL, KEY_PAGEDOWN]),
			_held([KEY_S, KEY_DOWN]) - _held([KEY_W, KEY_UP]))
		var speed := 8.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.0
		global_position += global_basis * move.normalized() * speed * delta
		return
	if not is_instance_valid(target):
		return
	Sound.listen(target.visual_position(), self)
	_shake = maxf(_shake - delta, 0.0)
	h_offset = randf_range(-1, 1) * _shake * 0.5
	v_offset = randf_range(-1, 1) * _shake * 0.5
	fov = BEHIND_FOV if Settings.third_person else FOV
	if Settings.third_person:
		_follow_behind(delta)
		return
	_current = lerpf(_current, distance, 1.0 - exp(-10.0 * delta))
	var closer := closeness()
	rotation = Vector3(-lerpf(Settings.camera_pitch, CLOSE_PITCH, closer), Settings.camera_yaw, 0)
	# Locked to the hero: any lag would make the hero shake on screen.
	global_position = target.visual_position() + Vector3.UP * lerpf(HEIGHT, CLOSE_HEIGHT, closer) \
			+ global_basis.z * _current


func _follow_behind(delta: float) -> void:
	# The tilt looks down at the hero; the raised crosshair makes up for it when aiming.
	var tilt := deg_to_rad(Settings.center_tilt if Settings.behind_centered else Settings.shoulder_tilt)
	rotation = Vector3(-clampf(behind_pitch + tilt, BEHIND_MIN_PITCH, deg_to_rad(80.0)), Settings.behind_yaw, 0)
	var pivot := target.visual_position() + Vector3.UP * BEHIND_HEIGHT
	if not Settings.behind_centered:
		var shoulder := _free_way(pivot, global_basis.x, SHOULDER)
		pivot += global_basis.x * shoulder
	# Trees and rocks push the camera in at once, then it returns slowly.
	_behind = minf(lerpf(_behind, behind_distance, 1.0 - exp(-6.0 * delta)), _free_way(pivot, global_basis.z, behind_distance))
	global_position = pivot + global_basis.z * _behind


func _free_way(from: Vector3, direction: Vector3, wanted: float) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + direction * (wanted + 0.25), 1))
	return wanted if hit.is_empty() else maxf(from.distance_to(hit.position) - 0.25, 0.05)


## Point on the screen the crosshair stands on.
static func aim_point(screen: Vector2) -> Vector2:
	var raised := Settings.center_aim if Settings.behind_centered else Settings.shoulder_aim
	return Vector2(screen.x / 2.0, screen.y * (0.5 - raised))


## Switches between the normal view and one of the views from behind; asking for
## the view already on returns to the normal one.
func toggle_view(centered := false) -> void:
	var was_on := Settings.third_person and Settings.behind_centered == centered
	Settings.behind_centered = centered
	Settings.third_person = not was_on
	if Settings.third_person and not was_on and is_instance_valid(target):
		var ahead := target.facing()
		Settings.behind_yaw = atan2(-ahead.x, -ahead.z)
		behind_pitch = BEHIND_PITCH
	Settings.save()


## F11 and the button in the camera window.
func reset() -> void:
	Settings.reset_camera()
	distance = DEFAULT_DISTANCE
	behind_distance = 4.2
	behind_pitch = BEHIND_PITCH


func _exit_tree() -> void:
	Sound.stop_listening()
	if distance != Settings.camera_distance:
		Settings.camera_distance = distance
		Settings.save()


## 0 in the normal view, 1 when the camera stands right in front of the hero.
func closeness() -> float:
	return 0.0 if Settings.third_person else smoothstep(DROP_DISTANCE, MIN_DISTANCE, _current)


static func _held(keys: Array) -> float:
	return 1.0 if keys.any(func(key: Key) -> bool: return Input.is_physical_key_pressed(key)) else 0.0


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_END:
		if not DevTools.unlocked:
			return
		free_camera = not free_camera
		h_offset = 0.0
		v_offset = 0.0
		get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if free_camera:
		if motion and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT or Settings.mouse_captured):
			rotation.y = wrapf(rotation.y - motion.relative.x * 0.004, -PI, PI)
			rotation.x = clampf(rotation.x - motion.relative.y * 0.004, -PI / 2, PI / 2)
		get_viewport().set_input_as_handled()
		return
	if Settings.third_person:
		if motion and Settings.mouse_captured:
			var speed := MOUSE_SPEED * Settings.mouse_sensitivity
			Settings.behind_yaw = wrapf(Settings.behind_yaw - motion.screen_relative.x * speed, -PI, PI)
			behind_pitch = clampf(behind_pitch + motion.screen_relative.y * speed, BEHIND_MIN_PITCH, BEHIND_MAX_PITCH)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				behind_distance = maxf(behind_distance - 0.5, 2.2)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				behind_distance = minf(behind_distance + 0.5, 7.5)
		return
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		Settings.camera_yaw = wrapf(Settings.camera_yaw - motion.relative.x * 0.006, -PI, PI)
		Settings.camera_pitch = clampf(Settings.camera_pitch + motion.relative.y * 0.005, MIN_PITCH, MAX_PITCH)
		return
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_MIDDLE and not button.pressed:
		Settings.save()
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		distance = maxf(distance - 1.2, MIN_DISTANCE)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		distance = minf(distance + 1.2, MAX_DISTANCE)
