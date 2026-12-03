class_name Combat
extends Node3D
## Host-authoritative combat. The host decides every hit, enemy and health value
## and announces the results as events; all machines, including the host, only
## show what those events say.

const STATE_INTERVAL := 0.05
const VITALS_INTERVAL := 0.1
const ENEMIES_PER_PACKET := 40
const WAVE_DELAY := 6.0

## Tests switch the automatic waves off.
static var waves_enabled := true

var world: World
var enemies: Dictionary = {}
var ng_level := 0
var wave := 0

## Host only: player id -> health and timers.
var _vitals: Dictionary = {}
## Host only: blows waiting for their wind-up to finish.
var _pending: Array[Dictionary] = []
## Host only: flying projectiles.
var _projectiles: Array[Dictionary] = []
## Projectile id -> { node, velocity, left }
var _missiles: Dictionary = {}
var _next_id := 1
var _state_timer := 0.0
var _vitals_timer := 0.0
var _wave_timer := 1.5


func _ready() -> void:
	Net.event_received.connect(_on_event)
	Net.request_received.connect(_on_request)


# --- Called by World --------------------------------------------------------

func add_player(id: int) -> void:
	if not Net.is_host():
		return
	var life: float = Data.HEROES[Net.players[id].hero].life
	_vitals[id] = {
		"life": life, "resource": 100.0 if Net.players[id].hero == "rogue" else 0.0,
		"downed": false, "ready_at": 0.0, "fury_hold": 0.0, "potion": 0.0,
		"healing": 0.0, "revive": 0.0, "helping_until": 0.0,
	}
	if id != Net.my_id():
		for enemy: Enemy in enemies.values():
			Net.send_event_to(id, "enemy_spawn",
					[enemy.id, enemy.kind, enemy.global_position, enemy.life, enemy.max_life])


func remove_player(id: int) -> void:
	_vitals.erase(id)


