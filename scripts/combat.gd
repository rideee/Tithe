class_name Combat
extends Node3D
## Host-authoritative combat. The host decides every hit, enemy and health value
## and announces the results as events; all machines, including the host, only
## show what those events say.

const STATE_INTERVAL := 0.05
const VITALS_INTERVAL := 0.1
const ENEMIES_PER_PACKET := 40
## Enemy groups wake up when a hero comes this close: beyond the edge of the
## screen even with the camera zoomed out, so they are there before they are seen.
const WAKE_RANGE := 50.0
## Rolls of loot a mini-boss drops (enemies with "boss" in Data.ENEMIES).
const BOSS_LOOT := 4
## Chance for each hero that a legendary item a mini-boss wears falls from him,
## besides his ordinary loot.
const WORN_UNIQUE_CHANCE := 0.08
## Share of life the elder's sword gives back for each kill.
const ELDERS_HEAL := 0.08
## Hidden groups jump out when a hero comes this close, from this far around
## (behind trees when there are any).
const AMBUSH_RANGE := 14.0
const AMBUSH_RING := Vector2(11.0, 15.0)
## A shout of alarm wakes enemies this close to the one who saw a hero.
const ALARM_RANGE := 13.0
## Chance that a group called by the alarm also brings runners from out of sight.
const RUNNER_CHANCE := 0.5
const RUNNER_DISTANCE := 34.0
## The she-bear and her cubs chase heroes only this far from where they stand.
const CAVE_LEASH := 16.0
## The ring of the monk heals its wearer and allies around.
const AURA_RANGE := 10.0
const AURA_HEAL := 2.0
const AURA_HEAL_SHARE := 0.006
## How often the fire aura of an enemy burns the heroes near it.
const BURN_TICK := 0.5
## A waypoint or chest can be used from this far.
const USE_RANGE := 4.0
const PACK_CHECK := 0.5
const CLOUD_TICK := 0.5
const BLAST_RADIUS := 2.8
const LEGENDARY_COLOR := Color("ffa040")
## Where a hero's arrows start: the bow in the left fist while aiming
## (measured on the model, facing -Z).
const BOW_HOLD := Vector3(-0.18, 1.4, -0.6)

## Tests switch the enemy groups of the map off.
static var packs_enabled := true

var _arrow_frame := -1
var _burn_left := 0.0
var world: World
var enemies: Dictionary = {}
var ng_level := 0
## Testing tools switched on by the host; they only affect the host's hero.
var dev: Dictionary = {}
## Testing tools: extra levels of enemies and loot everywhere.
var bonus_level := 0

## Host only: player id -> health and timers.
var _vitals: Dictionary = {}
## Host only: blows waiting for their wind-up to finish.
var _pending: Array[Dictionary] = []
## Host only: flying projectiles.
var _projectiles: Array[Dictionary] = []
## Host only: poison clouds { pos, left, tick, damage, owner }
var _clouds: Array[Dictionary] = []
## Host only: delayed explosions { pos, damage, owner, left }
var _blasts: Array[Dictionary] = []
## Projectile id -> { node, velocity, left }
var _missiles: Dictionary = {}
var _next_id := 1
var _state_timer := 0.0
var _vitals_timer := 0.0
var _pack_timer := 0.0
## Enemies of woken groups that have not appeared yet: [kind, position, setup].
var _spawn_queue: Array[Array] = []
## Host only: packs that have already raised the alarm, chests opened by each player,
## players who got the ring of the cave this session.
var _alarmed: Dictionary = {}
var _opened: Dictionary = {}
var _cellar_chest_opened: Dictionary = {}
var _ring_given: Dictionary = {}
## Legendary items dropped by the testing tools, to spread them around.
var _dev_drops := 0
## The she-bear of the cave is dead: the chest in the cave is open.
var cave_chest_open := false


func _ready() -> void:
	Net.event_received.connect(_on_event)
	Net.request_received.connect(_on_request)
	# Load enemy models now instead of during the first fight.
	for kind: String in Data.ENEMIES:
		if Data.ENEMIES[kind].look.has("animal"):
			var beast := AnimalModel.new()
			add_child(beast)
			beast.build(Data.ENEMIES[kind].look)
			beast.queue_free()
			continue
		var model := CharacterModel.new()
		add_child(model)
		model.build(Data.ENEMIES[kind].look)
		model.warm_up()
		model.queue_free()
	# Compiles the shaders of trails and arrows now, not in the first fight.
	Fx.slash(self, Vector3(0, -40, 0), 0.0, 1.0, 90.0)
	Fx.missile(self, Vector3(0, -40, 0), Vector3.FORWARD, true).queue_free()
	Fx.fire(self, Vector3(0, -40, 0), 1.0)
	Fx.burst(self, Vector3(0, -40, 0), Color.WHITE, 1.0)


# --- Called by World --------------------------------------------------------

func add_player(id: int) -> void:
	if not Net.is_host():
		return
	var totals: Dictionary = world.players[id].totals
	_vitals[id] = {
		"totals": totals, "dressed": false, "life": totals.max_life, "resource": 100.0 if Net.players[id].hero == "rogue" else 0.0,
		"downed": false, "ready_at": 0.0, "hit_at": -10.0, "fury_hold": 0.0, "potion": 0.0, "tonic": 0.0,
		"healing": 0.0, "build": Progress.new_build(), "skill_ready": {}, "buff_left": 0.0, "buff": 0.0, "was_dodging": false,
		"blocking": false,
	}
	if id != Net.my_id():
		Net.send_event_to(id, "bonus_level", [bonus_level])
		for enemy: Enemy in enemies.values():
			Net.send_event_to(id, "enemy_spawn",
					[enemy.id, enemy.kind, enemy.global_position, enemy.life, enemy.max_life, enemy.level])
		for other: int in world.players:
			if other != id:
				Net.send_event_to(id, "gear", [other, world.players[other].equipment, world.players[other].hide_helmet, world.players[other].build])


## Level of a new enemy at a place: any level of its area, at random.
func place_level(pos: Vector3) -> int:
	var levels := world.map.levels_at(pos)
	return randi_range(levels.x, levels.y) + bonus_level


