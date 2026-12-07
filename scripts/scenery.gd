class_name Scenery
extends Node3D
## Builds the look of the world from its layout (ForestMap): ground, walls of
## trees and rocks between the cells, trees and rocks inside them, plants, the
## dense forest around everything and the village (Village). Everything comes
## from the given random generator, so all players see the same.

const PHOTOS := "res://assets/textures/"
const NATURE := "res://assets/nature/"
const PROPS := "res://assets/props/"
const CHESTS := "res://assets/props/chests/"
## Forest from this level on gets the chests bound in iron.
const HEAVY_CHEST_LEVEL := 3
## The cave opens this way (towards the camera); its chest stands here from the middle.
const CAVE_OPENING := Vector3(0.70710678, 0, 0.70710678)
const CAVE_CHEST := Vector3(-0.8, 0, -0.8)
## No plants this close to a chest.
const CHEST_CLEAR := 1.8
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
## Plants are counted for this much ground (m²) and scaled to each part.
const PLANT_AREA := 3600.0
## The village has fewer plants: people walk there.
const VILLAGE_PLANTS := 0.35
## Wild plants on the fields, where the ground was tilled.
const FIELD_PLANTS := 0.55
## Crops of a field: the plant, its straw tint, rows apart, plants apart in a row.
const CROP := "Grass_Wispy_Tall"
const CROP_TINT := Color(2.5, 1.95, 0.8)
const CROP_ROWS := 1.3
const CROP_STEP := 0.45
## Burned patches in a field: how many, radius.
const BURNED := [1, 3]
const BURNED_RADIUS := [3.0, 7.0]
## Dense forest around the map: how far it reaches, distance between trees,
## how far it keeps from the walls, size of the pieces drawn at once.
const OUTER_REACH := 16.0
const OUTER_STEP := 4.2
const OUTER_KEEP := 2.5
const OUTER_CHUNK := 32.0
const OUTER_TREES := ["Pine_1", "Pine_2", "Pine_4", "DeadTree_1", "DeadTree_3"]
## Distance between trees in the walls between cells.
const WALL_STEP := 2.5
## Trees or rocks in one clump inside a cell, and how far they spread.
const CLUMP := [1, 4]
const CLUMP_SPREAD := 2.6
## Rocks of the cave around its middle.
const CAVE_ROCKS := 11
const WAYPOINT_COLOR := Color(0.45, 0.7, 1.0)
## Runes of a waypoint not found yet: plain carved stone.
const WAYPOINT_DARK := Color(0.2, 0.22, 0.26)
const WAYPOINT_SHINE := 2.6
## Collision layer of the walls between cells (besides layer 1), which hide heroes from enemies.
const WALL_LAYER := 8
## Paths through a cell (centre to each opening) stay this free.
const PATH_WIDTH := 2.6
## Trees and rocks keep this far from the middle of the trail, plants this far.
const TRAIL_CLEAR := 4.5
const TRAIL_PLANTS := 1.8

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
## Groups of trees and rocks for the map: [middle, radius].
var clumps: Array[Array] = []
## Walls between cells and around the map: [from, to], for the map.
var walls: Array[Array] = []
## Index of a chest among the map's points of interest (or "cave") -> its model.
var chests: Dictionary = {}

## Tests keep this area (x, z) free of trees and rocks. Empty in the game.
static var clear_area := Rect2()

static var _materials: Dictionary = {}
static var _faded_materials: Dictionary = {}

var _map: ForestMap


func build(rng: RandomNumberGenerator, map: ForestMap) -> void:
	_map = map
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
	var fences := map.fences()
	walls.append_array(fences)
	Village.new().fence_lines(self, fences)
	for index in map.pois.size():
		_poi(map.pois[index], index, map)
	if map.cave_spot.is_finite():
		_cave(rng, map.cave_spot)
	for point: Dictionary in map.waypoints():
		_waypoint(point.pos)
	for cell: Vector2i in map.all_cells():
		_fill_cell(rng, map, cell)
	var crops: Array[Transform3D] = []
	for cell: Vector2i in map.all_cells():
		if map.kinds[cell] == "field":
			_crops(rng, map, cell, crops)
	_many(CROP, crops, NATURE, false, CROP_TINT)
	for cell: Vector2i in map.all_cells():
		_plants(rng, ForestMap.cell_rect(cell), FIELD_PLANTS if map.area.get(cell) == "fields" else 1.0)
	_plants(rng, ForestMap.VILLAGE, VILLAGE_PLANTS, true)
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


