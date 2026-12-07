class_name RegionMap
extends Control
## Map of the whole region (key M), drawn like an old chart: north is up, the
## village, the parts of the forest the hero has seen, the road north, the
## heroes and the found waypoints. Opened at a waypoint it is also the travel
## window: a click on another found waypoint takes the hero there.

const PAPER := Color(0.78, 0.69, 0.52)
const PAPER_DARK := Color(0.55, 0.45, 0.31)
const INK := Color(0.24, 0.17, 0.1)
const FOREST_INK := Color(0.2, 0.27, 0.16)
const ROAD := Color(0.45, 0.3, 0.17)
const FIELD_INK := Color(0.55, 0.42, 0.12)
const RUNE := Color(0.22, 0.45, 0.85)
const MARGIN := 46.0

var world: World
var shown := false
## Opened at a waypoint: found waypoints can be clicked.
var travel := false

var _paper: NoiseTexture2D
## Waypoint index -> its spot on the screen while drawn.
var _spots: Dictionary = {}


func _ready() -> void:
	_paper = NoiseTexture2D.new()
	_paper.width = 256
	_paper.height = 256
	_paper.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	_paper.noise = noise
	# Only a soft play of light and dark, like old paper.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.86, 0.84, 0.8))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	_paper.color_ramp = ramp


func _process(_delta: float) -> void:
	if not Net.active:
		return
	visible = shown
	mouse_filter = Control.MOUSE_FILTER_STOP if shown and not Settings.mouse_captured else Control.MOUSE_FILTER_IGNORE
	if shown:
		queue_redraw()


func toggle() -> void:
	shown = not shown
	travel = false


func open_travel() -> void:
	shown = true
	travel = true


func owns_mouse() -> bool:
	return shown and _frame().has_point(get_local_mouse_position())


func _frame() -> Rect2:
	var side := minf(size.x * 0.8, size.y * 0.86)
	var frame_size := Vector2(side * 1.1, side)
	return Rect2((size - frame_size) / 2.0, frame_size)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if not shown or button == null or not button.pressed:
		return
	accept_event()
	if button.button_index == MOUSE_BUTTON_RIGHT or not _frame().has_point(button.position):
		shown = false
		return
	if not travel or button.button_index != MOUSE_BUTTON_LEFT:
		return
	for index: int in _spots:
		if _spots[index].distance_to(button.position) < 18.0:
			Sound.play("ui_click", -4.0)
			Net.send_request("waypoint", [index])
			shown = false
			return


## Places of the world (x, z) and their spot on the paper.
func _projection(frame: Rect2) -> Array:
	var area := world.map.bounds().grow(8.0)
	var inner := frame.grow(-MARGIN)
	var scale := minf(inner.size.x / area.size.x, (inner.size.y - 30.0) / area.size.y)
	var offset := inner.position + (inner.size - area.size * scale) / 2.0 + Vector2(0, 14)
	return [area, scale, offset]