## Level of chests and armor checks at a place, NG+ included: the middle of
## the area's levels.
func area_level(pos: Vector3) -> int:
	var levels := world.map.levels_at(pos)
	return ceili((levels.x + levels.y) / 2.0) + bonus_level + ng_level * 15


func was_hit_recently(id: int) -> bool:
	return _now() - _vitals[id].hit_at < 1.0


func totals_of(id: int) -> Dictionary:
	return _vitals[id].totals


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
	_update_clouds(delta)
	_update_blasts(delta)
	_update_packs(delta)
	_burn_by_auras(delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state_timer = STATE_INTERVAL
		_send_enemy_states()


func _update_vitals(delta: float) -> void:
	for id: int in _vitals:
		var v: Dictionary = _vitals[id]
		var hero: Dictionary = Data.HEROES[Net.players[id].hero]
		v.potion = maxf(v.potion - delta, 0.0)
		v.tonic = maxf(v.tonic - delta, 0.0)
		v.buff_left = maxf(v.buff_left - delta, 0.0)
		if id == 1 and dev.get("resource", false):
			v.resource = v.totals.max_resource
		var dodged: bool = world.players[id].sim_dodging
		if dodged and not v.was_dodging and not v.downed and v.totals.powers.has("gravediggers_boots"):
			var harm := Items.attack_damage({"weapon": "weapon", "power": 1.5}, v.totals)
			_blasts.append({"pos": world.players[id].sim_position, "damage": randf_range(harm[0], harm[1]), "owner": id, "left": 0.12})
		v.was_dodging = dodged
		if v.downed:
			continue
		if v.healing > 0.0:
			v.healing -= delta
			v.life += v.totals.max_life * Data.POTION_HEAL * (1.0 + v.totals.potion / 100.0) / Data.POTION_TIME * delta
		v.life = minf(v.life + v.totals.life_regen * delta, v.totals.max_life)
		if hero.resource == "focus":
			v.resource = minf(v.resource + Data.FOCUS_REGEN * v.totals.resource_factor * delta, v.totals.max_resource)
		else:
			v.fury_hold -= delta
			if v.fury_hold <= 0.0:
				v.resource = maxf(v.resource - Data.FURY_DECAY / v.totals.resource_factor * delta, 0.0)
		v.resource = minf(v.resource + v.totals.resource_regen * delta, v.totals.max_resource)
	_update_aura(delta)
	_vitals_timer -= delta
	if _vitals_timer <= 0.0:
		_vitals_timer = VITALS_INTERVAL
		for id: int in _vitals:
			_send_vitals(id)


## The ring of the monk: its wearer and every ally near heal a little all the time.
func _update_aura(delta: float) -> void:
	for id: int in _vitals:
		if _vitals[id].downed or not _vitals[id].totals.powers.has("monks_ring"):
			continue
		var center: Vector3 = world.players[id].sim_position
		for other: int in _vitals:
			var v: Dictionary = _vitals[other]
			if not v.downed and world.players[other].sim_position.distance_to(center) < AURA_RANGE:
				v.life = minf(v.life + (AURA_HEAL + v.totals.max_life * AURA_HEAL_SHARE) * delta, v.totals.max_life)


func _stand_up(id: int, life_part: float) -> void:
	var v: Dictionary = _vitals[id]
	v.downed = false
	v.healing = 0.0
	v.life = v.totals.max_life * life_part
	_send_vitals(id)


func _send_vitals(id: int) -> void:
	var v: Dictionary = _vitals[id]
	Net.send_event("vitals", [id, v.life, v.resource, v.downed, v.potion, v.tonic], false)


func _send_enemy_states() -> void:
	var values := PackedFloat32Array()
	for enemy: Enemy in enemies.values():
		# A sleeping enemy stands still; clients keep its last place.
		if enemy.asleep:
			continue
		values.append_array([enemy.id, enemy.global_position.x, enemy.global_position.y,
				enemy.global_position.z, enemy.yaw()])
		if values.size() >= ENEMIES_PER_PACKET * 5:
			Net.send_event("enemy_states", [values], false)
			values = PackedFloat32Array()
	if not values.is_empty():
		Net.send_event("enemy_states", [values], false)


## Groups placed on the map stand there from the start, but are only made when
## a hero comes near, so a large forest costs nothing until it is explored.
func _update_packs(delta: float) -> void:
	# One per step: building a character takes several milliseconds.
	if not _spawn_queue.is_empty():
		var next: Array = _spawn_queue.pop_front()
		var enemy: Enemy = enemies.get(spawn_enemy(next[0], next[1]))
		if enemy:
			enemy.prepare(next[2])
			if next[2].get("shout", false):
				_alarmed[enemy.pack] = true
				say(enemy, "shout.ambush", next[2].get("target", -1))
		return
	_pack_timer -= delta
	if not packs_enabled or _pack_timer > 0.0:
		return
	_pack_timer = PACK_CHECK
	for index in world.map.packs.size():
		var pack: Dictionary = world.map.packs[index]
		var style: String = pack.get("style", "group")
		var reach := AMBUSH_RANGE if style == "ambush" else WAKE_RANGE
		var near: Player = null
		for player: Player in world.players.values():
			if not player.downed and player.sim_position.distance_to(pack.pos) < reach:
				near = player
		if pack.spawned or near == null:
			continue
		pack.spawned = true
		var count: int = pack.size + (0 if style in ["pair", "cave", "bulls", "collector"] else Net.players.size() - 1)
		var kinds := ForestMap.pack_kinds(pack, count)
		for i in count:
			var setup := {"pack": index, "turn": float(pack.get("turn", 0.0)) + randf_range(-1.0, 1.0)}
			var spot: Vector3 = pack.pos + Vector3(randf_range(-3.0, 3.0), 0.1, randf_range(-3.0, 3.0))
			match style:
				"pair":
					# Two of them stand face to face and talk.
					var side := Vector3(0.9, 0, 0).rotated(Vector3.UP, pack.turn) * (1.0 if i == 0 else -1.0)
					spot = pack.pos + side + Vector3.UP * 0.1
					setup.turn = atan2(side.x, side.z)
					setup.chatty = true
				"ambush":
					spot = _hidden_spot(near.sim_position, i, count)
					setup.target = near.id
					setup.shout = i == 0
				"cave":
					spot = pack.pos + (Vector3.ZERO if i == 0 else Vector3(2.2, 0, 0).rotated(Vector3.UP, i * 2.4)) + Vector3.UP * 0.1
					setup.turn = PI * 0.75
					# The she-bear and her cubs stay by their cave.
					setup.leash = CAVE_LEASH
			_spawn_queue.append([kinds[i], spot, setup])


## A place around a hero to jump out from, behind trees if possible.
func _hidden_spot(around: Vector3, index: int, count: int) -> Vector3:
	var best := around + Vector3(AMBUSH_RING.x, 0.1, 0)
	for attempt in 8:
		var angle := TAU * (index + attempt * 0.37) / count
		var spot := around + Vector3(randf_range(AMBUSH_RING.x, AMBUSH_RING.y), 0, 0).rotated(Vector3.UP, angle)
		if not wall_between(around, spot) and world.map.bounds().has_point(Vector2(spot.x, spot.z)) and not World.in_camp(spot):
			best = spot
			if not has_line_of_sight(around, spot):
				break
	return Vector3(best.x, 0.1, best.z)


## An enemy saw a hero: it shouts, wakes everyone near and maybe calls runners
## from beyond the edge of the screen.
func raise_alarm(source: Enemy, player_id: int) -> void:
	# A boss calls nobody: he fights alone.
	for enemy: Enemy in ([] if source.is_boss() else enemies.values()):
		if enemy.global_position.distance_to(source.global_position) < ALARM_RANGE:
			enemy.alert(player_id)
	var pack := source.pack
	if pack < 0 or _alarmed.has(pack):
		return
	_alarmed[pack] = true
	var style: String = world.map.packs[pack].get("style", "group")
	if not source.is_beast():
		say(source, Data.ENEMIES[source.kind].get("shout", "shout.ambush" if style == "ambush" else "shout.alarm"), player_id)
	var player: Player = world.players.get(player_id)
	if player == null or world.map.packs[pack].get("cellar", false) or style not in ["group", "pair"] or world.map.depth.get(world.map.packs[pack].cell, 0) == 0 or randf() >= RUNNER_CHANCE:
		return
	var spot := _out_of_sight(player.sim_position)
	if spot.is_finite():
		for i in 2:
			var pool: Array = ForestMap.FIELD_PACK_KINDS if world.map.packs[pack].get("fields", false) else ForestMap.PACK_KINDS
			_spawn_queue.append([pool.pick_random(), spot + Vector3(i * 1.2, 0.1, 0), {"pack": -1, "target": player_id}])


## A place far enough to be off the screen, in the forest and not behind a wall.
func _out_of_sight(around: Vector3) -> Vector3:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, GameCamera.YAW)
	for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI]:
		var spot := around + forward.rotated(Vector3.UP, angle) * RUNNER_DISTANCE
		var cell := ForestMap.cell_at(spot)
		if world.map.has_cell(cell) and ForestMap.cell_rect(cell).grow(-3.0).has_point(Vector2(spot.x, spot.z)) \
				and not wall_between(around, spot) and not World.in_camp(spot):
			return spot
	return Vector3.INF


