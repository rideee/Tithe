@tool
class_name Village
extends RefCounted
## The village south of the forest. Its layout (houses, people, things, pens,
## lights, campfire) is the scene scenes/village.tscn, edited in Godot like any scene;
## this class reads it and builds the village. The fence with its gate to the
## north is built in code.
##
## The camera looks from the south-east, so a house hides what stands close
## north-west of it; the village test checks that no person stands there.

const SCENE := "res://scenes/village.tscn"
const VILLAGE := "res://assets/village/"
const PROPS := "res://assets/props/"
## Height of the walls, where roofs and gables start.
const WALL_TOP := 3.12
## Half of the opening in the northern fence.
const GATE_HALF := 4.0
const FENCE_STEP := 2.0
## The monk waits by the gate: a hero coming this close to the gate for the
## first time hears him call.
const MONK_GREETING := 4.5
## A talk the monk starts himself stays open this far, so a hero walking out of the gate can read it.
const GREETING_REACH := 16.0
## Looks of the village animals (AnimalModel).
const ANIMALS := {
	"cow": {"animal": "Cow", "scale": 0.33, "tint": Color(0.72, 0.68, 0.64), "patches": 0.4, "patch_color": Color(0.86, 0.83, 0.76)},
	"bull": {"animal": "Bull", "scale": 0.36, "tint": Color(0.62, 0.56, 0.52)},
	"horse": {"animal": "Horse", "scale": 0.36, "tint": Color(0.66, 0.6, 0.56)},
}
const DOOR_LIGHT := Color(1.0, 0.7, 0.4)
## Defaults preserve the original layout if an older scene has no markers.
const DEFAULT_SPAWNS: Array[Vector3] = [
	Vector3(3, 0.1, 0), Vector3(0, 0.1, -3), Vector3(-3, 0.1, 0), Vector3(0, 0.1, 3),
]
const DEFAULT_PORTALS: Array[Vector3] = [
	Vector3(6.3, 0, 0.6), Vector3(0.9, 0, 6.4), Vector3(-3.7, 0, 6.3), Vector3(-1.9, 0, -6.0),
]

## The layout read from the scene once: lists of houses, people, things, pens,
## lights and movable gameplay markers.
static var _layout: Dictionary = {}

var _scenery: Scenery


## Houses: pos, turn (radians, 0 = front to the south), size (width along the
## front x depth), walls, chimney, lamp (0 = none).
static func houses() -> Array:
	return _read().houses


## People: kind, pos, turn (they look towards their -Z), lean, maybe idle.
static func people() -> Array:
	return _read().people


## Things: model, folder, place (Transform3D), solid, stash, camp.
static func things() -> Array:
	return _read().things


## Pens: rect (x, z) and animals.
static func pens() -> Array:
	return _read().pens


## Where the elder waits for a new hero by the campfire ({} when nowhere).
static func welcome_spot() -> Dictionary:
	return _read().welcome


## Where the campfire burns.
static func campfire() -> Vector3:
	return _read().campfire


## Where the village waypoint stands.
static func waypoint() -> Vector3:
	return _read().waypoint


## Where a hero appears, independently of the campfire.
static func spawn_point(slot: int) -> Vector3:
	return _read().spawns.get(slot, campfire() + DEFAULT_SPAWNS[slot])


## Where a player's camp portal opens, independently of the campfire.
static func portal_point(slot: int) -> Vector3:
	return _read().portals.get(slot, campfire() + DEFAULT_PORTALS[slot])


## Where the stash chest stands.
static func stash_position() -> Vector3:
	for thing: Dictionary in things():
		if thing.stash:
			return thing.place.origin
	return Vector3.ZERO


