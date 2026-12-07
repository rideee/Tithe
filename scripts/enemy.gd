class_name Enemy
extends CharacterBody3D
## A human or animal enemy. The host runs its AI; clients show interpolated positions.

const AGGRO_RANGE := 13.0
const LOSE_RANGE := 22.0
const PROVOKED_TIME := 6.0
const MELEE_ARC := 100.0
## How far ahead enemies look for trees, rocks and camp equipment.
const LOOK_AHEAD := 1.8
const DETOUR_TIME := 0.5
## Farther than this from every hero an enemy sleeps: no AI, no movement, no
## animation, not drawn. It wakes when a hero comes nearer than WAKE_DISTANCE
## (a little less, so it does not flicker at the edge). Both lie beyond the
## screen and beyond Combat.WAKE_RANGE, where groups are made.
const SLEEP_DISTANCE := 70.0
const WAKE_DISTANCE := 60.0
const SLEEP_CHECK := 0.5

var id := 0
var kind := ""
var life := 1.0
var max_life := 1.0
## Level of the place it was made at (without NG+).
var level := 1
var combat: Combat
## Host only: when the next poison tick may hurt.
var poison_ready := 0.0
## Host only: index of its group in ForestMap.packs, -1 for none.
var pack := -1
## Host only: no hero is near, so its AI and movement stand still.
var asleep := false

var _stats: Dictionary
## CharacterModel for people, AnimalModel for beasts (same calls).
var _model: Node3D
var _beast := false
var _smooth := Interpolator.new()
var _steps := StepSmoother.new()
var _last_position := Vector3.ZERO
var _knockback := Vector3.ZERO
## Host only.
var _home := Vector3.ZERO
var _target_id := 0
var _provoked := 0.0
var _cooldown := 0.0
var _windup := 0.0
var _strafe := 1.0
var _detour := Vector3.ZERO
var _detour_left := 0.0
## Host only: talks with its neighbour while nothing happens.
var _chatty := false
var _chat_left := 0.0
var _home_turn := NAN
## Host only: never chases a hero this far from home (0: anywhere).
var _leash := 0.0
var _speech: Label3D
var _sleep_timer := randf() * SLEEP_CHECK
# The whirlwind of a boss (Data "spin"): time left, next hit, time until the next one.
var _spin_left := 0.0
var _spin_tick := 0.0
var _spin_ready := 4.0
# Time until a boss throws the next taunt at the hero (Data "taunt").
var _taunt_left := 6.0


func setup(enemy_id: int, enemy_kind: String, pos: Vector3, current: float, maximum: float) -> void:
	id = enemy_id
	kind = enemy_kind
	life = current
	max_life = maximum
	position = pos
	_home = pos
	_last_position = pos
	_stats = Data.ENEMIES[kind]
	_strafe = 1.0 if id % 2 == 0 else -1.0
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = float(_stats.get("radius", 0.35))
	capsule.height = maxf(1.8, capsule.radius * 2.0)
	shape.shape = capsule
	shape.position.y = capsule.height / 2.0
	add_child(shape)
	_beast = _stats.look.has("animal")
	_model = AnimalModel.new() if _beast else CharacterModel.new()
	_model.top_level = true
	add_child(_model)
	_model.build(_stats.look)
	_model.step_volume = -17.0
	if _stats.has("aura"):
		_light_fire(float(_stats.aura.radius))