## A line said aloud above an enemy; `key` names a group of texts key_1, key_2...
## About a heroine (`about` is her player id) it takes key_f_1, key_f_2... if
## there are any, so that she is not called "him".
func say(enemy: Enemy, key: String, about := -1) -> void:
	if Net.players.has(about) and Data.HEROES[Net.players[about].get("hero", "warrior")].look.female and Lang.has(key + "_f_1"):
		key += "_f"
	var count := 1
	while Lang.has("%s_%d" % [key, count + 1]):
		count += 1
	Net.send_event("say", [enemy.id, "%s_%d" % [key, randi_range(1, count)]])


func spawn_enemy(kind: String, pos: Vector3) -> int:
	var id := _next_id
	_next_id += 1
	var level := place_level(pos)
	var life: float = Data.enemy_life(kind, Net.players.size(), ng_level, level) * DevTools.part("enemy_life")
	Net.send_event("enemy_spawn", [id, kind, pos, life, life, level])
	return id


func _resolve_player_attack(blow: Dictionary) -> void:
	var player: Player = world.players.get(blow.player)
	if player == null or player.downed:
		return
	var attack: Dictionary = blow.attack
	var v: Dictionary = _vitals[player.id]
	var damage := Items.attack_damage(attack, v.totals)
	if damage.is_empty():
		return
	# A lunge is measured from where it began.
	var origin: Vector3 = blow.get("origin", player.sim_position)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, blow.yaw)
	if attack.type == "thrust":
		for enemy in _enemies_in_line(origin, forward, attack.range, attack.width, attack.max_hits):
			_player_hits(enemy, randf_range(damage[0], damage[1]), forward, attack.knockback, player.id)
			v.resource = minf(v.resource + attack.gain, v.totals.max_resource)
		# Legendary daggers throw more blades ahead.
		for i: int in attack.get("blades", 0):
			var way := forward.rotated(Vector3.UP, deg_to_rad((i - (attack.blades - 1) / 2.0) * 13.0))
			_launch(origin + Vector3.UP * 1.1 + way * 0.8, way, 20.0, 8.0, randf_range(damage[0], damage[1]) * 0.5, 0.0, player.id)
		return
	if attack.type == "arrow":
		# A volley fans out from the bow, which points where the hero aims.
		_launch(origin + BOW_HOLD.rotated(Vector3.UP, blow.get("bow_yaw", blow.yaw)), forward, attack.speed, attack.range,
				randf_range(damage[0], damage[1]), attack.knockback, player.id, attack.get("pierce", false), -BOW_HOLD.z)
		return
	if blow.get("shock", false):
		Net.send_event("blast", [origin, attack.range])
	if attack.has("wave"):
		# Those close enough for the blade itself are not hit twice.
		for enemy in _enemies_in_line(origin, forward, attack.wave, 0.8, 99):
			if not _in_arc(origin, forward, enemy.global_position, float(attack.range) + 0.35, attack.arc):
				_player_hits(enemy, randf_range(damage[0], damage[1]), forward, attack.knockback, player.id)
	for enemy: Enemy in enemies.values():
		if _in_arc(origin, forward, enemy.global_position, float(attack.range) + 0.35, attack.arc):
			var direction := (enemy.global_position - origin).normalized()
			_player_hits(enemy, randf_range(damage[0], damage[1]), direction, attack.knockback, player.id)
			v.resource = minf(v.resource + attack.gain, v.totals.max_resource)
			v.fury_hold = Data.FURY_HOLD


