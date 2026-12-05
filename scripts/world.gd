class_name World
extends Node3D
## The village and the forest, built from the host's seed, plus all players in the session.

## The local hero went through a portal or rose in the camp.
signal local_teleported

## Trees this close to the hero are checked for hiding someone.
const TREE_CHECK_RANGE := 22.0
const TREE_CHECK_INTERVAL := 0.1
const TREE_FADE := 0.8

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

## Enemies do not start fights here. Tests make it smaller to fight near the fire.
static var camp_area := ForestMap.VILLAGE

var _tree_timer := 0.0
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
	interactables.append({"kind": "stash", "pos": Scenery.STASH_POSITION, "reach": 2.4, "height": 1.3})
	var people := [{"kind": "monk", "pos": Vector3(0.6, 0, -4.9), "look_at": Vector3(0.6, 0, 0)}]
	people.append_array(Village.PEOPLE)
	for person: Dictionary in people:
		if Scenery._kept_clear(person.pos) and person.kind != "monk":
			continue
		var model := CharacterModel.new()
		model.position = person.pos
		var facing: Vector3 = person.look_at - person.pos
		model.rotation.y = atan2(-facing.x, -facing.z)
		add_child(model)
		model.build(Data.PEOPLE_LOOKS[person.kind])
		scenery.block(person.pos, 0.4)
		interactables.append({"kind": person.kind, "pos": person.pos, "reach": 2.8, "height": 2.3})


func local_player() -> Player:
	return players.get(Net.my_id())


func _process(delta: float) -> void:
	_tree_timer -= delta
	if _tree_timer <= 0.0:
		_tree_timer = TREE_CHECK_INTERVAL
		_find_hiding_trees()
	for tree in scenery.trees:
		var goal := TREE_FADE if tree.faded else 0.0
		if tree.amount != goal:
			tree.amount = move_toward(tree.amount, goal, delta * 4.0)
			scenery.fade_tree(tree, tree.amount)


## Marks trees that stand between the camera and any hero or enemy.
func _find_hiding_trees() -> void:
	var me := local_player()
	if me == null:
		return
	var center := me.visual_position()
	var people: Array[Vector3] = []
	for player: Player in players.values():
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
			if closest[0].distance_to(closest[1]) < tree.radius:
				tree.faded = true
				break


static func in_camp(pos: Vector3) -> bool:
	return camp_area.has_point(Vector2(pos.x, pos.z))


static func spawn_point(slot: int) -> Vector3:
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
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(rng, map)
	Sound.loop("forest", self, -8.0)
	Sound.start_music()
	tree_exiting.connect(Sound.stop_music)
