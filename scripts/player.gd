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
const TRANSITION_TIMEOUT := 2.0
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
var build: Dictionary = Progress.new_build()
## Skill -> seconds until it can be used again.
var skill_cooldowns: Dictionary = {}
## Seconds left of the war cry.
var buff_left := 0.0
## Extra damage in percent of the war cry now on the hero.
var buff_power := 0.0
## Set by the HUD while the mouse is busy with windows or item names.
var mouse_blocked := false
var input_enabled := true
## An accepted interaction consumes its mouse press before the attack polling.
var _action_block_left := 0.0
## A cellar change is immediate locally; the host's teleport finishes it.
var transitioning := false
var _transition_left := 0.0
var dodge_cooldown := 0.0
var dodging := false
## Shield raised (warrior's second attack, held).
var blocking := false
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
## Skills do not wait for the end of a basic attack, only for the previous skill.
var _skill_lock := 0.0
## A short press at a wrong moment is remembered: action and seconds left.
var _wanted := ""
var _wanted_left := 0.0
var _slow_left := 0.0
## Leap and lunge: forced movement.
var _dash_left := 0.0
var _dash_velocity := Vector3.ZERO
## Height of a leap for everyone watching: seconds left and total.
var _hop_left := 0.0
var _hop_time := 1.0
## Place on the ground under the mouse.
var _aim_point := Vector3.ZERO
var _smooth := Interpolator.new()
var _last_position := Vector3.ZERO
## Everything visible. Moves every frame, independently of the physics body.
var _visual: Node3D
var _steps := StepSmoother.new()
var _model: CharacterModel
var _label: Label3D
var _light: OmniLight3D
## Glow of the ring of the monk.
var _aura: Node3D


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
		if downed:
			voice("death", 0.0)


## The ring of the monk makes its wearer shine and heals everyone around (Combat).
func _show_aura(shown: bool) -> void:
	if shown == (_aura != null) or _visual == null:
		return
	if not shown:
		_aura.queue_free()
		_aura = null
		return
	_aura = Node3D.new()
	_visual.add_child(_aura)
	var light := OmniLight3D.new()
	light.position.y = 1.6
	light.light_color = Color(1.0, 0.86, 0.55)
	light.light_energy = 1.8
	light.omni_range = 7.0
	_aura.add_child(light)
	var motes := CPUParticles3D.new()
	motes.amount = 18
	motes.lifetime = 2.2
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = 0.7
	motes.emission_ring_inner_radius = 0.4
	motes.emission_ring_height = 0.1
	motes.direction = Vector3.UP
	motes.spread = 10.0
	motes.gravity = Vector3(0, 0.25, 0)
	motes.initial_velocity_min = 0.2
	motes.initial_velocity_max = 0.5
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.06
	dot.radial_segments = 4
	dot.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(3.0, 2.4, 1.2)
	dot.material = glow
	motes.mesh = dot
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.position.y = 0.2
	_aura.add_child(motes)


## Changes clothes, weapons and the numbers that come from them.
func wear(new_equipment: Dictionary, without_helmet := false, new_build := {}) -> void:
	var old_look := Items.look(hero, equipment, hide_helmet)
	equipment = new_equipment
	hide_helmet = without_helmet
	if not new_build.is_empty():
		build = new_build
	totals = Items.totals(hero, equipment, build)
	_show_aura(totals.powers.has("monks_ring"))
	var look := Items.look(hero, equipment, hide_helmet)
	if look == old_look:
		return
	if is_local and _model.is_inside_tree():
		Sound.play("equip", -6.0, "Effects")
	var yaw := _model.rotation.y
	_model.queue_free()
	_model = CharacterModel.new()
	_model.name = "CharacterModel"
	_visual.add_child(_model)
	_model.build(look)
	_model.rotation.y = yaw
	if downed:
		_model.set_fallen(true)