## The nearest enemies on a narrow line, not behind trees or rocks.
func _enemies_in_line(origin: Vector3, forward: Vector3, reach: float, width: float, limit: int) -> Array[Enemy]:
	var wall := _ray(origin + Vector3.UP * 1.1, origin + Vector3.UP * 1.1 + forward * reach)
	if not wall.is_empty():
		reach = minf(reach, origin.distance_to(Vector3(wall.position.x, origin.y, wall.position.z)))
	var found: Array[Enemy] = []
	for enemy: Enemy in enemies.values():
		var offset := Vector3(enemy.global_position.x - origin.x, 0, enemy.global_position.z - origin.z)
		var along := offset.dot(forward)
		if along > -0.2 and along < reach + 0.35 and (offset - forward * along).length() < width + 0.35:
			found.append(enemy)
	found.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	return found.slice(0, limit)


## A hero's blow or arrow: may be critical and may heal.
func _player_hits(enemy: Enemy, amount: float, direction: Vector3, knockback: float, attacker: int) -> void:
	var critical := false
	if _vitals.has(attacker):
		var v: Dictionary = _vitals[attacker]
		if v.buff_left > 0.0:
			amount *= 1.0 + v.buff / 100.0
		critical = randf() * 100.0 < Data.BASE_CRIT + v.totals.crit
		if critical:
			amount *= 1.0 + (Data.BASE_CRIT_DAMAGE + v.totals.crit_damage) / 100.0
		if not v.downed:
			var leeched: float = minf(amount, enemy.life) * v.totals.life_leech / 100.0
			v.life = minf(v.life + v.totals.life_on_hit + leeched, v.totals.max_life)
			v.resource = minf(v.resource + v.totals.resource_on_hit, v.totals.max_resource)
	_damage_enemy(enemy, amount, direction, knockback, attacker, critical)


## Legendary items a mini-boss wears: each hero may find them on his body.
func _drop_worn(enemy: Enemy, pos: Vector3) -> void:
	for unique: String in Data.ENEMIES[enemy.kind].get("wears", []):
		for id: int in Net.players:
			if randf() < WORN_UNIQUE_CHANCE * DevTools.part("drop_items") / Loot.ITEM_CHANCE:
				var item := Items.create_unique(unique, enemy.level + ng_level * 15)
				item.known = false
				world.loot.place(item, pos + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)), id)


func _damage_enemy(enemy: Enemy, amount: float, direction: Vector3, knockback: float, attacker: int, critical := false) -> void:
	var pos := enemy.global_position
	var left := maxf(enemy.life - amount, 0.0)
	Net.send_event("enemy_hit", [enemy.id, left, amount, direction, knockback, attacker, critical])
	if left <= 0.0:
		# The tax collector carries what he took: several rolls of loot.
		var boss: bool = Data.ENEMIES[enemy.kind].get("boss", false)
		for roll in (BOSS_LOOT if boss else 1):
			world.loot.drop_from_enemy(pos, enemy.level + ng_level * 15)
		if boss:
			_drop_worn(enemy, pos)
			Net.send_event("boss_down", [enemy.kind, pos])
		if enemy.kind == "bear" and world.map.cave_spot.is_finite() and pos.distance_to(world.map.cave_spot) < World.BEAR_REACH:
			cave_chest_open = true
			Net.send_event("cave_chest", [])
		if _vitals.has(attacker) and _vitals[attacker].totals.powers.has("elders_sword") and not _vitals[attacker].downed:
			var keeper: Dictionary = _vitals[attacker]
			keeper.life = minf(keeper.life + keeper.totals.max_life * ELDERS_HEAL, keeper.totals.max_life)
		if _vitals.has(attacker) and _vitals[attacker].totals.powers.has("broken_vow"):
			_blasts.append({"pos": pos, "damage": enemy.max_life * 0.4, "owner": attacker, "left": 0.18})
		var xp := Data.enemy_xp(enemy.kind, Net.players.size(), enemy.level + ng_level * 15)
		for id: int in _vitals:
			Net.send_event_private(id, "xp", [xp])


## Explosions of legendary items. One death may set off the next.
func _update_blasts(delta: float) -> void:
	for blast: Dictionary in _blasts.duplicate():
		blast.left -= delta
		if blast.left > 0.0:
			continue
		_blasts.erase(blast)
		Net.send_event("blast", [blast.pos, BLAST_RADIUS])
		for enemy: Enemy in enemies.values():
			var offset := Vector3(enemy.global_position.x - blast.pos.x, 0, enemy.global_position.z - blast.pos.z)
			if offset.length() < BLAST_RADIUS + 0.3:
				_damage_enemy(enemy, blast.damage, offset.normalized(), 4.0, blast.owner)


## Damages a player unless they are dodging or already down. A raised shield
## stops a blow that comes from the front (`from` is where it came from).
## A burn (`burn`) comes from a fire aura: no shield stops it and it shows lighter.
func damage_player(id: int, amount: float, from := Vector3.INF, burn := false) -> void:
	var player: Player = world.players[id]
	var v: Dictionary = _vitals[id]
	if v.downed or player.sim_dodging or (id == 1 and dev.get("god", false)):
		return
	v.hit_at = _now()
	amount *= Items.damage_taken(v.totals.armor, area_level(player.sim_position))
	if not burn and v.blocking and (not from.is_finite() or _in_arc(player.sim_position, player.facing(), from, 999.0, Data.BLOCK_ARC)):
		amount *= 1.0 - Data.BLOCK_SHIELD
		v.resource = minf(v.resource + Data.BLOCK_FURY, v.totals.max_resource)
		v.fury_hold = Data.FURY_HOLD
		Net.send_event("blocked", [id])
		if amount <= 0.0:
			_send_vitals(id)
			return
	v.life = maxf(v.life - amount, 0.0)
	if v.life <= 0.0:
		v.downed = true
		v.resource = 0.0
		Net.send_event_private(id, "lose_gold", [])
	Net.send_event("player_hit", [id, amount, burn])
	_send_vitals(id)