## Clumps of trees and rocks inside one cell, off the paths between its
## openings, the groups, the things to find, the cave and the waypoints.
func _fill_cell(rng: RandomNumberGenerator, map: ForestMap, cell: Vector2i) -> void:
	var middle := ForestMap.center(cell)
	var kind: String = map.kinds[cell]
	var known: Dictionary = {"end": ForestMap.END_KIND, "cave": ForestMap.CAVE_KIND, "barn": ForestMap.BARN_KIND}
	known.merge(ForestMap.FIELD_KINDS)
	var count: int = known.get(kind, ForestMap.KINDS.get(kind, ForestMap.END_KIND)).obstacles
	var rock_share := 0.65 if kind in ["rocks", "cave"] else 0.5 if map.area.get(cell) == "fields" else 0.25
	var reach := ForestMap.CELL / 2.0 - 3.0
	var keep_off: Array[Array] = []
	for pack: Dictionary in map.packs:
		keep_off.append([pack.pos, 4.0])
	for poi: Dictionary in map.pois:
		keep_off.append([poi.pos, 7.0])
	for point: Dictionary in map.waypoints():
		keep_off.append([point.pos, 5.0])
	if map.cave_spot.is_finite():
		keep_off.append([map.cave_spot + Vector3(4, 0, 4), ForestMap.CAVE_RADIUS + 7.0])
	for i in count:
		var spot := middle + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		var pieces := rng.randi_range(CLUMP[0], CLUMP[1])
		var rocky := rng.randf() < rock_share
		var placed: Array[Vector3] = []
		for piece in pieces:
			var here := spot + Vector3(rng.randf_range(-CLUMP_SPREAD, CLUMP_SPREAD), 0, rng.randf_range(-CLUMP_SPREAD, CLUMP_SPREAD)) * (0.0 if piece == 0 else 1.0)
			var is_tree := rng.randf() >= (0.8 if rocky else 0.15)
			var size := rng.randf()
			var turn := rng.randf() * TAU
			var tree_kind := rng.randf()
			var variant := rng.randi()
			if _kept_clear(here) or here.distance_to(middle) < ForestMap.OPEN_MIDDLE or map.on_way(cell, here, PATH_WIDTH) \
					or map.trail_distance(here) < TRAIL_CLEAR \
					or keep_off.any(func(spot_radius: Array) -> bool: return here.distance_to(spot_radius[0]) < spot_radius[1]):
				continue
			if is_tree:
				_tree(here, tree_kind, variant, size, turn)
			else:
				_rock(here, variant, lerpf(0.5, 0.95, size), turn)
			obstacles.append(here)
			placed.append(here)
		if not placed.is_empty():
			var clump_middle := Vector3.ZERO
			for here: Vector3 in placed:
				clump_middle += here / placed.size()
			var radius := 1.3
			for here: Vector3 in placed:
				radius = maxf(radius, here.distance_to(clump_middle) + 1.3)
			clumps.append([clump_middle, radius])


## Rows of grain over a field, across the cell one way or the other, leaving
## the trail, the openings, the places of things and a few burned patches free.
func _crops(rng: RandomNumberGenerator, map: ForestMap, cell: Vector2i, crops: Array[Transform3D]) -> void:
	var rect := ForestMap.cell_rect(cell).grow(-2.0)
	var across_x := rng.randf() < 0.5
	var burned: Array[Array] = []
	for i in rng.randi_range(BURNED[0], BURNED[1]):
		burned.append([_random_spot(rng, rect), rng.randf_range(BURNED_RADIUS[0], BURNED_RADIUS[1])])
	var keep_off: Array[Array] = burned.duplicate()
	for poi: Dictionary in map.pois:
		keep_off.append([poi.pos, 7.5])
	for point: Dictionary in map.waypoints():
		keep_off.append([point.pos, 3.5])
	var length := rect.size.x if across_x else rect.size.y
	var depth := rect.size.y if across_x else rect.size.x
	var row := CROP_ROWS / 2.0
	while row < depth:
		var step := rng.randf() * CROP_STEP
		while step < length:
			var offset := Vector2(step, row) if across_x else Vector2(row, step)
			var spot := Vector3(rect.position.x + offset.x + rng.randf_range(-0.15, 0.15), 0,
					rect.position.y + offset.y + rng.randf_range(-0.15, 0.15))
			var place := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.42, 0.6))
			step += CROP_STEP
			if _kept_clear(spot) or map.trail_distance(spot) < TRAIL_PLANTS + 0.6 or map.on_way(cell, spot, 1.2) \
					or keep_off.any(func(spot_radius: Array) -> bool: return spot.distance_to(spot_radius[0]) < spot_radius[1]):
				continue
			crops.append(Transform3D(place, spot))
		row += CROP_ROWS


