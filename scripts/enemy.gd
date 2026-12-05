class_name Enemy
extends CharacterBody3D
## A human enemy. The host runs its AI; clients show interpolated positions.

const AGGRO_RANGE := 13.0
const LOSE_RANGE := 22.0
const PROVOKED_TIME := 6.0
const MELEE_ARC := 100.0
## How far ahead enemies look for trees, rocks and camp equipment.
const LOOK_AHEAD := 1.8
const DETOUR_TIME := 0.5

var id := 0
var kind := ""
var life := 1.0
var max_life := 1.0
## Level of the place it was made at (without NG+).
var level := 1
var combat: Combat
## Host only: when the next poison tick may hurt.
var poison_ready := 0.0

var _stats: Dictionary
var _model: CharacterModel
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
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	_model = CharacterModel.new()
	_model.top_level = true
	add_child(_model)
	_model.build(_stats.look)
	_model.step_volume = -17.0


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
	if new_life > 0.0 and randf() < 0.25:
		Sound.play_at("hurt", visual_position() + Vector3.UP * 1.6, -6.0)
	if not Net.is_host():
		return
	_knockback = direction * knockback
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
	if Settings.gore and randf() < 0.6:
		var limb := _model.sever()
		limb.linear_velocity = direction * 4.0 + Vector3(randf_range(-1, 1), 4.5, randf_range(-1, 1))
		combat.add_child(limb)
		# After one bounce or so it lies still.
		var rest := limb.create_tween()
		rest.tween_callback(func() -> void: limb.freeze = true).set_delay(1.6)
		rest.tween_callback(limb.queue_free).set_delay(8.4)
	_model.set_fallen(true)
	Sound.play_at("death", visual_position() + Vector3.UP * 1.6, -3.0)
	create_tween().tween_callback(queue_free).set_delay(10.0)


func _process(delta: float) -> void:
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
	_cooldown = maxf(_cooldown - delta, 0.0)
	_provoked = maxf(_provoked - delta, 0.0)
	_knockback = _knockback.move_toward(Vector3.ZERO, 22.0 * delta)
	var wish := Vector3.ZERO
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_strike()
	else:
		_detour_left -= delta
		wish = _avoid_obstacles(_think())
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
			return Vector3.ZERO
		_turn(way_home)
		return way_home.normalized() * 0.6
	var offset := _flat(target.sim_position - global_position)
	var distance := offset.length()
	var direction := offset.normalized()
	_turn(direction)
	var in_reach: bool = distance <= float(_stats.range) * (0.85 if _stats.type == "melee" else 1.0)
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
		if not player.downed and distance < best_distance and not World.in_camp(player.sim_position) 				and not combat.wall_between(global_position, player.sim_position):
			best = player
			best_distance = distance
	if best:
		_target_id = best.id
		# Wake up nearby companions.
		combat.alert_group(self, best.id)
	return best


func alert(player_id: int) -> void:
	if _target_id == 0:
		_target_id = player_id


func _can_chase(player: Player) -> bool:
	if player.downed or player.sim_position.distance_to(global_position) > LOSE_RANGE:
		return false
	return _provoked > 0.0 or not World.in_camp(player.sim_position)


func _strike() -> void:
	if _stats.type == "melee":
		combat.enemy_melee(self, float(_stats.range), MELEE_ARC)
	else:
		combat.enemy_shoots(self, float(_stats.projectile_speed))


func _turn(direction: Vector3) -> void:
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-direction.x, -direction.z), 0.25)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