## The fire aura: embers rising from the ground around him and a flickering
## warm light, so its reach is seen without a marker.
func _light_fire(radius: float) -> void:
	var light := OmniLight3D.new()
	light.position.y = 1.2
	light.light_color = Color(1.0, 0.5, 0.18)
	light.light_energy = 2.0
	light.omni_range = radius + 2.5
	light.shadow_enabled = false
	_model.add_child(light)
	var flicker := light.create_tween().set_loops()
	flicker.tween_property(light, "light_energy", 2.8, 0.17)
	flicker.tween_property(light, "light_energy", 1.6, 0.23)
	flicker.tween_property(light, "light_energy", 2.3, 0.13)
	var embers := CPUParticles3D.new()
	embers.amount = 46
	embers.lifetime = 1.1
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	embers.emission_ring_axis = Vector3.UP
	embers.emission_ring_radius = radius * 0.9
	embers.emission_ring_inner_radius = 0.4
	embers.emission_ring_height = 0.05
	embers.direction = Vector3.UP
	embers.spread = 14.0
	embers.gravity = Vector3(0, 0.6, 0)
	embers.initial_velocity_min = 0.5
	embers.initial_velocity_max = 1.4
	embers.scale_amount_min = 0.6
	embers.scale_amount_max = 1.4
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	embers.scale_amount_curve = fade
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.72, 0.25))
	colors.add_point(0.35, Color(1.0, 0.38, 0.06))
	colors.set_color(2, Color(0.7, 0.08, 0.02, 0.0))
	embers.color_ramp = colors
	var dot := SphereMesh.new()
	dot.radius = 0.045
	dot.height = 0.09
	dot.radial_segments = 4
	dot.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dot.material = glow
	embers.mesh = dot
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.position.y = 0.1
	_model.add_child(embers)


func is_boss() -> bool:
	return _stats.get("boss", false)


## The hero it fights now, 0 for none (host).
func target_id() -> int:
	return _target_id


## Every machine: the whirlwind of a boss.
func play_spin(time: float) -> void:
	if _model.has_method("spin"):
		_model.spin(time)
	var spin: Dictionary = _stats.get("spin", {})
	var tick := float(spin.get("tick", 0.4))
	for i in int(time / tick):
		create_tween().tween_callback(func() -> void:
			if life > 0.0 and _model.visible:
				Fx.slash(combat, visual_position(), yaw(), float(spin.get("reach", 2.5)), 359.0)
				Sound.play_at("swing", visual_position() + Vector3.UP, -3.0)
		).set_delay(0.1 + i * tick)


## Host only: settings of a fresh enemy from its group: { pack, turn, chatty, target }.
func prepare(setup: Dictionary) -> void:
	pack = setup.get("pack", -1)
	if setup.has("turn"):
		_home_turn = setup.turn
		_model.rotation.y = setup.turn
	_leash = setup.get("leash", 0.0)
	_chatty = setup.get("chatty", false) and not _beast
	_chat_left = randf_range(1.0, 5.0)
	if setup.has("target"):
		_target_id = setup.target
		_provoked = PROVOKED_TIME * 2.0


func is_beast() -> bool:
	return _beast


## Words above the head for a few seconds.
func say(text: String) -> void:
	if _speech:
		_speech.queue_free()
	_speech = Label3D.new()
	_speech.text = text
	_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speech.no_depth_test = true
	_speech.font_size = 40
	_speech.pixel_size = 0.006
	_speech.outline_size = 12
	_speech.modulate = Color("f2e6c8")
	_speech.position.y = 2.45
	_model.add_child(_speech)
	var tween := _speech.create_tween()
	tween.tween_interval(2.6)
	tween.tween_property(_speech, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_speech.queue_free)


func _ready() -> void:
	_steps.reset(global_position)
	_model.global_position = global_position


func visual_position() -> Vector3:
	return _model.global_position


func yaw() -> float:
	return _model.rotation.y


func receive_state(pos: Vector3, new_yaw: float) -> void:
	_smooth.push(pos, new_yaw)


func play_attack(new_yaw: float) -> void:
	_model.rotation.y = new_yaw
	_model.attack(_stats.type, _stats.windup)


func take_hit(new_life: float, direction: Vector3, knockback: float, attacker: int) -> void:
	life = new_life
	_model.flash()
	if new_life > 0.0 and randf() < 0.25 and not _beast:
		Sound.play_at("hurt", visual_position() + Vector3.UP * 1.6, -6.0)
	if not Net.is_host():
		return
	_knockback = direction * knockback
	asleep = false
	_target_id = attacker
	_provoked = PROVOKED_TIME
	if knockback >= 5.0 and _windup > 0.0:
		_windup = 0.0
		_cooldown = 0.6