func _draw() -> void:
	if not Net.active or world == null or world.local_player() == null:
		return
	var frame := _frame()
	_spots.clear()
	# Old paper with a dark edge.
	draw_rect(frame.grow(6), Color(0, 0, 0, 0.55))
	draw_texture_rect(_paper, frame, true, PAPER)
	for i in 6:
		draw_rect(frame.grow(-i * 5.0), Color(PAPER_DARK, 0.16 - i * 0.025), false, 6.0)
	draw_rect(frame.grow(-14), Color(INK, 0.6), false, 2.0)
	var projection := _projection(frame)
	var area: Rect2 = projection[0]
	var scale: float = projection[1]
	var offset: Vector2 = projection[2]
	var at := func(pos: Vector3) -> Vector2: return offset + (Vector2(pos.x, pos.z) - area.position) * scale
	var font := UiStyle.TITLE_FONT
	var seen := _seen_cells()
	# Parts of the forest: trees drawn as little marks; unknown parts are blank.
	var rng := RandomNumberGenerator.new()
	for cell: Vector2i in world.map.all_cells():
		if not seen.has(cell):
			continue
		var rect := ForestMap.cell_rect(cell)
		var corner: Vector2 = at.call(Vector3(rect.position.x, 0, rect.position.y))
		var shade := Rect2(corner, rect.size * scale)
		rng.seed = hash(cell)
		if world.map.area.get(cell) == "fields":
			# Fields: a pale patch with furrows.
			draw_rect(shade.grow(-1), Color(FIELD_INK, 0.16))
			var rows := 7
			for i in rows:
				var y := shade.position.y + (i + 0.5) / rows * shade.size.y
				var bend := rng.randf_range(-0.08, 0.08) * shade.size.y
				draw_line(Vector2(shade.position.x + 4, y), Vector2(shade.end.x - 4, y + bend), Color(FIELD_INK, 0.35), 1.0, true)
			continue
		draw_rect(shade.grow(-1), Color(FOREST_INK, 0.13))
		for i in 40:
			var spot := shade.position + Vector2(rng.randf(), rng.randf()) * shade.size
			_tree_mark(spot, scale * rng.randf_range(2.0, 3.2))
	for wall: Array in world.scenery.walls:
		var middle: Vector3 = (wall[0] + wall[1]) / 2.0
		if seen.has(ForestMap.cell_at(middle)) or seen.has(ForestMap.cell_at(middle + Vector3(0, 0, 1))):
			draw_line(at.call(wall[0]), at.call(wall[1]), Color(FOREST_INK, 0.75), 2.0, true)
	# The trail from the gate to the end, where the hero has been.
	var trail: PackedVector3Array = world.map.trail
	var run := PackedVector2Array()
	for i in range(0, trail.size(), 3):
		if world.is_revealed(trail[i]):
			run.append(at.call(trail[i]))
		if (not world.is_revealed(trail[i]) or i + 3 >= trail.size()) and run.size() > 1:
			draw_polyline(run, Color(ROAD, 0.55), 2.0, true)
			run.clear()
		elif not world.is_revealed(trail[i]):
			run.clear()
	# The village: fence, houses and the name.
	var village := ForestMap.VILLAGE
	var village_rect := Rect2(at.call(Vector3(village.position.x, 0, village.position.y)), village.size * scale)
	draw_rect(village_rect, Color(0.6, 0.45, 0.25, 0.25))
	draw_rect(village_rect, Color(INK, 0.8), false, 2.0)
	for house: Dictionary in Village.houses():
		var shape := PackedVector2Array()
		for corner: Vector2 in Village.outline(house):
			shape.append(at.call(Vector3(corner.x, 0, corner.y)))
		draw_colored_polygon(shape, Color(0.45, 0.25, 0.15, 0.85))
		shape.append(shape[0])
		draw_polyline(shape, INK, 1.0)
	_label(village_rect.get_center() + Vector2(0, village_rect.size.y * 0.32), Lang.t("map.village"), 22, font)
	# Names of the regions.
	if seen.has(world.map.path[0]):
		_label(at.call(ForestMap.center(world.map.path[0])) + Vector2(0, -6), Lang.t("map.forest"), 26, font)
	var end: Vector2 = at.call(ForestMap.center(world.map.path.back()))
	if seen.has(world.map.path.back()):
		_label(end, Lang.t("map.end"), 20, font)
	if seen.has(world.map.field_entry):
		_label(at.call(ForestMap.center(world.map.field_entry)) + Vector2(0, -6), Lang.t("map.fields"), 26, font)
	if seen.has(world.map.barn):
		var barn: Vector2 = at.call(world.map.barn_spot)
		draw_rect(Rect2(barn - Vector2(6, 8), Vector2(12, 16)), Color(0.45, 0.25, 0.15, 0.85))
		draw_rect(Rect2(barn - Vector2(6, 8), Vector2(12, 16)), INK, false, 1.0)
		_label(barn + Vector2(0, -16), Lang.t("map.barn"), 15, font)
	else:
		_label(Vector2(frame.get_center().x, frame.position.y + 56), Lang.t("map.north"), 18, font, 0.6)
	if world.map.cave_spot.is_finite() and seen.has(world.map.cave):
		var cave: Vector2 = at.call(world.map.cave_spot)
		draw_arc(cave + Vector2(0, 5), 9, PI, TAU, 12, INK, 3.0, true)
		draw_line(cave + Vector2(-9, 5), cave + Vector2(9, 5), INK, 2.0)
		_label(cave + Vector2(0, -14), Lang.t("interact.cave"), 15, font)
	# Waypoints: found ones shine; at a waypoint they can be clicked.
	var mouse := get_local_mouse_position()
	for i in world.waypoints.size():
		var point: Dictionary = world.waypoints[i]
		if not point.id in Save.character.get("waypoints", []):
			continue
		var spot: Vector2 = at.call(point.pos)
		_spots[i] = spot
		var hovered := travel and spot.distance_to(mouse) < 18.0
		draw_circle(spot, 11.0 if hovered else 9.0, Color(0.05, 0.1, 0.2, 0.8))
		draw_arc(spot, 11.0 if hovered else 9.0, 0, TAU, 20, RUNE.lightened(0.4 if hovered else 0.0), 3.0, true)
		draw_circle(spot, 3.5, RUNE.lightened(0.5))
		if travel:
			_label(spot + Vector2(0, 26), Lang.t("waypoint." + (point.id if point.id in ["village", "end", "cave", "fields"] else "forest")), 15, UiStyle.TEXT_FONT, 1.0 if hovered else 0.75)
	# Heroes.
	for id: int in world.players:
		var hero: Player = world.players[id]
		var spot: Vector2 = at.call(hero.visual_position())
		if hero == world.local_player():
			var facing := hero.facing()
			var tip := Vector2(facing.x, facing.z).normalized()
			var side := tip.orthogonal() * 6.0
			var arrow := PackedVector2Array([spot + tip * 12.0, spot - tip * 7.0 + side, spot - tip * 3.0, spot - tip * 7.0 - side])
			draw_colored_polygon(arrow, Color(0.7, 0.08, 0.05))
			draw_polyline(arrow + PackedVector2Array([arrow[0]]), INK, 1.5, true)
		else:
			draw_circle(spot, 5.0, Color(0.15, 0.45, 0.15))
			draw_arc(spot, 5.0, 0, TAU, 12, INK, 1.2, true)
	_compass(frame.end - Vector2(76, 86))
	UiStyle.draw_text(self, Vector2(frame.get_center().x, frame.end.y - 22),
			Lang.t("map.travel_hint" if travel else "map.region_hint"), Color(INK, 0.85), 15, true)


