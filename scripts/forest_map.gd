class_name ForestMap
extends RefCounted
## Layout of the world: the village in the south and the forest north of its
## gate. The forest is one wide area as in Diablo 2: a band of square cells
## three wide that wanders north row by row, with pockets to the sides and a
## few cells of the edge cut off, so it stretches one way and its edge is uneven. Most cells are open to
## their neighbours; some borders are lines of trees with a gap and a few are
## closed, so the area has parts without being a maze. A random tree of ways
## keeps every cell reachable. The way on (the end, later the road to the
## fields) lies at the far end of the band and the bear's cave in a corner
## halfway there, so both have to be found. A trail leads from the gate to the
## end, not to every place. Deeper cells hold stronger enemies. Walls
## wander a little, so the forest has no straight edges. Everything comes from
## the given random generator, so all players get the same forest.
##
## Beyond the end of the forest lie the fields (the second area): a narrow cut
## through the trees in the last forest part leads out to a block of open cells,
## also walled by forest, with crops, fences between some parts, burned farms
## and the tithe barn in the far row, where the tax collector waits. They use
## the same grid of cells, so fights, levels, maps and waypoints work alike;
## `area` tells which cell belongs where.

const CELL := 48.0
## The village (x, z); its gate is in the middle of the northern fence.
const VILLAGE := Rect2(-28, -14, 56, 44)
const GATE := Vector3(0, 0, -14)
## The area: ROWS rows north of the gate, each three cells wide around a middle
## that moves at most one cell sideways per row and stays within MAX_SIDE.
const MAX_SIDE := 2
const ROWS := 8
## The end lies in the last row, this many rows north of the gate.
const MIN_ROWS := ROWS - 1
## Chance of a pocket: one more cell beside a row.
const POCKET_CHANCE := 0.4
## How many cells of the edge are cut off, so the edge is uneven.
const CUT_CELLS := [1, 3]
## The cave lies about this many steps from the gate.
const CAVE_DEPTH := 5
## The trail: how far its bends wander from the middle of a cell, its width,
## and how far from it the distance to the trail is known.
const TRAIL_WANDER := 9.0
const TRAIL_WIDTH := 3.6
const TRAIL_REACH := 7
## Borders between neighbours: open, a line of trees with a gap, or closed.
## Borders on the tree of ways are never closed.
const BORDERS_ON_WAY := {"open": 0.7, "partial": 0.3}
const BORDERS := {"open": 0.55, "partial": 0.27, "closed": 0.18}
## Width of the gap in a line of trees.
const GAP := 16.0
## The highest level of enemies in the forest.
const MAX_LEVEL := 3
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
## No other group stands this near the tax collector, so he is fought alone.
const BARN_QUIET := 26.0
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

## The fields: rows beyond the forest and cells across, how many of the edge
## are cut off, borders between their parts (fences with a gap or open),
## kinds of parts, enemy levels and what is worth finding there.
const FIELD_ROWS := 4
const FIELD_WIDTH := 4
const FIELD_CUT := [1, 2]
const FIELD_BORDERS := {"open": 0.7, "partial": 0.3}
const FIELD_KINDS := {
	"field": {"chance": 0.6, "obstacles": 4},
	"pasture": {"chance": 0.4, "obstacles": 7},
}
const BARN_KIND := {"obstacles": 3}
const FIELD_LEVEL := 4
const FIELD_MAX_LEVEL := 6
## Groups keep this far from a burned farm, so nobody stands on its walls.
const PACK_FARM_ROOM := 11.0
const FIELD_PACK_STYLES := {"group": 0.5, "dogs": 0.2, "pair": 0.15, "bulls": 0.15}
## Plain groups of the fields: the collector's men more than robbers.
const FIELD_PACK_KINDS := ["soldier", "soldier", "thug", "crossbowman"]
const FIELD_POI_CHANCES := {"farm": 0.55, "wagon": 0.15, "chest": 0.3}
## The barn stands this far north of the middle of its part, its door south.
const BARN_OFFSET := Vector3(0, 0, -7)
## Waypoint of the fields, from the middle of the first part beyond the forest.
const FIELD_WAYPOINT := Vector3(7, 0, 6)