## Clicking a label or an interactable must never also use a bound attack.
func block_actions(seconds := 0.25) -> void:
	_action_block_left = maxf(_action_block_left, seconds)
	_wanted = ""
	_wanted_left = 0.0
	_set_blocking(false)


## Freeze immediately, including during the host/client round trip. A rejected
## request cannot strand the hero: the timeout restores control.
func begin_transition() -> void:
	transitioning = true
	_transition_left = TRANSITION_TIMEOUT
	block_actions(TRANSITION_TIMEOUT)
	velocity = Vector3.ZERO
	dodging = false
	_dash_left = 0.0
	portal_progress = 0.0


func end_transition() -> void:
	transitioning = false
	_transition_left = 0.0
	_action_block_left = 0.0


func teleport(pos: Vector3) -> void:
	sim_position = pos
	Sound.play_at("portal_use", pos + Vector3.UP, -4.0)
	if is_local:
		end_transition()
		global_position = pos
		velocity = Vector3.ZERO
		_steps.reset(pos)
		(get_parent() as World).local_teleported.emit()


func play_attack(slot: String, yaw: float) -> void:
	var attack := Items.attack(hero, slot, totals)
	_model.rotation.y = yaw
	var windup: float = attack.windup / _pace()
	_model.attack(attack.type, windup, attack.get("slow", false))
	if attack.type == "thrust":
		create_tween().tween_callback(func() -> void:
			Fx.thrust(get_parent(), _visual.global_position, _model.rotation.y, attack.range)
		).set_delay(windup * 0.7)
	if attack.type == "melee":
		create_tween().tween_callback(func() -> void:
			Fx.slash(get_parent(), _visual.global_position, _model.rotation.y, attack.range, attack.arc)
		).set_delay(windup)
	if attack.has("wave"):
		create_tween().tween_callback(func() -> void:
			Fx.thrust(get_parent(), _visual.global_position + Vector3.DOWN * 0.6, _model.rotation.y, attack.wave, 0.9, Combat.LEGENDARY_COLOR, 0.35)
		).set_delay(windup)


func _pace() -> float:
	return 1.0 + totals.attack_speed / 100.0


## Skills of the local hero are shown at once, those of others when the host tells.
func show_skill(id: String, yaw: float, target: Vector3) -> void:
	var skill := Progress.shape(id, totals)
	if skill.kind == "cloud":
		Fx.poison(get_parent(), target, skill.radius, skill.time)
		Sound.play_at("poison", target)
	if is_local:
		return
	_perform(id, yaw)


func _perform(id: String, yaw: float) -> void:
	var skill := Progress.shape(id, totals)
	_model.rotation.y = yaw
	match skill.kind:
		"spin":
			_model.attack("melee", 0.1)
			_model.spin(0.18 * skill.hits)
			for i: int in skill.hits:
				create_tween().tween_callback(func() -> void:
					Fx.slash(get_parent(), _visual.global_position, _model.rotation.y, skill.radius, 359.0)
				).set_delay(0.08 + i * 0.18)
		"leap":
			_hop_left = skill.time
			_hop_time = skill.time
			_model.attack("melee", skill.time)
			create_tween().tween_callback(func() -> void:
				Fx.burst(get_parent(), _visual.global_position, Color("c9a27a"), skill.radius)
				Sound.play_at("hit_heavy", _visual.global_position)
			).set_delay(skill.time)
		"lunge":
			_model.attack("thrust", skill.time)
			Fx.thrust(get_parent(), _visual.global_position, yaw, skill.range + 1.5, 0.12)
		"arrows": _model.attack("arrow", 0.03)
		"cloud": _model.attack("melee", 0.2)
		"buff":
			Fx.burst(get_parent(), _visual.global_position, Color("e8b850"), 6.0, 3, 0.45)
			voice("war_cry")


