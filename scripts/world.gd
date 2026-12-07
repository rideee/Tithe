class_name World
extends Node3D
## The village and the forest, built from the host's seed, plus all players in the session.

## The local hero went through a portal or rose in the camp.
signal local_teleported
## A person starts talking to the local hero on their own (the monk at the gate).
signal greeted(person: Dictionary, page: String)
## Short news for the local player, e.g. a waypoint was found.
signal notice(text: String)

## Trees this close to the hero are checked for hiding someone.
const TREE_CHECK_RANGE := 22.0
const TREE_CHECK_INTERVAL := 0.1
const TREE_FADE := 0.8
## In the views from behind trees only thin out a little, and only those close
## to the line between the camera and the own hero.
const TREE_FADE_BEHIND := 0.45
const LOCAL_CHECK := 0.25
## Heroes this close to the cave get the ring once its chest is open.
const BEAR_REACH := 20.0
## A waypoint is found by stepping this close; the map is revealed this far around.
const WAYPOINT_FIND := 5.0
const REVEAL_RANGE := 20.0
const REVEAL_TILE := 4.0

var players: Dictionary = {}
var camera: GameCamera
var combat: Combat
var scenery: Scenery
var dungeon: DungeonScenery
## Layout of the forest; the host places enemy groups from it.
var map: ForestMap
var loot: Loot
var portals: Portals
## People and objects used with F: { kind, pos, reach, height }
var interactables: Array[Dictionary] = []
## Waypoints of the map: { id, pos }, the village first.
var waypoints: Array[Dictionary] = []
## Tiles of the map (REVEAL_TILE metres) the local hero has seen this session.
var revealed: Dictionary = {}

## Enemies do not start fights here. Tests make it smaller to fight near the fire.
static var camp_area := ForestMap.VILLAGE
## The monk greets heroes at the gate; tests switch it off.
static var greetings := true

## A hero new to the village finds the elder by the campfire (the welcome
## spot in scenes/village.tscn) and he speaks first (Dialogs "welcome" pages).
## Once he has, he goes back to his own place while the hero is away from the
## village, so nobody sees him move. Only this computer moves him. The hud
## says while his talk is open (elder_listened).
const ELDER_CALL := 5.0
## The elder at his welcome spot turns to a hero closer than this.
const ELDER_FACE := 9.0
var elder_listened := false
var intro_playing := false
var _elder := {}
var _elder_model: CharacterModel
var _elder_home := Transform3D.IDENTITY
var _elder_waits := false
var _elder_time := 0.0
var _tree_timer := 0.0
var _local_timer := 0.0
var _ring_asked := 0.0
var _environment: Environment
## Where the moonlight comes from; the moon in the sky stands lower in the same
## direction (height of its direction), so the view from behind sees it.
const MOON_ROTATION := Vector3(-50, -20, 0)
const MOON_SKY_HEIGHT := 0.3
## Share of the ambient light taken from the sky (the rest is the plain night colour).
const SKY_AMBIENT := 0.35
const FOG_ON_SKY := 0.3


func _ready() -> void:
	if Save.inventory == null:
		Save.open_temporary(Settings.player_name, Settings.hero)
	_build_environment()
	_build_map()
	_build_camp_people()
	camera = GameCamera.new()
	add_child(camera)
	combat = Combat.new()
	combat.world = self
	loot = Loot.new()
	loot.world = self
	add_child(loot)
	portals = Portals.new()
	portals.world = self
	add_child(portals)
	add_child(combat)
	Net.player_joined.connect(_spawn)
	Net.player_left.connect(_despawn)
	Net.player_state.connect(_on_player_state)
	for id: int in Net.players:
		_spawn(id)
	send_gear()
	Save.inventory.equipment_changed.connect(send_gear)
	Save.build_changed.connect(send_gear)


func send_gear() -> void:
	Net.send_request("gear", [Save.inventory.equipment, Settings.hide_helmet, Save.character.build])


