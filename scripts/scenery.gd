class_name Scenery
extends Node3D
## Builds the look of the world from its layout (ForestMap): ground, walls of
## trees and rocks between the cells, trees and rocks inside them, plants, the
## dense forest around everything and the village (Village). Everything comes
## from the given random generator, so all players see the same.

const PHOTOS := "res://assets/textures/"
const NATURE := "res://assets/nature/"
const PROPS := "res://assets/props/"
## Names, scale range and chance of each tree kind.
const TREES := [
	{"names": ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"], "scale": [0.6, 0.85], "chance": 0.6, "crown": 1.9},
	{"names": ["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5"], "scale": [0.38, 0.52], "chance": 0.32, "crown": 2.2},
	{"names": ["TwistedTree_1", "TwistedTree_2", "TwistedTree_3"], "scale": [0.36, 0.44], "chance": 0.08, "crown": 3.6},
]
const ROCKS := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]
## Plant, amount, scale range.
const PLANTS := [
	["Grass_Common_Short", 900, [0.25, 0.45]],
	["Grass_Common_Tall", 350, [0.25, 0.4]],
	["Grass_Wispy_Tall", 250, [0.3, 0.45]],
	["Fern_1", 90, [0.3, 0.55]],
	["Plant_7", 80, [0.6, 1.0]],
	["Mushroom_Common", 45, [0.4, 0.8]],
	["Pebble_Round_1", 120, [0.6, 1.5]],
	["Pebble_Round_2", 120, [0.6, 1.5]],
	["Bush_Common", 30, [0.45, 0.7]],
]
## Prop, position around the campfire, rotation in degrees.
const STASH_POSITION := Vector3(-5.8, 0, 1.4)
const CAMP := [
	["Chest_Wood", STASH_POSITION, 80.0],
	["Crate_Wooden", Vector3(-5.6, 0, -1.6), 15.0],
	["Barrel", Vector3(-6.1, 0, -0.6), 0.0],
	["Bench", Vector3(-1.5, 0, 4.7), 12.0],
	["Stool", Vector3(2.6, 0, 4.2), 0.0],
	["Cauldron", Vector3(4.6, 0, 2.9), 0.0],
	["Bag", Vector3(-4.7, 0, 3.2), 30.0],
]
## Plants are counted for this much ground (m²) and scaled to each part.
const PLANT_AREA := 3600.0
## The village has fewer plants: people walk there.
const VILLAGE_PLANTS := 0.35
## Dense forest around the map: how far it reaches, distance between trees,
## how far it keeps from the walls, size of the pieces drawn at once.
const OUTER_REACH := 16.0
const OUTER_STEP := 4.2
const OUTER_KEEP := 2.5
const OUTER_CHUNK := 32.0
const OUTER_TREES := ["Pine_1", "Pine_2", "Pine_4", "DeadTree_1", "DeadTree_3"]
## Distance between trees in the walls between cells.
const WALL_STEP := 2.3
## Collision layer of the walls between cells (besides layer 1), which hide heroes from enemies.
const WALL_LAYER := 8
## Paths through a cell (centre to each opening) stay this free.
const PATH_WIDTH := 2.6

## Dark tints: the originals are made for sunny scenes.
const LEAF_TINT := Color(0.36, 0.42, 0.36)
const GRASS_TINT := Color(0.34, 0.37, 0.27)
const BARK_TINT := Color(0.55, 0.52, 0.52)
const STONE_TINT := Color(0.5, 0.52, 0.56)
const PROP_TINT := Color(0.46, 0.5, 0.52)

## { base, top, radius, meshes, faded, amount }
var trees: Array[Dictionary] = []
## Places blocked by trees and rocks inside the cells.
var obstacles: Array[Vector3] = []
## Walls between cells and around the map: [from, to], for the map.
var walls: Array[Array] = []

## Tests keep this area (x, z) free of trees and rocks. Empty in the game.
static var clear_area := Rect2()

static var _materials: Dictionary = {}
static var _faded_materials: Dictionary = {}


