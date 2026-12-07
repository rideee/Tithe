class_name DungeonMap
extends RefCounted
## A small connected dungeon made from square room modules. The first use is the
## cellar below the tithe barn. Its seed is derived from the world seed but kept
## separate, so adding a room never changes the forest above.

const CELL := 10.0
const DEPTH := 24.0
const ROOMS := [5, 6]
## Wide enough for the hero capsule even when a wall module has an uneven edge.
const DOOR_WIDTH := 3.2
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## The hatch outside the barn, the ladder inside and the ledger in the far room.
var outside := Vector3.ZERO
## One canonical surface destination, shared by the ladder and developer travel.
var exit := Vector3.ZERO
var entrance := Vector3.ZERO
var ledger := Vector3.ZERO
var reward := Vector3.ZERO
## Room cells, shared doors ("x,y|x,y"), walls and enemy groups.
var rooms: Array[Vector2i] = []
var doors: Dictionary = {}
var walls: Array[Array] = []
var packs: Array[Dictionary] = []
var ledger_room := Vector2i.ZERO
var anchor := Vector3.ZERO


func _init(world_seed: int, barn: Vector3) -> void:
	anchor = Vector3(barn.x, 0, barn.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("tithe_cellar") ^ world_seed
	_lay_rooms(rng)
	outside = barn + Vector3(0, 0.05, 5.2)
	exit = outside + Vector3(0, 0.05, 1.7)
	entrance = center(Vector2i.ZERO) + Vector3(0, 0.1, 2.0)
	ledger_room = _farthest_room()
	ledger = center(ledger_room) + Vector3(0, 0.8, -1.0)
	reward = center(ledger_room) + Vector3(2.8, 0.05, 2.8)
	_lay_walls()
	for i in range(1, rooms.size()):
		var cell: Vector2i = rooms[i]
		packs.append({"pos": center(cell) + Vector3(0, 0.1, 1.0), "cell": cell,
				"size": 3 if cell == ledger_room else rng.randi_range(2, 3), "spawned": false,
				"style": "cellar", "turn": rng.randf() * TAU, "cellar": true})


func center(cell: Vector2i) -> Vector3:
	# The same x/z as the barn, one storey far below the surface.
	return anchor + Vector3(cell.x * CELL, -DEPTH, -cell.y * CELL)


func has_room(cell: Vector2i) -> bool:
	return cell in rooms


func has_point(pos: Vector3) -> bool:
	if absf(pos.y + DEPTH) > 8.0:
		return false
	var local := pos - anchor
	var cell := Vector2i(roundi(local.x / CELL), roundi(-local.z / CELL))
	return has_room(cell) and Rect2(Vector2(center(cell).x, center(cell).z) - Vector2.ONE * CELL / 2.0,
			Vector2.ONE * CELL).grow(0.2).has_point(Vector2(pos.x, pos.z))


## Loot belongs inside a room, not piled in a doorway or over the ladder label.
## Only called for cellar drops; surface drops keep their original position.
func clear_of_passages(pos: Vector3) -> Vector3:
	var result := pos
	for key: String in doors:
		var pair := key.split("|")
		var a := center(_cell(pair[0]))
		var b := center(_cell(pair[1]))
		var middle := (a + b) / 2.0
		if Vector2(pos.x - middle.x, pos.z - middle.z).length() < 2.5:
			var direction := (b - a).normalized()
			var side := 1.0 if (pos - middle).dot(direction) >= 0.0 else -1.0
			result = middle + direction * side * 2.7
			result.y = pos.y
			break
	var ladder := entrance - Vector3(0, 0.1, 2.0)
	if Vector2(result.x - ladder.x, result.z - ladder.z).length() < 2.0:
		result = entrance + Vector3(1.8, 0.0, 0.8)
		result.y = pos.y
	return result


func bounds() -> Rect2:
	var result := Rect2()
	for cell in rooms:
		var middle := center(cell)
		var rect := Rect2(middle.x - CELL / 2.0, middle.z - CELL / 2.0, CELL, CELL)
		result = rect if rooms.find(cell) == 0 else result.merge(rect)
	return result


func _lay_rooms(rng: RandomNumberGenerator) -> void:
	rooms.append(Vector2i.ZERO)
	var wanted := rng.randi_range(ROOMS[0], ROOMS[1])
	var attempts := 0
	while rooms.size() < wanted and attempts < 200:
		attempts += 1
		var from: Vector2i = rooms[rng.randi_range(0, rooms.size() - 1)]
		var step: Vector2i = STEPS[rng.randi_range(0, STEPS.size() - 1)]
		var next: Vector2i = from + step
		if has_room(next) or absi(next.x) > 2 or absi(next.y) > 2:
			continue
		rooms.append(next)
		doors[_key(from, next)] = true


func _farthest_room() -> Vector2i:
	var distance := {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in STEPS:
			var next: Vector2i = cell + step
			if doors.has(_key(cell, next)) and not distance.has(next):
				distance[next] = distance[cell] + 1
				queue.append(next)
	var result := Vector2i.ZERO
	for cell in distance:
		if distance[cell] > distance[result]:
			result = cell
	return result


func _lay_walls() -> void:
	var half := CELL / 2.0
	for cell in rooms:
		var middle := center(cell)
		# Cell y grows towards negative world z; keep each neighbour on this
		# exact physical side, otherwise its doorway is cut in the opposite wall.
		var sides := [
			[Vector2i(0, -1), middle + Vector3(half, 0, half), middle + Vector3(-half, 0, half)],
			[Vector2i(1, 0), middle + Vector3(half, 0, -half), middle + Vector3(half, 0, half)],
			[Vector2i(0, 1), middle + Vector3(-half, 0, -half), middle + Vector3(half, 0, -half)],
			[Vector2i(-1, 0), middle + Vector3(-half, 0, half), middle + Vector3(-half, 0, -half)],
		]
		for side: Array in sides:
			var other: Vector2i = cell + side[0]
			# Each shared side belongs to the room with the smaller coordinates.
			if has_room(other) and (other.y < cell.y or (other.y == cell.y and other.x < cell.x)):
				continue
			var from: Vector3 = side[1]
			var to: Vector3 = side[2]
			if has_room(other) and doors.has(_key(cell, other)):
				var along := (to - from).normalized()
				var doorway := (from + to) / 2.0
				walls.append([from, doorway - along * DOOR_WIDTH / 2.0])
				walls.append([doorway + along * DOOR_WIDTH / 2.0, to])
			else:
				walls.append([from, to])


static func _cell(text: String) -> Vector2i:
	var pair := text.split(",")
	return Vector2i(int(pair[0]), int(pair[1]))


static func _key(a: Vector2i, b: Vector2i) -> String:
	if b.y < a.y or (b.y == a.y and b.x < a.x):
		var swap := a
		a = b
		b = swap
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]