## A cabin, an abandoned wagon, a chest worth opening, a burned farm or the tithe barn.
func _poi(poi: Dictionary, index: int, map: ForestMap) -> void:
	match poi.kind:
		"farm":
			var ruin_rng := RandomNumberGenerator.new()
			ruin_rng.seed = hash(poi.pos)
			Village.new().ruin(self, poi.pos, poi.turn, ruin_rng)
			_prop(PROPS, "Barrel", poi.pos + Vector3(4.2, 0, 2.6), 0.0)
			_prop(PROPS, "Bucket_Wooden_1", poi.pos + Vector3(3.6, 0, 3.8), 30.0, false)
		"barn":
			Village.new().barn(self, poi.pos)
		"cabin":
			var village := Village.new()
			village.cabin(self, poi.pos, poi.turn)
		"wagon":
			_prop(Village.VILLAGE, "Prop_Wagon", poi.pos, poi.turn + 15.0)
			_prop(Village.VILLAGE, "Prop_Crate", poi.pos + Vector3(2.4, 0, 1.2), poi.turn)
			_prop(PROPS, "Barrel", poi.pos + Vector3(-1.6, 0, 2.2), 0.0)
			_prop(PROPS, "Bag", poi.pos + Vector3(1.2, 0, 2.6), 40.0, false)
		"chest":
			_forest_chest(poi.pos, poi.turn, index, map.level_at(poi.pos) >= HEAVY_CHEST_LEVEL)
			_rock(poi.pos + Vector3(-1.8, 0, -1.4), 1, 0.55, 0.4)
			var glow := OmniLight3D.new()
			glow.position = poi.pos + Vector3(0, 1.2, 0)
			glow.light_color = Color(1.0, 0.8, 0.45)
			glow.light_energy = 0.7
			glow.omni_range = 4.0
			add_child(glow)


## Own chests of the forest (Kimi): mossy and rotting near the village, bound
## in iron deeper in. The lid opens with the model's own animation.
func _forest_chest(pos: Vector3, turn: float, index: Variant, heavy: bool) -> void:
	var chest: Node3D = (load(CHESTS + ("ForestChest_Heavy" if heavy else "ForestChest_Mossy") + ".glb") as PackedScene).instantiate()
	chest.position = pos
	chest.rotation_degrees.y = turn
	add_child(chest)
	chests[index] = chest
	var bounds := _bounds(chest)
	var body := _solid_box(Vector3(bounds.size.x, 2.0, bounds.size.z), Vector3.ZERO)
	body.transform = chest.transform * Transform3D(Basis.IDENTITY,
			Vector3(bounds.get_center().x, 1.0, bounds.get_center().z))


## Lifts the lid of an opened chest (an index of the map's points, or "cave").
func open_chest(index: Variant) -> void:
	var chest: Node3D = chests.get(index)
	if chest == null or chest.has_meta("open"):
		return
	chest.set_meta("open", true)
	var player := chest.find_children("*", "AnimationPlayer", true, false)
	if not player.is_empty():
		(player[0] as AnimationPlayer).play("Open")


