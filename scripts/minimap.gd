class_name Minimap
extends Control
## Map of the surroundings, turned like the camera so that up is where the camera
## looks. The small one sits in a corner and can be dragged; the large one (Tab) is
## drawn over the game or in a window. Shows the ground of the forest with its
## passages, the village, obstacles, portals, people, enemies and allies.

const SMALL_SIZE := 220.0
const SMALL_MIN := 120.0
## Pixels per metre.
const SMALL_SCALE := 3.0
const LARGE_SCALE := 13.0
const LARGE_WINDOW := 700.0
const ENEMY := Color("e0473a")
const ALLY := Color("5fd36a")
const PORTAL := Color("6fa8ff")
const PLACE := Color("e8c66a")
const LINE := Color("c9b48a")
const FOREST_GROUND := Color(0.36, 0.42, 0.3, 0.22)
const VILLAGE_GROUND := Color(0.6, 0.48, 0.3, 0.28)
const HOUSE := Color("7a5a3c")

var world: World
var windows: ItemWindows
## true for the large map shown with Tab.
var large := false

var _forest_shape: Array[PackedVector2Array] = []
var _dragging := false
var _grab := Vector2.ZERO


func _process(_delta: float) -> void:
	if not Net.active:
		return
	visible = _wanted()
	if visible:
		queue_redraw()


func _wanted() -> bool:
	if world.local_player() == null:
		return false
	if large:
		return Settings.map_shown and not windows.menu_open()
	return Settings.minimap and not Settings.map_shown


## Small map: its rectangle on the screen, moved below the inventory when that is open.
func frame() -> Rect2:
	if large:
		if Settings.map_overlay:
			return Rect2(Vector2.ZERO, size)
		return Rect2((size - Vector2.ONE * LARGE_WINDOW) / 2.0, Vector2.ONE * LARGE_WINDOW)
	if windows.inventory_open:
		var bag := windows.inventory_area()
		var room := size.y - bag.end.y - 110.0
		var side := clampf(room, SMALL_MIN, SMALL_SIZE)
		if room >= SMALL_MIN:
			return Rect2(Vector2(bag.end.x - side, bag.end.y + 8), Vector2.ONE * side)
		return Rect2(Vector2(bag.position.x - SMALL_SIZE - 10, bag.position.y), Vector2.ONE * SMALL_SIZE)
	var corner: Vector2 = Settings.windows.get("minimap", Vector2(size.x - SMALL_SIZE - 20, 44))
	corner = corner.clamp(Vector2.ZERO, size - Vector2.ONE * SMALL_SIZE)
	return Rect2(corner, Vector2.ONE * SMALL_SIZE)