func enemy_attacks(enemy: Enemy) -> void:
	Net.send_event("enemy_attack", [enemy.id, enemy.yaw()])


## A boss starts his whirlwind (Data "spin"); every machine shows him spinning.
func enemy_whirls(enemy: Enemy, time: float) -> void:
	Net.send_event("enemy_spin", [enemy.id, time])
	var spin: Dictionary = Data.ENEMIES[enemy.kind].spin
	if spin.has("shout") and randf() < 0.5:
		say(enemy, spin.shout, enemy.target_id())


## One turn of the whirlwind: hits every hero within its reach.
func enemy_whirl_hit(enemy: Enemy) -> void:
	var spin: Dictionary = Data.ENEMIES[enemy.kind].spin
	var harm := Data.enemy_damage(enemy.kind, ng_level, enemy.level) * DevTools.part("enemy_damage") * float(spin.share)
	for id: int in world.players:
		if Enemy._flat(world.players[id].sim_position - enemy.global_position).length() < float(spin.reach):
			damage_player(id, harm, enemy.global_position)


## Fire auras of enemies (Data "aura") burn the heroes near them a little.
func _burn_by_auras(delta: float) -> void:
	_burn_left -= delta
	if _burn_left > 0.0:
		return
	_burn_left = BURN_TICK
	for enemy: Enemy in enemies.values():
		var aura: Dictionary = Data.ENEMIES[enemy.kind].get("aura", {})
		if aura.is_empty() or enemy.asleep or enemy.life <= 0.0:
			continue
		var harm := Data.enemy_damage(enemy.kind, ng_level, enemy.level) * DevTools.part("enemy_damage") * float(aura.share) * BURN_TICK
		for id: int in world.players:
			if Enemy._flat(world.players[id].sim_position - enemy.global_position).length() < float(aura.radius):
				damage_player(id, harm, Vector3.INF, true)


func enemy_melee(enemy: Enemy, reach: float, arc: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, enemy.yaw())
	for id: int in world.players:
		if _in_arc(enemy.global_position, forward, world.players[id].sim_position, reach + 0.3, arc):
			damage_player(id, Data.enemy_damage(enemy.kind, ng_level, enemy.level) * DevTools.part("enemy_damage"), enemy.global_position)


func enemy_shoots(enemy: Enemy, speed: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, enemy.yaw())
	_launch(enemy.global_position + Vector3.UP * 1.1 + forward * 0.5, forward, speed, 20.0,
			Data.enemy_damage(enemy.kind, ng_level, enemy.level), 0.0, 0)


## Push that keeps enemies from standing inside each other or the players.
func separation(enemy: Enemy) -> Vector3:
	var push := Vector3.ZERO
	for other: Enemy in enemies.values():
		if other != enemy and not other.asleep:
			push += _push_from(enemy.global_position, other.global_position, 0.95)
	for player: Player in world.players.values():
		push += _push_from(enemy.global_position, player.sim_position, 0.9)
	return push.limit_length(1.5)


## True when a wall of the forest (not a single tree) stands between two places.
func wall_between(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.1, to + Vector3.UP * 1.1, Scenery.WALL_LAYER)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	return _ray(from + Vector3.UP * 1.1, to + Vector3.UP * 1.1).is_empty()


## An owner of 0 means an enemy fired the projectile. `behind` is how far the
## shooter's body stands behind the start: its first step reaches back there,
## so an enemy pressed against the shooter is still hit.
func _launch(pos: Vector3, direction: Vector3, speed: float, reach: float,
		damage: float, knockback: float, owner_id: int, pierce := false, behind := 0.0) -> void:
	var id := _next_id
	_next_id += 1
	_projectiles.append({
		"id": id, "pos": pos, "velocity": direction * speed, "left": reach / speed,
		"damage": damage, "knockback": knockback, "owner": owner_id,
		"pierce": pierce, "hit": {}, "behind": behind,
	})
	Net.send_event("missile", [id, pos, direction * speed, reach / speed, owner_id == 0])


func _update_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var from: Vector3 = p.pos
		var to: Vector3 = from + p.velocity * delta
		if p.behind > 0.0:
			from -= p.velocity.normalized() * p.behind
			p.behind = 0.0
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
				damage_player(id, p.damage * DevTools.part("enemy_damage"), from)
				return true
	else:
		for enemy: Enemy in enemies.values():
			if not p.hit.has(enemy.id) and _touches(enemy.global_position, from, to):
				p.hit[enemy.id] = true
				_player_hits(enemy, p.damage, p.velocity.normalized(), p.knockback, p.owner)
				if not p.pierce:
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
		"block":
			if args.size() == 1 and args[0] is bool and v.blocking != args[0]:
				v.blocking = args[0] and not v.downed and Items.attack(Net.players[id].hero, "secondary", v.totals).type == "block" \
						and Items.has_shield(world.players[id].equipment)
				Net.send_event("block", [id, v.blocking])
		"potion":
			if not v.downed and v.potion <= 0.0:
				v.potion = Data.POTION_COOLDOWN
				v.healing = Data.POTION_TIME
		"gear":
			if args.size() == 3:
				var hero: String = Net.players[id].hero
				_change_gear(id, v, Items.sanitize_equipment(args[0], hero), args[1] is bool and args[1], Progress.sanitize(args[2], hero))
		"skill":
			if args.size() == 3 and args[0] is String and args[1] is float and is_finite(args[1]) and args[2] is Vector3 and args[2].is_finite():
				_use_skill(id, v, args[0], args[1], args[2])
		"tonic":
			if not v.downed and v.tonic <= 0.0:
				v.tonic = Data.POTION_COOLDOWN
				v.resource = minf(v.resource + v.totals.max_resource * Data.TONIC_POWER, v.totals.max_resource)
				v.fury_hold = Data.FURY_HOLD
		"dev":
			if id == 1 and args.size() == 1 and args[0] is String:
				_use_dev_tool(args[0])
			elif id == 1 and args.size() == 2 and args[0] == "legendary" and args[1] is String and Items.UNIQUES.has(args[1]):
				_drop_legendary(args[1])
		"dev_teleport":
			if id == 1 and args.size() == 1 and args[0] is String:
				_dev_teleport(args[0])
		"waypoint":
			var here: Vector3 = world.players[id].sim_position
			if args.size() == 1 and args[0] is int and args[0] >= 0 and args[0] < world.waypoints.size() and not v.downed \
					and world.waypoints.any(func(point: Dictionary) -> bool: return point.pos.distance_to(here) < USE_RANGE):
				Net.send_event("teleport", [id, world.waypoints[args[0]].pos + Vector3(1.6, 0.1, 1.6)])
		"chest":
			if args.size() == 1 and args[0] is int and args[0] >= 0 and args[0] < world.map.pois.size() and not v.downed:
				_open_chest(id, args[0])
		"cave_ring":
			_give_ring(id)
		"cellar":
			if args.size() == 1 and args[0] is bool and not v.downed:
				var entering: bool = args[0]
				var from: Vector3 = world.map.cellar.outside if entering else world.map.cellar.entrance - Vector3(0, 0.1, 2.0)
				if world.players[id].sim_position.distance_to(from) <= USE_RANGE:
					Net.send_event("teleport", [id, world.map.cellar.entrance if entering else world.map.cellar.exit])
		"cellar_chest":
			if not v.downed:
				_open_cellar_chest(id)
		"ledger":
			if not v.downed and world.players[id].sim_position.distance_to(world.map.cellar.ledger) <= USE_RANGE:
				Net.send_event_private(id, "ledger_read", [])
		"respawn":
			if v.downed:
				_stand_up(id, 1.0)
				Net.send_event("teleport", [id, World.spawn_point(Net.players[id].slot)])