func show_buff(time: float, power := 0.0) -> void:
	buff_left = time
	buff_power = power
	Fx.burst(get_parent(), _visual.global_position, Color("e8b850"), 1.5)


func show_hit() -> void:
	portal_progress = 0.0
	_model.flash(Color(1, 0.2, 0.1, 0.18))
	Sound.play_at("punch", _visual.global_position + Vector3.UP)
	if randf() < 0.35:
		voice("hurt")


## Sound of the hero's voice: women use the "_female" variant and stay
## silent where there is none (war cry).
func voice(sound: String, volume_db := -2.0) -> void:
	if _model.female:
		sound += "_female"
	Sound.play_at(sound, _visual.global_position + Vector3.UP * 1.6, volume_db)


func visual_position() -> Vector3:
	return _visual.global_position


func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _model.rotation.y)


func _physics_process(delta: float) -> void:
	if not is_local:
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_slow_left = maxf(_slow_left - delta, 0.0)
	_skill_lock = maxf(_skill_lock - delta, 0.0)
	_wanted_left = maxf(_wanted_left - delta, 0.0)
	_action_block_left = maxf(_action_block_left - delta, 0.0)
	if transitioning:
		_transition_left -= delta
		if _transition_left <= 0.0:
			end_transition()
	for skill_id: String in skill_cooldowns:
		skill_cooldowns[skill_id] = maxf(skill_cooldowns[skill_id] - delta, 0.0)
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
	buff_left = maxf(buff_left - delta, 0.0)
	_hop_left = maxf(_hop_left - delta, 0.0)
	_model.position.y = sin(_hop_left / _hop_time * PI) * 1.5
	_model.animate(moved, delta, dodging)


func drink_potion() -> void:
	if downed or potion_cooldown > 0.0 or life >= totals.max_life or not Save.use_supply("potions"):
		return
	# Set at once, so a second press cannot waste another potion.
	potion_cooldown = Data.POTION_COOLDOWN
	Net.send_request("potion", [])
	Sound.play("potion", -4.0, "Effects")


func drink_tonic() -> void:
	if downed or tonic_cooldown > 0.0 or resource >= totals.max_resource - 1.0 or not Save.use_supply("tonics"):
		return
	tonic_cooldown = Data.POTION_COOLDOWN
	Net.send_request("tonic", [])
	Sound.play("tonic", -4.0, "Effects")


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
	# The session may have ended earlier in this frame.
	if Save.inventory == null:
		return
	if transitioning:
		_set_blocking(false)
		return
	if downed:
		_set_blocking(false)
		if Input.is_action_just_pressed("interact"):
			Net.send_request("respawn", [])
		return
	if _action_block_left > 0.0:
		_set_blocking(false)
		return
	if Input.is_action_just_pressed("potion"):
		drink_potion()
	if Input.is_action_just_pressed("tonic"):
		drink_tonic()
	if Input.is_action_just_pressed("town"):
		start_portal()
	var bar: Dictionary = Save.character.skill_bar
	var held: Array = bar.keys().filter(func(action: String) -> bool: return Settings.keys.has(action) and _is_slot_pressed(action))
	for action: String in held:
		if bar[action] not in Save.ATTACKS and Input.is_action_just_pressed(action):
			_wanted = action
			_wanted_left = 0.3
	var guard: bool = Items.attack(hero, "secondary", totals).type == "block" and Items.has_shield(equipment) \
			and held.any(func(action: String) -> bool: return bar[action] == "secondary")
	_set_blocking(guard and not dodging and _dash_left <= 0.0)
	if dodging or _dash_left > 0.0 or blocking:
		return
	if _wanted_left > 0.0 and not _wanted in held:
		held.append(_wanted)
	# The free basic attack waits until nothing else can be used.
	for basic: bool in [false, true]:
		for action: String in held:
			if (bar[action] == "primary") == basic and _use_slot(bar[action]):
				return


func _set_blocking(on: bool) -> void:
	if on == blocking:
		return
	show_block(on)
	Net.send_request("block", [on])