func build(rng: RandomNumberGenerator, map: ForestMap) -> void:
	var area := map.bounds()
	_ground(rng, area)
	_border(area)
	_camp()
	Village.new().build(self)
	var bushes: Array[Transform3D] = []
	for wall: Array in map.walls():
		walls.append(wall)
		_wall(rng, wall[0], wall[1], bushes)
	_many("Bush_Common", bushes)
	for cell: Vector2i in map.all_cells():
		_fill_cell(rng, map, cell)
	for cell: Vector2i in map.all_cells():
		_plants(rng, ForestMap.cell_rect(cell), 1.0)
	_plants(rng, ForestMap.VILLAGE, VILLAGE_PLANTS)
	_outer_forest(rng, map)


## A thick line of trees, rocks and bushes with an invisible wall inside, dense
## enough near the ground to look closed.
func _wall(rng: RandomNumberGenerator, from: Vector3, to: Vector3, bushes: Array[Transform3D]) -> void:
	var length := from.distance_to(to)
	var along := (to - from) / length
	var across := along.cross(Vector3.UP)
	var steps := maxi(roundi(length / WALL_STEP), 1)
	for i in steps + 1:
		var spot := from + along * (length * i / steps) + across * rng.randf_range(-0.7, 0.7)
		var is_tree := rng.randf() < 0.6
		var size := rng.randf()
		var turn := rng.randf() * TAU
		var variant := rng.randi()
		var stone := rng.randf() < 0.5
		var stone_spot := spot + along * rng.randf_range(-1.0, 1.0) + across * rng.randf_range(-1.0, 1.0)
		var stone_size := rng.randf_range(0.45, 0.7)
		for b in 2:
			var bush_spot := spot + along * rng.randf_range(-1.3, 1.3) + across * rng.randf_range(-1.2, 1.2)
			var bush := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.5))
			if not _kept_clear(bush_spot):
				bushes.append(Transform3D(bush, bush_spot))
		if _kept_clear(spot):
			continue
		if is_tree:
			_tree(spot, rng.randf() * 0.85, variant, 0.6 + size * 0.4, turn)
		else:
			_rock(spot, variant, lerpf(0.8, 1.15, size), turn)
		if stone:
			_rock(stone_spot, variant + 1, stone_size, turn + 1.0)
	var middle := (from + to) / 2.0
	if clear_area.intersects(Rect2(Vector2(minf(from.x, to.x), minf(from.z, to.z)) - Vector2.ONE, (Vector2(absf(to.x - from.x), absf(to.z - from.z)) + Vector2.ONE * 2.0))):
		return
	var body := _solid_box(Vector3(length + 1.0, 6, 1.6), middle + Vector3.UP * 3.0)
	body.basis = Basis(Vector3.UP, atan2(-along.z, along.x))
	body.collision_layer = 1 | WALL_LAYER


## Trees and rocks inside one cell, off the paths between its openings.
func _fill_cell(rng: RandomNumberGenerator, map: ForestMap, cell: Vector2i) -> void:
	var middle := ForestMap.center(cell)
	var kind: String = map.kinds[cell]
	var count: int = ForestMap.KINDS.get(kind, ForestMap.END_KIND).obstacles
	var rock_share := 0.65 if kind == "rocks" else 0.25
	var paths := map.openings(cell)
	var reach := ForestMap.CELL / 2.0 - 2.0
	for i in count:
		var spot := middle + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		var is_tree := rng.randf() >= rock_share
		var size := rng.randf()
		var turn := rng.randf() * TAU
		var tree_kind := rng.randf()
		var variant := rng.randi()
		if _kept_clear(spot) or spot.distance_to(middle) < ForestMap.OPEN_MIDDLE:
			continue
		if paths.any(func(gap: Vector3) -> bool:
				return Geometry3D.get_closest_point_to_segment(spot, middle, gap).distance_to(spot) < PATH_WIDTH):
			continue
		if is_tree:
			_tree(spot, tree_kind, variant, size, turn)
		else:
			_rock(spot, variant, lerpf(0.5, 0.85, size), turn)
		obstacles.append(spot)


static func _kept_clear(spot: Vector3) -> bool:
	return clear_area.has_point(Vector2(spot.x, spot.z))


