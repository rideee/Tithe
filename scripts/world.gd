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

## The elder walks up to a hero new to the village and tells them about it
## (Dialogs "welcome" pages), then goes back to his place. Only this computer
## sees him walk. The hud says while his talk is open (elder_listened).
const ELDER_WAIT := 1.5
const ELDER_STOP := 1.7
const ELDER_GIVE_UP := 30.0
var elder_listened := false
var intro_playing := false
var _elder := {}
var _elder_model: CharacterModel
var _elder_home := Transform3D.IDENTITY
var _elder_state := ""
var _elder_time := 0.0
var _tree_timer := 0.0
var _local_timer := 0.0
var _ring_asked := 0.0
var _environment: Environment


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
	waypoints = map.waypoints()
	for i in waypoints.size():
		interactables.append({"kind": "waypoint", "index": i, "pos": waypoints[i].pos, "reach": 2.6, "height": 1.2})
	for i in map.pois.size():
		if map.pois[i].kind == "chest":
			interactables.append({"kind": "chest", "index": i, "pos": map.pois[i].pos, "reach": 2.4, "height": 1.2})
	if map.cave_spot.is_finite():
		interactables.append({"kind": "cave", "pos": map.cave_spot, "reach": 0.0, "height": 3.6})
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


func local_player() -> Player:
	return players.get(Net.my_id())


func _process(delta: float) -> void:
	_walk_elder(delta)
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
		if target.kind == "monk" and greetings and target.pos.distance_to(here) < Village.MONK_GREETING and not Save.character.seen.has("monk/met") \
				and not Save.character.seen.has("elder/met"):
			greeted.emit(target, "intro")
	var cave := map.cave_spot
	_ring_asked -= LOCAL_CHECK
	if cave.is_finite() and here.distance_to(cave) < BEAR_REACH and Quests.stage("ring") != Quests.DONE \
			and not Quests.has_item("monks_ring") and _ring_asked <= 0.0:
		_ring_asked = 3.0
		Net.send_request("cave_ring", [])


## A hero who has met neither the elder nor the monk is new to the village.
func _elder_welcomes(me: Player) -> bool:
	return greetings and not intro_playing and not me.downed and in_camp(me.global_position) \
			and not Save.character.seen.has("elder/met") and not Save.character.seen.has("monk/met")


func _walk_elder(delta: float) -> void:
	if _elder_model == null:
		return
	var me := local_player()
	var goal := _elder_home.origin
	match _elder_state:
		"":
			if me and Save.inventory and _elder_welcomes(me):
				_elder_time += delta
				if _elder_time > ELDER_WAIT:
					_elder_state = "coming"
					_elder_time = 0.0
			else:
				_elder_time = 0.0
		"coming":
			_elder_time += delta
			if me == null or not _elder_welcomes(me) or _elder_time > ELDER_GIVE_UP:
				_elder_state = "going"
			else:
				var hero := me.global_position
				var away := Vector3(goal.x - hero.x, 0, goal.z - hero.z).normalized()
				goal = hero + away * ELDER_STOP
				if Vector2(_elder_model.position.x - goal.x, _elder_model.position.z - goal.z).length() < 0.15:
					_elder_state = "talking"
					_elder_time = 0.0
					greeted.emit(_elder, "welcome")
		"talking":
			goal = _elder_model.position
			_face(_elder_model, me.global_position if me else goal)
			_elder_time += delta
			if elder_listened:
				pass
			elif Save.character.seen.has("elder/met"):
				_elder_state = "going"
			elif me == null or _elder_model.position.distance_to(me.global_position) > ELDER_STOP * 3.0:
				_elder_state = "coming"
				_elder_time = 0.0
			elif _elder_time > 1.0:
				# Another window was open: he tries again.
				_elder_time = 0.0
				greeted.emit(_elder, "welcome")
		"going":
			if Vector2(_elder_model.position.x - goal.x, _elder_model.position.z - goal.z).length() < 0.05:
				_elder_state = ""
				_elder_model.transform = _elder_home
				_elder_time = 0.0
	var step := Vector3(goal.x - _elder_model.position.x, 0, goal.z - _elder_model.position.z)
	step = step.limit_length(CharacterModel.WALK_SPEED * delta)
	if step.length() > 0.001:
		_elder_model.position += step
		_face(_elder_model, _elder_model.position + step)
	_elder_model.stroll(step, delta)
	_elder.pos = _elder_model.position


static func _face(model: Node3D, target: Vector3) -> void:
	var way := Vector3(target.x - model.position.x, 0, target.z - model.position.z)
	if way.length() > 0.01:
		# A person model looks along -Z.
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-way.x, -way.z), 0.15)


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
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0e14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a6c8c")
	env.ambient_light_energy = 0.45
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
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	_environment = env
	_apply_quality()
	Settings.quality_changed.connect(_apply_quality)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50, -20, 0)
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
	Sound.loop("forest", self, -8.0)
	Sound.start_music()
	tree_exiting.connect(Sound.stop_music)