## Cell -> kind, for every cell of the forest. Cell (0, 0) lies just north of the gate.
var kinds: Dictionary = {}
## Cell -> steps from the gate along the open ways.
var depth: Dictionary = {}
## "x,y|x,y" of joined neighbours (smaller cell first) -> centre of the gap along the wall.
var gaps: Dictionary = {}
## Same keys -> "open", "partial" or "closed" for every pair of neighbours.
var borders: Dictionary = {}
## Keys of the borders on the tree of ways; the way through them stays free.
var ways: Dictionary = {}
## Cells of the way from the gate to the end, in order.
var path: Array[Vector2i] = []
## The trail from the gate to the end: points about a metre apart.
var trail := PackedVector3Array()
## Squares of a metre near the trail -> distance from it.
var _trail_near: Dictionary = {}
## The cell of the bear's cave and the middle of the cave (the ring lies there).
var cave := Vector2i(0, -99)
var cave_spot := Vector3.INF
## Things worth finding: { kind, pos, turn, cell }
var pois: Array[Dictionary] = []
## Cell -> "forest" or "fields".
var area: Dictionary = {}
## The first part of the fields, the key of the cut from the forest into it,
## the part with the tithe barn and the middle of the barn.
var field_entry := Vector2i(0, -99)
var exit_joint := ""
var barn := Vector2i(0, -99)
var barn_spot := Vector3.INF
## Cells from the gate to the barn: the forest path, then on through the fields.
var road: Array[Vector2i] = []
## Reusable modular dungeon under the tithe barn, generated from its own seed.
var cellar: DungeonMap

## Host's enemy groups: { pos, cell, size, spawned }
var packs: Array[Dictionary] = []


func _init(rng: RandomNumberGenerator) -> void:
	_lay_area(rng)
	for cell: Vector2i in kinds:
		area[cell] = "forest"
	_lay_fields(rng)
	_measure_depth()
	_lay_trail(rng)
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		if area[cell] == "fields":
			kinds[cell] = "barn" if cell == barn else _roll(rng, _chances(FIELD_KINDS))
		else:
			kinds[cell] = "end" if cell == path.back() else _roll_kind(rng)
	_place_cave(rng)
	barn_spot = center(barn) + BARN_OFFSET
	pois.append({"kind": "barn", "pos": barn_spot, "turn": 0.0, "cell": barn})
	for cell: Vector2i in cells:
		_place_pois(rng, cell)
		_place_packs(rng, cell)
	cellar = DungeonMap.new(rng.seed, barn_spot)
	packs.append_array(cellar.packs)


## Waypoints, the village first: { id, pos }. The same on every machine.
func waypoints() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "village", "pos": village_waypoint}]
	for entry: Array in FOREST_WAYPOINTS:
		var index: int = entry[0] if entry[0] >= 0 else path.size() + entry[0]
		result.append({"id": "path_%d" % index if entry[0] >= 0 else "end", "pos": center(path[index]) + entry[1]})
	# Always one near the bear's cave, in its part of the forest but off the rocks.
	if cave_spot.is_finite():
		result.append({"id": "cave", "pos": center(cave) + CAVE_WAYPOINT})
	if has_cell(field_entry):
		result.append({"id": "fields", "pos": center(field_entry) + FIELD_WAYPOINT})
	return result


## Which area a spot lies in: "village", "forest", "fields" or "cellar".
func area_at(pos: Vector3) -> String:
	if cellar != null and cellar.has_point(pos):
		return "cellar"
	var cell := cell_at(pos)
	if has_cell(cell) and cell_rect(cell).grow(0.01).has_point(Vector2(pos.x, pos.z)):
		return area[cell]
	return "village"


## A corner off the way to the end, about halfway there, with few neighbours.
func _place_cave(rng: RandomNumberGenerator) -> void:
	var best := -1
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		if cell in path or area[cell] != "forest":
			continue
		var neighbours := STEPS.filter(func(step: Vector2i) -> bool: return has_cell(cell + step)).size()
		var score: int = -absi(depth[cell] - CAVE_DEPTH) * 10 + (4 - neighbours) * 6 + rng.randi_range(0, 5)
		if score > best:
			best = score
			cave = cell
	if best < 0:
		cave = path[path.size() - 2]
	kinds[cave] = "cave"
	cave_spot = center(cave) + CAVE_OFFSET


