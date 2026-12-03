class_name Player
extends CharacterBody3D
## A hero. The owner simulates movement; everyone else sees it interpolated.
## Health and resource come from the host (see Combat).

const ACCELERATION := 60.0
const ATTACK_SLOWDOWN := 0.45
const DODGE_SPEED := 15.0
const DODGE_TIME := 0.3
const DODGE_COOLDOWN := 0.8
const GRAVITY := 25.0
const SEND_INTERVAL := 1.0 / 30.0
const COLORS: Array[Color] = [
	Color("a8322d"), Color("3d6fb0"), Color("4f8f45"), Color("c09a35"),
]

var id := 1
var hero := "warrior"
var stats: Dictionary
var is_local := false
## slot -> item, and everything calculated from it.
var equipment: Dictionary = {}
var totals: Dictionary = {}
## Set by the HUD while the mouse is busy with windows or item names.
var mouse_blocked := false
var input_enabled := true
var dodge_cooldown := 0.0
var dodging := false
## Set by tests to aim without a mouse.
var aim_override: Variant = null

var life := 1.0
var resource := 0.0
var downed := false
var potion_cooldown := 0.0
var tonic_cooldown := 0.0
var hide_helmet := false
## 0 = not opening a portal, 1 = about to open.
var portal_progress := 0.0

## Newest known state, without the smoothing delay. The host uses it for hits.
var sim_position := Vector3.ZERO
var sim_dodging := false

var _dodge_left := 0.0
var _dodge_direction := Vector3.ZERO
var _send_timer := 0.0
var _attack_cooldown := 0.0
var _slow_left := 0.0
var _smooth := Interpolator.new()
var _last_position := Vector3.ZERO
## Everything visible. Moves every frame, independently of the physics body.
var _visual: Node3D
var _steps := StepSmoother.new()
var _model: CharacterModel
var _label: Label3D
var _light: OmniLight3D


func setup(player_id: int, info: Dictionary, local: bool) -> void:
	id = player_id
	hero = info.hero
	stats = Data.HEROES[hero]
	equipment = Items.starting_equipment(hero)
	totals = Items.totals(hero, equipment)
	life = totals.max_life
	is_local = local
	name = "Player%d" % player_id
	_build(info.name, COLORS[int(info.slot) % COLORS.size()])


func _ready() -> void:
	_last_position = global_position
	sim_position = global_position
	_steps.reset(global_position)
	_visual.global_position = global_position


func receive_state(pos: Vector3, yaw: float, is_dodging: bool) -> void:
	sim_position = pos
	sim_dodging = is_dodging
	_smooth.push(pos, yaw, is_dodging)


func set_vitals(new_life: float, new_resource: float, is_downed: bool, potion: float, tonic: float) -> void:
	life = new_life
	resource = new_resource
	potion_cooldown = potion
	tonic_cooldown = tonic
	if downed != is_downed:
		downed = is_downed
		_model.set_fallen(downed)


## Changes clothes, weapons and the numbers that come from them.
func wear(new_equipment: Dictionary, without_helmet := false) -> void:
	var old_look := Items.look(hero, equipment, hide_helmet)
	equipment = new_equipment
	hide_helmet = without_helmet
	totals = Items.totals(hero, equipment)
	var look := Items.look(hero, equipment, hide_helmet)
	if look == old_look:
		return
	var yaw := _model.rotation.y
	_model.queue_free()
	_model = CharacterModel.new()
	_visual.add_child(_model)
	_model.build(look)
	_model.rotation.y = yaw
	if downed:
		_model.set_fallen(true)


func teleport(pos: Vector3) -> void:
	sim_position = pos
	if is_local:
		global_position = pos
		velocity = Vector3.ZERO
		_steps.reset(pos)


func play_attack(slot: String, yaw: float) -> void:
	var attack: Dictionary = stats[slot]
	_model.rotation.y = yaw
	_model.attack(attack.type, attack.windup)
	if attack.type == "melee":
		create_tween().tween_callback(func() -> void:
			Fx.slash(get_parent(), _visual.global_position, _model.rotation.y, attack.range, attack.arc)
		).set_delay(attack.windup)


func show_hit() -> void:
	portal_progress = 0.0
	_model.flash(Color(1, 0.2, 0.1, 0.18))


func visual_position() -> Vector3:
	return _visual.global_position


func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _model.rotation.y)


func _physics_process(delta: float) -> void:
	if not is_local:
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_slow_left = maxf(_slow_left - delta, 0.0)
	if input_enabled:
		_handle_actions()
	_simulate(delta)
	_update_portal(delta)
	_steps.step(global_position)
	sim_position = global_position
	sim_dodging = dodging
	_send_timer -= delta
	if _send_timer <= 0.0:
		_send_timer += SEND_INTERVAL
		Net.send_state(global_position, _model.rotation.y, dodging)


func _process(delta: float) -> void:
	if not is_local:
		if _smooth.sample():
			global_position = _smooth.position
			_model.rotation.y = _smooth.yaw
			dodging = _smooth.flag
		_visual.global_position = global_position
	else:
		# Aim first: the camera still matches the previous visual position.
		if input_enabled and not downed:
			_aim()
		_visual.global_position = _steps.sample()
		_adapt_to_zoom()
	var moved := _visual.global_position - _last_position
	_last_position = _visual.global_position
	_model.animate(moved, delta, dodging)


