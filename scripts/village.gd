class_name Village
extends RefCounted
## The village south of the forest: a fence with a gate to the north, houses
## built from modular walls and roofs, pens with cattle and horses, and the
## campfire square in the middle. People and their spots are listed here too.
##
## The camera looks from the south-east, so a house hides what stands north-west
## of it. Houses therefore only stand along the northern and western fence, with
## their fronts to the south or east, and people stand in front of them. Low
## things (pens, wagons) fill the east and the south.

const VILLAGE := "res://assets/village/"
const PROPS := "res://assets/props/"
## Height of the walls, where roofs and gables start.
const WALL_TOP := 3.12
## Half of the opening in the northern fence.
const GATE_HALF := 4.0
const FENCE_STEP := 2.0
## Front of a house (its door) -> turn of the house.
const FACES := {"south": 0.0, "east": PI / 2.0, "north": PI, "west": -PI / 2.0}
## Houses: middle, width along the front and depth (metres, even), front side,
## a few degrees of skew, walls, chimney, light over the door. Set back and
## skewed unevenly, as a village grows, not in rows. Roofs exist for 4x6, 6x6 and 6x8.
const HOUSES := [
	{"pos": Vector3(-20.4, 0, -9.9), "size": Vector2i(6, 6), "face": "south", "skew": -9.0, "walls": "Plaster", "chimney": true},
	{"pos": Vector3(-11.4, 0, -9.2), "size": Vector2i(6, 8), "face": "south", "skew": 4.0, "walls": "UnevenBrick", "chimney": false, "lamp": 1.2},
	{"pos": Vector3(10.8, 0, -9.1), "size": Vector2i(6, 8), "face": "south", "skew": -6.0, "walls": "UnevenBrick", "chimney": true},
	{"pos": Vector3(20.8, 0, -8.6), "size": Vector2i(6, 6), "face": "south", "skew": 10.0, "walls": "Plaster", "chimney": true, "lamp": 0.8},
	{"pos": Vector3(-22.6, 0, 3.4), "size": Vector2i(6, 8), "face": "east", "skew": -8.0, "walls": "Plaster", "chimney": true, "lamp": 1.0},
	{"pos": Vector3(-23.6, 0, 14.6), "size": Vector2i(6, 6), "face": "east", "skew": 11.0, "walls": "UnevenBrick", "chimney": true, "lamp": 1.0},
	{"pos": Vector3(-24.6, 0, 24.4), "size": Vector2i(4, 6), "face": "east", "skew": -5.0, "walls": "Plaster", "chimney": false},
]
## People of the village: kind, where they stand, where they look, how far they
## lean back (the monk rests against a post of the gate).
const PEOPLE := [
	{"kind": "monk", "pos": Vector3(-4.75, 0, -13.0), "look_at": Vector3(0, 0, -6), "lean": 0.1},
	{"kind": "merchant", "pos": Vector3(-11.0, 0, -3.7), "look_at": Vector3(-9, 0, 4)},
	{"kind": "smith", "pos": Vector3(11.6, 0, -3.4), "look_at": Vector3(8, 0, 3)},
	{"kind": "elder", "pos": Vector3(-19.4, 0, 14.0), "look_at": Vector3(-10, 0, 16)},
	# The huntress sits on the bench by the campfire, warming herself.
	{"kind": "hunter", "pos": Vector3(-2.38, 0.05, -2.38), "look_at": Vector3(0, 0, 0), "idle": "Sitting_Idle_Loop"},
]
## Where the monk waits by the gate: coming this close for the first time starts his talk.
const MONK_GREETING := 7.0
## A talk the monk starts himself stays open this far, so a hero walking out of the gate can read it.
const GREETING_REACH := 16.0
## Things standing around: model, folder, position, turn in degrees, solid.
const THINGS := [
	["Barrel_Apples", PROPS, Vector3(-8.4, 0, -4.4), 0.0, true],
	["FarmCrate_Apple", PROPS, Vector3(-13.6, 0, -4.0), 20.0, true],
	["FarmCrate_Carrot", PROPS, Vector3(-14.2, 0, -2.9), -10.0, true],
	["Crate_Wooden", PROPS, Vector3(-15.8, 0, -6.6), 15.0, true],
	["Anvil_Log", PROPS, Vector3(9.4, 0, -3.6), 80.0, true],
	["Whetstone", PROPS, Vector3(13.8, 0, -3.9), -60.0, true],
	["WeaponStand", PROPS, Vector3(14.9, 0, -4.8), 0.0, true],
	["Barrel", PROPS, Vector3(7.2, 0, -4.2), 0.0, true],
	["Workbench", PROPS, Vector3(16.2, 0, -6.6), 0.0, true],
	["Barrel", PROPS, Vector3(-16.0, 0, -12.6), 0.0, true],
	["Barrel", PROPS, Vector3(15.9, 0, -12.6), 0.0, true],
	["Crate_Wooden", PROPS, Vector3(16.0, 0, -11.2), 30.0, true],
	["Bench", PROPS, Vector3(-19.4, 0, 17.6), 90.0, true],
	["Table_Large", PROPS, Vector3(-16.4, 0, 19.0), 0.0, true],
	["Dummy", PROPS, Vector3(-15.4, 0, 1.2), 200.0, true],
	["Barrel", PROPS, Vector3(-20.0, 0, 8.6), 0.0, true],
	["Crate_Wooden", PROPS, Vector3(-21.0, 0, 9.4), 40.0, true],
	["Barrel", PROPS, Vector3(-24.6, 0, -2.2), 0.0, true],
	["Bucket_Wooden_1", PROPS, Vector3(10.6, 0, 3.0), 0.0, false],
	["Prop_Wagon", VILLAGE, Vector3(-4.0, 0, 24.0), 70.0, true],
	["Prop_Crate", VILLAGE, Vector3(-0.8, 0, 25.6), 10.0, true],
	["Prop_Crate", VILLAGE, Vector3(0.3, 0, 26.4), 35.0, true],
	["Stall_Cart_Empty", PROPS, Vector3(4.6, 0, 22.0), -30.0, true],
	["Barrel", PROPS, Vector3(-16.0, 0, 26.0), 0.0, true],
	["Bucket_Wooden_1", PROPS, Vector3(-13.0, 0, 22.6), 0.0, false],
]
## Pens of the animals east of the square: area (x, z) and who lives there.
const PENS := [
	{"rect": Rect2(12, 3, 14, 10), "animals": ["cow", "cow", "cow"]},
	{"rect": Rect2(12, 17, 14, 10), "animals": ["bull", "horse", "horse"]},
]
## Looks of the village animals (AnimalModel).
const ANIMALS := {
	"cow": {"animal": "Cow", "scale": 0.33, "tint": Color(0.72, 0.68, 0.64), "patches": 0.4, "patch_color": Color(0.86, 0.83, 0.76)},
	"bull": {"animal": "Bull", "scale": 0.36, "tint": Color(0.62, 0.56, 0.52)},
	"horse": {"animal": "Horse", "scale": 0.36, "tint": Color(0.66, 0.6, 0.56)},
}
## Small warm light of the forge; doors have theirs in HOUSES. No shadows, they are cheap.
const LIGHTS := [
	[Vector3(9.8, 1.2, -3.6), Color(1.0, 0.45, 0.15), 2.2, 6.0],
]
const DOOR_LIGHT := Color(1.0, 0.7, 0.4)

