class_name ForestMap
extends RefCounted
## Layout of the world: the village in the south and the forest north of its
## gate. The forest is a winding main path of square cells leading north to its
## end, with a few short side branches. Joined cells have a gap in the wall
## between them; deeper cells hold stronger enemies. Everything comes from the
## given random generator, so all players get the same forest.

const CELL := 24.0
## The village (x, z); its gate is in the middle of the northern fence.
const VILLAGE := Rect2(-22, -14, 44, 34)
const GATE := Vector3(0, 0, -14)
## Cells of the main path, counted from the gate, and how far it may wander sideways.
const PATH_LENGTH := 8
const MAX_SIDE := 3
## The end lies at least this many rows north of the gate.
const MIN_ROWS := 5
## Side branches: how many and how long.
const BRANCHES := 3
const BRANCH_LENGTH := [1, 2]
## Chance that two neighbouring cells that are not joined get a way anyway.
const LOOP_CHANCE := 0.25
## Width of the opening between two joined cells.
const GAP := 8.0
## Kind of a cell: chance and number of trees and rocks inside.
const KINDS := {
	"clearing": {"chance": 0.3, "obstacles": 9},
	"woods": {"chance": 0.45, "obstacles": 26},
	"rocks": {"chance": 0.25, "obstacles": 16},
}
## The last cell of the main path; later the gate of the monastery.
const END_KIND := {"obstacles": 12}
## Kinds of enemies in the groups, picked at random.
const PACK_KINDS := ["thug", "thug", "knifer", "crossbowman"]
## Trees and rocks keep this far from the middle of a cell, where groups stand.
const OPEN_MIDDLE := 5.0
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Cell -> kind, for every cell of the forest. Cell (0, 0) lies just north of the gate.
var kinds: Dictionary = {}
## Cell -> steps from the gate along the open ways.
var depth: Dictionary = {}
## "x,y|x,y" of joined neighbours (smaller cell first) -> centre of the gap along the wall.
var gaps: Dictionary = {}
## Cells of the main path in order, from the gate to the end.
var path: Array[Vector2i] = []

## Host's enemy groups: { pos, cell, size, spawned }
var packs: Array[Dictionary] = []


func _init(rng: RandomNumberGenerator) -> void:
	_lay_path(rng)
	_add_branches(rng)
	_add_loops(rng)
	_measure_depth()
	for cell: Vector2i in kinds:
		kinds[cell] = "end" if cell == path.back() else _roll_kind(rng)
	for cell: Vector2i in all_cells():
		var count := 1 if depth[cell] == 0 else (3 if kinds[cell] == "end" else 2)
		for i in count:
			var spot := center(cell) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			packs.append({"pos": spot, "cell": cell, "size": rng.randi_range(3, 5), "spawned": false})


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
					result.append([from, gap - along * GAP / 2.0])
					result.append([gap + along * GAP / 2.0, to])
				else:
					result.append([from, to])
			elif i == 0 and cell.y == 0:
				# Along the village fence only the part beyond it needs trees.
				for piece: Array in [[minf(from.x, to.x), VILLAGE.position.x], [VILLAGE.end.x, maxf(from.x, to.x)]]:
					if piece[1] - piece[0] > 0.5:
						result.append([Vector3(piece[0], 0, from.z), Vector3(piece[1], 0, from.z)])
			else:
				result.append([from, to])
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
	var roll := rng.randf()
	for kind: String in KINDS:
		if roll < KINDS[kind].chance:
			return kind
		roll -= KINDS[kind].chance
	return "woods"
