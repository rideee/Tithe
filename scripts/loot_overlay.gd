class_name LootOverlay
extends Control
## Clickable names of items on the ground, and the hint for the F key.

const FONT_SIZE := 17
const CLICK_REACH := 4.5
## Names of people and usable things are shown this far from the hero.
const NAME_RANGE := 28.0

var world: World
var windows: ItemWindows
var region_map: RegionMap

## id -> screen rectangle of its label
var _labels: Dictionary = {}


func _process(_delta: float) -> void:
	if not Net.active:
		return
	_arrange()
	queue_redraw()


func owns_mouse() -> bool:
	if Settings.mouse_captured:
		return false
	var mouse := get_global_mouse_position()
	return _label_at(mouse) != 0 or not _target_at(mouse).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if Settings.mouse_captured:
		return
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not windows.owns_mouse():
		var id := _label_at(button.position)
		if id != 0:
			get_viewport().set_input_as_handled()
			_take(id)
			return
		var target := _target_at(button.position)
		if not target.is_empty():
			get_viewport().set_input_as_handled()
			_use(target)


## F: pick up the nearest item, or use the nearest person or object.
func interact() -> void:
	var player := world.local_player()
	var id := world.loot.nearest(player.global_position, 2.2)
	if id != 0:
		_take(id)
		return
	var target := world.nearest_interactable(player.global_position)
	if not target.is_empty():
		_use(target)


func _use(target: Dictionary) -> void:
	var player := world.local_player()
	if player == null or player.transitioning:
		return
	# Input polling would otherwise see the same held mouse button as an attack.
	player.block_actions()
	if target.kind == "stash":
		windows.open_stash()
	elif target.kind == "portal":
		world.portals.use(target.owner, target.in_camp)
	elif target.kind == "waypoint":
		region_map.open_travel()
	elif target.kind == "chest":
		Net.send_request("chest", [target.index])
	elif target.kind == "cellar_chest":
		Net.send_request("cellar_chest", [])
	elif target.kind == "cellar_enter":
		player.begin_transition()
		world.notice.emit(Lang.t("area.loading"))
		Net.send_request("cellar", [true])
	elif target.kind == "cellar_exit":
		player.begin_transition()
		world.notice.emit(Lang.t("area.loading"))
		Net.send_request("cellar", [false])
	elif target.kind == "ledger":
		Net.send_request("ledger", [])
		windows.talk_to(target, "note")
	elif target.kind == "cave":
		pass
	else:
		windows.talk_to(target)


## Person or object under the mouse that is close enough to be used, or {}.
func _target_at(mouse: Vector2) -> Dictionary:
	var player := world.local_player()
	if player == null or player.downed:
		return {}
	for target in world.interactables:
		if target.pos.distance_to(player.global_position) > CLICK_REACH or absf(target.pos.y - player.global_position.y) > 5.0 or world.camera.is_position_behind(target.pos):
			continue
		var feet := world.camera.unproject_position(target.pos)
		var top := world.camera.unproject_position(target.pos + Vector3.UP * target.height * 0.85)
		if Geometry2D.get_closest_point_to_segment(mouse, feet, top).distance_to(mouse) < feet.distance_to(top) * 0.3 + 6.0:
			return target
	return {}


func _take(id: int) -> void:
	var player := world.local_player()
	if player == null:
		return
	player.block_actions()
	if world.loot.visible_items[id].node.global_position.distance_to(player.global_position) > Loot.TAKE_RANGE:
		windows.show_message(Lang.t("loot.too_far"))
	elif not world.loot.take(id):
		windows.show_message(Lang.t("loot.full"))


func _label_at(pos: Vector2) -> int:
	for id: int in _labels:
		if _labels[id].has_point(pos):
			return id
	return 0


## Places labels above the items and moves them apart.
func _arrange() -> void:
	_labels.clear()
	if not (Input.is_action_pressed("labels") if Settings.labels_hold else Settings.labels_shown):
		return
	var font := get_theme_default_font()
	var ids := world.loot.visible_items.keys()
	for id: int in ids:
		var entry: Dictionary = world.loot.visible_items[id]
		var pos: Vector3 = entry.node.global_position + Vector3.UP * 0.5
		if world.camera.is_position_behind(pos) or pos.distance_to(world.camera.target.global_position) > 22.0:
			continue
		var text_size := font.get_string_size(Items.display_name(entry.item), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		var area := Rect2(world.camera.unproject_position(pos) - Vector2(text_size.x / 2.0 + 6, 11), Vector2(text_size.x + 12, 22))
		for attempt in 12:
			var blocked := false
			for other: Rect2 in _labels.values():
				if area.intersects(other):
					area.position.y = other.position.y - 24
					blocked = true
			if not blocked:
				break
		_labels[id] = area


func _draw() -> void:
	if not Net.active:
		return
	var font := get_theme_default_font()
	var mouse := Vector2.INF if Settings.mouse_captured else get_local_mouse_position()
	for id: int in _labels:
		if not world.loot.visible_items.has(id):
			continue
		var item: Dictionary = world.loot.visible_items[id].item
		var area: Rect2 = _labels[id]
		draw_style_box(UiStyle.box(Color(0.25, 0.2, 0.15, 0.95), UiStyle.GOLD, 5, 1) if area.has_point(mouse) else UiStyle.box(Color(0, 0, 0, 0.68), Color(0, 0, 0, 0), 5, 0), area)
		if item.rarity == Items.Rarity.UNIQUE:
			draw_style_box(UiStyle.box(Color(0.2, 0.1, 0.02, 0.85), Items.LEGENDARY_TEXT, 5, 2), area.grow(2))
			for x: float in [area.position.x - 9, area.end.x + 9]:
				var c := Vector2(x, area.get_center().y)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)]), Items.LEGENDARY_TEXT)
		draw_string(font, area.position + Vector2(6, 16), Items.display_name(item), HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, Items.color(item))
	var player := world.local_player()
	if player == null or player.downed or windows.is_open():
		return
	# Names of people and things that can be used stay visible; the one in reach is brighter.
	var target := world.nearest_interactable(player.global_position)
	for thing: Dictionary in world.interactables:
		# Portals already carry the name of their owner.
		if thing.kind == "portal" or thing.pos.distance_to(player.global_position) > NAME_RANGE or absf(thing.pos.y - player.global_position.y) > 5.0 \
				or world.camera.is_position_behind(thing.pos):
			continue
		var near: bool = thing == target
		var text := Lang.t("interact." + thing.kind)
		var size := 17 if near else 15
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var pos := world.camera.unproject_position(thing.pos + Vector3.UP * thing.height) - Vector2(width / 2.0, 0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.9 if near else 0.7))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("f4e6bc") if near else Color(0.85, 0.79, 0.64, 0.8))