# --- Host simulation ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not Net.is_host():
		return
	_update_vitals(delta)
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].left -= delta
		if _pending[i].left <= 0.0:
			var blow: Dictionary = _pending.pop_at(i)
			_resolve_player_attack(blow)
	_update_projectiles(delta)
	_update_waves(delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state_timer = STATE_INTERVAL
		_send_enemy_states()


func _update_vitals(delta: float) -> void:
	for id: int in _vitals:
		var v: Dictionary = _vitals[id]
		var hero: Dictionary = Data.HEROES[Net.players[id].hero]
		v.potion = maxf(v.potion - delta, 0.0)
		if v.downed:
			_update_revive(id, v, delta)
			continue
		if v.healing > 0.0:
			v.healing -= delta
			v.life = minf(v.life + hero.life * Data.POTION_HEAL / Data.POTION_TIME * delta, hero.life)
		if hero.resource == "focus":
			v.resource = minf(v.resource + Data.FOCUS_REGEN * delta, hero.max_resource)
		else:
			v.fury_hold -= delta
			if v.fury_hold <= 0.0:
				v.resource = maxf(v.resource - Data.FURY_DECAY * delta, 0.0)
	_vitals_timer -= delta
	if _vitals_timer <= 0.0:
		_vitals_timer = VITALS_INTERVAL
		for id: int in _vitals:
			_send_vitals(id)


func _update_revive(id: int, v: Dictionary, delta: float) -> void:
	var fallen: Player = world.players[id]
	var helped := false
	for other: int in _vitals:
		var helper: Dictionary = _vitals[other]
		if other != id and not helper.downed and helper.helping_until > _now() \
				and world.players[other].sim_position.distance_to(fallen.sim_position) < Data.REVIVE_RANGE:
			helped = true
	v.revive = v.revive + delta if helped else maxf(v.revive - delta, 0.0)
	if v.revive >= Data.REVIVE_TIME:
		_stand_up(id, Data.REVIVE_LIFE)


func _stand_up(id: int, life_part: float) -> void:
	var v: Dictionary = _vitals[id]
	v.downed = false
	v.revive = 0.0
	v.healing = 0.0
	v.life = Data.HEROES[Net.players[id].hero].life * life_part
	_send_vitals(id)


func _send_vitals(id: int) -> void:
	var v: Dictionary = _vitals[id]
	Net.send_event("vitals", [id, v.life, v.resource, v.downed, v.potion, v.revive], false)


func _send_enemy_states() -> void:
	var values := PackedFloat32Array()
	for enemy: Enemy in enemies.values():
		values.append_array([enemy.id, enemy.global_position.x, enemy.global_position.y,
				enemy.global_position.z, enemy.yaw()])
		if values.size() >= ENEMIES_PER_PACKET * 5:
			Net.send_event("enemy_states", [values], false)
			values = PackedFloat32Array()
	if not values.is_empty():
		Net.send_event("enemy_states", [values], false)


func _update_waves(delta: float) -> void:
	if not waves_enabled or not enemies.is_empty():
		return
	_wave_timer -= delta
	if _wave_timer > 0.0:
		return
	_wave_timer = WAVE_DELAY
	wave += 1
	var count := mini(4 + wave * 2 + Net.players.size() * 2, 30)
	while count > 0:
		var center := world.random_open_spot(15.0, World.HALF_SIZE - 4.0)
		for i in mini(count, randi_range(3, 5)):
			var kind: String = ["thug", "thug", "knifer", "crossbowman"].pick_random()
			spawn_enemy(kind, center + Vector3(randf_range(-2, 2), 0.1, randf_range(-2, 2)))
			count -= 1


func spawn_enemy(kind: String, pos: Vector3) -> int:
	var id := _next_id
	_next_id += 1
	var life := Data.enemy_life(kind, Net.players.size(), ng_level)
	Net.send_event("enemy_spawn", [id, kind, pos, life, life])
	return id


func _resolve_player_attack(blow: Dictionary) -> void:
	var player: Player = world.players.get(blow.player)
	if player == null or player.downed:
		return
	var attack: Dictionary = blow.attack
	var origin := player.sim_position
	var forward := Vector3.FORWARD.rotated(Vector3.UP, blow.yaw)
	if attack.type != "melee":
		_launch(origin + Vector3.UP * 1.1 + forward * 0.5, forward, attack.speed, attack.range,
				randf_range(attack.damage[0], attack.damage[1]), attack.knockback, player.id)
		return
	for enemy: Enemy in enemies.values():
		if _in_arc(origin, forward, enemy.global_position, float(attack.range) + 0.35, attack.arc):
			var direction := (enemy.global_position - origin).normalized()
			_damage_enemy(enemy, randf_range(attack.damage[0], attack.damage[1]),
					direction, attack.knockback, player.id)
			var v: Dictionary = _vitals[player.id]
			v.resource = minf(v.resource + attack.gain, 100.0)
			v.fury_hold = Data.FURY_HOLD


func _damage_enemy(enemy: Enemy, amount: float, direction: Vector3, knockback: float, attacker: int) -> void:
	Net.send_event("enemy_hit", [enemy.id, maxf(enemy.life - amount, 0.0), amount, direction, knockback, attacker])


## Damages a player unless they are dodging or already down.
func damage_player(id: int, amount: float) -> void:
	var player: Player = world.players[id]
	var v: Dictionary = _vitals[id]
	if v.downed or player.sim_dodging:
		return
	v.life = maxf(v.life - amount, 0.0)
	if v.life <= 0.0:
		v.downed = true
		v.revive = 0.0
		v.resource = 0.0
	Net.send_event("player_hit", [id, amount])
	_send_vitals(id)


func enemy_attacks(enemy: Enemy) -> void:
	Net.send_event("enemy_attack", [enemy.id, enemy.yaw()])


func enemy_melee(enemy: Enemy, reach: float, arc: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, enemy.yaw())
	for id: int in world.players:
		if _in_arc(enemy.global_position, forward, world.players[id].sim_position, reach + 0.3, arc):
			damage_player(id, Data.enemy_damage(enemy.kind, ng_level))


func enemy_shoots(enemy: Enemy, speed: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, enemy.yaw())
	_launch(enemy.global_position + Vector3.UP * 1.1 + forward * 0.5, forward, speed, 20.0,
			Data.enemy_damage(enemy.kind, ng_level), 0.0, 0)


func alert_group(source: Enemy, player_id: int) -> void:
	for enemy: Enemy in enemies.values():
		if enemy.global_position.distance_to(source.global_position) < 6.0:
			enemy.alert(player_id)


## Push that keeps enemies from standing inside each other or the players.
func separation(enemy: Enemy) -> Vector3:
	var push := Vector3.ZERO
	for other: Enemy in enemies.values():
		if other != enemy:
			push += _push_from(enemy.global_position, other.global_position, 0.95)
	for player: Player in world.players.values():
		push += _push_from(enemy.global_position, player.sim_position, 0.9)
	return push.limit_length(1.5)


func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	return _ray(from + Vector3.UP * 1.1, to + Vector3.UP * 1.1).is_empty()


## An owner of 0 means an enemy fired the projectile.
func _launch(pos: Vector3, direction: Vector3, speed: float, reach: float,
		damage: float, knockback: float, owner_id: int) -> void:
	var id := _next_id
	_next_id += 1
	_projectiles.append({
		"id": id, "pos": pos, "velocity": direction * speed, "left": reach / speed,
		"damage": damage, "knockback": knockback, "owner": owner_id,
	})
	Net.send_event("missile", [id, pos, direction * speed, reach / speed, owner_id == 0])


func _update_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var from: Vector3 = p.pos
		var to: Vector3 = from + p.velocity * delta
		p.pos = to
		p.left -= delta
		if _projectile_hits(p, from, to) or p.left <= 0.0:
			_projectiles.remove_at(i)
			Net.send_event("missile_end", [p.id])


func _projectile_hits(p: Dictionary, from: Vector3, to: Vector3) -> bool:
	if p.owner == 0:
		for id: int in world.players:
			var player: Player = world.players[id]
			if not player.downed and not player.sim_dodging and _touches(player.sim_position, from, to):
				damage_player(id, p.damage)
				return true
	else:
		for enemy: Enemy in enemies.values():
			if _touches(enemy.global_position, from, to):
				_damage_enemy(enemy, p.damage, p.velocity.normalized(), p.knockback, p.owner)
				return true
	return not _ray(from, to).is_empty()


func _touches(feet: Vector3, from: Vector3, to: Vector3) -> bool:
	var center := Vector3(feet.x, from.y, feet.z)
	return Geometry3D.get_closest_point_to_segment(center, from, to).distance_to(center) < 0.5


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, 1))


