class_name DungeonScenery
extends Node3D
## Modular look and collision of a DungeonMap. Brick walls and village props keep
## the cellar in the same visual family as the barn above it. There is no solid
## ceiling: the isometric camera needs a cutaway view into every room.

const WALL_TOP := 3.0
const MODULE := 2.0

var map: DungeonMap
var walls: Array[Array] = []
var _stone: StandardMaterial3D
var _wood: StandardMaterial3D
var _reward_chest: Node3D


func build(layout: DungeonMap) -> void:
	map = layout
	_materials()
	for room in map.rooms:
		_room(room)
	_continuous_floor()
	for wall in map.walls:
		walls.append(wall)
		_wall(wall[0], wall[1])
	for cell in map.doors:
		_lintel(cell)
	_hatch()
	_ladder(map.entrance - Vector3(0, 0.1, 2.0))
	_furnish()
	_reward()
	for room in map.rooms:
		_lamp(map.center(room) + Vector3(-3.9, 1.8, -3.9))


func _materials() -> void:
	_stone = StandardMaterial3D.new()
	_stone.albedo_color = Color(0.42, 0.4, 0.37)
	_stone.albedo_texture = load("res://assets/textures/Rock030_Color.jpg")
	_stone.normal_enabled = true
	_stone.normal_texture = load("res://assets/textures/Rock030_NormalGL.jpg")
	_stone.roughness = 0.96
	_stone.uv1_triplanar = true
	_stone.uv1_scale = Vector3.ONE * 0.65
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = Color(0.28, 0.22, 0.17)
	_wood.albedo_texture = load("res://assets/textures/Bark012_Color.jpg")
	_wood.normal_enabled = true
	_wood.normal_texture = load("res://assets/textures/Bark012_NormalGL.jpg")
	_wood.roughness = 1.0
	_wood.uv1_triplanar = true
	_wood.uv1_scale = Vector3.ONE * 1.4


func _room(cell: Vector2i) -> void:
	var middle := map.center(cell)
	_box(middle + Vector3(0, -0.16, 0), Vector3(DungeonMap.CELL, 0.3, DungeonMap.CELL), _stone)
	# A PlaneMesh faces up. Culling its front face hides it from the isometric
	# camera above, while the back remains visible when looking up in third person.
	var ceiling := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * DungeonMap.CELL
	ceiling.mesh = plane
	var material := _stone.duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	material.albedo_color = Color(0.32, 0.29, 0.25)
	ceiling.material_override = material
	ceiling.position = middle + Vector3.UP * WALL_TOP
	add_child(ceiling)
	# Heavy beams read as a low cellar ceiling without blocking the camera.
	for offset in [-3.2, 0.0, 3.2]:
		_box(middle + Vector3(offset, WALL_TOP, 0), Vector3(0.22, 0.25, DungeonMap.CELL), _wood)
	for x in [-4.65, 4.65]:
		for z in [-4.65, 4.65]:
			_box(middle + Vector3(x, 1.5, z), Vector3(0.28, 3.0, 0.28), _wood)


## Adjacent floor boxes have internal edges that can catch a character capsule
## in an otherwise open doorway. One collision surface has no such seams.
func _continuous_floor() -> void:
	var area := map.bounds()
	var body := StaticBody3D.new()
	var plane := PlaneMesh.new()
	plane.size = area.size
	var collision := CollisionShape3D.new()
	collision.shape = plane.create_trimesh_shape()
	body.add_child(collision)
	body.position = Vector3(area.get_center().x, -DungeonMap.DEPTH - 0.01, area.get_center().y)
	body.collision_layer = 1
	add_child(body)


func _wall(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var along := (to - from).normalized()
	var count := maxi(1, roundi(length / MODULE))
	var turn := atan2(-along.z, along.x)
	for i in count:
		var spot := from.lerp(to, (i + 0.5) / count)
		var piece := Scenery._model(Village.VILLAGE, "Wall_UnevenBrick_Straight")
		piece.transform = Transform3D(Basis(Vector3.UP, turn), spot)
		add_child(piece)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, WALL_TOP + 0.5, 0.35)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = (from + to) / 2.0 + Vector3.UP * WALL_TOP / 2.0
	body.rotation.y = turn
	body.collision_layer = 1 | Scenery.WALL_LAYER
	add_child(body)


func _lintel(key: String) -> void:
	var cells := key.split("|")
	var a := _cell(cells[0])
	var b := _cell(cells[1])
	var middle := (map.center(a) + map.center(b)) / 2.0
	var across_x := a.y != b.y
	_box(middle + Vector3(0, 2.75, 0), Vector3(0.35, 0.35, DungeonMap.DOOR_WIDTH + 0.5) if across_x else Vector3(DungeonMap.DOOR_WIDTH + 0.5, 0.35, 0.35), _wood)


