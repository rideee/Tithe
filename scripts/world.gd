class_name World
extends Node3D
## Test clearing built from the host's seed, plus all players in the session.

const HALF_SIZE := 30.0
## Enemies do not start fights this close to the campfire.
const CAMP_RADIUS := 7.0
## Trees this close to the hero are checked for hiding someone.
const TREE_CHECK_RANGE := 22.0
const TREE_CHECK_INTERVAL := 0.1
const TREE_FADE := 0.8

var players: Dictionary = {}
var camera: GameCamera
var combat: Combat

var _obstacles: Array[Vector3] = []
## { base, top, radius, meshes, faded, amount }
var _trees: Array[Dictionary] = []
var _tree_timer := 0.0


func _ready() -> void:
	_build_environment()
	_build_map()
	camera = GameCamera.new()
	add_child(camera)
	combat = Combat.new()
	combat.world = self
	add_child(combat)
	Net.player_joined.connect(_spawn)
	Net.player_left.connect(_despawn)
	Net.player_state.connect(_on_player_state)
	for id: int in Net.players:
		_spawn(id)


func local_player() -> Player:
	return players.get(Net.my_id())


func _process(delta: float) -> void:
	_tree_timer -= delta
	if _tree_timer <= 0.0:
		_tree_timer = TREE_CHECK_INTERVAL
		_find_hiding_trees()
	for tree in _trees:
		var goal := TREE_FADE if tree.faded else 0.0
		if tree.amount != goal:
			tree.amount = move_toward(tree.amount, goal, delta * 4.0)
			for mesh: MeshInstance3D in tree.meshes:
				mesh.transparency = tree.amount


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
	for tree in _trees:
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
	return Vector2(pos.x, pos.z).length() < CAMP_RADIUS


static func spawn_point(slot: int) -> Vector3:
	return Vector3(3, 0.1, 0).rotated(Vector3.UP, slot * TAU / Net.MAX_PLAYERS)


## Random place between two distances from the campfire, clear of trees and rocks.
func random_open_spot(min_radius: float, max_radius: float) -> Vector3:
	var spot := Vector3.ZERO
	for attempt in 20:
		spot = Vector3(0, 0, randf_range(min_radius, max_radius)).rotated(Vector3.UP, randf() * TAU)
		if _obstacles.all(func(o: Vector3) -> bool: return o.distance_to(spot) > 2.5):
			break
	return spot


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


func _despawn(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
	combat.remove_player(id)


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
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color("8794ab")
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50, -20, 0)
	moon.light_color = Color("9db4e0")
	moon.light_energy = 1.1
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)


func _build_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Net.world_seed
	var size := HALF_SIZE * 2.0
	_solid_box(Vector3(size + 8, 1, size + 8), Vector3(0, -0.5, 0), Color("2c3327"))
	for side: float in [-1.0, 1.0]:
		_solid_box(Vector3(size + 4, 4, 2), Vector3(0, 1, side * (HALF_SIZE + 1)), Color("34363b"))
		_solid_box(Vector3(2, 4, size + 4), Vector3(side * (HALF_SIZE + 1), 1, 0), Color("34363b"))
	_campfire()
	for i in 70:
		var spot := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (HALF_SIZE - 1.0)
		var scale_factor := rng.randf_range(0.8, 1.4)
		var is_tree := rng.randf() < 0.75
		if spot.length() < 8.0:
			continue
		_obstacles.append(spot)
		if is_tree:
			_tree(spot, scale_factor)
		else:
			_rock(spot, scale_factor)


func _campfire() -> void:
	var stones := _solid_box(Vector3(1.2, 0.3, 1.2), Vector3(0, 0.15, 0), Color("3c3a38"))
	var flame := CylinderMesh.new()
	flame.top_radius = 0.0
	flame.bottom_radius = 0.35
	flame.height = 0.9
	flame.radial_segments = 6
	var material := _material(Color("ff8a2b"))
	material.emission_enabled = true
	material.emission = Color("ff6a14")
	material.emission_energy_multiplier = 3.0
	_mesh(stones, flame, Vector3(0, 0.6, 0), material)
	var light := OmniLight3D.new()
	light.position.y = 1.8
	light.light_color = Color("ff9a4a")
	light.light_energy = 5.0
	light.omni_range = 14.0
	light.shadow_enabled = true
	stones.add_child(light)


func _tree(pos: Vector3, scale_factor: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3 * scale_factor
	cylinder.height = 3.0
	shape.shape = cylinder
	shape.position.y = 1.5
	body.add_child(shape)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16 * scale_factor
	trunk.bottom_radius = 0.28 * scale_factor
	trunk.height = 2.0 * scale_factor
	trunk.radial_segments = 6
	var meshes: Array[MeshInstance3D] = []
	meshes.append(_mesh(body, trunk, Vector3(0, scale_factor, 0), _material(Color("35281f"))))
	for i in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = (1.4 - i * 0.35) * scale_factor
		cone.height = 1.6 * scale_factor
		cone.radial_segments = 7
		meshes.append(_mesh(body, cone, Vector3(0, (2.0 + i * 0.9) * scale_factor, 0), _material(Color("24382b"))))
	_trees.append({
		"base": pos + Vector3.UP * 0.5, "top": pos + Vector3.UP * 4.2 * scale_factor,
		"radius": 1.4 * scale_factor + 0.4, "meshes": meshes, "faded": false, "amount": 0.0,
	})


func _rock(pos: Vector3, scale_factor: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = scale_factor * 9.0
	add_child(body)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.75 * scale_factor
	cylinder.height = 2.0
	shape.shape = cylinder
	shape.position.y = 1.0
	body.add_child(shape)
	for part: Array in [[0.85, Vector3.ZERO], [0.5, Vector3(0.5, 0, 0.35)], [0.4, Vector3(-0.5, 0, 0.4)]]:
		var mesh := SphereMesh.new()
		mesh.radius = part[0] * scale_factor
		mesh.height = mesh.radius * 1.7
		mesh.radial_segments = 7
		mesh.rings = 3
		_mesh(body, mesh, part[1] * scale_factor + Vector3.UP * 0.1, _material(Color("4a4c50")))


func _solid_box(size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(body, mesh, Vector3.ZERO, _material(color))
	return body


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material