func owns_mouse() -> bool:
	return visible and not large and not Settings.mouse_captured and frame().has_point(get_local_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if large or not visible or Settings.mouse_captured or windows.inventory_open:
		return
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and frame().has_point(button.position):
			_dragging = true
			_grab = button.position - frame().position
			get_viewport().set_input_as_handled()
		elif not button.pressed and _dragging:
			_dragging = false
			Settings.save()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		Settings.windows["minimap"] = (event.position - _grab).clamp(Vector2.ZERO, size - Vector2.ONE * SMALL_SIZE)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var me := world.local_player()
	if me == null:
		return
	var area := frame()
	var opacity := Settings.map_opacity if large else (Settings.minimap_dim if windows.inventory_open else Settings.minimap_opacity)
	var overlay := large and Settings.map_overlay
	if not overlay:
		draw_style_box(UiStyle.box(Color(0.03, 0.03, 0.035, 0.8 * opacity), Color(UiStyle.GOLD_DIM, opacity), 8, 1), area)
	var scale := LARGE_SCALE if large else SMALL_SCALE
	var center := me.visual_position()
	var yaw := Settings.view_yaw()
	var middle := area.get_center()
	var to_screen := func(pos: Vector3) -> Vector2:
		var dx := pos.x - center.x
		var dz := pos.z - center.z
		return middle + Vector2(dx * cos(yaw) - dz * sin(yaw), dx * sin(yaw) + dz * cos(yaw)) * scale
	var inside := func(point: Vector2) -> bool: return area.grow(-6).has_point(point)
	var fade := func(color: Color, alpha := 1.0) -> Color: return Color(color, color.a * alpha * opacity)

	var inner := area.grow(-4)
	# Ground where one can walk: parts of the forest and the village, without borders.
	if _forest_shape.is_empty():
		_forest_shape = _merged_cells()
	for shape: PackedVector2Array in _forest_shape:
		_ground(inner, shape, to_screen, fade.call(FOREST_GROUND))
	var village := ForestMap.VILLAGE
	_ground(inner, _corners(village), to_screen, fade.call(VILLAGE_GROUND))
	for house: Rect2 in Village.footprints():
		_ground(inner, _corners(house), to_screen, fade.call(HOUSE, 0.85))
	# The fence with its gate.
	var gate := Village.GATE_HALF
	var corners := [Vector3(-gate, 0, village.position.y), Vector3(village.position.x, 0, village.position.y),
			Vector3(village.position.x, 0, village.end.y), Vector3(village.end.x, 0, village.end.y),
			Vector3(village.end.x, 0, village.position.y), Vector3(gate, 0, village.position.y)]
	for i in corners.size() - 1:
		_clipped_line(inner, to_screen.call(corners[i]), to_screen.call(corners[i + 1]), fade.call(LINE, 0.6), 2.0 if large else 1.2)
	# Passages between the parts of the forest: a soft bar across each opening.
	for passage: Array in world.map.passages():
		var half: Vector3 = passage[1] * ForestMap.GAP * 0.3
		_clipped_line(inner, to_screen.call(passage[0] - half), to_screen.call(passage[0] + half),
				fade.call(LINE, 0.45), 5.0 if large else 3.0)
	# Campfire.
	var camp: Vector2 = to_screen.call(Vector3.ZERO)
	if inside.call(camp):
		draw_circle(camp, 6.0 if large else 3.0, fade.call(Color.BLACK, 0.6))
		draw_circle(camp, 4.5 if large else 2.5, fade.call(Color("ff9a3c")))
	for spot: Vector3 in world.scenery.obstacles:
		var point: Vector2 = to_screen.call(spot)
		if inside.call(point):
			draw_circle(point, 3.5 if large else 1.6, fade.call(Color("a39a8a"), 0.7))
	for target: Dictionary in world.interactables:
		var point: Vector2 = to_screen.call(target.pos)
		if not inside.call(point):
			continue
		if target.kind == "portal":
			draw_arc(point, 8.0 if large else 4.0, 0, TAU, 20, fade.call(PORTAL), 3.0 if large else 2.0, true)
		else:
			var half := 5.0 if large else 3.0
			draw_rect(Rect2(point - Vector2.ONE * (half + 1.5), Vector2.ONE * (half + 1.5) * 2.0), fade.call(Color.BLACK, 0.6))
			draw_rect(Rect2(point - Vector2.ONE * half, Vector2.ONE * half * 2.0), fade.call(PLACE))
	for enemy: Enemy in world.combat.enemies.values():
		if enemy.life <= 0.0:
			continue
		var point: Vector2 = to_screen.call(enemy.visual_position())
		if inside.call(point):
			draw_circle(point, 6.0 if large else 3.2, fade.call(Color.BLACK, 0.6))
			draw_circle(point, 4.5 if large else 2.6, fade.call(ENEMY))
	var font := get_theme_default_font()
	if large:
		var label := Lang.t("map.village")
		var spot: Vector2 = to_screen.call(Vector3(village.get_center().x, 0, village.get_center().y + 9.0))
		if inside.call(spot):
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string_outline(font, spot - Vector2(width / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, fade.call(Color.BLACK, 0.8))
			draw_string(font, spot - Vector2(width / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, fade.call(PLACE))
	for id: int in world.players:
		var hero: Player = world.players[id]
		if hero == me:
			continue
		var point: Vector2 = to_screen.call(hero.visual_position())
		if inside.call(point):
			draw_circle(point, 7.0 if large else 3.8, fade.call(Color.BLACK, 0.6))
			draw_circle(point, 5.5 if large else 3.2, fade.call(ALLY))
			if large:
				var name: String = Net.players.get(id, {}).get("name", "")
				draw_string_outline(font, point + Vector2(7, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, fade.call(Color.BLACK))
				draw_string(font, point + Vector2(7, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fade.call(ALLY))
	# The own hero: an arrow pointing where the hero faces.
	var facing := me.facing()
	var tip := Vector2(facing.x * cos(yaw) - facing.z * sin(yaw), facing.x * sin(yaw) + facing.z * cos(yaw)).normalized()
	var length := 13.0 if large else 7.0
	var side := tip.orthogonal() * length * 0.55
	var arrow := PackedVector2Array([middle + tip * length, middle - tip * length * 0.6 + side, middle - tip * length * 0.25, middle - tip * length * 0.6 - side])
	draw_colored_polygon(arrow, fade.call(Color("f4ecd8")))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), fade.call(Color.BLACK, 0.7), 1.0, true)


## Outline of all parts of the forest as one shape (x, z), so that no borders
## between them show.
func _merged_cells() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for cell: Vector2i in world.map.all_cells():
		var next := _corners(ForestMap.cell_rect(cell))
		var joined := false
		for i in result.size():
			var merged := Geometry2D.merge_polygons(result[i], next)
			# Separate shapes give two outlines; a ring of parts gives one outline
			# and a hole, which simply stays filled.
			if merged.size() == 2 and Geometry2D.is_point_in_polygon(merged[1][0], merged[0]):
				merged = [merged[0]]
			elif merged.size() == 2 and Geometry2D.is_point_in_polygon(merged[0][0], merged[1]):
				merged = [merged[1]]
			if merged.size() == 1:
				result[i] = merged[0]
				joined = true
				break
		if not joined:
			result.append(next)
	return result


static func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## A shape of the ground (x, z), turned with the map and cut to the frame.
func _ground(frame_area: Rect2, outline: PackedVector2Array, to_screen: Callable, color: Color) -> void:
	var shape := PackedVector2Array()
	for corner: Vector2 in outline:
		shape.append(to_screen.call(Vector3(corner.x, 0, corner.y)))
	var window := PackedVector2Array([frame_area.position, Vector2(frame_area.end.x, frame_area.position.y),
			frame_area.end, Vector2(frame_area.position.x, frame_area.end.y)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(shape, window):
		draw_colored_polygon(piece, color)


## Line cut to the rectangle, so the edge of the area never spills out of the frame.
func _clipped_line(area: Rect2, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var start := 0.0
	var end := 1.0
	var delta := to - from
	for axis in 2:
		for bound: float in [area.position[axis], area.end[axis]]:
			if absf(delta[axis]) < 0.0001:
				if (bound == area.position[axis] and from[axis] < bound) or (bound == area.end[axis] and from[axis] > bound):
					return
				continue
			var t := (bound - from[axis]) / delta[axis]
			var entering := (delta[axis] > 0.0) == (bound == area.position[axis])
			if entering:
				start = maxf(start, t)
			else:
				end = minf(end, t)
	if start < end:
		draw_line(from + delta * start, from + delta * end, color, width, true)