## 0 = solid, 1 = invisible.
func fade_tree(tree: Dictionary, amount: float) -> void:
	for mesh: MeshInstance3D in tree.meshes:
		# Cut-out leaves would vanish at once, so faded trees use blended materials.
		if (amount > 0.0) != (mesh.transparency > 0.0):
			for surface in mesh.mesh.get_surface_count():
				var solid: BaseMaterial3D = _materials[mesh.mesh.surface_get_material(surface)]
				mesh.set_surface_override_material(surface, _faded(solid) if amount > 0.0 else solid)
		mesh.transparency = amount


func _random_spot(rng: RandomNumberGenerator, area: Rect2) -> Vector3:
	return Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))


func _ground(rng: RandomNumberGenerator, area: Rect2) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7fffffff
	noise.frequency = 0.01
	noise.fractal_octaves = 5
	var patches := NoiseTexture2D.new()
	patches.width = 512
	patches.height = 512
	patches.seamless = true
	patches.generate_mipmaps = true
	patches.noise = noise
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ground.gdshader")
	material.set_shader_parameter("patches", patches)
	for layer: Array in [["soil", "Ground106"], ["moss", "Ground037"]]:
		material.set_shader_parameter(layer[0] + "_color", load(PHOTOS + layer[1] + "_Color.jpg"))
		material.set_shader_parameter(layer[0] + "_normal", load(PHOTOS + layer[1] + "_NormalGL.jpg"))
	var plane := PlaneMesh.new()
	plane.size = area.size + Vector2.ONE * OUTER_REACH * 3.0
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = material
	var middle := Vector3(area.get_center().x, 0, area.get_center().y)
	mesh.position = middle
	add_child(mesh)
	_solid_box(Vector3(plane.size.x, 1, plane.size.y), middle + Vector3(0, -0.5, 0))


## Invisible walls around everything; the walls of trees and the fence normally
## stop heroes long before.
func _border(area: Rect2) -> void:
	var middle := Vector3(area.get_center().x, 0, area.get_center().y)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var half := (area.size.x if side % 2 == 0 else area.size.y) / 2.0
		var out := (area.size.y if side % 2 == 0 else area.size.x) / 2.0
		var wall := _solid_box(Vector3(half * 2.0 + 4.0, 6, 2), middle + turn * Vector3(0, 3, -out - 1.0))
		wall.basis = turn


## Dense trees outside the walls and the fence, drawn in pieces so that only
## what the camera sees is drawn. No shadows and nothing solid: nobody gets there.
func _outer_forest(rng: RandomNumberGenerator, map: ForestMap) -> void:
	var area := map.bounds().grow(OUTER_REACH)
	var inside: Array[Rect2] = [ForestMap.VILLAGE.grow(OUTER_KEEP + 1.0)]
	for cell: Vector2i in map.all_cells():
		inside.append(ForestMap.cell_rect(cell).grow(OUTER_KEEP))
	var chunks: Dictionary = {}
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var spot := Vector3(x + rng.randf_range(-1.6, 1.6), 0, z + rng.randf_range(-1.6, 1.6))
			var kind := rng.randi() % OUTER_TREES.size()
			var size := rng.randf_range(0.65, 1.0) if kind < 3 else rng.randf_range(0.4, 0.55)
			var turn := rng.randf() * TAU
			z += OUTER_STEP
			if inside.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(spot.x, spot.z))):
				continue
			var chunk := Vector3i(floori(spot.x / OUTER_CHUNK), floori(spot.z / OUTER_CHUNK), kind)
			if not chunks.has(chunk):
				chunks[chunk] = [] as Array[Transform3D]
			chunks[chunk].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), spot))
		x += OUTER_STEP
	for chunk: Vector3i in chunks:
		_many(OUTER_TREES[chunk.z], chunks[chunk])


func _camp() -> void:
	for item: Array in CAMP:
		var prop := _model(PROPS, item[0])
		prop.position = item[1]
		prop.rotation_degrees.y = item[2]
		add_child(prop)
		var bounds := _bounds(prop)
		var body := _solid_box(Vector3(bounds.size.x, 2.0, bounds.size.z), Vector3.ZERO)
		body.transform = prop.transform * Transform3D(Basis.IDENTITY,
				Vector3(bounds.get_center().x, 1.0, bounds.get_center().z))
	_campfire()