## The bear's den: a ring of large rocks open to the south-east (towards the
## camera), dark ground inside and the faint shine of the ring.
func _cave(rng: RandomNumberGenerator, middle: Vector3) -> void:
	var opening := CAVE_OPENING
	# The chest with the monk's ring, its front to the opening; the she-bear
	# guards it and it opens when she dies.
	_forest_chest(middle + CAVE_CHEST, rad_to_deg(atan2(opening.x, opening.z)), "cave", true)
	for i in CAVE_ROCKS:
		var direction := Vector3(0, 0, 1).rotated(Vector3.UP, i * TAU / CAVE_ROCKS)
		if direction.dot(opening) > 0.45:
			continue
		var spot := middle + direction * ForestMap.CAVE_RADIUS * rng.randf_range(0.9, 1.1)
		_rock(spot, i, rng.randf_range(1.6, 2.2), rng.randf() * TAU)
		obstacles.append(spot)
		if direction.dot(opening) < -0.3:
			# A second row and rocks on top make the back look like a hill.
			_rock(spot + direction * 2.2 + Vector3.UP * 0.6, i + 1, rng.randf_range(1.8, 2.4), rng.randf() * TAU)
	clumps.append([middle - opening * 1.5, ForestMap.CAVE_RADIUS + 1.0])
	var floor := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = ForestMap.CAVE_RADIUS * 0.85
	disc.bottom_radius = ForestMap.CAVE_RADIUS * 0.85
	disc.height = 0.02
	floor.mesh = disc
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.045, 0.04)
	dark.roughness = 1.0
	floor.material_override = dark
	floor.position = middle + Vector3.UP * 0.01
	add_child(floor)
	_prop(PROPS, "Bag", middle + Vector3(-1.5, 0, -1.2), 70.0, false)
	_prop(PROPS, "Shield_Wooden", middle + Vector3(1.2, 0.05, -1.8), 20.0, false)
	var shine := OmniLight3D.new()
	shine.position = middle + Vector3(0.6, 0.6, 0.6)
	shine.light_color = Color(1.0, 0.85, 0.5)
	shine.light_energy = 0.8
	shine.omni_range = 3.5
	add_child(shine)


## Lights of the waypoints in the order of ForestMap.waypoints(): the ring of
## runes and the lamp above it, dark until the local hero finds the stone.
var _waypoint_glow: Array[Array] = []


## Lights up (or puts out) the runes of a waypoint, softly.
func light_waypoint(index: int, lit: bool) -> void:
	if index >= _waypoint_glow.size():
		return
	var glow: StandardMaterial3D = _waypoint_glow[index][0]
	var light: OmniLight3D = _waypoint_glow[index][1]
	if light.visible == lit:
		return
	light.visible = lit
	var tween := create_tween().set_parallel()
	tween.tween_property(glow, "albedo_color", WAYPOINT_COLOR if lit else WAYPOINT_DARK, 0.8)
	tween.tween_property(glow, "emission_energy_multiplier", WAYPOINT_SHINE if lit else 0.0, 0.8)
	if lit:
		light.light_energy = 0.0
		tween.tween_property(light, "light_energy", 1.2, 0.8)


## A waypoint: a round stone with a ring of runes that glows once it is found.
func _waypoint(pos: Vector3) -> void:
	var stone := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.5
	disc.bottom_radius = 1.7
	disc.height = 0.3
	disc.radial_segments = 20
	stone.mesh = disc
	var rock := StandardMaterial3D.new()
	_use_photo(rock, "Rock030", 0.6, Color(0.5, 0.52, 0.56))
	rock.roughness = 1.0
	stone.material_override = rock
	stone.position = pos + Vector3.UP * 0.12
	add_child(stone)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.1
	torus.rings = 24
	ring.mesh = torus
	# Lit: bright, unlit-looking runes; dark: carved stone with no glow.
	var glow := StandardMaterial3D.new()
	glow.albedo_color = WAYPOINT_DARK
	glow.roughness = 0.9
	glow.emission_enabled = true
	glow.emission = WAYPOINT_COLOR
	glow.emission_energy_multiplier = 0.0
	ring.material_override = glow
	ring.scale = Vector3(1, 0.15, 1)
	ring.position = pos + Vector3.UP * 0.29
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	for i in 4:
		_rock(pos + Vector3(2.3, 0, 0).rotated(Vector3.UP, PI / 4.0 + i * PI / 2.0), i, 0.32, i * 1.3)
	var light := OmniLight3D.new()
	light.position = pos + Vector3.UP * 1.2
	light.light_color = WAYPOINT_COLOR
	light.light_energy = 1.2
	light.omni_range = 6.0
	light.visible = false
	add_child(light)
	_waypoint_glow.append([glow, light])
	_solid_cylinder(pos + Vector3.DOWN * 1.3, 1.6)


## One prop, solid unless told otherwise.
func _prop(folder: String, model_name: String, pos: Vector3, turn: float, solid := true) -> void:
	var prop := _model(folder, model_name)
	prop.position = pos
	prop.rotation_degrees.y = turn
	add_child(prop)
	if solid:
		var bounds := _bounds(prop)
		var body := _solid_box(Vector3(bounds.size.x, 2.0, bounds.size.z), Vector3.ZERO)
		body.transform = prop.transform * Transform3D(Basis.IDENTITY,
				Vector3(bounds.get_center().x, 1.0, bounds.get_center().z))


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
	var fire := Village.campfire()
	material.set_shader_parameter("camp_center", Vector2(fire.x, fire.z))
	_trail_texture(material, area)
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