var _scenery: Scenery


func build(scenery: Scenery) -> void:
	_scenery = scenery
	for house: Dictionary in HOUSES:
		if not _blocked(_footprint(house)):
			_house(house)
	_fence()
	for pen: Dictionary in PENS:
		_pen(pen.rect)
	for thing: Array in THINGS:
		if not Scenery._kept_clear(thing[2]):
			_thing(thing[0], thing[1], thing[2], thing[3], thing[4])
	var lights := LIGHTS.duplicate()
	for house: Dictionary in HOUSES:
		if house.has("lamp") and not _blocked(_footprint(house)):
			lights.append([_place(house) * Vector3(0, 2.6, house.size.y / 2.0 + 0.8), DOOR_LIGHT, house.lamp, 7.0 if house.lamp > 1.0 else 6.0])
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
	for house: Dictionary in HOUSES:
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
	return Transform3D(Basis(Vector3.UP, FACES[house.face] + deg_to_rad(house.get("skew", 0.0))), house.pos)


static func _footprint(house: Dictionary) -> Rect2:
	var corners := outline(house)
	var area := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		area = area.expand(corner)
	return area


static func _blocked(area: Rect2) -> bool:
	return Scenery.clear_area.intersects(area)


## Walls on a grid of two metres, corners, a door in the front, windows, the
## roof and its two gables.
func _house(house: Dictionary) -> void:
	var root := Node3D.new()
	root.transform = _place(house)
	_scenery.add_child(root)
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
	var body := _scenery._solid_box(Vector3(width, 4.0, depth), Vector3.ZERO)
	body.transform = root.transform * Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0))
	# Houses never fade: the layout keeps them from hiding anyone.