func _furnish() -> void:
	var first := map.center(Vector2i.ZERO)
	_prop("Barrel", first + Vector3(-3.5, 0, 2.7), 0.0, true)
	_prop("Crate_Wooden", first + Vector3(3.4, 0, -3.2), 0.2, true)
	# Keep every possible north/south doorway clear; the shelf hugs the side wall.
	_prop("Shelf_Simple", first + Vector3(-4.65, 0, 0), PI / 2.0, false)
	for room in map.rooms:
		if room == Vector2i.ZERO or room == map.ledger_room:
			continue
		var middle := map.center(room)
		_prop("Barrel", middle + Vector3(-3.6, 0, -3.4), 0.0, true)
		_prop("Crate_Wooden", middle + Vector3(3.5, 0, 3.2), -0.25, true)
	var desk := map.center(map.ledger_room) + Vector3(0, 0, -1.0)
	_prop("Table_Large", desk, 0.0, true)
	_prop("Stool", desk + Vector3(0, 0, 1.6), PI, false)
	_prop("Scroll_1", map.ledger, 0.25, false)
	_prop("Shelf_Simple", desk + Vector3(-3.0, 0, -3.5), 0.0, true)


func _reward() -> void:
	_reward_chest = load("res://assets/props/chests/ForestChest_Heavy.glb").instantiate() as Node3D
	_reward_chest.position = map.reward
	_reward_chest.rotation.y = PI
	add_child(_reward_chest)
	var bounds := Scenery._bounds(_reward_chest)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(bounds.size.x, 0.5), maxf(bounds.size.y, 0.5), maxf(bounds.size.z, 0.5))
	collision.shape = shape
	body.add_child(collision)
	body.position = map.reward + Vector3.UP * shape.size.y / 2.0
	body.rotation.y = _reward_chest.rotation.y
	body.collision_layer = 1
	add_child(body)


func open_reward_chest() -> void:
	if _reward_chest != null and not _reward_chest.has_meta("open"):
		_reward_chest.set_meta("open", true)
		var players := _reward_chest.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and (players[0] as AnimationPlayer).has_animation("Open"):
			(players[0] as AnimationPlayer).play("Open")


func _hatch() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.025, 0.022, 0.018)
	dark.roughness = 1.0
	_box(map.outside + Vector3(0, -0.015, 0), Vector3(1.6, 0.04, 1.9), dark)
	for x in [-0.9, 0.9]:
		_box(map.outside + Vector3(x, 0.07, 0), Vector3(0.16, 0.14, 2.1), _wood)
	for z in [-1.0, 1.0]:
		_box(map.outside + Vector3(0, 0.07, z), Vector3(1.9, 0.14, 0.16), _wood)


func _ladder(spot: Vector3) -> void:
	for x in [-0.48, 0.48]:
		_box(spot + Vector3(x, 1.45, 0), Vector3(0.12, 2.9, 0.12), _wood)
	for i in 8:
		_box(spot + Vector3(0, 0.25 + i * 0.34, 0), Vector3(1.05, 0.09, 0.14), _wood)


func _lamp(spot: Vector3) -> void:
	_prop("Torch_Metal", spot, 0.0, false)
	var light := OmniLight3D.new()
	light.position = spot + Vector3(0, 0.35, 0)
	light.light_color = Color(1.0, 0.56, 0.25)
	light.light_energy = 2.2
	light.omni_range = 8.5
	light.shadow_enabled = true
	add_child(light)


func _prop(model_name: String, spot: Vector3, turn: float, solid: bool) -> void:
	var prop := Scenery._model(Scenery.PROPS, model_name)
	prop.position = spot
	prop.rotation.y = turn
	add_child(prop)
	if solid:
		var bounds := Scenery._bounds(prop)
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(bounds.size.x, 0.3), maxf(bounds.size.y, 0.5), maxf(bounds.size.z, 0.3))
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		body.position = spot + Vector3(0, shape.size.y / 2.0, 0)
		body.rotation.y = turn
		add_child(body)


func _box(spot: Vector3, size: Vector3, material: Material, solid := false) -> void:
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	piece.mesh = mesh
	piece.material_override = material
	piece.position = spot
	add_child(piece)
	if solid:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		body.position = spot
		add_child(body)


static func _cell(text: String) -> Vector2i:
	var pair := text.split(",")
	return Vector2i(int(pair[0]), int(pair[1]))