## The trail drawn into a picture of the area, a pixel per metre: bright on the
## trail, fading out at its edge. The ground shader lays bare soil there.
func _trail_texture(material: ShaderMaterial, area: Rect2) -> void:
	var origin := area.position.floor()
	var size := Vector2i(ceili(area.size.x) + 1, ceili(area.size.y) + 1)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var half := ForestMap.TRAIL_WIDTH / 2.0
	for y in size.y:
		for x in size.x:
			var distance := _map.trail_distance(Vector3(origin.x + x + 0.5, 0, origin.y + y + 0.5))
			if distance < half + 1.5:
				var bright := clampf((half + 1.5 - distance) / 2.0, 0.0, 1.0)
				image.set_pixel(x, y, Color(bright, bright, bright))
	material.set_shader_parameter("trail", ImageTexture.create_from_image(image))
	material.set_shader_parameter("trail_origin", origin)
	material.set_shader_parameter("trail_size", Vector2(size))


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


## The campfire burns where the village scene puts it; the things around it
## stand in its group Camp. Heroes appear between them (World.spawn_point), so
## they keep off the four main directions.
func _camp() -> void:
	var fire := Node3D.new()
	fire.position = Village.campfire()
	add_child(fire)
	_campfire(fire)


func _campfire(fire: Node3D) -> void:
	for i in 9:
		var stone := _model(NATURE, ROCKS[i % 3])
		stone.position = Vector3(0.75, 0, 0).rotated(Vector3.UP, i * TAU / 9.0)
		stone.rotation.y = i * 2.1
		stone.scale = Vector3.ONE * 0.11
		fire.add_child(stone)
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
		fire.add_child(piece)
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
	fire.add_child(flames)
	fire.add_child(FireLight.new())
	Sound.loop_at("campfire", fire, 0.0, 3.0)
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
	fire.add_child(sparks)
	_solid_cylinder(fire.position, 0.85)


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
func _plants(rng: RandomNumberGenerator, area: Rect2, share: float, village := false) -> void:
	var houses := Village.footprints()
	for plant: Array in PLANTS:
		var places: Array[Transform3D] = []
		for i in roundi(plant[1] * share * area.get_area() / PLANT_AREA):
			var spot := _random_spot(rng, area)
			var place := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(plant[2][0], plant[2][1]))
			if village and (spot.distance_to(Village.campfire()) < 7.0 or (absf(spot.x) < 3.0 and spot.z < 0.0)
					or houses.any(func(house: Rect2) -> bool: return house.grow(0.3).has_point(Vector2(spot.x, spot.z)))):
				continue
			# Nothing grows on the trail or through a chest.
			if _map and _map.trail_distance(spot) < TRAIL_PLANTS:
				continue
			if chests.values().any(func(chest: Node3D) -> bool: return chest.position.distance_to(spot) < CHEST_CLEAR):
				continue
			places.append(Transform3D(place, spot))
		_many(plant[0], places)


## Many copies of one model drawn at once, with all its materials.
func _many(model_name: String, places: Array[Transform3D], folder := NATURE, shadows := false, tint := Color.WHITE) -> void:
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
		if tint != Color.WHITE:
			var tinted: BaseMaterial3D = node.material_override.duplicate()
			tinted.albedo_color *= tint
			node.material_override = tinted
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
				elif original.resource_name.begins_with("Leaves"):
					_photo_detail(copy, "Ground037", 2.6)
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


## Keeps the painted cut-out shape of leaves but lays a photographed surface over
## it, so crowns stop looking like plastic.
static func _photo_detail(material: BaseMaterial3D, photo: String, texture_scale: float) -> void:
	material.detail_enabled = true
	material.detail_albedo = load(PHOTOS + photo + "_Color.jpg")
	material.detail_normal = load(PHOTOS + photo + "_NormalGL.jpg")
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	material.uv2_triplanar = true
	material.uv2_scale = Vector3.ONE * texture_scale
	material.normal_scale = 1.2
	# Multiplying by the photo darkens; the tint makes up for it.
	material.albedo_color = LEAF_TINT * 2.4
	material.normal_enabled = true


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