func die(direction: Vector3) -> void:
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	set_process(false)
	_model.visible = true
	_model.process_mode = Node.PROCESS_MODE_INHERIT
	if Settings.gore and randf() < 0.6 and not _beast:
		var limb: RigidBody3D = _model.sever()
		limb.linear_velocity = direction * 4.0 + Vector3(randf_range(-1, 1), 4.5, randf_range(-1, 1))
		combat.add_child(limb)
		# After one bounce or so it lies still.
		var rest := limb.create_tween()
		rest.tween_callback(func() -> void: limb.freeze = true).set_delay(1.6)
		rest.tween_callback(limb.queue_free).set_delay(8.4)
	_model.set_fallen(true)
	if not _beast:
		Sound.play_at("death", visual_position() + Vector3.UP * 1.6, -3.0)
	create_tween().tween_callback(queue_free).set_delay(10.0)


func _process(delta: float) -> void:
	# Too far from this computer's hero to be seen: not moved, animated or drawn.
	var local: Player = combat.world.local_player()
	if local:
		var distance := _flat(local.sim_position - global_position).length()
		var far := distance > (WAKE_DISTANCE if not _model.visible else SLEEP_DISTANCE)
		if _model.visible == far:
			_model.visible = not far
			# Its animation players stop too.
			_model.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
		if far:
			return
	if Net.is_host():
		_model.global_position = _steps.sample()
	else:
		if _smooth.sample():
			global_position = _smooth.position
			_model.rotation.y = _smooth.yaw
		_model.global_position = global_position
	var moved := _model.global_position - _last_position
	_last_position = _model.global_position
	_model.animate(moved, delta, false)


func _physics_process(delta: float) -> void:
	if not Net.is_host():
		return
	_sleep_timer -= delta
	if _sleep_timer <= 0.0:
		_sleep_timer = SLEEP_CHECK
		var nearest := INF
		for player: Player in combat.world.players.values():
			nearest = minf(nearest, _flat(player.sim_position - global_position).length())
		asleep = _provoked <= 0.0 and nearest > (WAKE_DISTANCE if asleep else SLEEP_DISTANCE)
	if asleep:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_provoked = maxf(_provoked - delta, 0.0)
	_knockback = _knockback.move_toward(Vector3.ZERO, 22.0 * delta)
	_spin_ready = maxf(_spin_ready - delta, 0.0)
	var wish := Vector3.ZERO
	if _spin_left > 0.0:
		wish = _avoid_obstacles(_whirl(delta))
	elif _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_strike()
	else:
		_detour_left -= delta
		wish = _avoid_obstacles(_think())
		if _chatty and _target_id == 0:
			_chat_left -= delta
			if _chat_left <= 0.0:
				_chat_left = randf_range(5.0, 9.0)
				combat.say(self, "talk.pair")
		if _stats.has("taunt") and _target_id != 0:
			_taunt_left -= delta
			if _taunt_left <= 0.0:
				_taunt_left = randf_range(11.0, 17.0)
				combat.say(self, _stats.taunt, _target_id)
	var flat := wish * float(_stats.speed) + _knockback
	if _windup <= 0.0:
		flat += combat.separation(self) * 2.5
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - 25.0 * delta, flat.z)
	move_and_slide()
	_steps.step(global_position)