func drink_potion() -> void:
	if downed or potion_cooldown > 0.0 or life >= totals.max_life or not Save.use_supply("potions"):
		return
	# Set at once, so a second press cannot waste another potion.
	potion_cooldown = Data.POTION_COOLDOWN
	Net.send_request("potion", [])


func drink_tonic() -> void:
	if downed or tonic_cooldown > 0.0 or resource >= totals.max_resource - 1.0 or not Save.use_supply("tonics"):
		return
	tonic_cooldown = Data.POTION_COOLDOWN
	Net.send_request("tonic", [])


## Standing still for a moment opens a portal to the camp.
func start_portal() -> void:
	if not downed and not World.in_camp(global_position):
		portal_progress = 0.001


func _update_portal(delta: float) -> void:
	if portal_progress <= 0.0:
		return
	if downed or dodging or _attack_cooldown > 0.0 or Vector2(velocity.x, velocity.z).length() > 0.5:
		portal_progress = 0.0
		return
	portal_progress += delta / Data.PORTAL_CAST_TIME
	if portal_progress >= 1.0:
		portal_progress = 0.0
		Net.send_request("portal_open", [])


func _handle_actions() -> void:
	if downed:
		if Input.is_action_just_pressed("interact"):
			Net.send_request("respawn", [])
		return
	if Input.is_action_just_pressed("potion"):
		drink_potion()
	if Input.is_action_just_pressed("tonic"):
		drink_tonic()
	if Input.is_action_just_pressed("town"):
		start_portal()
	if dodging or _attack_cooldown > 0.0 or mouse_blocked:
		return
	for slot: String in ["secondary", "primary"]:
		var attack: Dictionary = stats[slot]
		if Input.is_action_pressed("attack_" + slot) and resource >= attack.cost \
				and not Items.attack_damage(attack, totals).is_empty():
			_attack_cooldown = attack.cooldown
			_slow_left = float(attack.windup) + 0.15
			# Shown at once; the host confirms with its next vitals update.
			resource -= attack.cost
			play_attack(slot, _model.rotation.y)
			Net.send_request("attack", [slot, _model.rotation.y])
			return


func _simulate(delta: float) -> void:
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	var input := Vector2.ZERO
	if input_enabled and not downed:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, GameCamera.YAW)

	if input_enabled and not downed and dodge_cooldown <= 0.0 and Input.is_action_just_pressed("dodge"):
		dodging = true
		_dodge_left = DODGE_TIME
		dodge_cooldown = DODGE_COOLDOWN
		_dodge_direction = direction.normalized() if direction.length() > 0.1 else facing()

	if dodging:
		velocity.x = _dodge_direction.x * DODGE_SPEED
		velocity.z = _dodge_direction.z * DODGE_SPEED
		_dodge_left -= delta
		dodging = _dodge_left > 0.0 and not downed
	else:
		var speed: float = stats.speed * (1.0 + totals.speed / 100.0)
		# Limiting first keeps dodge momentum out of the run.
		var flat := Vector3(velocity.x, 0, velocity.z).limit_length(speed)
		if _slow_left > 0.0:
			speed *= ATTACK_SLOWDOWN
		flat = flat.move_toward(direction * speed, ACCELERATION * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	# Enemies block the way, but a dodge slips through them.
	collision_mask = 1 if dodging or downed else 1 | 4
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _aim() -> void:
	if aim_override != null:
		_model.rotation.y = aim_override
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var game_camera := camera as GameCamera
	if game_camera and game_camera.closeness() > 0.1:
		# Close to eye level the ground is nearly edge-on, so aim by screen direction.
		var direction := mouse - camera.unproject_position(_visual.global_position + Vector3.UP)
		if direction.length() > 20.0:
			_model.rotation.y = GameCamera.YAW + atan2(-direction.x, -direction.y)
		return
	# Aim at chest height, where weapons and arrows travel.
	var hit: Variant = Plane(Vector3.UP, _visual.global_position.y + 1.0).intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return
	var offset: Vector3 = hit - _visual.global_position
	if Vector2(offset.x, offset.z).length() > 0.2:
		_model.rotation.y = atan2(-offset.x, -offset.z)


## Up close the face needs light from the front.
func _adapt_to_zoom() -> void:
	var camera := get_viewport().get_camera_3d() as GameCamera
	if camera == null:
		return
	var near := camera.closeness()
	_light.position = Vector3(0, 3.5, 0).lerp(Vector3(0, 2.2, 2.6).rotated(Vector3.UP, GameCamera.YAW - 0.5), near)


func _build(display_name: String, color: Color) -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	_visual = Node3D.new()
	_visual.top_level = true
	add_child(_visual)
	_model = CharacterModel.new()
	_visual.add_child(_model)
	_model.build(Items.look(hero, equipment))

	if is_local:
		# Light radius around the hero, so nearby enemies stay readable.
		_light = OmniLight3D.new()
		_light.position.y = 3.5
		_light.light_color = Color("e8d3b0")
		_light.light_energy = 2.2
		_light.omni_range = 12.0
		_light.omni_attenuation = 0.8
		_visual.add_child(_light)

	_label = Label3D.new()
	_label.text = display_name
	# Nobody needs to read their own name.
	_label.visible = not is_local
	_label.position.y = 2.25
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.006
	_label.outline_size = 12
	_label.modulate = color.lightened(0.5)
	_label.no_depth_test = true
	_visual.add_child(_label)