func _place_pois(rng: RandomNumberGenerator, cell: Vector2i) -> void:
	if cell == Vector2i.ZERO or kinds[cell] in ["end", "cave", "barn"] or cell == field_entry:
		return
	var fields: bool = area[cell] == "fields"
	var chances: Dictionary = FIELD_POI_CHANCES if fields else POI_CHANCES
	for kind: String in chances:
		if rng.randf() >= chances[kind]:
			continue
		# A burned farm is bigger: a ruin with its yard.
		var room := 14.0 if kind == "farm" else 10.0
		var reach := CELL / 2.0 - (10.0 if kind == "farm" else 7.0)
		for attempt in 10:
			var spot := center(cell) + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
			if spot.distance_to(center(cell)) < 10.0 or pois.any(func(poi: Dictionary) -> bool: return poi.pos.distance_to(spot) < room) \
					or on_way(cell, spot, room / 2.0) or trail_distance(spot) < room / 2.0 + 1.0:
				continue
			# Fronts face the camera (south or east), so nothing hides behind them.
			pois.append({"kind": kind, "pos": spot, "turn": [0.0, 90.0][rng.randi() % 2] + rng.randf_range(-15, 15), "cell": cell})
			break


func _place_packs(rng: RandomNumberGenerator, cell: Vector2i) -> void:
	if cell == cave:
		packs.append({"pos": cave_spot + Vector3(6, 0, 6), "cell": cell, "size": 3, "spawned": false, "style": "cave"})
		return
	if cell == barn:
		# The tax collector alone before the door of the barn; his men roam the fields.
		packs.append({"pos": barn_spot + Vector3(0, 0, 9), "cell": cell, "size": 1, "spawned": false, "style": "collector", "turn": 0.0})
		return
	var fields: bool = area[cell] == "fields"
	var count := 2 if depth[cell] == 0 else rng.randi_range(PACKS_PER_CELL[0], PACKS_PER_CELL[1]) + (1 if kinds[cell] == "end" else 0)
	var reach := CELL / 2.0 - 6.0
	var placed: Array[Vector3] = []
	for i in count:
		var spot := center(cell)
		for attempt in 12:
			spot = center(cell) + Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
			if spot.distance_to(barn_spot) > BARN_QUIET and not placed.any(func(other: Vector3) -> bool: return other.distance_to(spot) < PACK_SPACING) \
					and not pois.any(func(poi: Dictionary) -> bool: return poi.pos.distance_to(spot) < (PACK_FARM_ROOM if poi.kind == "farm" else 5.0)):
				break
		# Next to the village only plain groups, so the first fight is fair.
		var style := "group" if depth[cell] == 0 else _roll(rng, FIELD_PACK_STYLES if fields else PACK_STYLES)
		var size := rng.randi_range(3, 5)
		if style == "pair":
			size = 2
		elif style in ["wolves", "dogs"]:
			size = rng.randi_range(3, 4)
		elif style == "bulls":
			size = rng.randi_range(1, 2)
		placed.append(spot)
		packs.append({"pos": spot, "cell": cell, "size": size, "spawned": false, "style": style, "turn": rng.randf() * TAU, "fields": fields})


## Kinds of enemies of a group, the first one first.
static func pack_kinds(pack: Dictionary, count: int) -> Array[String]:
	var result: Array[String] = []
	for i in count:
		match pack.get("style", "group"):
			"wolves": result.append("wolf")
			"dogs": result.append("dog")
			"cave": result.append("bear" if i == 0 else "bear_cub")
			"bulls": result.append("bull")
			"collector": result.append("collector")
			"cellar": result.append(["soldier", "thug", "crossbowman"][randi() % 3])
			_:
				var pool: Array = FIELD_PACK_KINDS if pack.get("fields", false) else PACK_KINDS
				result.append(pool[randi() % pool.size()])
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


## Enemy levels of the area at a place, [lowest, highest]: the whole area
## shares them (author, 2026-12-07), any enemy may roll any of them.
func levels_at(pos: Vector3) -> Vector2i:
	match area_at(pos):
		"forest": return Vector2i(1, MAX_LEVEL)
		"fields", "cellar": return Vector2i(FIELD_LEVEL, FIELD_MAX_LEVEL)
	return Vector2i(1, 1)


## How deep a place lies, as 1 by the village up to MAX_LEVEL (forest) or
## FIELD_MAX_LEVEL (fields). Only the look of things follows it now (iron-bound
## chests deeper in), not the strength of enemies.
func level_at(pos: Vector3) -> int:
	var cell := cell_at(pos)
	if not has_cell(cell) or not cell_rect(cell).grow(0.01).has_point(Vector2(pos.x, pos.z)):
		return 1
	if area[cell] == "fields":
		return mini(FIELD_LEVEL + (depth[cell] - depth[field_entry]) / 2, FIELD_MAX_LEVEL)
	return mini(1 + depth[cell] / 3, MAX_LEVEL)