## Chooses a target, maybe starts an attack, and returns the walking direction.
func _think() -> Vector3:
	var target := _pick_target()
	if target == null:
		var way_home := _flat(_home - global_position)
		if way_home.length() < 1.0:
			if not is_nan(_home_turn):
				_model.rotation.y = lerp_angle(_model.rotation.y, _home_turn, 0.1)
			return Vector3.ZERO
		_turn(way_home)
		return way_home.normalized() * 0.6
	var offset := _flat(target.sim_position - global_position)
	var distance := offset.length()
	var direction := offset.normalized()
	_turn(direction)
	var in_reach: bool = distance <= float(_stats.range) * (0.85 if _stats.type == "melee" else 1.0)
	if _stats.has("spin") and _spin_ready <= 0.0 and distance < float(_stats.spin.from):
		_spin_left = float(_stats.spin.time)
		_spin_tick = 0.25
		_spin_ready = float(_stats.spin.every) + randf_range(0.0, 2.0)
		combat.enemy_whirls(self, _spin_left)
		return direction
	if _stats.type != "melee" and not combat.has_line_of_sight(global_position, target.sim_position):
		# Circle around whatever hides the target, coming closer only from afar.
		return direction.rotated(Vector3.UP, deg_to_rad(80.0 if distance < 8.0 else 35.0) * _strafe)
	if in_reach and _cooldown <= 0.0:
		_windup = _stats.windup
		_cooldown = float(_stats.cooldown) + randf_range(0.0, 0.4)
		combat.enemy_attacks(self)
		return Vector3.ZERO
	if _stats.type == "bolt":
		if distance < float(_stats.keep_away):
			return -direction
		if in_reach:
			return direction.rotated(Vector3.UP, PI / 2 * _strafe) * 0.4
		return direction
	return Vector3.ZERO if in_reach else direction


## Bends the path around obstacles. A chosen detour is kept for a moment, so the
## enemy does not hesitate between left and right.
func _avoid_obstacles(wish: Vector3) -> Vector3:
	if wish.length() < 0.1:
		return wish
	if _detour_left > 0.0 and _is_free(_detour):
		return _detour * wish.length()
	var direction := wish.normalized()
	if _is_free(direction):
		return wish
	for angle: float in [40.0, -40.0, 75.0, -75.0, 110.0, -110.0]:
		var option := direction.rotated(Vector3.UP, deg_to_rad(angle) * _strafe)
		if _is_free(option):
			_detour = option
			_detour_left = DETOUR_TIME
			return option * wish.length()
	return wish


func _is_free(direction: Vector3) -> bool:
	var side := direction.cross(Vector3.UP) * 0.35
	for offset: Vector3 in [side, -side]:
		var from := global_position + offset
		if not combat.has_line_of_sight(from, from + direction * LOOK_AHEAD):
			return false
	return true


func _pick_target() -> Player:
	var current: Player = combat.world.players.get(_target_id)
	if current and _can_chase(current):
		return current
	_target_id = 0
	var best: Player = null
	var best_distance := AGGRO_RANGE
	for player: Player in combat.world.players.values():
		var distance := player.sim_position.distance_to(global_position)
		# The walls of the forest hide heroes in the next part.
		if not player.downed and distance < best_distance and not World.in_camp(player.sim_position) 				and not combat.wall_between(global_position, player.sim_position) and not _beyond_leash(player):
			best = player
			best_distance = distance
	if best:
		_target_id = best.id
		# Shout and wake up everyone near.
		combat.raise_alarm(self, best.id)
	return best


func _beyond_leash(player: Player) -> bool:
	return _leash > 0.0 and player.sim_position.distance_to(_home) > _leash


func alert(player_id: int) -> void:
	if _target_id == 0:
		_target_id = player_id


func _can_chase(player: Player) -> bool:
	if _beyond_leash(player):
		return false
	if player.downed or (player.sim_position.distance_to(global_position) > LOSE_RANGE and _provoked <= 0.0):
		return false
	return _provoked > 0.0 or not World.in_camp(player.sim_position)


## One moment of the whirlwind: hits all around now and then and walks after
## the hero, a little slower than usual so a hero can run away.
func _whirl(delta: float) -> Vector3:
	_spin_left -= delta
	_spin_tick -= delta
	if _spin_tick <= 0.0:
		_spin_tick = float(_stats.spin.tick)
		combat.enemy_whirl_hit(self)
	var target: Player = combat.world.players.get(_target_id)
	if target == null or target.downed:
		return Vector3.ZERO
	return _flat(target.sim_position - global_position).normalized() * 0.75


func _strike() -> void:
	if _stats.type == "melee":
		combat.enemy_melee(self, float(_stats.range), MELEE_ARC)
	else:
		combat.enemy_shoots(self, float(_stats.projectile_speed))


func _turn(direction: Vector3) -> void:
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-direction.x, -direction.z), 0.25)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