func show_block(on: bool) -> void:
	blocking = on
	_model.guard(on)


## Testing tools belong to the host's hero.
func is_testing(tool: String) -> bool:
	return id == 1 and Net.is_host() and (get_parent() as World).combat.dev.get(tool, false)


## Uses whatever is on a slot: one of the two attacks or a skill.
func _use_slot(content: String) -> bool:
	if content.is_empty():
		return false
	if content not in Save.ATTACKS:
		if _skill_lock > 0.0 or not use_skill(content):
			return false
		_wanted_left = 0.0
		return true
	var attack := Items.attack(hero, content, totals)
	if _attack_cooldown > 0.0 or resource < attack.cost or Items.attack_damage(attack, totals).is_empty():
		return false
	_attack_cooldown = attack.cooldown / _pace()
	_slow_left = attack.windup / _pace() + 0.15
	# Shown at once; the host confirms with its next vitals update.
	resource -= attack.cost
	play_attack(content, _model.rotation.y)
	Net.send_request("attack", [content, _model.rotation.y])
	return true


func _is_slot_pressed(action: String) -> bool:
	var by_mouse: bool = Settings.keys[action].any(func(binding: String) -> bool: return binding.begins_with("Mouse"))
	var camera := get_viewport().get_camera_3d()
	if by_mouse and (mouse_blocked or camera is GameCamera and camera.free_camera):
		return false
	# Keys need an exact match: Shift+C opens a window and must not trigger C.
	return Input.is_action_pressed(action, not by_mouse)


func can_use(id: String) -> bool:
	var skill := Progress.shape(id, totals)
	var rank: int = build.skills.get(id, 0)
	if downed or rank < 1 or resource < skill.cost or skill_cooldowns.get(id, 0.0) > 0.0:
		return false
	return skill.kind == "buff" or not Items.attack_damage(Progress.as_attack(id, rank), totals).is_empty()


func use_skill(id: String) -> bool:
	if not can_use(id):
		return false
	var skill := Progress.shape(id, totals)
	skill_cooldowns[id] = 0.0 if is_testing("cooldown") else float(skill.cooldown)
	# The host still counts the rest of the last attack.
	_attack_cooldown = maxf(_attack_cooldown, 0.3)
	_skill_lock = Progress.busy_time(skill)
	resource -= skill.cost
	portal_progress = 0.0
	if skill.kind in ["leap", "lunge"]:
		var offset := _aim_point - global_position
		offset.y = 0.0
		var distance := minf(offset.length(), Progress.reach(id, build.skills.get(id, 1))) if skill.kind == "leap" else float(skill.range)
		_dash_left = skill.time
		_dash_velocity = facing() * distance / skill.time
		_attack_cooldown = maxf(_attack_cooldown, skill.time + 0.1)
	_perform(id, _model.rotation.y)
	Net.send_request("skill", [id, _model.rotation.y, _aim_point])
	return true