## The closest person or object that can be used from here, or {}.
func nearest_interactable(pos: Vector3) -> Dictionary:
	var best := {}
	var best_distance := INF
	for target in interactables:
		var distance: float = target.pos.distance_to(pos)
		if distance < target.reach and distance < best_distance:
			best = target
			best_distance = distance
	return best


func _build_camp_people() -> void:
	interactables.append({"kind": "stash", "pos": Village.stash_position(), "reach": 2.4, "height": 1.3})
	for person: Dictionary in Village.people():
		if Scenery._kept_clear(person.pos) and person.kind != "monk":
			continue
		var model := CharacterModel.new()
		model.position = person.pos
		model.rotation.y = person.turn
		model.rotate_object_local(Vector3.RIGHT, person.get("lean", 0.0))
		add_child(model)
		var look: Dictionary = Data.PEOPLE_LOOKS[person.kind].duplicate()
		if person.has("idle"):
			look.idle = person.idle
		model.build(look)
		scenery.block(person.pos, 0.4)
		interactables.append({"kind": person.kind, "pos": person.pos, "reach": 2.8, "height": 2.3})
		if person.kind == "elder":
			_elder = interactables[-1]
			_elder_model = model
			_elder_home = model.transform
			var spot := Village.welcome_spot()
			if not spot.is_empty() and _elder_new():
				_elder_waits = true
				model.position = spot.pos
				model.rotation = Vector3(0, spot.turn, 0)
				_elder.pos = spot.pos
	waypoints = map.waypoints()
	for i in waypoints.size():
		interactables.append({"kind": "waypoint", "index": i, "pos": waypoints[i].pos, "reach": 2.6, "height": 1.2})
	for i in map.pois.size():
		if map.pois[i].kind == "chest":
			interactables.append({"kind": "chest", "index": i, "pos": map.pois[i].pos, "reach": 2.4, "height": 1.2})
	if map.cave_spot.is_finite():
		interactables.append({"kind": "cave", "pos": map.cave_spot, "reach": 0.0, "height": 3.6})
	interactables.append({"kind": "cellar_enter", "pos": map.cellar.outside, "reach": 2.6, "height": 0.5})
	interactables.append({"kind": "cellar_exit", "pos": map.cellar.entrance - Vector3(0, 0.1, 2.0), "reach": 2.6, "height": 2.8})
	interactables.append({"kind": "ledger", "pos": map.cellar.ledger, "reach": 2.5, "height": 0.7})
	interactables.append({"kind": "cellar_chest", "pos": map.cellar.reward, "reach": 2.4, "height": 1.2})
	# Animals in the pens; on tests' small maps there may be no room for them.
	for pen: Dictionary in Village.pens():
		if scenery.clear_area.intersects(pen.rect):
			continue
		for i in pen.animals.size():
			var animal := Grazer.new()
			add_child(animal)
			var start := Vector3(pen.rect.position.x + (i + 1) * pen.rect.size.x / (pen.animals.size() + 1), 0, pen.rect.get_center().y)
			animal.setup(Village.ANIMALS[pen.animals[i]], pen.rect, start)


## A chest that the host has opened for the local hero.
func open_chest(index: int) -> void:
	for i in range(interactables.size() - 1, -1, -1):
		if interactables[i].kind == "chest" and interactables[i].index == index:
			interactables.remove_at(i)
	scenery.open_chest(index)
	Sound.play_at("equip", map.pois[index].pos + Vector3.UP, -2.0)


## The cellar chest has a private reward for each hero in the session.
func open_cellar_chest() -> void:
	for i in range(interactables.size() - 1, -1, -1):
		if interactables[i].kind == "cellar_chest":
			interactables.remove_at(i)
	dungeon.open_reward_chest()
	Sound.play_at("equip", map.cellar.reward + Vector3.UP, -2.0)


## The local hero found the tax ledger. This is a persistent clue, not an item
## that can be lost or traded; every hero in co-op reads it independently.
func read_ledger() -> void:
	if not Save.character.seen.has("tithe_ledger"):
		Save.character.seen["tithe_ledger"] = true
		Save.mark_dirty()