static func _read() -> Dictionary:
	if not _layout.is_empty():
		return _layout
	_layout = {"houses": [], "people": [], "things": [], "pens": [], "lights": [],
			"campfire": Vector3.ZERO, "waypoint": ForestMap.VILLAGE_WAYPOINT, "spawns": {}, "portals": {}, "welcome": {}}
	var root: Node3D = (load(SCENE) as PackedScene).instantiate()
	for node: Node in root.find_children("*", "", true, false):
		if node is VillageHouse:
			_layout.houses.append(node.data())
		elif node is VillagePerson and node.welcome:
			_layout.welcome = node.data()
		elif node is VillagePerson:
			_layout.people.append(node.data())
		elif node is VillageThing:
			var thing: Dictionary = node.data()
			# Things by the campfire stand even where tests keep the ground clear.
			thing.camp = node.get_parent().name == "Camp"
			_layout.things.append(thing)
		elif node is VillagePen:
			_layout.pens.append(node.data())
		elif node is VillageCampfire:
			_layout.campfire = node.position
		elif node is VillageMarker:
			if node.kind == 0:
				_layout.waypoint = node.position
			elif node.kind <= 4:
				_layout.spawns[node.kind - 1] = node.position
			else:
				_layout.portals[node.kind - 5] = node.position
		elif node is OmniLight3D:
			_layout.lights.append([node.position, node.light_color, node.light_energy, node.omni_range])
	root.free()
	return _layout


func build(scenery: Scenery) -> void:
	_scenery = scenery
	var lights: Array = _read().lights.duplicate()
	for house: Dictionary in houses():
		if _blocked(_footprint(house)):
			continue
		_house(house)
		if house.lamp > 0.0:
			lights.append([_place(house) * Vector3(0, 2.6, house.size.y / 2.0 + 0.8), DOOR_LIGHT, house.lamp, 7.0 if house.lamp > 1.0 else 6.0])
	_fence()
	for pen: Dictionary in pens():
		_pen(pen.rect)
	for thing: Dictionary in things():
		if thing.camp or not Scenery._kept_clear(thing.place.origin):
			_thing(thing.model, thing.folder, thing.place, thing.solid)
	# Small warm lights without shadows: they are cheap.
	for light: Array in lights:
		var lamp := OmniLight3D.new()
		lamp.position = light[0]
		lamp.light_color = light[1]
		lamp.light_energy = light[2]
		lamp.omni_range = light[3]
		scenery.add_child(lamp)


## Houses seen from above (x, z), for the map.
static func footprints() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for house: Dictionary in houses():
		result.append(_footprint(house))
	return result


## Corners of a house seen from above (x, z), for the maps.
static func outline(house: Dictionary) -> PackedVector2Array:
	var corners := PackedVector2Array()
	var half := Vector2(house.size.x, house.size.y) / 2.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var spot := _place(house) * Vector3(corner.x * half.x, 0, corner.y * half.y)
		corners.append(Vector2(spot.x, spot.z))
	return corners


## Where a house stands and how it is turned.
static func _place(house: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, house.turn), house.pos)


static func _footprint(house: Dictionary) -> Rect2:
	var corners := outline(house)
	var area := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		area = area.expand(corner)
	return area


static func _blocked(area: Rect2) -> bool:
	return Scenery.clear_area.intersects(area)


## Fence pieces around a rectangle (x, z), two metres each.
static func fence_around(rect: Rect2, gate_half := -1.0) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var x := rect.position.x + FENCE_STEP / 2.0
	while x < rect.end.x:
		if absf(x) > gate_half:
			places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, rect.position.y)))
		places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, rect.end.y)))
		x += FENCE_STEP
	var z := rect.position.y + FENCE_STEP / 2.0
	while z < rect.end.y:
		for side: float in [rect.position.x, rect.end.x]:
			places.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(side, 0, z)))
		z += FENCE_STEP
	return places


## The village fence, open to the north by the gate.
static func village_fence() -> Array[Transform3D]:
	return fence_around(ForestMap.VILLAGE, GATE_HALF)


