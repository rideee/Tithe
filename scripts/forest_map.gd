class_name ForestMap
extends RefCounted
## Layout of the forest: a grid of square cells joined like a maze, with the camp
## in the middle of the southern edge. Cells that are joined have a gap in the
## wall between them; deeper cells hold stronger enemies. Everything comes from
## the given random generator, so all players get the same forest.

const CELL := 24.0
const COLS := 5
const ROWS := 5
const CAMP_CELL := Vector2i(2, 0)
## Extra openings beyond the maze, so not every way is a dead end.
const EXTRA_LINKS := 3
## Width of the opening between two joined cells.
const GAP := 8.0
## Kind of a cell: chance and number of trees and rocks inside.
const KINDS := {
	"clearing": {"chance": 0.3, "obstacles": 9},
	"woods": {"chance": 0.45, "obstacles": 26},
	"rocks": {"chance": 0.25, "obstacles": 16},
}
## Kinds of enemies in the groups, picked at random.
const PACK_KINDS := ["thug", "thug", "knifer", "crossbowman"]

## Cell -> kind.
var kinds: Dictionary = {}
## Cell -> steps from the camp along the open ways.
var depth: Dictionary = {}
## "x,y|x,y" of joined neighbours (smaller cell first) -> centre of the gap along the wall.
var gaps: Dictionary = {}
## Trees and rocks keep this far from the middle of a cell, where groups stand.
const OPEN_MIDDLE := 5.0

## Host's enemy groups: one in the cells next to the camp, two deeper.
## { pos, cell, size, spawned }
var packs: Array[Dictionary] = []


func _init(rng: RandomNumberGenerator) -> void:
	_join_cells(rng)
	_measure_depth()
	for cell: Vector2i in all_cells():
		kinds[cell] = "camp" if cell == CAMP_CELL else _roll_kind(rng)
	for cell: Vector2i in all_cells():
		if depth[cell] == 0:
			continue
		for i in (1 if depth[cell] == 1 else 2):
			var spot := center(cell) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			packs.append({"pos": spot, "cell": cell, "size": rng.randi_range(3, 5), "spawned": false})


static func all_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in ROWS:
		for x in COLS:
			result.append(Vector2i(x, y))
	return result


## Centre of a cell on the ground. Row 0 is the south; the north is -Z.
static func center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x - CAMP_CELL.x) * CELL, 0, -(cell.y - CAMP_CELL.y) * CELL)


static func cell_at(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / CELL) + CAMP_CELL.x, roundi(-pos.z / CELL) + CAMP_CELL.y)


static func has_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < COLS and cell.y < ROWS


## The whole map seen from above: x and z.
static func bounds() -> Rect2:
	var corner := center(Vector2i(0, ROWS - 1)) - Vector3(CELL, 0, CELL) / 2.0
	return Rect2(corner.x, corner.z, COLS * CELL, ROWS * CELL)


## Level of the place: 1 next to the camp, higher deeper in the forest.
func level_at(pos: Vector3) -> int:
	var cell := cell_at(pos)
	if not has_cell(cell):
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


## Walls between neighbours and around the map: [from, to] on the ground, with
## the gaps of joined cells left out.
func walls() -> Array[Array]:
	var result: Array[Array] = []
	for cell: Vector2i in all_cells():
		var middle := center(cell)
		var half := CELL / 2.0
		# Each cell draws its eastern and northern side; the map edge the other two.
		for side: Array in [[Vector2i(1, 0), Vector3(half, 0, -half), Vector3(half, 0, half)],
				[Vector2i(0, 1), Vector3(-half, 0, -half), Vector3(half, 0, -half)]]:
			var other: Vector2i = cell + side[0]
			var from: Vector3 = middle + side[1]
			var to: Vector3 = middle + side[2]
			if not has_cell(other):
				result.append([from, to])
			elif joined(cell, other):
				var along := (to - from).normalized()
				var gap: Vector3 = gaps[key(cell, other)]
				result.append([from, gap - along * GAP / 2.0])
				result.append([gap + along * GAP / 2.0, to])
			else:
				result.append([from, to])
		if cell.x == 0:
			result.append([middle + Vector3(-half, 0, half), middle + Vector3(-half, 0, -half)])
		if cell.y == 0:
			result.append([middle + Vector3(-half, 0, half), middle + Vector3(half, 0, half)])
	return result


## Middle of each opening of a cell, for keeping the way through it free.
func openings(cell: Vector2i) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if has_cell(cell + step) and joined(cell, cell + step):
			result.append(gaps[key(cell, cell + step)])
	return result


func _join_cells(rng: RandomNumberGenerator) -> void:
	var visited := {CAMP_CELL: true}
	var stack: Array[Vector2i] = [CAMP_CELL]
	while not stack.is_empty():
		var cell: Vector2i = stack.back()
		var options: Array[Vector2i] = []
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if has_cell(cell + step) and not visited.has(cell + step):
				options.append(cell + step)
		if options.is_empty():
			stack.pop_back()
			continue
		var next: Vector2i = options[rng.randi() % options.size()]
		_open(cell, next, rng)
		visited[next] = true
		stack.append(next)
	var added := 0
	for attempt in 40:
		if added >= EXTRA_LINKS:
			break
		var cell := Vector2i(rng.randi() % COLS, rng.randi() % ROWS)
		var next: Vector2i = cell + [Vector2i(1, 0), Vector2i(0, 1)][rng.randi() % 2]
		if has_cell(next) and not joined(cell, next):
			_open(cell, next, rng)
			added += 1


func _open(a: Vector2i, b: Vector2i, rng: RandomNumberGenerator) -> void:
	var middle := (center(a) + center(b)) / 2.0
	var along := Vector3(0, 0, 1) if a.y == b.y else Vector3(1, 0, 0)
	gaps[key(a, b)] = middle + along * rng.randf_range(-5.0, 5.0)


func _measure_depth() -> void:
	depth = {CAMP_CELL: 0}
	var queue: Array[Vector2i] = [CAMP_CELL]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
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
