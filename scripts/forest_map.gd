class_name ForestMap
extends RefCounted
## Layout of the world: the village in the south and the forest north of its
## gate. The forest is a winding main path of square cells leading north to its
## end, with a few short side branches; one of them hides the bear's cave.
## Joined cells have a wide opening in the wall between them; deeper cells hold
## stronger enemies. Walls wander a little, so the forest has no straight edges.
## Everything comes from the given random generator, so all players get the
## same forest.

const CELL := 48.0
## The village (x, z); its gate is in the middle of the northern fence.
const VILLAGE := Rect2(-28, -14, 56, 44)
const GATE := Vector3(0, 0, -14)
## Cells of the main path, counted from the gate, and how far it may wander sideways.
const PATH_LENGTH := 6
const MAX_SIDE := 2
## The end lies at least this many rows north of the gate.
const MIN_ROWS := 4
## Side branches: how many and how long.
const BRANCHES := 3
const BRANCH_LENGTH := [1, 2]
## Chance that two neighbouring cells that are not joined get a way anyway.
const LOOP_CHANCE := 0.25
## Width of the opening between two joined cells.
const GAP := 14.0
## How far the walls wander from a straight line, and the length of their pieces.
const WALL_WOBBLE := 2.6
const WALL_PIECE := 6.0
## Kind of a cell: chance and number of clumps of trees and rocks inside.
const KINDS := {
	"clearing": {"chance": 0.3, "obstacles": 9},
	"woods": {"chance": 0.45, "obstacles": 22},
	"rocks": {"chance": 0.25, "obstacles": 15},
}
## The last cell of the main path; later the gate of the monastery.
const END_KIND := {"obstacles": 12}
const CAVE_KIND := {"obstacles": 10}
## Kinds of enemies in the groups, picked at random.
const PACK_KINDS := ["thug", "thug", "knifer", "crossbowman"]
## Kind of group -> chance. Pairs talk, ambushes wait hidden until a hero is close.
const PACK_STYLES := {"group": 0.5, "wolves": 0.22, "pair": 0.14, "ambush": 0.14}
## Groups in a cell (not counting the first one next to the gate) and how far apart they keep.
const PACKS_PER_CELL := [2, 4]
const PACK_SPACING := 13.0
## Trees and rocks keep this far from the middle of a cell.
const OPEN_MIDDLE := 7.0
## Things worth finding: kind -> chance per cell.
const POI_CHANCES := {"cabin": 0.25, "wagon": 0.3, "chest": 0.35}
## The cave: where it lies in its cell, how big the ring of rocks is.
const CAVE_OFFSET := Vector3(-8, 0, -8)
const CAVE_RADIUS := 6.0
## The waypoint of the cave, from the middle of its part of the forest.
const CAVE_WAYPOINT := Vector3(9, 0, 9)
## Waypoint of the village, south-east of the campfire.
const VILLAGE_WAYPOINT := Vector3(7.0, 0, 6.5)
## The world replaces this default with the movable scene marker before building.
var village_waypoint := VILLAGE_WAYPOINT
## Waypoints in the forest: cell of the main path (index) and offset from its middle.
const FOREST_WAYPOINTS := [[2, Vector3(5, 0, 5)], [-1, Vector3(6, 0, 6)]]
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Cell -> kind, for every cell of the forest. Cell (0, 0) lies just north of the gate.
var kinds: Dictionary = {}
## Cell -> steps from the gate along the open ways.
var depth: Dictionary = {}
## "x,y|x,y" of joined neighbours (smaller cell first) -> centre of the gap along the wall.
var gaps: Dictionary = {}
## Cells of the main path in order, from the gate to the end.
var path: Array[Vector2i] = []
## The cell of the bear's cave and the middle of the cave (the ring lies there).
var cave := Vector2i(0, -99)
var cave_spot := Vector3.INF
## Things worth finding: { kind, pos, turn, cell }
var pois: Array[Dictionary] = []

## Host's enemy groups: { pos, cell, size, spawned }
var packs: Array[Dictionary] = []