static func _in_arc(origin: Vector3, forward: Vector3, target: Vector3, reach: float, arc: float) -> bool:
	var offset := Vector3(target.x - origin.x, 0, target.z - origin.z)
	var distance := offset.length()
	if distance > reach:
		return false
	return distance < 0.7 or rad_to_deg(forward.angle_to(offset)) <= arc / 2.0


static func _push_from(me: Vector3, other: Vector3, radius: float) -> Vector3:
	var offset := Vector3(me.x - other.x, 0, me.z - other.z)
	var distance := offset.length()
	if distance >= radius:
		return Vector3.ZERO
	if distance < 0.01:
		return Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	return offset / distance * (1.0 - distance / radius) * 2.0


static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0


# --- Requests from players (host side, never trusted) --------------------------

func _on_request(id: int, request: String, args: Array) -> void:
	if not _vitals.has(id):
		return
	var v: Dictionary = _vitals[id]
	match request:
		"attack":
			if args.size() == 2 and args[0] is String and args[1] is float and is_finite(args[1]):
				_start_player_attack(id, v, args[0], args[1])
		"potion":
			if not v.downed and v.potion <= 0.0:
				v.potion = Data.POTION_COOLDOWN
				v.healing = Data.POTION_TIME
		"help":
			v.helping_until = _now() + 0.4
		"respawn":
			if v.downed:
				_stand_up(id, 1.0)
				Net.send_event("teleport", [id, World.spawn_point(Net.players[id].slot)])