static func key(a: Vector2i, b: Vector2i) -> String:
	if b.y < a.y or (b.y == a.y and b.x < a.x):
		var swap := a
		a = b
		b = swap
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]


func joined(a: Vector2i, b: Vector2i) -> bool:
	return borders.get(key(a, b), "closed") != "closed"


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
				var inside_fields: bool = area[cell] == "fields" and area[other] == "fields"
				match borders[key(cell, other)]:
					"partial" when inside_fields:
						pass
					"partial":
						var along := (to - from).normalized()
						var gap: Vector3 = gaps[key(cell, other)]
						result.append_array(_wobbly(from, gap - along * GAP / 2.0))
						result.append_array(_wobbly(gap + along * GAP / 2.0, to))
					"closed":
						result.append_array(_wobbly(from, to))
			elif i == 0 and cell.y == 0:
				# Along the village fence only the part beyond it needs trees.
				var low := minf(from.x, to.x)
				var high := maxf(from.x, to.x)
				for piece: Array in [[low, minf(VILLAGE.position.x, high)], [maxf(VILLAGE.end.x, low), high]]:
					if piece[1] - piece[0] > 0.5:
						result.append([Vector3(piece[0], 0, from.z), Vector3(piece[1], 0, from.z)])
			else:
				result.append_array(_wobbly(from, to))
	return result


## Fences between parts of the fields: [from, to] with the gap left out.
func fences() -> Array[Array]:
	var result: Array[Array] = []
	for joint: String in borders:
		if borders[joint] != "partial":
			continue
		var cells := joint.split("|")
		var a := Vector2i(int(cells[0].split(",")[0]), int(cells[0].split(",")[1]))
		var b := Vector2i(int(cells[1].split(",")[0]), int(cells[1].split(",")[1]))
		if area[a] != "fields" or area[b] != "fields":
			continue
		var middle := (center(a) + center(b)) / 2.0
		var along := Vector3(0, 0, 1) if a.y == b.y else Vector3(1, 0, 0)
		var gap: Vector3 = gaps[joint]
		result.append([middle - along * CELL / 2.0, gap - along * GAP / 2.0])
		result.append([gap + along * GAP / 2.0, middle + along * CELL / 2.0])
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


## Middle of each opening of a cell that must stay free: the gate, gaps in
## lines of trees and the borders on the tree of ways.
func openings(cell: Vector2i) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if cell == Vector2i.ZERO:
		result.append(GATE)
	for step: Vector2i in STEPS:
		var joint := key(cell, cell + step)
		if has_cell(cell + step) and (ways.has(joint) or borders[joint] == "partial"):
			result.append(gaps[joint])
	return result


## Openings between cells and the gate, for the map: [middle, direction along the wall].
func passages() -> Array[Array]:
	var result: Array[Array] = [[GATE, Vector3.RIGHT]]
	for joint: String in gaps:
		if borders[joint] != "partial":
			continue
		var cells := joint.split("|")
		var a := cells[0].split(",")
		var b := cells[1].split(",")
		result.append([gaps[joint], Vector3.RIGHT if a[1] != b[1] else Vector3.BACK])
	return result