func _init(rng: RandomNumberGenerator) -> void:
	_lay_path(rng)
	_add_branches(rng)
	_add_loops(rng)
	_measure_depth()
	for cell: Vector2i in kinds:
		kinds[cell] = "end" if cell == path.back() else _roll_kind(rng)
	_place_cave(rng)
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		_place_pois(rng, cell)
		_place_packs(rng, cell)


## Waypoints, the village first: { id, pos }. The same on every machine.
func waypoints() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "village", "pos": village_waypoint}]
	for entry: Array in FOREST_WAYPOINTS:
		var index: int = entry[0] if entry[0] >= 0 else path.size() + entry[0]
		result.append({"id": "path_%d" % index if entry[0] >= 0 else "end", "pos": center(path[index]) + entry[1]})
	# Always one near the bear's cave, in its part of the forest but off the rocks.
	if cave_spot.is_finite():
		result.append({"id": "cave", "pos": center(cave) + CAVE_WAYPOINT})
	return result


## A dead end of a side branch, as far from the gate as possible.
func _place_cave(rng: RandomNumberGenerator) -> void:
	var best := -1
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		if cell in path or openings(cell).size() != 1:
			continue
		var score: int = depth[cell] * 10 + rng.randi_range(0, 5)
		if score > best:
			best = score
			cave = cell
	if best < 0:
		cave = path[path.size() - 2]
	kinds[cave] = "cave"
	cave_spot = center(cave) + CAVE_OFFSET


func _place_pois(rng: RandomNumberGenerator, cell: Vector2i) -> void:
	if cell == Vector2i.ZERO or kinds[cell] in ["end", "cave"]:
		return
	for kind: String in POI_CHANCES:
		if rng.randf() >= POI_CHANCES[kind]:
			continue
		var reach := CELL / 2.0 - 7.0
		for attempt in 10:
			var spot := center(cell) + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
			if spot.distance_to(center(cell)) < 10.0 or pois.any(func(poi: Dictionary) -> bool: return poi.pos.distance_to(spot) < 10.0) \
					or on_way(cell, spot, 5.0):
				continue
			# Fronts face the camera (south or east), so nothing hides behind them.
			pois.append({"kind": kind, "pos": spot, "turn": [0.0, 90.0][rng.randi() % 2] + rng.randf_range(-15, 15), "cell": cell})
			break


func _place_packs(rng: RandomNumberGenerator, cell: Vector2i) -> void:
	if cell == cave:
		packs.append({"pos": cave_spot + Vector3(6, 0, 6), "cell": cell, "size": 3, "spawned": false, "style": "cave"})
		return
	var count := 2 if depth[cell] == 0 else rng.randi_range(PACKS_PER_CELL[0], PACKS_PER_CELL[1]) + (1 if kinds[cell] == "end" else 0)
	var reach := CELL / 2.0 - 6.0
	var placed: Array[Vector3] = []
	for i in count:
		var spot := center(cell)
		for attempt in 12:
			spot = center(cell) + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
			if not placed.any(func(other: Vector3) -> bool: return other.distance_to(spot) < PACK_SPACING) \
					and not pois.any(func(poi: Dictionary) -> bool: return poi.pos.distance_to(spot) < 5.0):
				break
		# Next to the village only plain groups, so the first fight is fair.
		var style := "group" if depth[cell] == 0 else _roll(rng, PACK_STYLES)
		var size := rng.randi_range(3, 5)
		if style == "pair":
			size = 2
		elif style == "wolves":
			size = rng.randi_range(3, 4)
		placed.append(spot)
		packs.append({"pos": spot, "cell": cell, "size": size, "spawned": false, "style": style, "turn": rng.randf() * TAU})


## Kinds of enemies of a group, the first one first.
static func pack_kinds(pack: Dictionary, count: int) -> Array[String]:
	var result: Array[String] = []
	for i in count:
		match pack.get("style", "group"):
			"wolves": result.append("wolf")
			"cave": result.append("bear" if i == 0 else "bear_cub")
			_: result.append(PACK_KINDS[randi() % PACK_KINDS.size()])
	return result


