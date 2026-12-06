class_name Minimap
extends Control
## Map of the surroundings, turned like the camera so that up is where the camera
## looks. The small one sits in a corner and can be dragged; the large one (Tab) is
## drawn over the game or in a window. Like an old automap it only shows what the
## hero has seen (World.revealed): walls of the forest and clumps of trees and
## rocks as uneven lines, the village, portals, waypoints, people with their
## names, enemies and allies. Openings between parts are simply gaps.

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
const VILLAGE_GROUND := Color(0.6, 0.48, 0.3, 0.13)
const WALL := Color("b7a27a")
const WAYPOINT := Color("7fb2ff")
const HOUSE := Color("7a5a3c")

## Points of a clump outline between two of its corners.
const CURVE_STEPS := 5

var world: World
var windows: ItemWindows
## true for the large map shown with Tab.
var large := false

## Outline of each clump of trees and rocks (x, z), made once.
var _clump_shapes: Array[PackedVector2Array] = []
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
	var corner: Vector2 = Settings.windows.get("minimap", Vector2(UiStyle.frame(size).end.x - SMALL_SIZE - 20, 44))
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
	var village := ForestMap.VILLAGE
	_ground(inner, _corners(village), to_screen, fade.call(VILLAGE_GROUND))
	for house: Dictionary in Village.houses():
		_ground(inner, Village.outline(house), to_screen, fade.call(HOUSE, 0.85))
	# The fence with its gate.
	var gate := Village.GATE_HALF
	var corners := [Vector3(-gate, 0, village.position.y), Vector3(village.position.x, 0, village.position.y),
			Vector3(village.position.x, 0, village.end.y), Vector3(village.end.x, 0, village.end.y),
			Vector3(village.end.x, 0, village.position.y), Vector3(gate, 0, village.position.y)]
	for i in corners.size() - 1:
		_clipped_line(inner, to_screen.call(corners[i]), to_screen.call(corners[i + 1]), fade.call(LINE, 0.6), 2.0 if large else 1.2)
	# Walls of the forest that the hero has seen.
	var reach := (area.size.length() / 2.0) / scale + 6.0
	for wall: Array in world.scenery.walls:
		var halfway: Vector3 = (wall[0] + wall[1]) / 2.0
		if absf(halfway.x - center.x) > reach or absf(halfway.z - center.z) > reach or not world.is_revealed(halfway):
			continue
		_clipped_line(inner, to_screen.call(wall[0]), to_screen.call(wall[1]), fade.call(WALL, 0.8), 2.5 if large else 1.6)
	# Campfire.
	var camp: Vector2 = to_screen.call(Village.campfire())
	if inside.call(camp):
		draw_circle(camp, 6.0 if large else 3.0, fade.call(Color.BLACK, 0.6))
		draw_circle(camp, 4.5 if large else 2.5, fade.call(Color("ff9a3c")))
	# Clumps of trees and rocks as uneven outlines.
	if _clump_shapes.is_empty():
		_clump_shapes = _clump_outlines()
	for shape: PackedVector2Array in _clump_shapes:
		var first := Vector3(shape[0].x, 0, shape[0].y)
		if absf(first.x - center.x) > reach or absf(first.z - center.z) > reach or not world.is_revealed(first):
			continue
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			_clipped_line(inner, to_screen.call(Vector3(a.x, 0, a.y)), to_screen.call(Vector3(b.x, 0, b.y)), fade.call(WALL, 0.55), 1.8 if large else 1.0)
	var font := get_theme_default_font()
	for target: Dictionary in world.interactables:
		var point: Vector2 = to_screen.call(target.pos)
		if not inside.call(point) or not world.is_revealed(target.pos):
			continue
		match target.kind:
			"portal":
				draw_arc(point, 8.0 if large else 4.0, 0, TAU, 20, fade.call(PORTAL), 3.0 if large else 2.0, true)
			"waypoint":
				# Only found stones shine; the others are plain grey rings.
				var found: bool = world.waypoints[target.index].id in Save.character.get("waypoints", [])
				var color: Color = WAYPOINT if found else Color(WALL, 0.6)
				draw_arc(point, 7.0 if large else 4.0, 0, TAU, 16, fade.call(color), 3.0 if large else 1.8, true)
				if found:
					draw_circle(point, 2.5 if large else 1.4, fade.call(WAYPOINT))
			"cave":
				draw_arc(point, 8.0 if large else 4.5, PI, TAU, 10, fade.call(WALL), 3.0 if large else 2.0, true)
			_:
				var half := 5.0 if large else 3.0
				draw_rect(Rect2(point - Vector2.ONE * (half + 1.5), Vector2.ONE * (half + 1.5) * 2.0), fade.call(Color.BLACK, 0.6))
				draw_rect(Rect2(point - Vector2.ONE * half, Vector2.ONE * half * 2.0), fade.call(PLACE))
		# People are named on both maps, places only on the large one.
		if target.kind in Data.PEOPLE_LOOKS or (large and target.kind in ["waypoint", "cave", "stash"]):
			var text := Lang.t("interact." + target.kind)
			var text_size := 15 if large else 11
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			var spot := point + Vector2(-width / 2.0, -(9.0 if large else 6.0))
			if area.grow(-2).has_point(spot) and area.grow(-2).has_point(spot + Vector2(width, 0)):
				draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 4, fade.call(Color.BLACK, 0.85))
				draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, fade.call(PLACE))
	for enemy: Enemy in world.combat.enemies.values():
		if enemy.life <= 0.0:
			continue
		var point: Vector2 = to_screen.call(enemy.visual_position())
		if inside.call(point):
			draw_circle(point, 6.0 if large else 3.2, fade.call(Color.BLACK, 0.6))
			draw_circle(point, 4.5 if large else 2.6, fade.call(ENEMY))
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


## An uneven, smooth ring around each clump of trees and rocks.
func _clump_outlines() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for clump: Array in world.scenery.clumps:
		var middle: Vector3 = clump[0]
		var radius: float = clump[1]
		var shape := PackedVector2Array()
		for i in 9:
			var angle := i * TAU / 9.0
			var wobble := 0.82 + 0.36 * fposmod(sin(middle.x * 3.1 + middle.z * 1.7 + i * 2.3) * 917.3, 1.0)
			shape.append(Vector2(middle.x, middle.z) + Vector2(radius * wobble, 0).rotated(angle))
		result.append(_rounded(shape, CURVE_STEPS))
	return result


## A closed curve through the corners (Catmull-Rom), so outlines bend softly.
static func _rounded(corners: PackedVector2Array, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := corners.size()
	for i in count:
		var p0 := corners[(i - 1 + count) % count]
		var p1 := corners[i]
		var p2 := corners[(i + 1) % count]
		var p3 := corners[(i + 2) % count]
		for step in steps:
			var t := float(step) / steps
			var t2 := t * t
			var t3 := t2 * t
			result.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3))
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
		# Slivers along the edge of the frame cannot be filled.
		if not Geometry2D.triangulate_polygon(piece).is_empty():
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