func _open_chest(id: int, index: int) -> void:
	var poi: Dictionary = world.map.pois[index]
	var opened: Array = _opened.get(index, [])
	if poi.kind != "chest" or id in opened or world.players[id].sim_position.distance_to(poi.pos) > USE_RANGE:
		return
	opened.append(id)
	_opened[index] = opened
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var level := area_level(poi.pos) + 1
	for i in rng.randi_range(2, 3):
		world.loot.place(world.loot.roll_for(id, level, rng), poi.pos + Vector3(1.4, 0, 0).rotated(Vector3.UP, PI * 0.25 + i * 0.9), id)
	Net.send_event_private(id, "chest_opened", [index])


## One useful reward for every hero, independently of who opens the chest first.
func _open_cellar_chest(id: int) -> void:
	var spot := world.map.cellar.reward
	if _cellar_chest_opened.has(id) or world.players[id].sim_position.distance_to(spot) > USE_RANGE:
		return
	_cellar_chest_opened[id] = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var level := area_level(spot) + 1
	for i in 3:
		world.loot.place(world.loot.roll_for(id, level, rng), spot + Vector3(1.5, 0, 0).rotated(Vector3.UP, PI * 0.25 + i * 0.9), id)
	Net.send_event_private(id, "gold", [rng.randi_range(40, 80) * level, spot])
	Net.send_event_private(id, "cellar_chest_opened", [])


## The ring lies in the chest of the cave, which opens when the she-bear
## guarding it dies. Each hero near the cave then finds a ring and a few
## other things in front of the chest (only once in a session).
func _give_ring(id: int) -> void:
	var spot: Vector3 = world.map.cave_spot
	if not cave_chest_open or _ring_given.has(id) or not spot.is_finite() \
			or world.players[id].sim_position.distance_to(spot) > World.BEAR_REACH:
		return
	_ring_given[id] = true
	# Heroes who were not there when she fell see the chest open too.
	Net.send_event_private(id, "cave_chest", [])
	var front := spot + Scenery.CAVE_CHEST + Scenery.CAVE_OPENING * 1.6
	var level := area_level(spot)
	world.loot.place(Items.create_unique("monks_ring", level), front, id)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in rng.randi_range(2, 3):
		world.loot.place(world.loot.roll_for(id, level + 1, rng), front + Vector3(1.3, 0, 0).rotated(Vector3.UP, PI * 0.6 + i * 1.1), id)


## Fixed destinations only: no arbitrary coordinates travel over the network.
func _dev_teleport(destination: String) -> void:
	var map := world.map
	var target := Vector3.INF
	match destination:
		"camp": target = World.spawn_point(0)
		"gate": target = ForestMap.GATE + Vector3(0, 0.1, 2.5)
		"end": target = ForestMap.center(map.path.back()) + Vector3(0, 0.1, 0)
		"fields": target = ForestMap.center(map.field_entry) + Vector3(0, 0.1, 0)
		"barn": target = map.cellar.exit
		"cellar": target = map.cellar.entrance
		"ledger": target = map.cellar.ledger + Vector3(0, 0.05, 1.4)
	if target.is_finite():
		Net.send_event("teleport", [1, target])


## Testing tools; the request is accepted from the host's own machine only.
func _use_dev_tool(tool: String) -> void:
	var here: Vector3 = world.players[1].sim_position
	match tool:
		"god", "resource", "cooldown": dev[tool] = not dev.get(tool, false)
		"spawn":
			for i in 5:
				spawn_enemy(["thug", "thug", "knifer", "knifer", "crossbowman"][i], here + Vector3(0, 0.1, 6).rotated(Vector3.UP, i * 0.35 + randf()))
		"kill":
			for enemy: Enemy in enemies.values():
				_damage_enemy(enemy, enemy.life + 1.0, Vector3.ZERO, 0.0, 1)
		"stronger":
			bonus_level += 5
			Net.send_event("bonus_level", [bonus_level])
		"items":
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for i in 10:
				world.loot.place(Items.roll(area_level(here), rng), here + Vector3(0, 0, 1.6).rotated(Vector3.UP, i * TAU / 10.0), 1)



## Testing tools: one chosen legendary item, dropped next to the host's hero
## (each next drop a little further round, so they do not pile up).
func _drop_legendary(unique: String) -> void:
	var here: Vector3 = world.players[1].sim_position
	_dev_drops += 1
	world.loot.place(Items.create_unique(unique, area_level(here)), here + Vector3(0, 0, 1.8).rotated(Vector3.UP, _dev_drops * 0.9), 1)