## Cells with at least one revealed tile.
func _seen_cells() -> Dictionary:
	var result := {}
	for tile: Vector2i in world.revealed:
		var pos := Vector3((tile.x + 0.5) * World.REVEAL_TILE, 0, (tile.y + 0.5) * World.REVEAL_TILE)
		result[ForestMap.cell_at(pos)] = true
	return result


func _tree_mark(spot: Vector2, size: float) -> void:
	size = clampf(size, 3.0, 9.0)
	draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -size), spot + Vector2(size * 0.6, size * 0.4), spot + Vector2(-size * 0.6, size * 0.4)]), Color(FOREST_INK, 0.55))
	draw_line(spot + Vector2(0, size * 0.4), spot + Vector2(0, size * 0.8), Color(FOREST_INK, 0.55), 1.0)


func _dashed(from: Vector2, to: Vector2, color: Color) -> void:
	var length := from.distance_to(to)
	var step := 9.0
	var count := int(length / step)
	for i in range(0, count, 2):
		draw_line(from.lerp(to, i * step / length), from.lerp(to, minf((i + 1) * step / length, 1.0)), color, 2.5, true)


func _label(center: Vector2, text: String, font_size: int, font: Font, alpha := 1.0) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := center - Vector2(width / 2.0, -font_size * 0.35)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(PAPER, 0.85 * alpha))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(INK, alpha))


func _compass(center: Vector2) -> void:
	draw_circle(center, 26, Color(PAPER_DARK, 0.35))
	draw_arc(center, 26, 0, TAU, 28, Color(INK, 0.7), 1.5, true)
	for i in 4:
		var direction := Vector2.UP.rotated(i * PI / 2.0)
		var side := direction.orthogonal() * 5.0
		draw_colored_polygon(PackedVector2Array([center + direction * 24.0, center + side, center - side]),
				Color(0.55, 0.1, 0.06) if i == 0 else Color(INK, 0.8))
	_label(center + Vector2(0, -38), Lang.t("map.n"), 16, UiStyle.TITLE_FONT)
