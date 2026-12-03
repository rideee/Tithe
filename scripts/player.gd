class_name Player
extends CharacterBody3D
## A hero. The owner simulates movement; everyone else sees it interpolated.

const SPEED := 6.0
const ACCELERATION := 60.0
const DODGE_SPEED := 15.0
const DODGE_TIME := 0.3
const DODGE_COOLDOWN := 2.5
const GRAVITY := 25.0
const SEND_INTERVAL := 1.0 / 30.0
## Remote players are shown slightly in the past to hide network jitter.
const INTERPOLATION_DELAY := 0.1
const TELEPORT_DISTANCE := 6.0
const COLORS: Array[Color] = [
	Color("a8322d"), Color("3d6fb0"), Color("4f8f45"), Color("c09a35"),
]

var id := 1
var is_local := false
var input_enabled := true
var dodge_cooldown := 0.0
var dodging := false

var _dodge_left := 0.0
var _dodge_direction := Vector3.ZERO
var _send_timer := 0.0
## Received states: { time, pos, yaw, dodging }
var _snapshots: Array[Dictionary] = []
var _walk_phase := 0.0
var _last_position := Vector3.ZERO

var _model: Node3D
var _left_leg: Node3D
var _right_leg: Node3D


func setup(player_id: int, info: Dictionary, local: bool) -> void:
	id = player_id
	is_local = local
	name = "Player%d" % player_id
	_build(info.name, COLORS[int(info.slot) % COLORS.size()])


func _ready() -> void:
	_last_position = global_position


func receive_state(pos: Vector3, yaw: float, is_dodging: bool) -> void:
	_snapshots.append({"time": _now(), "pos": pos, "yaw": yaw, "dodging": is_dodging})
	if _snapshots.size() > 30:
		_snapshots.pop_front()


func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _model.rotation.y)


func _physics_process(delta: float) -> void:
	if not is_local:
		return
	_simulate(delta)
	_send_timer -= delta
	if _send_timer <= 0.0:
		_send_timer += SEND_INTERVAL
		Net.send_state(global_position, _model.rotation.y, dodging)


func _process(delta: float) -> void:
	if not is_local:
		_interpolate()
	elif input_enabled:
		_aim_at_mouse()
	_animate(delta)


func _simulate(delta: float) -> void:
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, GameCamera.YAW)

	if input_enabled and Input.is_action_just_pressed("dodge") and dodge_cooldown <= 0.0:
		dodging = true
		_dodge_left = DODGE_TIME
		dodge_cooldown = DODGE_COOLDOWN
		_dodge_direction = direction.normalized() if direction.length() > 0.1 else facing()

	if dodging:
		velocity.x = _dodge_direction.x * DODGE_SPEED
		velocity.z = _dodge_direction.z * DODGE_SPEED
		_dodge_left -= delta
		dodging = _dodge_left > 0.0
	else:
		# Limiting first keeps dodge momentum out of the run.
		var flat := Vector3(velocity.x, 0, velocity.z).limit_length(SPEED)
		flat = flat.move_toward(direction * SPEED, ACCELERATION * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _aim_at_mouse() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return
	var offset: Vector3 = hit - global_position
	if Vector2(offset.x, offset.z).length() > 0.2:
		_model.rotation.y = atan2(-offset.x, -offset.z)


func _interpolate() -> void:
	if _snapshots.is_empty():
		return
	var time := _now() - INTERPOLATION_DELAY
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
	global_position = from_pos.lerp(to_pos, weight)
	_model.rotation.y = lerp_angle(from.yaw, to.yaw, weight)
	dodging = from.dodging


func _animate(delta: float) -> void:
	var moved := global_position - _last_position
	_last_position = global_position
	moved.y = 0.0
	var speed := moved.length() / maxf(delta, 0.001)
	_walk_phase += moved.length() * 2.4
	var swing := sin(_walk_phase) * 0.7 * clampf(speed / SPEED, 0.0, 1.0)
	_left_leg.rotation.x = lerpf(_left_leg.rotation.x, swing, minf(delta * 20.0, 1.0))
	_right_leg.rotation.x = lerpf(_right_leg.rotation.x, -swing, minf(delta * 20.0, 1.0))
	# Placeholder dodge pose: crouch low.
	_model.scale.y = lerpf(_model.scale.y, 0.55 if dodging else 1.0, minf(delta * 25.0, 1.0))


static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0


## Placeholder model made of primitives, replaced once the asset pack is chosen.
func _build(display_name: String, color: Color) -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	_model = Node3D.new()
	add_child(_model)
	var iron := Color("5b6068")
	var leather := Color("3b2a20")
	_box(_model, Vector3(0.62, 0.7, 0.36), Vector3(0, 1.15, 0), leather)
	_box(_model, Vector3(0.66, 0.12, 0.4), Vector3(0, 0.82, 0), iron)
	_box(_model, Vector3(0.32, 0.34, 0.32), Vector3(0, 1.68, 0), Color("b98d70"))
	_box(_model, Vector3(0.38, 0.16, 0.38), Vector3(0, 1.84, 0), iron)
	for side: float in [-1.0, 1.0]:
		_box(_model, Vector3(0.24, 0.2, 0.36), Vector3(side * 0.42, 1.42, 0), iron)
		_box(_model, Vector3(0.16, 0.6, 0.18), Vector3(side * 0.42, 1.05, 0), leather)
	var cloak := _box(_model, Vector3(0.7, 1.05, 0.06), Vector3(0, 0.98, 0.27), color)
	cloak.rotation.x = -0.14
	_box(_model, Vector3(0.07, 0.05, 1.1), Vector3(0.42, 0.78, -0.55), Color("9aa0a8"))
	_box(_model, Vector3(0.3, 0.07, 0.07), Vector3(0.42, 0.78, -0.1), leather)
	_left_leg = _leg(-0.17, leather)
	_right_leg = _leg(0.17, leather)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.7
	ring.mesh = torus
	ring.scale.y = 0.2
	ring.position.y = 0.04
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.albedo_color = color
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = 0.8
	ring.material_override = glow
	add_child(ring)

	var label := Label3D.new()
	label.text = display_name
	label.position.y = 2.35
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 12
	label.modulate = color.lightened(0.5)
	label.no_depth_test = true
	add_child(label)


func _leg(x: float, color: Color) -> Node3D:
	var hip := Node3D.new()
	hip.position = Vector3(x, 0.8, 0)
	_model.add_child(hip)
	_box(hip, Vector3(0.22, 0.8, 0.24), Vector3(0, -0.4, 0), color)
	return hip


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	return instance