## A lonely cabin in the forest, its front to the south or the east.
func cabin(scenery: Scenery, pos: Vector3, turn: float) -> void:
	_scenery = scenery
	var face := "south" if fposmod(turn, 180.0) < 45.0 else "east"
	_house({"pos": pos, "size": Vector2i(4, 6), "face": face, "walls": "Plaster", "chimney": true})
	var back := Vector3(-3.6, 0, -2.8) if face == "south" else Vector3(-2.8, 0, -3.6)
	_thing("Barrel", PROPS, pos + back, 0.0, true)
	_thing("Crate_Wooden", PROPS, pos + back + Vector3(1.2, 0, -0.4), 25.0, true)


func _part(root: Node3D, model_name: String, place: Transform3D) -> void:
	var part := Scenery._model(VILLAGE, model_name)
	part.transform = place
	root.add_child(part)


## A small fence around a pen.
func _pen(rect: Rect2) -> void:
	var places: Array[Transform3D] = []
	var x := rect.position.x + FENCE_STEP / 2.0
	while x < rect.end.x:
		for z: float in [rect.position.y, rect.end.y]:
			places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
		x += FENCE_STEP
	var z := rect.position.y + FENCE_STEP / 2.0
	while z < rect.end.y:
		for side: float in [rect.position.x, rect.end.x]:
			places.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(side, 0, z)))
		z += FENCE_STEP
	places = places.filter(func(place: Transform3D) -> bool: return not Scenery._kept_clear(place.origin))
	_scenery._many("Prop_WoodenFence_Single", places, VILLAGE, true)
	for place: Transform3D in places:
		var body := _scenery._solid_box(Vector3(FENCE_STEP, 3.0, 0.4), Vector3.ZERO)
		body.transform = place * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))


## A low wooden fence around the village with the gate to the forest in the north.
func _fence() -> void:
	var area := ForestMap.VILLAGE
	var places: Array[Transform3D] = []
	var x := area.position.x + FENCE_STEP / 2.0
	while x < area.end.x:
		if absf(x) > GATE_HALF:
			places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, area.position.y)))
		places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, area.end.y)))
		x += FENCE_STEP
	var z := area.position.y + FENCE_STEP / 2.0
	while z < area.end.y:
		for side: float in [area.position.x, area.end.x]:
			places.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(side, 0, z)))
		z += FENCE_STEP
	places = places.filter(func(place: Transform3D) -> bool: return not Scenery._kept_clear(place.origin))
	_scenery._many("Prop_WoodenFence_Single", places, VILLAGE, true)
	for place: Transform3D in places:
		var body := _scenery._solid_box(Vector3(FENCE_STEP, 3.0, 0.5), Vector3.ZERO)
		body.transform = place * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))
	for side: float in [-GATE_HALF, GATE_HALF]:
		var post := Vector3(side, 0, area.position.y)
		if not Scenery._kept_clear(post):
			_thing("Corner_Exterior_Wood", VILLAGE, post, 0.0, false)
			# Banners hang outwards from the posts, on the forest side.
			_thing("Banner_1", PROPS, post + Vector3(0.12 * signf(side), 2.9, -0.2), 0.0 if side > 0.0 else 180.0, false)


func _thing(model_name: String, folder: String, pos: Vector3, turn: float, solid: bool) -> void:
	var prop := Scenery._model(folder, model_name)
	prop.position = pos
	prop.rotation_degrees.y = turn
	_scenery.add_child(prop)
	if solid:
		var bounds := Scenery._bounds(prop)
		var body := _scenery._solid_box(Vector3(bounds.size.x, 2.0, bounds.size.z), Vector3.ZERO)
		body.transform = prop.transform * Transform3D(Basis.IDENTITY,
				Vector3(bounds.get_center().x, 1.0, bounds.get_center().z))