func _campfire() -> void:
	for i in 9:
		var stone := _model(NATURE, ROCKS[i % 3])
		stone.position = Vector3(0.75, 0, 0).rotated(Vector3.UP, i * TAU / 9.0)
		stone.rotation.y = i * 2.1
		stone.scale = Vector3.ONE * 0.11
		add_child(stone)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("241811")
	for i in 5:
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.06
		log_mesh.bottom_radius = 0.08
		log_mesh.height = 0.9
		log_mesh.radial_segments = 7
		var piece := MeshInstance3D.new()
		piece.mesh = log_mesh
		piece.material_override = bark
		piece.rotation = Vector3(0.85, i * TAU / 5.0, 0)
		piece.position = Vector3(0, 0.28, 0) + Basis(Vector3.UP, i * TAU / 5.0) * Vector3(0, 0, -0.22)
		add_child(piece)
	var flames := CPUParticles3D.new()
	flames.position.y = 0.25
	flames.amount = 55
	flames.lifetime = 0.8
	flames.preprocess = 1.0
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.25
	flames.direction = Vector3.UP
	flames.spread = 8.0
	flames.gravity = Vector3(0, 1.2, 0)
	flames.initial_velocity_min = 0.6
	flames.initial_velocity_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	flames.scale_amount_curve = shrink
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("ffc45e"), Color("c22a04")])
	flames.color_ramp = fade
	var drop := SphereMesh.new()
	drop.radius = 0.13
	drop.height = 0.34
	drop.radial_segments = 6
	drop.rings = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = Color(3.0, 1.5, 0.6)
	drop.material = glow
	flames.mesh = drop
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flames)
	add_child(FireLight.new())
	Sound.loop_at("campfire", self, 0.0, 3.0)
	var sparks := CPUParticles3D.new()
	sparks.position.y = 0.6
	sparks.amount = 14
	sparks.lifetime = 1.6
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.gravity = Vector3(0.2, 0.6, 0)
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.0
	var spark := SphereMesh.new()
	spark.radius = 0.014
	spark.height = 0.028
	spark.radial_segments = 4
	spark.rings = 2
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(5.0, 1.8, 0.4)
	spark.material = hot
	sparks.mesh = spark
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	_solid_cylinder(Vector3.ZERO, 0.85)


func _tree(pos: Vector3, kind: float, variant: int, size: float, turn: float) -> void:
	var entry: Dictionary = TREES[TREES.size() - 1]
	for candidate: Dictionary in TREES:
		if kind < candidate.chance:
			entry = candidate
			break
		kind -= candidate.chance
	var tree := _model(NATURE, entry.names[variant % entry.names.size()])
	tree.position = pos
	tree.rotation.y = turn
	tree.scale = Vector3.ONE * lerpf(entry.scale[0], entry.scale[1], size)
	add_child(tree)
	_solid_cylinder(pos, 0.32)
	var bounds := _bounds(tree)
	var meshes: Array[MeshInstance3D] = []
	meshes.assign(tree.find_children("*", "MeshInstance3D", true, false))
	trees.append({
		"base": pos + Vector3.UP * 0.5,
		"top": pos + Vector3.UP * bounds.end.y * tree.scale.y * 0.95,
		"radius": float(entry.crown), "meshes": meshes, "faded": false, "amount": 0.0,
	})


func _rock(pos: Vector3, variant: int, size: float, turn: float) -> void:
	var rock := _model(NATURE, ROCKS[variant % ROCKS.size()])
	rock.position = pos
	rock.rotation.y = turn
	rock.scale = Vector3.ONE * size
	add_child(rock)
	var center := rock.transform * _bounds(rock).get_center()
	_solid_cylinder(Vector3(center.x, 0, center.z), 1.35 * size)