## The band of cells with some of its edge cut off, a random tree of ways
## through it, the kind of every border, and the way from the gate to the end.
func _lay_area(rng: RandomNumberGenerator) -> void:
	var band := 0
	for y in ROWS:
		if y > 1:
			band = clampi(band + rng.randi_range(-1, 1), -MAX_SIDE, MAX_SIDE)
		for x in range(band - 1, band + 2):
			kinds[Vector2i(x, y)] = ""
		if y > 1 and rng.randf() < POCKET_CHANCE:
			kinds[Vector2i(band + (2 if rng.randf() < 0.5 else -2), y)] = ""
	var to_cut := rng.randi_range(CUT_CELLS[0], CUT_CELLS[1])
	for attempt in 60:
		if to_cut == 0:
			break
		var cells := all_cells()
		cells.sort()
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		# Only the edge, never next to the gate, and the last row keeps two cells.
		var edge := STEPS.any(func(step: Vector2i) -> bool: return not has_cell(cell + step))
		var last_row := cells.filter(func(other: Vector2i) -> bool: return other.y == ROWS - 1).size()
		if not edge or cell.y == 0 or (cell.y == 1 and cell.x == 0) or (cell.y == ROWS - 1 and last_row <= 2):
			continue
		kinds.erase(cell)
		if _connected():
			to_cut -= 1
		else:
			kinds[cell] = ""
	# A random tree of ways from the gate, growing from cells already reached.
	var reached: Array[Vector2i] = [Vector2i.ZERO]
	var reach_set := {Vector2i.ZERO: true}
	while reach_set.size() < kinds.size():
		var from: Vector2i = reached[rng.randi() % reached.size()]
		var options: Array[Vector2i] = []
		for step: Vector2i in STEPS:
			if has_cell(from + step) and not reach_set.has(from + step):
				options.append(from + step)
		if options.is_empty():
			continue
		var next: Vector2i = options[rng.randi() % options.size()]
		ways[key(from, next)] = true
		reached.append(next)
		reach_set[next] = true
	var cells := all_cells()
	cells.sort()
	for cell: Vector2i in cells:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next := cell + step
			if not has_cell(next):
				continue
			var joint := key(cell, next)
			borders[joint] = _roll(rng, BORDERS_ON_WAY if ways.has(joint) else BORDERS)
			var middle := (center(cell) + center(next)) / 2.0
			var along := Vector3(0, 0, 1) if cell.y == next.y else Vector3(1, 0, 0)
			gaps[joint] = middle + along * rng.randf_range(-(CELL - GAP) / 2.0 + 4.0, (CELL - GAP) / 2.0 - 4.0)
	# The end: a cell of the last row, then the way to it along the tree.
	var last := cells.filter(func(cell: Vector2i) -> bool: return cell.y == ROWS - 1)
	var end: Vector2i = last[rng.randi() % last.size()]
	path = _way_to(end)