## Walls on a grid of two metres, corners, a door in the front, windows, the
## roof and its two gables, put under root as the house stands at its origin.
static func house_parts(root: Node3D, house: Dictionary) -> void:
	var width: int = house.size.x
	var depth: int = house.size.y
	var walls := "Wall_%s_" % house.walls
	# Front, back, east and west side: middle, direction along the wall, turn, pieces.
	var sides := [
		[Vector3(0, 0, depth / 2.0), Vector3.RIGHT, 0.0, width / 2],
		[Vector3(0, 0, -depth / 2.0), Vector3.LEFT, PI, width / 2],
		[Vector3(width / 2.0, 0, 0), Vector3.FORWARD, PI / 2.0, depth / 2],
		[Vector3(-width / 2.0, 0, 0), Vector3.BACK, -PI / 2.0, depth / 2],
	]
	for s in sides.size():
		var side: Array = sides[s]
		for i in side[3]:
			var place := Transform3D(Basis(Vector3.UP, side[2]),
					side[0] + side[1] * (-side[3] + 1.0 + i * 2.0))
			if s == 0 and i == side[3] / 2:
				_part(root, walls + "Door_Round", place)
				_part(root, "Door_1_Round", place * Transform3D(Basis.IDENTITY, Vector3(-0.52, 0, -0.11)))
			elif (i + s) % 2 == 0:
				_part(root, walls + "Window_Wide_Round", place)
				_part(root, "Window_Wide_Round1", place)
				_part(root, "WindowShutters_Wide_Round_Open", place)
			else:
				_part(root, walls + "Straight", place)
	for x: float in [-width / 2.0, width / 2.0]:
		for z: float in [-depth / 2.0, depth / 2.0]:
			_part(root, "Corner_Exterior_Wood", Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
	_part(root, "Roof_RoundTiles_%dx%d" % [width, depth], Transform3D(Basis.IDENTITY, Vector3(0, WALL_TOP, 0)))
	_part(root, "Roof_Front_Brick%d" % width, Transform3D(Basis.IDENTITY, Vector3(0, WALL_TOP, depth / 2.0)))
	_part(root, "Roof_Front_Brick%d" % width, Transform3D(Basis(Vector3.UP, PI), Vector3(0, WALL_TOP, -depth / 2.0)))
	if house.chimney:
		_part(root, "Prop_Chimney", Transform3D(Basis.IDENTITY, Vector3(width / 2.0 - 0.7, WALL_TOP, -depth / 4.0)))


func _house(house: Dictionary) -> void:
	var root := Node3D.new()
	root.transform = _place(house)
	_scenery.add_child(root)
	house_parts(root, house)
	var body := _scenery._solid_box(Vector3(house.size.x, 4.0, house.size.y), Vector3.ZERO)
	body.transform = root.transform * Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0))
	# Houses never fade: the layout keeps them from hiding anyone.


## A lonely cabin in the forest, its front to the south or the east.
func cabin(scenery: Scenery, pos: Vector3, turn: float) -> void:
	_scenery = scenery
	var south := fposmod(turn, 180.0) < 45.0
	_house({"pos": pos, "turn": 0.0 if south else PI / 2.0, "size": Vector2i(4, 6), "walls": "Plaster", "chimney": true})
	var back := Vector3(-3.6, 0, -2.8) if south else Vector3(-2.8, 0, -3.6)
	_thing("Barrel", PROPS, Transform3D(Basis.IDENTITY, pos + back), true)
	_thing("Crate_Wooden", PROPS, Transform3D(Basis(Vector3.UP, deg_to_rad(25.0)), pos + back + Vector3(1.2, 0, -0.4)), true)