func _change_gear(id: int, v: Dictionary, equipment: Dictionary, hide_helmet: bool, build: Dictionary) -> void:
	v.totals = Items.totals(Net.players[id].hero, equipment, build)
	if v.dressed and build.level > v.build.level:
		v.life = v.totals.max_life
		Net.send_event("level_up", [id, build.level])
	v.build = build
	# The first outfit comes right after joining, so the hero starts healthy.
	v.life = minf(v.life, v.totals.max_life) if v.dressed else v.totals.max_life
	v.resource = minf(v.resource, v.totals.max_resource)
	v.dressed = true
	Net.send_event("gear", [id, equipment, hide_helmet, build])


func _start_player_attack(id: int, v: Dictionary, slot: String, yaw: float) -> void:
	if v.downed or slot not in ["primary", "secondary"]:
		return
	var attack := Items.attack(Net.players[id].hero, slot, v.totals)
	if attack.type == "block" or Items.attack_damage(attack, v.totals).is_empty():
		return
	# Small tolerance, because network jitter can bunch two valid requests.
	if _now() < v.ready_at - 0.08 or v.resource < attack.cost - 2.0:
		return
	var pace: float = 1.0 + v.totals.attack_speed / 100.0
	v.ready_at = maxf(_now(), v.ready_at) + attack.cooldown / pace
	v.resource = maxf(v.resource - attack.cost, 0.0)
	_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": attack.windup / pace})
	Net.send_event("player_attack", [id, slot, yaw])


func _use_skill(id: int, v: Dictionary, skill_id: String, yaw: float, target: Vector3) -> void:
	var rank: int = v.build.skills.get(skill_id, 0)
	if v.downed or rank < 1:
		return
	var skill := Progress.shape(skill_id, v.totals)
	var attack := {} if skill.kind == "buff" else Progress.as_attack(skill_id, rank, v.totals)
	if not attack.is_empty() and Items.attack_damage(attack, v.totals).is_empty():
		return
	var ready: bool = _now() >= v.skill_ready.get(skill_id, 0.0) - 0.08 or (id == 1 and dev.get("cooldown", false))
	if not ready or v.resource < skill.cost - 2.0:
		return
	v.skill_ready[skill_id] = _now() + skill.cooldown
	v.resource = maxf(v.resource - skill.cost, 0.0)
	if skill.get("gain", 0.0) > 0.0:
		v.resource = minf(v.resource + skill.gain, v.totals.max_resource)
		v.fury_hold = Data.FURY_HOLD
	var from := world.players[id].sim_position as Vector3
	var offset := Vector3(target.x - from.x, 0, target.z - from.z).limit_length(Progress.reach(skill_id, rank))
	target = Vector3(from.x, 0, from.z) + offset
	match skill.kind:
		"spin":
			for i: int in skill.hits:
				_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": 0.08 + i * 0.18})
		"leap":
			_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": skill.time})
			for i: int in skill.get("shocks", 0):
				_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": skill.time + 0.4 * (i + 1), "shock": true})
		"lunge":
			_pending.append({"player": id, "attack": attack, "yaw": yaw, "left": skill.time * 0.6, "origin": from})
		"arrows":
			var count := Progress.arrow_count(rank)
			for i in count:
				_pending.append({"player": id, "attack": attack, "yaw": yaw + deg_to_rad(Progress.arrow_step(rank, offset.length())) * (i - (count - 1) / 2.0),
						"bow_yaw": yaw, "left": 0.0})
		"cloud":
			var damage := Items.attack_damage(attack, v.totals)
			_clouds.append({"pos": target, "left": skill.time, "tick": 0.3, "radius": skill.radius, "damage": damage, "owner": id})
		"buff":
			for other: int in _vitals:
				if world.players[other].sim_position.distance_to(from) < skill.radius and not _vitals[other].downed:
					_vitals[other].buff = Progress.buff_power(rank)
					_vitals[other].buff_left = skill.time
					if v.totals.powers.has("martyrs_shield"):
						_vitals[other].life = minf(_vitals[other].life + _vitals[other].totals.max_life * 0.3, _vitals[other].totals.max_life)
					Net.send_event("buff", [other, skill.time, Progress.buff_power(rank)])
	Net.send_event("player_skill", [id, skill_id, yaw, target])


## Clouds do not add up: every enemy suffers only from the strongest one per tick.
func _update_clouds(delta: float) -> void:
	var suffering := {}
	for i in range(_clouds.size() - 1, -1, -1):
		var cloud := _clouds[i]
		cloud.left -= delta
		cloud.tick -= delta
		if cloud.tick <= 0.0:
			cloud.tick += CLOUD_TICK
			for enemy: Enemy in enemies.values():
				var flat := Vector2(enemy.global_position.x - cloud.pos.x, enemy.global_position.z - cloud.pos.z)
				if flat.length() < cloud.radius + 0.3 and _now() >= enemy.poison_ready:
					var amount := randf_range(cloud.damage[0], cloud.damage[1])
					if not suffering.has(enemy) or suffering[enemy][0] < amount:
						suffering[enemy] = [amount, cloud.owner]
		if cloud.left <= 0.0 or not _vitals.has(cloud.owner):
			_clouds.remove_at(i)
	for enemy: Enemy in suffering:
		enemy.poison_ready = _now() + CLOUD_TICK * 0.9
		_player_hits(enemy, suffering[enemy][0], Vector3.ZERO, 0.0, suffering[enemy][1])


# --- Events (every machine) -----------------------------------------------------