## True when a spot lies on the way between the middle of a cell and one of its openings.
func on_way(cell: Vector2i, spot: Vector3, width: float) -> bool:
	var middle := center(cell)
	return openings(cell).any(func(gap: Vector3) -> bool:
			return Geometry3D.get_closest_point_to_segment(spot, middle, gap).distance_to(spot) < width)


func all_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(kinds.keys())
	return result


func has_cell(cell: Vector2i) -> bool:
	return kinds.has(cell)


## Centre of a cell on the ground. Row 0 touches the village; the north is -Z.
static func center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0, GATE.z - CELL / 2.0 - cell.y * CELL)


static func cell_at(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / CELL), roundi((GATE.z - CELL / 2.0 - pos.z) / CELL))


static func cell_rect(cell: Vector2i) -> Rect2:
	var middle := center(cell)
	return Rect2(middle.x - CELL / 2.0, middle.z - CELL / 2.0, CELL, CELL)


## The village and all cells seen from above: x and z.
func bounds() -> Rect2:
	var result := VILLAGE
	for cell: Vector2i in kinds:
		result = result.merge(cell_rect(cell))
	return result


## Level of the place: 1 in the village and next to it, higher deeper in the forest.
func level_at(pos: Vector3) -> int:
	var cell := cell_at(pos)
	if not has_cell(cell) or not cell_rect(cell).grow(0.01).has_point(Vector2(pos.x, pos.z)):
		return 1
	return 1 + depth[cell] * 2 / 3


static func key(a: Vector2i, b: Vector2i) -> String:
	if b.y < a.y or (b.y == a.y and b.x < a.x):
		var swap := a
		a = b
		b = swap
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]


func joined(a: Vector2i, b: Vector2i) -> bool:
	return gaps.has(key(a, b))