## The tithe barn of the order on the fields: a big brick house, its door to the
## south, with crates and a cart of the taken tithe before it.
func barn(scenery: Scenery, pos: Vector3) -> void:
	_scenery = scenery
	_house({"pos": pos, "turn": 0.0, "size": Vector2i(6, 8), "walls": "UnevenBrick", "chimney": false})
	_thing("Stall_Cart_Empty", PROPS, Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)), pos + Vector3(5.2, 0, 3.0)), true)
	_thing("FarmCrate_Apple", PROPS, Transform3D(Basis.IDENTITY, pos + Vector3(-4.2, 0, 3.4)), true)
	_thing("FarmCrate_Carrot", PROPS, Transform3D(Basis(Vector3.UP, 0.4), pos + Vector3(-4.4, 0, 2.0)), true)
	_thing("Barrel", PROPS, Transform3D(Basis.IDENTITY, pos + Vector3(-4.0, 0, -1.0)), true)
	_thing("Bag", PROPS, Transform3D(Basis(Vector3.UP, 1.1), pos + Vector3(4.2, 0, 5.2)), false)


## A burned farm: what is left of the walls of a house, black, without a roof,
## with fallen beams, faint embers and smoke. The layout of the ruin comes from rng.
func ruin(scenery: Scenery, pos: Vector3, turn: float, rng: RandomNumberGenerator) -> void:
	_scenery = scenery
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(roundf(turn / 90.0) * 90.0)
	scenery.add_child(root)
	var size := Vector2i(4, 6) if rng.randf() < 0.5 else Vector2i(6, 6)
	for place: Transform3D in ruin_parts(root, size, rng):
		var body := scenery._solid_box(Vector3(FENCE_STEP, 3.0, 0.4), Vector3.ZERO)
		body.transform = root.transform * place * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.11, 0.095, 0.085)
	black.roughness = 1.0
	for beam in rng.randi_range(2, 4):
		var piece := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(rng.randf_range(2.5, 4.5), 0.22, 0.22)
		piece.mesh = mesh
		piece.position = Vector3(rng.randf_range(-1.2, 1.2), 0.25, rng.randf_range(-2.0, 2.0))
		piece.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		root.add_child(piece)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = black
	var embers := OmniLight3D.new()
	embers.position = Vector3(rng.randf_range(-1.0, 1.0), 0.4, rng.randf_range(-1.0, 1.0))
	embers.light_color = Color(1.0, 0.42, 0.15)
	embers.light_energy = 0.9
	embers.omni_range = 3.2
	root.add_child(embers)
	var smoke := CPUParticles3D.new()
	smoke.position = embers.position
	smoke.amount = 14
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.8
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.25, 0.35, 0)
	smoke.initial_velocity_min = 0.4
	smoke.initial_velocity_max = 0.8
	smoke.scale_amount_min = 1.2
	smoke.scale_amount_max = 2.2
	var puff := QuadMesh.new()
	puff.size = Vector2(1.2, 1.2)
	var gray := StandardMaterial3D.new()
	gray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gray.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gray.vertex_color_use_as_albedo = true
	gray.albedo_color = Color(0.3, 0.29, 0.28, 0.22)
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	var round_puff := GradientTexture2D.new()
	round_puff.gradient = soft
	round_puff.fill = GradientTexture2D.FILL_RADIAL
	round_puff.fill_from = Vector2(0.5, 0.5)
	round_puff.fill_to = Vector2(0.5, 0.0)
	gray.albedo_texture = round_puff
	puff.material = gray
	smoke.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = fade
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(smoke)