func _start_player_attack(id: int, v: Dictionary, slot: String, yaw: float) -> void:
	if v.downed or slot not in ["primary", "secondary"]:
		return
	var attack: Dictionary = Data.HEROES[Net.players[id].hero][slot]
	# Small tolerance, because network jitter can bunch two valid requests.
	if _now() < v.ready_at - 0.08 or v.resource < attack.cost - 2.0:
		return
	v.ready_at = maxf(_now(), v.ready_at) + attack.cooldown
	v.resource = maxf(v.resource - attack.cost, 0.0)
	_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": attack.windup})
	Net.send_event("player_attack", [id, slot, yaw])


# --- Events (every machine) -----------------------------------------------------

func _on_event(event: String, args: Array) -> void:
	match event:
		"enemy_spawn": _show_spawn(args[0], args[1], args[2], args[3], args[4])
		"enemy_states": _show_states(args[0])
		"enemy_attack":
			if enemies.has(args[0]):
				enemies[args[0]].play_attack(args[1])
		"enemy_hit": _show_enemy_hit(args[0], args[1], args[2], args[3], args[4], args[5])
		"missile": _show_missile(args[0], args[1], args[2], args[3], args[4])
		"missile_end": _remove_missile(args[0])
		"player_attack":
			if world.players.has(args[0]) and args[0] != Net.my_id():
				world.players[args[0]].play_attack(args[1], args[2])
		"player_hit": _show_player_hit(args[0], args[1])
		"vitals":
			if world.players.has(args[0]):
				world.players[args[0]].set_vitals(args[1], args[2], args[3], args[4], args[5])
		"teleport":
			if world.players.has(args[0]):
				world.players[args[0]].teleport(args[1])


func _show_spawn(id: int, kind: String, pos: Vector3, life: float, max_life: float) -> void:
	if enemies.has(id):
		return
	var enemy := Enemy.new()
	enemy.combat = self
	enemy.setup(id, kind, pos, life, max_life)
	enemies[id] = enemy
	add_child(enemy)


func _show_states(values: PackedFloat32Array) -> void:
	if Net.is_host():
		return
	for i in range(0, values.size() - 4, 5):
		var enemy: Enemy = enemies.get(int(values[i]))
		if enemy:
			enemy.receive_state(Vector3(values[i + 1], values[i + 2], values[i + 3]), values[i + 4])


func _show_enemy_hit(id: int, life: float, amount: float, direction: Vector3, knockback: float, attacker: int) -> void:
	var enemy: Enemy = enemies.get(id)
	if enemy == null:
		return
	var chest := enemy.global_position + Vector3.UP * 1.2
	enemy.take_hit(life, direction, knockback, attacker)
	Fx.number(self, chest + Vector3.UP, amount, Color("ffe9b0"))
	Fx.blood(self, chest, direction, 14 if life > 0.0 else 40)
	if life <= 0.0:
		enemies.erase(id)
		Fx.blood_pool(self, enemy.global_position)
		enemy.die(direction)


func _show_player_hit(id: int, amount: float) -> void:
	var player: Player = world.players.get(id)
	if player == null:
		return
	player.show_hit()
	Fx.number(self, player.global_position + Vector3.UP * 2.2, amount, Color("ff5a4a"))
	Fx.blood(self, player.global_position + Vector3.UP * 1.2, Vector3.ZERO, 10)
	if player.is_local:
		world.camera.shake(0.25)


func _show_missile(id: int, pos: Vector3, velocity: Vector3, left: float, hostile: bool) -> void:
	_missiles[id] = {
		"node": Fx.missile(self, pos, velocity.normalized(), hostile),
		"velocity": velocity, "left": left + 0.5,
	}


func _remove_missile(id: int) -> void:
	if _missiles.has(id):
		_missiles[id].node.queue_free()
		_missiles.erase(id)


func _process(delta: float) -> void:
	for id: int in _missiles.keys():
		var missile: Dictionary = _missiles[id]
		missile.node.position += missile.velocity * delta
		missile.left -= delta
		if missile.left <= 0.0:
			_remove_missile(id)