func _on_event(event: String, args: Array) -> void:
	match event:
		"enemy_spawn": _show_spawn(args[0], args[1], args[2], args[3], args[4], args[5])
		"bonus_level": bonus_level = args[0]
		"enemy_states": _show_states(args[0])
		"enemy_attack":
			if enemies.has(args[0]):
				enemies[args[0]].play_attack(args[1])
		"enemy_spin":
			if enemies.has(args[0]):
				enemies[args[0]].play_spin(args[1])
		"enemy_hit": _show_enemy_hit(args[0], args[1], args[2], args[3], args[4], args[5], args[6])
		"missile": _show_missile(args[0], args[1], args[2], args[3], args[4])
		"missile_end": _remove_missile(args[0])
		"player_attack":
			if world.players.has(args[0]) and args[0] != Net.my_id():
				world.players[args[0]].play_attack(args[1], args[2])
		"player_skill":
			if world.players.has(args[0]):
				world.players[args[0]].show_skill(args[1], args[2], args[3])
		"buff":
			if world.players.has(args[0]):
				world.players[args[0]].show_buff(args[1], args[2] if args.size() > 2 else 0.0)
		"block":
			if world.players.has(args[0]) and args[0] != Net.my_id():
				world.players[args[0]].show_block(args[1])
		"blocked":
			if world.players.has(args[0]):
				var guard: Player = world.players[args[0]]
				Fx.sparks(self, guard.visual_position() + guard.facing() * 0.5 + Vector3.UP * 1.1, Color("ffe2a8"))
				Sound.play_at("block", guard.visual_position() + Vector3.UP)
		"blast":
			Fx.fire(self, args[0], args[1])
			Sound.play_at("fire_blast", args[0])
		"xp":
			Save.add_xp(args[0])
		"level_up":
			if world.players.has(args[0]):
				var hero: Player = world.players[args[0]]
				# The local player gets a large banner instead.
				if args[0] != multiplayer.get_unique_id():
					Fx.text(self, hero.visual_position() + Vector3.UP * 2.6, Lang.t("level_up", {"level": args[1]}), Color("ffd977"))
				Fx.burst(self, hero.visual_position(), Color("ffcf60"), 1.6)
				Sound.play_at("level_up", hero.visual_position() + Vector3.UP)
		"player_hit": _show_player_hit(args[0], args[1], args.size() > 2 and args[2] == true)
		"vitals":
			if world.players.has(args[0]):
				world.players[args[0]].set_vitals(args[1], args[2], args[3], args[4], args[5])
		"gear":
			if world.players.has(args[0]):
				world.players[args[0]].wear(args[1], args[2], args[3])
		"lose_gold":
			var lost := ceili(Save.character.gold * Loot.GOLD_LOST_ON_DEATH)
			if lost > 0:
				Save.add_gold(-lost)
				Fx.text(self, world.local_player().global_position + Vector3.UP * 2.6, Lang.t("loot.gold_lost", {"value": lost}), Color("e3c04f"))
		"teleport":
			if world.players.has(args[0]):
				world.players[args[0]].teleport(args[1])
		"say":
			if enemies.has(args[0]) and args[1] is String and Lang.has(args[1]):
				enemies[args[0]].say(Lang.t(args[1]))
				if args[1].begins_with("shout.collector"):
					Sound.say(args[1])
		"cave_chest":
			world.scenery.open_chest("cave")
		"boss_down":
			if args[0] is String and Data.ENEMIES.has(args[0]):
				var name := Lang.t("enemy." + args[0])
				Fx.text(self, args[1] + Vector3.UP * 3.2, Lang.t("enemy.boss_down", {"name": name}), Color("ffcf60"))
				Fx.burst(self, args[1], Color("ff7a3a"), 2.4, 2, 0.8)
				Sound.play_at("drop_legendary", args[1] + Vector3.UP, 0.0, 0.0)
				if Save.character != null and Quests.foe_down(args[0]):
					world.notice.emit(Lang.t("quest.%s.killed" % _quest_of(args[0])))
		"chest_opened":
			world.open_chest(args[0])
		"cellar_chest_opened":
			world.open_cellar_chest()
		"ledger_read":
			world.read_ledger()


## The quest whose foe is this kind of enemy.
static func _quest_of(kind: String) -> String:
	for id: String in Quests.LIST:
		if Quests.LIST[id].get("foe", "") == kind:
			return id
	return ""


func _show_spawn(id: int, kind: String, pos: Vector3, life: float, max_life: float, level: int) -> void:
	if enemies.has(id):
		return
	var enemy := Enemy.new()
	enemy.combat = self
	enemy.level = level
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


func _show_enemy_hit(id: int, life: float, amount: float, direction: Vector3, knockback: float, attacker: int, critical: bool) -> void:
	var enemy: Enemy = enemies.get(id)
	if enemy == null:
		return
	var chest := enemy.global_position + Vector3.UP * 1.2
	enemy.take_hit(life, direction, knockback, attacker)
	Fx.number(self, chest + Vector3.UP, amount, Color("ff9a3c") if critical else Color("ffe9b0"))
	Fx.blood(self, chest, direction, 14 if life > 0.0 else 40)
	# No impact sound: the recorded one sounded wrong (author); the hurt and
	# death voices of the enemy carry the hit.
	if life <= 0.0:
		enemies.erase(id)
		Fx.blood_pool(self, enemy.global_position)
		enemy.die(direction)


func _show_player_hit(id: int, amount: float, burn := false) -> void:
	var player: Player = world.players.get(id)
	if player == null:
		return
	if burn:
		# A small fire number, no blood and no shaking for a burn.
		Fx.number(self, player.global_position + Vector3.UP * 2.2, amount, Color("ff9a3a"))
		return
	player.show_hit()
	Fx.number(self, player.global_position + Vector3.UP * 2.2, amount, Color("ff5a4a"))
	Fx.blood(self, player.global_position + Vector3.UP * 1.2, Vector3.ZERO, 10)
	if player.is_local:
		world.camera.shake(0.1)


func _show_missile(id: int, pos: Vector3, velocity: Vector3, left: float, hostile: bool) -> void:
	# A volley of arrows is heard as one shot.
	if hostile or Engine.get_process_frames() != _arrow_frame:
		Sound.play_at("bolt_shot" if hostile else "arrow_shot", pos, -11.0 if hostile else -14.0)
	if not hostile:
		_arrow_frame = Engine.get_process_frames()
	_missiles[id] = {
		"node": Fx.missile(self, pos, velocity.normalized(), hostile),
		"velocity": velocity, "left": left + 0.5,
	}


func _remove_missile(id: int) -> void:
	if _missiles.has(id):
		Sound.play_at("bolt_hit", _missiles[id].node.global_position, -8.0)
		_missiles[id].node.queue_free()
		_missiles.erase(id)


func _process(delta: float) -> void:
	for id: int in _missiles.keys():
		var missile: Dictionary = _missiles[id]
		missile.node.position += missile.velocity * delta
		missile.left -= delta
		if missile.left <= 0.0:
			_remove_missile(id)