## Walls of a burned house under root: some gone, some broken low, the door
## frame empty, the corner posts standing. Returns the places of the walls left.
static func ruin_parts(root: Node3D, size: Vector2i, rng: RandomNumberGenerator) -> Array[Transform3D]:
	var kept: Array[Transform3D] = []
	var sides := [
		[Vector3(0, 0, size.y / 2.0), Vector3.RIGHT, 0.0, size.x / 2],
		[Vector3(0, 0, -size.y / 2.0), Vector3.LEFT, PI, size.x / 2],
		[Vector3(size.x / 2.0, 0, 0), Vector3.FORWARD, PI / 2.0, size.y / 2],
		[Vector3(-size.x / 2.0, 0, 0), Vector3.BACK, -PI / 2.0, size.y / 2],
	]
	for s in sides.size():
		var side: Array = sides[s]
		for i in side[3]:
			var place := Transform3D(Basis(Vector3.UP, side[2]),
					side[0] + side[1] * (-side[3] + 1.0 + i * 2.0))
			var roll := rng.randf()
			var low := rng.randf_range(0.3, 0.6)
			if s == 0 and i == side[3] / 2:
				_part(root, "Wall_Plaster_Door_Round", place)
				kept.append(place)
			elif roll < 0.3:
				continue
			elif roll < 0.65:
				_part(root, "Wall_Plaster_Straight", place * Transform3D(Basis.IDENTITY.scaled(Vector3(1, low, 1)), Vector3.ZERO))
				kept.append(place)
			else:
				_part(root, "Wall_Plaster_Window_Wide_Round" if (i + s) % 2 == 0 else "Wall_Plaster_Straight", place)
				kept.append(place)
	for x: float in [-size.x / 2.0, size.x / 2.0]:
		for z: float in [-size.y / 2.0, size.y / 2.0]:
			_part(root, "Corner_Exterior_Wood", Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
	return kept


## A fence along the lines given ([from, to]), solid like the village fence.
func fence_lines(scenery: Scenery, lines: Array[Array]) -> void:
	_scenery = scenery
	var places: Array[Transform3D] = []
	for line: Array in lines:
		var from: Vector3 = line[0]
		var to: Vector3 = line[1]
		var length := from.distance_to(to)
		var steps := maxi(roundi(length / FENCE_STEP), 1)
		var along := (to - from) / length
		var turn := Basis(Vector3.UP, atan2(-along.z, along.x))
		for i in steps:
			places.append(Transform3D(turn, from + along * (length * (i + 0.5) / steps)))
	_fence_pieces(places, 0.4)


static func _part(root: Node3D, model_name: String, place: Transform3D) -> void:
	var part := Scenery._model(VILLAGE, model_name)
	part.transform = place
	root.add_child(part)


## A small fence around a pen.
func _pen(rect: Rect2) -> void:
	_fence_pieces(fence_around(rect), 0.4)


## A low wooden fence around the village with the gate to the forest in the north.
func _fence() -> void:
	_fence_pieces(village_fence(), 0.5)
	var area := ForestMap.VILLAGE
	for side: float in [-GATE_HALF, GATE_HALF]:
		var post := Vector3(side, 0, area.position.y)
		if not Scenery._kept_clear(post):
			_thing("Corner_Exterior_Wood", VILLAGE, Transform3D(Basis.IDENTITY, post), false)
			# Banners hang outwards from the posts, on the forest side.
			_thing("Banner_1", PROPS, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI),
					post + Vector3(0.12 * signf(side), 2.9, -0.2)), false)


func _fence_pieces(all: Array[Transform3D], thickness: float) -> void:
	var places := all.filter(func(place: Transform3D) -> bool: return not Scenery._kept_clear(place.origin))
	var typed: Array[Transform3D] = []
	typed.assign(places)
	_scenery._many("Prop_WoodenFence_Single", typed, VILLAGE, true)
	for place: Transform3D in typed:
		var body := _scenery._solid_box(Vector3(FENCE_STEP, 3.0, thickness), Vector3.ZERO)
		body.transform = place * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))


func _thing(model_name: String, folder: String, place: Transform3D, solid: bool) -> void:
	var prop := Scenery._model(folder, model_name)
	prop.transform = place
	_scenery.add_child(prop)
	if solid:
		var bounds := Scenery._bounds(prop)
		var size := bounds.size * place.basis.get_scale()
		var body := _scenery._solid_box(Vector3(size.x, 2.0, size.z), Vector3.ZERO)
		body.transform = Transform3D(place.basis.orthonormalized(),
				place * Vector3(bounds.get_center().x, 0, bounds.get_center().z) + Vector3.UP)