## Plants of one part of the map, drawn together. In the village they keep off
## the houses, the road from the gate and the campfire.
func _plants(rng: RandomNumberGenerator, area: Rect2, share: float) -> void:
	var houses := Village.footprints()
	for plant: Array in PLANTS:
		var places: Array[Transform3D] = []
		for i in roundi(plant[1] * share * area.get_area() / PLANT_AREA):
			var spot := _random_spot(rng, area)
			var place := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(plant[2][0], plant[2][1]))
			if share < 1.0 and (spot.length() < 7.0 or (absf(spot.x) < 3.0 and spot.z < 0.0)
					or houses.any(func(house: Rect2) -> bool: return house.grow(0.3).has_point(Vector2(spot.x, spot.z)))):
				continue
			places.append(Transform3D(place, spot))
		_many(plant[0], places)


## Many copies of one model drawn at once, with all its materials.
func _many(model_name: String, places: Array[Transform3D], folder := NATURE, shadows := false) -> void:
	if places.is_empty():
		return
	var source := _model(folder, model_name)
	var instance: MeshInstance3D = source.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = instance.mesh
	if mesh.get_surface_count() > 1:
		# A copy that carries the darkened materials itself.
		var copy: ArrayMesh = mesh.duplicate()
		for surface in copy.get_surface_count():
			copy.surface_set_material(surface, instance.get_surface_override_material(surface))
		mesh = copy
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i] * instance.transform)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	if mesh.get_surface_count() == 1:
		node.material_override = instance.get_surface_override_material(0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	source.free()


## Loads a model and darkens its materials to fit the night.
static func _model(folder: String, model_name: String) -> Node3D:
	var root: Node3D = (load(folder + model_name + ".gltf") as PackedScene).instantiate()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if not _materials.has(original):
				var copy: BaseMaterial3D = original.duplicate()
				copy.albedo_color = _tint_for(original.resource_name)
				copy.roughness = 1.0
				copy.metallic *= 0.4
				if original.resource_name.begins_with("Bark"):
					_use_photo(copy, "Bark012", 0.45, Color(0.42, 0.38, 0.36))
				elif original.resource_name == "Rocks" or original.resource_name == "PathRocks":
					_use_photo(copy, "Rock030", 0.4 if original.resource_name == "Rocks" else 1.5, Color(0.62, 0.63, 0.65))
				_materials[original] = copy
			mesh.set_surface_override_material(surface, _materials[original])
	return root


static func _faded(solid: BaseMaterial3D) -> BaseMaterial3D:
	if not _faded_materials.has(solid):
		var copy: BaseMaterial3D = solid.duplicate()
		copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_faded_materials[solid] = copy
	return _faded_materials[solid]


## Replaces a painted surface with a photographed one, projected from the sides.
static func _use_photo(material: BaseMaterial3D, photo: String, texture_scale: float, tint: Color) -> void:
	material.albedo_texture = load(PHOTOS + photo + "_Color.jpg")
	material.albedo_color = tint
	material.vertex_color_use_as_albedo = false
	material.normal_enabled = true
	material.normal_texture = load(PHOTOS + photo + "_NormalGL.jpg")
	material.normal_scale = 1.2
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * texture_scale


static func _tint_for(material: String) -> Color:
	if material.begins_with("MI_"):
		return PROP_TINT
	if material.begins_with("Leaves"):
		return LEAF_TINT
	if material.begins_with("Grass"):
		return GRASS_TINT
	if material.begins_with("Bark"):
		return BARK_TINT
	return STONE_TINT


## Bounds of all meshes in the model's own space, before its scale.
static func _bounds(model: Node3D) -> AABB:
	var result := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var to_model := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != model:
			to_model = node.transform * to_model
			node = node.get_parent()
		var box := to_model * mesh.mesh.get_aabb()
		result = box if result.size == Vector3.ZERO else result.merge(box)
	return result


func block(pos: Vector3, radius: float) -> void:
	_solid_cylinder(pos, radius)


func _solid_cylinder(pos: Vector3, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 3.0
	_solid(shape, pos + Vector3.UP * 1.5)


func _solid_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _solid(shape, pos)


func _solid(shape: Shape3D, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	add_child(body)
	return body