func _connected() -> bool:
	var seen := {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			if has_cell(cell + step) and not seen.has(cell + step):
				seen[cell + step] = true
				queue.append(cell + step)
	return seen.size() == kinds.size()


## Cells from the gate to a cell along the tree of ways.
func _way_to(goal: Vector2i) -> Array[Vector2i]:
	var came := {Vector2i.ZERO: Vector2i.ZERO}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			var next := cell + step
			if has_cell(next) and ways.has(key(cell, next)) and not came.has(next):
				came[next] = cell
				queue.append(next)
	var result: Array[Vector2i] = [goal]
	while result[0] != Vector2i.ZERO:
		result.insert(0, came[result[0]])
	return result


## A winding trail from the gate through the gaps of the way to the end and on
## through the fields to the barn, bending around the middles of its cells.
func _lay_trail(rng: RandomNumberGenerator) -> void:
	var points: Array[Vector3] = [GATE + Vector3(0, 0, 3), GATE]
	for i in road.size():
		if i > 0:
			points.append(gaps[key(road[i - 1], road[i])])
		var bend := Vector3(rng.randf_range(-TRAIL_WANDER, TRAIL_WANDER), 0, rng.randf_range(-TRAIL_WANDER, TRAIL_WANDER))
		# The road ends before the door of the barn.
		var last := center(road[i]) + Vector3(0, 0, 4)
		points.append(last if i == road.size() - 1 else center(road[i]) + bend)
	points.append(points.back())
	trail.clear()
	for i in range(1, points.size() - 2):
		var p0 := points[i - 1]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[i + 2]
		var steps := maxi(ceili(p1.distance_to(p2)), 1)
		for step in steps:
			var t := float(step) / steps
			trail.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	trail.append(points.back())
	for point: Vector3 in trail:
		var here := Vector2i(floori(point.x), floori(point.z))
		for dx in range(-TRAIL_REACH, TRAIL_REACH + 1):
			for dz in range(-TRAIL_REACH, TRAIL_REACH + 1):
				var square := here + Vector2i(dx, dz)
				var distance := Vector2(square.x + 0.5 - point.x, square.y + 0.5 - point.z).length()
				if distance < _trail_near.get(square, INF):
					_trail_near[square] = distance


## How far a spot is from the trail; INF when further than TRAIL_REACH.
func trail_distance(spot: Vector3) -> float:
	return _trail_near.get(Vector2i(floori(spot.x), floori(spot.z)), INF)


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
	return _roll(rng, _chances(KINDS))


static func _chances(table: Dictionary) -> Dictionary:
	var chances := {}
	for kind: String in table:
		chances[kind] = table[kind].chance
	return chances


## The fields beyond the last row of the forest: a block of cells, a few of its
## edge cut off, a tree of ways from the cell behind the end, fences or open
## borders inside, one narrow cut from the end of the forest and closed forest
## everywhere else between the areas. The barn lies in the far row.
func _lay_fields(rng: RandomNumberGenerator) -> void:
	var end: Vector2i = path.back()
	field_entry = Vector2i(end.x, ROWS)
	var left := end.x - rng.randi_range(1, FIELD_WIDTH - 2)
	var cells: Array[Vector2i] = []
	for y in range(ROWS, ROWS + FIELD_ROWS):
		for x in range(left, left + FIELD_WIDTH):
			cells.append(Vector2i(x, y))
	var to_cut := rng.randi_range(FIELD_CUT[0], FIELD_CUT[1])
	for attempt in 40:
		if to_cut == 0:
			break
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		var edge := STEPS.any(func(step: Vector2i) -> bool: return not cells.has(cell + step))
		var last_row := cells.filter(func(other: Vector2i) -> bool: return other.y == ROWS + FIELD_ROWS - 1).size()
		if not edge or cell == field_entry or (cell.y == ROWS + FIELD_ROWS - 1 and last_row <= 2):
			continue
		cells.erase(cell)
		if _reaches_all(field_entry, cells):
			to_cut -= 1
		else:
			cells.append(cell)
	cells.sort()
	for cell: Vector2i in cells:
		kinds[cell] = ""
		area[cell] = "fields"
	var reached: Array[Vector2i] = [field_entry]
	var reach_set := {field_entry: true}
	while reach_set.size() < cells.size():
		var from: Vector2i = reached[rng.randi() % reached.size()]
		var options: Array[Vector2i] = []
		for step: Vector2i in STEPS:
			if cells.has(from + step) and not reach_set.has(from + step):
				options.append(from + step)
		if options.is_empty():
			continue
		var next: Vector2i = options[rng.randi() % options.size()]
		ways[key(from, next)] = true
		reached.append(next)
		reach_set[next] = true
	for cell: Vector2i in cells:
		for step: Vector2i in STEPS:
			var next := cell + step
			if not has_cell(next) or borders.has(key(cell, next)):
				continue
			var joint := key(cell, next)
			if area[next] == "forest":
				borders[joint] = "closed"
				continue
			borders[joint] = "open" if ways.has(joint) and rng.randf() < 0.5 else _roll(rng, FIELD_BORDERS)
			var middle := (center(cell) + center(next)) / 2.0
			var along := Vector3(0, 0, 1) if cell.y == next.y else Vector3(1, 0, 0)
			gaps[joint] = middle + along * rng.randf_range(-(CELL - GAP) / 2.0 + 4.0, (CELL - GAP) / 2.0 - 4.0)
	# At least one fence, so the fields never read as one bare plain.
	var inner := borders.keys().filter(func(joint: String) -> bool:
		var pair := joint.split("|")
		var a := Vector2i(int(pair[0].split(",")[0]), int(pair[0].split(",")[1]))
		var b := Vector2i(int(pair[1].split(",")[0]), int(pair[1].split(",")[1]))
		return area.get(a) == "fields" and area.get(b) == "fields")
	if not inner.is_empty() and not inner.any(func(joint: String) -> bool: return borders[joint] == "partial"):
		borders[inner[rng.randi() % inner.size()]] = "partial"
	# The way out of the forest: a narrow cut in its wall.
	exit_joint = key(end, field_entry)
	borders[exit_joint] = "partial"
	ways[exit_joint] = true
	gaps[exit_joint] = (center(end) + center(field_entry)) / 2.0 + Vector3(rng.randf_range(-12.0, 12.0), 0, 0)
	var far := cells.filter(func(cell: Vector2i) -> bool: return cell.y == ROWS + FIELD_ROWS - 1)
	far.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absi(a.x - field_entry.x) > absi(b.x - field_entry.x))
	barn = far[0] if rng.randf() < 0.7 else far[rng.randi() % far.size()]
	road = _way_to(barn)


static func _reaches_all(start: Vector2i, cells: Array[Vector2i]) -> bool:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			if cells.has(cell + step) and not seen.has(cell + step):
				seen[cell + step] = true
				queue.append(cell + step)
	return seen.size() == cells.size()


static func _roll(rng: RandomNumberGenerator, chances: Dictionary) -> String:
	var roll := rng.randf()
	for kind: String in chances:
		if roll < chances[kind]:
			return kind
		roll -= chances[kind]
	return chances.keys()[0]