## Walls of the forest: [from, to] on the ground, with the gaps of joined cells
## left out. The village fence closes the side of the cells that touch it.
func walls() -> Array[Array]:
	var result: Array[Array] = []
	var half := CELL / 2.0
	var corners := [Vector3(-half, 0, half), Vector3(half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]
	# South, east, north, west side of a cell, as steps to the neighbour.
	var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for cell: Vector2i in kinds:
		var middle := center(cell)
		for i in 4:
			var other: Vector2i = cell + sides[i]
			var from: Vector3 = middle + corners[i]
			var to: Vector3 = middle + corners[(i + 1) % 4]
			if has_cell(other):
				# Shared sides are drawn once, by the cell further north or east.
				if i < 2:
					continue
				if joined(cell, other):
					var along := (to - from).normalized()
					var gap: Vector3 = gaps[key(cell, other)]
					result.append_array(_wobbly(from, gap - along * GAP / 2.0))
					result.append_array(_wobbly(gap + along * GAP / 2.0, to))
				else:
					result.append_array(_wobbly(from, to))
			elif i == 0 and cell.y == 0:
				# Along the village fence only the part beyond it needs trees.
				for piece: Array in [[minf(from.x, to.x), VILLAGE.position.x], [VILLAGE.end.x, maxf(from.x, to.x)]]:
					if piece[1] - piece[0] > 0.5:
						result.append([Vector3(piece[0], 0, from.z), Vector3(piece[1], 0, from.z)])
			else:
				result.append_array(_wobbly(from, to))
	return result


## A straight wall cut into pieces whose joints wander to the sides. The ends stay,
## so walls still meet at the corners and openings keep their width. The wander
## depends only on the place, so a shared wall looks the same from both cells.
static func _wobbly(from: Vector3, to: Vector3) -> Array[Array]:
	var length := from.distance_to(to)
	var count := maxi(roundi(length / WALL_PIECE), 1)
	var across := (to - from).normalized().cross(Vector3.UP)
	var points: Array[Vector3] = []
	for i in count + 1:
		var point := from.lerp(to, float(i) / count)
		if i > 0 and i < count:
			var noise := fposmod(sin(point.x * 12.9898 + point.z * 78.233) * 43758.5453, 1.0)
			point += across * (noise * 2.0 - 1.0) * WALL_WOBBLE
		points.append(point)
	var result: Array[Array] = []
	for i in count:
		result.append([points[i], points[i + 1]])
	return result


## Middle of each opening of a cell, for keeping the way through it free.
func openings(cell: Vector2i) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if cell == Vector2i.ZERO:
		result.append(GATE)
	for step: Vector2i in STEPS:
		if has_cell(cell + step) and joined(cell, cell + step):
			result.append(gaps[key(cell, cell + step)])
	return result


## Openings between cells and the gate, for the map: [middle, direction along the wall].
func passages() -> Array[Array]:
	var result: Array[Array] = [[GATE, Vector3.RIGHT]]
	for joint: String in gaps:
		var cells := joint.split("|")
		var a := cells[0].split(",")
		var b := cells[1].split(",")
		result.append([gaps[joint], Vector3.RIGHT if a[1] != b[1] else Vector3.BACK])
	return result


## A winding way north: mostly straight on, sometimes to the side, never back.
func _lay_path(rng: RandomNumberGenerator) -> void:
	var cell := Vector2i.ZERO
	path = [cell]
	kinds[cell] = ""
	while path.size() < PATH_LENGTH:
		var options: Array[Vector2i] = [Vector2i(0, 1)]
		# Sideways only while there are still enough steps left to go north.
		if PATH_LENGTH - path.size() > MIN_ROWS - cell.y:
			for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
				var next := cell + side
				if absi(next.x) <= MAX_SIDE and not kinds.has(next):
					options.append(side)
		var next: Vector2i = cell + options[rng.randi() % options.size()]
		_open(cell, next, rng)
		kinds[next] = ""
		path.append(next)
		cell = next


## Short dead ends to the sides of the main path, with groups of their own.
func _add_branches(rng: RandomNumberGenerator) -> void:
	var added := 0
	for attempt in 30:
		if added >= BRANCHES:
			return
		var cell: Vector2i = path[rng.randi_range(1, path.size() - 2)]
		var length := rng.randi_range(BRANCH_LENGTH[0], BRANCH_LENGTH[1])
		var made := 0
		for i in length:
			var options: Array[Vector2i] = []
			for step: Vector2i in STEPS:
				var next := cell + step
				if next.y >= 0 and absi(next.x) <= MAX_SIDE + 1 and not kinds.has(next):
					options.append(next)
			if options.is_empty():
				break
			var next: Vector2i = options[rng.randi() % options.size()]
			_open(cell, next, rng)
			kinds[next] = ""
			cell = next
			made += 1
		if made > 0:
			added += 1


func _add_loops(rng: RandomNumberGenerator) -> void:
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next := cell + step
			# The end stays a dead end, so the way to it is the path.
			if has_cell(next) and not joined(cell, next) and next != path.back() and cell != path.back() \
					and rng.randf() < LOOP_CHANCE:
				_open(cell, next, rng)


func _open(a: Vector2i, b: Vector2i, rng: RandomNumberGenerator) -> void:
	var middle := (center(a) + center(b)) / 2.0
	var along := Vector3(0, 0, 1) if a.y == b.y else Vector3(1, 0, 0)
	gaps[key(a, b)] = middle + along * rng.randf_range(-5.0, 5.0)


func _measure_depth() -> void:
	depth = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			var next := cell + step
			if has_cell(next) and joined(cell, next) and not depth.has(next):
				depth[next] = depth[cell] + 1
				queue.append(next)


func _roll_kind(rng: RandomNumberGenerator) -> String:
	var chances := {}
	for kind: String in KINDS:
		chances[kind] = KINDS[kind].chance
	return _roll(rng, chances)


static func _roll(rng: RandomNumberGenerator, chances: Dictionary) -> String:
	var roll := rng.randf()
	for kind: String in chances:
		if roll < chances[kind]:
			return kind
		roll -= chances[kind]
	return chances.keys()[0]