func local_player() -> Player:
	return players.get(Net.my_id())


func _process(delta: float) -> void:
	_elder_by_fire(delta)
	_local_timer -= delta
	if _local_timer <= 0.0:
		_local_timer = LOCAL_CHECK
		_local_checks()
	_tree_timer -= delta
	if _tree_timer <= 0.0:
		_tree_timer = TREE_CHECK_INTERVAL
		_find_hiding_trees()
	for tree in scenery.trees:
		var goal := (TREE_FADE_BEHIND if Settings.third_person else TREE_FADE) if tree.faded else 0.0
		if tree.amount != goal:
			tree.amount = move_toward(tree.amount, goal, delta * 4.0)
			scenery.fade_tree(tree, tree.amount)


## Marks trees that stand between the camera and any hero or enemy. In the
## views from behind only trees right on the line to the own hero count, so the
## forest does not keep vanishing around the camera.
func _find_hiding_trees() -> void:
	var me := local_player()
	if me == null:
		return
	var center := me.visual_position()
	var people: Array[Vector3] = [center + Vector3.UP]
	var narrow := 0.45 if Settings.third_person else 1.0
	if not Settings.third_person:
		for player: Player in players.values():
			if player != me:
				people.append(player.visual_position() + Vector3.UP)
		for enemy: Enemy in combat.enemies.values():
			if enemy.visual_position().distance_to(center) < TREE_CHECK_RANGE:
				people.append(enemy.visual_position() + Vector3.UP)
	for tree in scenery.trees:
		tree.faded = false
		if center.distance_to(tree.base) > TREE_CHECK_RANGE:
			continue
		for person in people:
			var closest := Geometry3D.get_closest_points_between_segments(
					person, camera.global_position, tree.base, tree.top)
			if closest[0].distance_to(closest[1]) < tree.radius * narrow:
				tree.faded = true
				break


## Things only the local hero checks: found waypoints, the monk's greeting,
## the ring in the cave and the revealed part of the map.
func _local_checks() -> void:
	var me := local_player()
	if me == null or Save.inventory == null:
		return
	var here := me.global_position
	_reveal(here)
	if me.downed:
		return
	for i in waypoints.size():
		scenery.light_waypoint(i, waypoints[i].id in Save.character.waypoints)
	for point: Dictionary in waypoints:
		if not point.id in Save.character.waypoints and (point.id == "village" or point.pos.distance_to(here) < WAYPOINT_FIND):
			Save.character.waypoints.append(point.id)
			Save.mark_dirty()
			if point.id != "village":
				notice.emit(Lang.t("waypoint.found"))
	for target: Dictionary in interactables:
		# The hud marks the greeting as done once the talk really opens.
		if target.kind == "monk" and greetings and ForestMap.GATE.distance_to(here * Vector3(1, 0, 1)) < Village.MONK_GREETING and not Save.character.seen.has("monk/met"):
			greeted.emit(target, "intro")
	var cave := map.cave_spot
	_ring_asked -= LOCAL_CHECK
	if cave.is_finite() and here.distance_to(cave) < BEAR_REACH and Quests.stage("ring") != Quests.DONE \
			and not Quests.has_item("monks_ring") and _ring_asked <= 0.0:
		_ring_asked = 3.0
		Net.send_request("cave_ring", [])


## A hero who has not met the elder yet is new to the village.
static func _elder_new() -> bool:
	return Save.character != null and not Save.character.seen.has("elder/met")


func _elder_by_fire(delta: float) -> void:
	if not _elder_waits:
		return
	var me := local_player()
	if me == null or Save.inventory == null:
		return
	if not _elder_new():
		if not in_camp(me.global_position):
			_elder_waits = false
			_elder_model.transform = _elder_home
			_elder.pos = _elder_home.origin
		else:
			_face_hero(_elder_model, me.global_position, delta)
		return
	_face_hero(_elder_model, me.global_position, delta)
	_elder_time -= delta
	if greetings and not intro_playing and not me.downed and not elder_listened and _elder_time <= 0.0 \
			and me.global_position.distance_to(_elder.pos) < ELDER_CALL:
		# Tried again while another window keeps the talk from opening.
		_elder_time = 1.0
		greeted.emit(_elder, "welcome")