func _simulate(delta: float) -> void:
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	if transitioning:
		velocity = Vector3.ZERO
		return
	var input := Vector2.ZERO
	# The fitting camera takes WASD and Space for itself.
	var camera := get_viewport().get_camera_3d()
	var steering: bool = input_enabled and not downed and not (camera is GameCamera and camera.free_camera)
	if steering:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, Settings.view_yaw())

	if steering and _dash_left <= 0.0 and dodge_cooldown <= 0.0 and Input.is_action_just_pressed("dodge"):
		dodging = true
		_dodge_left = DODGE_TIME
		dodge_cooldown = DODGE_COOLDOWN
		_dodge_direction = direction.normalized() if direction.length() > 0.1 else facing()

	if _dash_left > 0.0 and not downed:
		_dash_left -= delta
		velocity.x = _dash_velocity.x
		velocity.z = _dash_velocity.z
	elif dodging:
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
		if blocking:
			speed *= Data.BLOCK_SLOWDOWN
		flat = flat.move_toward(direction * speed, ACCELERATION * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	# Enemies block the way, but a dodge slips through them.
	collision_mask = 1 if dodging or downed or _dash_left > 0.0 else 1 | 4
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _aim() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera is GameCamera and camera.free_camera:
		# The fitting camera looks around independently of the hero.
		return
	if aim_override != null:
		_model.rotation.y = aim_override
		_aim_point = global_position + facing() * 5.0
		return
	if camera == null:
		return
	if Settings.third_person:
		_aim_ahead(camera)
		return
	var mouse := get_viewport().get_mouse_position()
	var game_camera := camera as GameCamera
	if game_camera and game_camera.closeness() > 0.1:
		# Close to eye level the ground is nearly edge-on, so aim by screen direction.
		var direction := mouse - camera.unproject_position(_visual.global_position + Vector3.UP)
		if direction.length() > 20.0:
			_model.rotation.y = Settings.view_yaw() + atan2(-direction.x, -direction.y)
		_aim_point = global_position + facing() * 5.0
		return
	# Aim at chest height, where weapons and arrows travel.
	var hit: Variant = Plane(Vector3.UP, _visual.global_position.y + 1.0).intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return
	_aim_point = hit
	var offset: Vector3 = hit - _visual.global_position
	if Vector2(offset.x, offset.z).length() > 0.2:
		_model.rotation.y = atan2(-offset.x, -offset.z)


## View from behind: towards whatever is under the crosshair.
func _aim_ahead(camera: Camera3D) -> void:
	if not Settings.mouse_captured:
		return
	var screen := get_viewport().get_visible_rect().size
	var cross := GameCamera.aim_point(screen)
	var ahead := camera.project_ray_normal(cross)
	# Things between the camera and the hero do not count.
	var from := camera.global_position + ahead * maxf((_visual.global_position + Vector3.UP - camera.global_position).dot(ahead), 0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + ahead * 25.0, 1 | 4))
	_aim_point = from + ahead * 25.0 if hit.is_empty() else hit.position
	if hit.is_empty() or not hit.collider is Enemy:
		var helped := _enemy_near(camera, cross)
		if helped:
			_aim_point = helped.global_position + Vector3.UP
	var offset := _aim_point - _visual.global_position
	if Vector2(offset.x, offset.z).length() > 1.5:
		_model.rotation.y = atan2(-offset.x, -offset.z)
	else:
		_model.rotation.y = Settings.behind_yaw


## Gentle help for the view from behind: an enemy close to the crosshair on the
## screen is aimed at, so blows do not go into the ground just above or below it.
func _enemy_near(camera: Camera3D, cross: Vector2) -> Enemy:
	var best: Enemy = null
	var best_gap := INF
	for enemy: Enemy in (get_parent() as World).combat.enemies.values():
		var feet := enemy.visual_position()
		if camera.is_position_behind(feet) or feet.distance_to(global_position) > 22.0 or enemy.life <= 0.0:
			continue
		var low := camera.unproject_position(feet + Vector3.UP * 0.2)
		var high := camera.unproject_position(feet + Vector3.UP * 1.75)
		var gap := Geometry2D.get_closest_point_to_segment(cross, low, high).distance_to(cross)
		if gap < low.distance_to(high) * 0.6 + 18.0 and gap < best_gap:
			best = enemy
			best_gap = gap
	return best


## Up close the face needs light from the front.
func _adapt_to_zoom() -> void:
	var camera := get_viewport().get_camera_3d() as GameCamera
	if camera == null:
		return
	var near := camera.closeness()
	_light.position = Vector3(0, 3.5, 0).lerp(Vector3(0, 2.2, 2.6).rotated(Vector3.UP, Settings.view_yaw() - 0.5), near)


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
	_model.name = "CharacterModel"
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