## Turns a person by the fire towards a hero who comes near.
func _face_hero(model: Node3D, hero: Vector3, delta: float) -> void:
	var offset := hero - model.position
	if offset.length() > ELDER_FACE or offset.length() < 0.3:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-offset.x, -offset.z), minf(1.0, delta * 5.0))


func _reveal(here: Vector3) -> void:
	var reach := ceili(REVEAL_RANGE / REVEAL_TILE)
	var middle := Vector2i(floori(here.x / REVEAL_TILE), floori(here.z / REVEAL_TILE))
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			if x * x + z * z <= reach * reach:
				revealed[middle + Vector2i(x, z)] = true


func is_revealed(pos: Vector3) -> bool:
	return revealed.has(Vector2i(floori(pos.x / REVEAL_TILE), floori(pos.z / REVEAL_TILE)))


static func in_camp(pos: Vector3) -> bool:
	return camp_area.has_point(Vector2(pos.x, pos.z))


static func spawn_point(slot: int) -> Vector3:
	return Village.spawn_point(slot)


## Where a hero appears, seen from the campfire.
static func spawn_offset(slot: int) -> Vector3:
	return Vector3(3, 0.1, 0).rotated(Vector3.UP, slot * TAU / Net.MAX_PLAYERS)


func _spawn(id: int) -> void:
	if players.has(id):
		return
	var info: Dictionary = Net.players[id]
	var player := Player.new()
	player.setup(id, info, id == Net.my_id())
	player.position = spawn_point(info.slot)
	players[id] = player
	add_child(player)
	if player.is_local:
		camera.target = player
	combat.add_player(id)
	loot.add_player(id)
	portals.add_player(id)


func _despawn(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
	combat.remove_player(id)
	loot.remove_player(id)
	portals.remove_player(id)


func _on_player_state(id: int, pos: Vector3, yaw: float, dodging: bool) -> void:
	if players.has(id) and not players[id].is_local:
		players[id].receive_state(pos, yaw, dodging)


func _build_environment() -> void:
	var env := Environment.new()
	# The night sky (shaders/night_sky.gdshader): seen from behind the hero, and the
	# source of a part of the ambient light and of what metal and wet things reflect.
	var moon_turn := Basis.from_euler(MOON_ROTATION * PI / 180.0)
	var toward_moon := moon_turn.z * Vector3(1, 0, 1)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://shaders/night_sky.gdshader")
	sky_material.set_shader_parameter("moon_direction", (toward_moon.normalized() + Vector3.UP * MOON_SKY_HEIGHT).normalized())
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("5a6c8c")
	env.ambient_light_sky_contribution = SKY_AMBIENT
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.2
	env.ssao_enabled = true
	env.glow_enabled = true
	env.ssao_intensity = 3.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.88
	env.adjustment_contrast = 1.06
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color("8794ab")
	# The fog thins the sky but does not hide it.
	env.volumetric_fog_sky_affect = FOG_ON_SKY
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	_environment = env
	_apply_quality()
	Settings.quality_changed.connect(_apply_quality)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = MOON_ROTATION
	moon.light_color = Color("9db4e0")
	moon.light_energy = 1.1
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)


## Lower quality drops the shading of corners and then the fog.
func _apply_quality() -> void:
	_environment.ssao_enabled = Settings.quality >= 2
	_environment.volumetric_fog_enabled = Settings.quality >= 1


func _build_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Net.world_seed
	map = ForestMap.new(rng)
	map.village_waypoint = Village.waypoint()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(rng, map)
	dungeon = DungeonScenery.new()
	add_child(dungeon)
	dungeon.build(map.cellar)
	Sound.loop("forest", self, -8.0)
	Sound.start_music()
	tree_exiting.connect(Sound.stop_music)
