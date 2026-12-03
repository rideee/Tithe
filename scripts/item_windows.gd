class_name ItemWindows
extends Control
## Inventory (I or V), character sheet (K) and the shared stash. Left click moves
## items with the mouse, right click wears them or sends them to the open stash.
## Windows are dragged by their title and the game remembers where they were left.

const CELL := 40
const PAD := 18
const TITLE_HEIGHT := 44.0
const SHEET_SIZE := Vector2(340, 700)
const SKILLS_SIZE := Vector2(470, 470)
const DIALOG_WIDTH := 400.0
const OPTIONS_WIDTH := 440.0
const KEYS_SIZE := Vector2(600, 136 + 27 * 24)
const KEY_ROW := 24
const DOLL_ROWS := 7.1
const DIALOG_REACH := 5.5
const WORN_COLOR := Color("69b06a")
const STASH_CELL := 62
const STASH_COLUMNS := 8
const STASH_ROWS := 9
## Space for the two rows of controls above the stash items.
const STASH_TOP := 138
const SORT_ORDERS := ["kind", "rarity", "level"]
const EDGE := Color("5a4a38")
const TEXT := UiStyle.TEXT
const HINT := UiStyle.TEXT_DIM
## Rows of the menu under Esc and of the options; an empty text is a gap.
const MENUS := {
	"options": ["resume", "", "settings", "code", "", "leave", "quit"],
	"settings": ["hide_helmet", "gore", "show_numbers", "show_fps", "labels_hold", "", "camera_menu", "display_menu", "map_menu", "keys", "", "defaults", "back"],
	"camera": ["view", "sensitivity", "", "shoulder_aim", "shoulder_tilt", "", "center_aim", "center_tilt", "", "camera", "back"],
	"display": ["window_mode", "resolution", "", "fps_limit", "vsync", "", "quality", "render_scale", "", "back"],
	"map": ["minimap", "minimap_opacity", "minimap_dim", "", "map_overlay", "map_opacity", "", "back"],
}
## Sub-windows of the settings and the option that opens each.
const SUBMENUS := {"camera_menu": "camera", "display_menu": "display", "map_menu": "map"}
const MENU_TITLES := {"options": "options.title", "settings": "options.settings", "camera": "options.camera_menu",
		"display": "options.display_menu", "map": "options.map_menu"}
## Options with a value: left click raises it, right click lowers it.
const STEPPED := ["view", "sensitivity", "shoulder_aim", "shoulder_tilt", "center_aim", "center_tilt", "window_mode",
		"resolution", "fps_limit", "quality", "render_scale", "minimap_opacity", "minimap_dim", "map_opacity"]
const MENU_ROW := 42
const MENU_GAP := 20
const SWITCHES := ["hide_helmet", "gore", "show_numbers", "show_fps", "vsync", "labels_hold", "minimap", "map_overlay"]
## Slot -> position and size in cells within the equipment area.
const DOLL := {
	"weapon": Rect2(1.8, 0.8, 2, 3.8), "offhand": Rect2(6.2, 0.8, 2, 3.8),
	"head": Rect2(4, 0, 2, 2), "body": Rect2(4, 2.1, 2, 2.5), "legs": Rect2(4, 4.7, 2, 2.3),
	"hands": Rect2(1.8, 4.7, 2, 2), "feet": Rect2(6.2, 4.7, 2, 2),
	"amulet": Rect2(8.4, 0.8, 1, 1), "ring": Rect2(0.6, 4.7, 1, 1), "ring2": Rect2(8.4, 4.7, 1, 1),
}

var world: World
var bar: ActionBar
var inventory_open := false
var stash_open := false
var sheet_open := false
var options_open := false
var settings_open := false
## Open sub-window of the settings: "camera", "display", "map" or "".
var submenu := ""
var keys_open := false
var skills_open := false
var dev_open := false
var _code: LineEdit
## The person being talked to: an entry of World.interactables, {} for nobody.
var partner: Dictionary = {}

var _search: LineEdit
var _sort: OptionButton
## Holds the controls of the stash window.
var _stash_controls: Control
var _page_list: OptionButton
var _page_name: LineEdit
## Page of the stash being shown.
var _stash_page := 0
var _scroll := 0
## Filtered and sorted view of the stash.
var _shown: Array = []
## Back to front.
var _order: Array[String] = ["sheet", "stash", "inventory", "dialog", "options", "settings", "camera", "display", "map", "keys", "skills", "dev"]
## Binding that waits for a key: [action, index], [] for none.
var _capturing: Array = []
## The pressed key must not act in the game right after it was bound.
var _capture_pause := 0.0
var _page := "start"
var _page_values: Dictionary = {}
var _dragged := ""
var _drag_offset := Vector2.ZERO
var _message := ""
var _message_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_build_stash_controls()
	_code = LineEdit.new()
	_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.placeholder_text = Lang.t("options.code")
	_code.text_submitted.connect(_try_code)
	_code.focus_exited.connect(_code.hide)
	_code.hide()
	add_child(_code)
	Save.inventory.changed.connect(_refresh_stash)
	add_child(ItemIcons.new())
	_update_visibility()


func _build_stash_controls() -> void:
	_stash_controls = Control.new()
	_stash_controls.size = Vector2(STASH_COLUMNS * STASH_CELL, STASH_TOP - 54)
	_stash_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stash_controls)
	var width := _stash_controls.size.x
	# First row: pages.
	_stash_button("<", Rect2(0, 0, 34, 34), func() -> void: _show_page(_stash_page - 1))
	_page_list = OptionButton.new()
	_page_list.clip_text = true
	_page_list.item_selected.connect(_show_page)
	_place_stash_control(_page_list, Rect2(40, 0, width - 40 - 40 - 106 - 80, 34))
	_page_name = LineEdit.new()
	_page_name.max_length = Save.PAGE_NAME_LENGTH
	_page_name.placeholder_text = Lang.t("stash.page_name")
	_page_name.hide()
	_page_name.text_submitted.connect(func(_text: String) -> void: _finish_rename())
	_page_name.focus_exited.connect(_finish_rename)
	_place_stash_control(_page_name, Rect2(_page_list.position, _page_list.size))
	_page_name.focus_mode = Control.FOCUS_ALL
	_stash_button(">", Rect2(width - 220, 0, 34, 34), func() -> void: _show_page(_stash_page + 1))
	_stash_button(Lang.t("stash.rename"), Rect2(width - 180, 0, 100, 34), _start_rename)
	_stash_button("+", Rect2(width - 74, 0, 34, 34), func() -> void: _show_page(Save.add_page()))
	_stash_button("-", Rect2(width - 34, 0, 34, 34), func() -> void:
		if not Save.remove_page(_stash_page):
			show_message(Lang.t("stash.page_not_empty"))
		_show_page(_stash_page))
	# Second row: search through all pages, sorting of this page.
	_search = LineEdit.new()
	_search.placeholder_text = Lang.t("stash.search")
	_search.text_changed.connect(func(_text: String) -> void:
		_scroll = 0
		_refresh_stash())
	_place_stash_control(_search, Rect2(0, 42, width - 270, 34))
	_search.focus_mode = Control.FOCUS_ALL
	_sort = OptionButton.new()
	for key: String in SORT_ORDERS:
		_sort.add_item(Lang.t("stash.sort_" + key))
	_place_stash_control(_sort, Rect2(width - 262, 42, 156, 34))
	_stash_button(Lang.t("stash.sort"), Rect2(width - 100, 42, 100, 34), func() -> void:
		Save.sort_page(_stash_page, SORT_ORDERS[_sort.selected])
		_refresh_stash())


func _stash_button(text: String, place: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.clip_text = true
	button.pressed.connect(action)
	_place_stash_control(button, place)


func _place_stash_control(control: Control, place: Rect2) -> void:
	control.focus_mode = Control.FOCUS_NONE
	control.add_theme_font_size_override("font_size", 16)
	_stash_controls.add_child(control)
	control.position = place.position
	control.size = place.size


func _page_title(index: int) -> String:
	var given: String = Save.pages[index].name
	return given if not given.is_empty() else Lang.t("stash.page", {"number": index + 1})


func _show_page(index: int) -> void:
	_finish_rename()
	_stash_page = posmod(index, Save.pages.size())
	_scroll = 0
	_search.text = ""
	_search.release_focus()
	_refresh_stash()


func _start_rename() -> void:
	_page_name.text = Save.pages[_stash_page].name
	_page_name.show()
	_page_list.hide()
	_page_name.grab_focus()
	_page_name.select_all()


func _finish_rename() -> void:
	if not _page_name.visible:
		return
	_page_name.hide()
	_page_list.show()
	if Save.inventory:
		Save.rename_page(_stash_page, _page_name.text)
		_refresh_stash()


## Follows an item that was put on another page because this one is full.
func _stored_on(page: int) -> void:
	if page >= 0 and page != _stash_page:
		_show_page(page)
		show_message(Lang.t("stash.next_page", {"page": _page_title(page)}))
	_refresh_stash()


func is_open() -> bool:
	return inventory_open or stash_open or sheet_open or menu_open() or skills_open or dev_open or not partner.is_empty()


## The Esc menu or any of the settings windows; solo is paused while one is open.
func menu_open() -> bool:
	return options_open or settings_open or keys_open or not submenu.is_empty()


func is_typing() -> bool:
	return _search.has_focus() or _page_name.has_focus() or _code.has_focus() or not _capturing.is_empty() or _capture_pause > 0.0


## True when a click belongs to the windows and not to the game world.
func owns_mouse() -> bool:
	if Save.inventory == null:
		return false
	var mouse := get_global_mouse_position()
	return not Save.inventory.held.is_empty() or not _dragged.is_empty() or not _window_at(mouse).is_empty()


## Name of the topmost open window under the mouse, or "".
func _window_at(mouse: Vector2) -> String:
	# The list of skills for a slot lies above all windows.
	if bar and bar.is_picking():
		return ""
	for i in range(_order.size() - 1, -1, -1):
		if _is_window_open(_order[i]) and _rect(_order[i]).has_point(mouse):
			return _order[i]
	return ""


func _is_window_open(window: String) -> bool:
	return {"inventory": inventory_open, "stash": stash_open, "sheet": sheet_open, "dialog": not partner.is_empty(), "options": options_open, "settings": settings_open, "keys": keys_open, "skills": skills_open, "dev": dev_open,
			"camera": submenu == "camera", "display": submenu == "display", "map": submenu == "map"}[window]


func _raise(window: String) -> void:
	_order.erase(window)
	_order.append(window)


func toggle_inventory() -> void:
	inventory_open = not inventory_open
	if inventory_open:
		_raise("inventory")
	else:
		close()
	_update_visibility()


func toggle_sheet() -> void:
	sheet_open = not sheet_open
	_raise("sheet")


func toggle_skills() -> void:
	skills_open = not skills_open
	_raise("skills")


func toggle_options() -> void:
	options_open = not options_open
	_raise("options")


## Starts a conversation.
func talk_to(person: Dictionary) -> void:
	partner = person
	_page = "start"
	_page_values = {}
	_raise("dialog")


func _choose(option: Dictionary) -> void:
	if option.has("action"):
		var result := Dialogs.run(option.action)
		_page = result[0]
		_page_values = result[1]
	elif option.has("goto"):
		var topic := Dialogs.topic(partner.kind, option)
		if not topic.is_empty():
			Save.character.seen[topic] = true
			Save.mark_dirty()
		_page = option.goto
		_page_values = {}
	else:
		partner = {}


## Esc leaves the key window and the options one step at a time.
## Home opens the testing tools once their code was typed.
func toggle_dev() -> void:
	var was_open := dev_open
	close_all()
	dev_open = not was_open
	if dev_open:
		_raise("dev")


func go_back() -> bool:
	if keys_open:
		_close_window("keys")
		return true
	if not submenu.is_empty():
		submenu = ""
		settings_open = true
		_raise("settings")
		return true
	if settings_open:
		settings_open = false
		options_open = true
		_raise("options")
		return true
	return false


func close_all() -> void:
	sheet_open = false
	options_open = false
	settings_open = false
	submenu = ""
	keys_open = false
	skills_open = false
	dev_open = false
	_capturing = []
	partner = {}
	close()


func open_stash() -> void:
	if not Save.stash_open:
		show_message(Lang.t("stash.in_use"))
		return
	stash_open = true
	inventory_open = true
	_refresh_stash()
	_update_visibility()


## Closes the inventory and the stash.
func close() -> void:
	_stop_drag()
	inventory_open = false
	stash_open = false
	_search.release_focus()
	var inventory := Save.inventory
	if inventory and not inventory.held.is_empty():
		var item := inventory.held
		inventory.held = {}
		if not inventory.add(item):
			world.loot.drop(item)
			inventory.changed.emit()
	_update_visibility()


func _close_window(window: String) -> void:
	match window:
		"inventory": close()
		"stash":
			stash_open = false
			_update_visibility()
		"sheet": sheet_open = false
		"options": options_open = false
		"settings": settings_open = false
		"camera", "display", "map": submenu = ""
		"skills": skills_open = false
		"dev": dev_open = false
		"keys":
			keys_open = false
			_capturing = []
		"dialog": partner = {}


## The next key or mouse button becomes the binding. Esc cancels, Delete clears.
func _input(event: InputEvent) -> void:
	if _capturing.is_empty():
		# Pressing the key of a slot over a learned skill puts it there.
		var hovered := _skill_at(get_local_mouse_position())
		if not hovered.is_empty() and Save.character.build.skills.has(hovered):
			for i in 6:
				var action := "skill_%d" % (i + 1)
				if event.is_action_pressed(action, false, true):
					get_viewport().set_input_as_handled()
					Input.action_release(action)
					Save.assign_skill(hovered, action)
		return
	var key := event as InputEventKey
	var button := event as InputEventMouseButton
	if key == null and button == null:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	var binding := Settings.encode(event)
	if key:
		# A modifier may start a combination, so alone it counts when released.
		var is_modifier := key.physical_keycode in Settings.MODIFIER_KEYS
		if key.pressed == is_modifier:
			return
		if key.physical_keycode == KEY_ESCAPE:
			binding = Settings.keys[_capturing[0]][_capturing[1]]
		elif key.physical_keycode in [KEY_DELETE, KEY_BACKSPACE]:
			binding = ""
	elif not button.pressed or binding.is_empty():
		return
	if binding != Settings.keys[_capturing[0]][_capturing[1]]:
		Settings.bind(_capturing[0], _capturing[1], binding)
	_capturing = []
	_capture_pause = 0.25


func _try_code(text: String) -> void:
	_code.hide()
	if text.strip_edges().to_lower() != DevTools.CODE:
		show_message(Lang.t("options.wrong_code"))
		return
	DevTools.unlocked = true
	options_open = false
	dev_open = true
	_raise("dev")


func show_message(text: String) -> void:
	_message = text
	_message_left = 3.0


func _process(delta: float) -> void:
	_message_left -= delta
	_capture_pause = maxf(_capture_pause - delta, 0.0)
	var player := world.local_player()
	if not partner.is_empty() and (player == null or player.downed or player.global_position.distance_to(partner.pos) > DIALOG_REACH):
		partner = {}
	if not _dragged.is_empty():
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			Settings.windows[_dragged] = get_local_mouse_position() - _drag_offset
			# Store the position that is really shown, not one outside the screen.
			Settings.windows[_dragged] = _rect(_dragged).position
		else:
			_stop_drag()
	if not options_open:
		_code.hide()
	elif _code.visible:
		var row := _menu_row("options", "code")
		_code.position = row.position
		_code.size = row.size
	if stash_open:
		var area := _stash_rect()
		_stash_controls.position = area.position + Vector2(PAD, 54)
		# These controls are drawn above everything, so hide them under other windows.
		var bar := Rect2(_stash_controls.position, _stash_controls.size)
		var covered := false
		for window in _order.slice(_order.find("stash") + 1):
			covered = covered or (_is_window_open(window) and _rect(window).intersects(bar))
		_stash_controls.visible = not covered
	queue_redraw()


func _stop_drag() -> void:
	if not _dragged.is_empty():
		_dragged = ""
		Settings.save()


func _update_visibility() -> void:
	if not stash_open:
		_finish_rename()
	_stash_controls.visible = stash_open


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or not is_open():
		return
	if not owns_mouse():
		return
	get_viewport().set_input_as_handled()
	_search.release_focus()
	_page_name.release_focus()
	_code.release_focus()
	var mouse := button.position
	var window := _window_at(mouse)
	if not window.is_empty():
		_raise(window)
		var area := _rect(window)
		if button.button_index == MOUSE_BUTTON_LEFT and _close_rect(area).has_point(mouse):
			_close_window(window)
			return
		if button.button_index == MOUSE_BUTTON_LEFT and Save.inventory.held.is_empty() \
				and mouse.y < area.position.y + TITLE_HEIGHT:
			_dragged = window
			_drag_offset = mouse - area.position
			return
	if window == "stash":
		_click_stash(mouse, button.button_index)
	elif window == "inventory":
		_click_inventory(mouse, button.button_index, button.ctrl_pressed)
	elif window == "dialog" and button.button_index == MOUSE_BUTTON_LEFT:
		var options: Array = Dialogs.PEOPLE[partner.kind][_page].options
		for i in options.size():
			if _option_rect(i, options.size()).has_point(mouse):
				_choose(options[i])
				break
	elif MENUS.has(window) and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		for option: String in MENUS[window]:
			if not option.is_empty() and _menu_row(window, option).has_point(mouse):
				if button.button_index == MOUSE_BUTTON_LEFT:
					_change_option(option)
				elif option in STEPPED:
					_step_option(option, -1)
				break
	elif window == "dev" and button.button_index == MOUSE_BUTTON_LEFT:
		for i in DevTools.ACTIONS.size():
			if _dev_rect(i).has_point(mouse):
				if DevTools.ACTIONS[i] in DevTools.HOST_ONLY and not Net.is_host():
					show_message(Lang.t("dev.host_only"))
				else:
					DevTools.run(DevTools.ACTIONS[i], world)
	elif window == "sheet" and button.button_index == MOUSE_BUTTON_LEFT:
		if _reset_stats_rect().has_point(mouse) and not Save.character.build.stats.is_empty():
			Save.reset_stats()
			return
		for i in Progress.STATS.size():
			if _plus_rect(i).has_point(mouse):
				Save.spend_stat(Progress.STATS[i], Progress.STAT_POINTS if button.shift_pressed else 1)
	elif window == "skills" and button.button_index == MOUSE_BUTTON_LEFT:
		if _reset_skills_rect().has_point(mouse) and not Save.character.build.skills.is_empty():
			Save.reset_skills()
			return
		var skill := _skill_at(mouse)
		if not skill.is_empty():
			Save.spend_skill(skill)
	elif window == "keys" and button.button_index == MOUSE_BUTTON_LEFT:
		if _reset_rect().has_point(mouse):
			Settings.reset_keys()
		for row in Settings.DEFAULT_KEYS.size():
			for i in 2:
				if _key_rect(row, i).has_point(mouse):
					_capturing = [Settings.DEFAULT_KEYS.keys()[row], i]
	elif window.is_empty() and button.button_index == MOUSE_BUTTON_LEFT and not Save.inventory.held.is_empty():
		# Outside the windows: throw it on the ground.
		var item := Save.inventory.held
		Save.inventory.held = {}
		Save.inventory.changed.emit()
		world.loot.drop(item)


## Takes an item out of the bag or off the hero and throws it on the ground,
## where every player in the session can see and take it.
func _throw_away(slot: String, entry: Dictionary) -> void:
	var inventory := Save.inventory
	if slot.is_empty():
		inventory.take(entry)
	else:
		inventory.take_worn(slot)
	var item := inventory.held
	inventory.held = {}
	inventory.changed.emit()
	if not item.is_empty():
		world.loot.drop(item)


func _click_inventory(mouse: Vector2, button: MouseButton, with_ctrl: bool) -> void:
	var inventory := Save.inventory
	for slot: String in DOLL:
		if _slot_rect(slot).has_point(mouse):
			if button == MOUSE_BUTTON_LEFT and with_ctrl and inventory.held.is_empty():
				_throw_away(slot, {})
			elif button == MOUSE_BUTTON_RIGHT:
				inventory.quick_remove(slot)
			elif button == MOUSE_BUTTON_LEFT:
				if inventory.held.is_empty():
					inventory.take_worn(slot)
				elif not inventory.wear_held(slot):
					show_message(_why_not(inventory.held))
			return
	if button == MOUSE_BUTTON_LEFT and inventory.held.is_empty() and _bag_sort_rect().has_point(mouse):
		inventory.sort_bag()
		return
	var grid := _grid_rect()
	if not grid.has_point(mouse):
		return
	var cell := Vector2i((mouse - grid.position) / CELL)
	var entry := inventory.entry_at(cell.x, cell.y)
	if button == MOUSE_BUTTON_LEFT and with_ctrl and inventory.held.is_empty() and not entry.is_empty():
		_throw_away("", entry)
	elif button == MOUSE_BUTTON_LEFT:
		if not inventory.held.is_empty():
			var corner := _held_cell(mouse)
			inventory.place_held(corner.x, corner.y)
		elif not entry.is_empty():
			inventory.take(entry)
	elif button == MOUSE_BUTTON_RIGHT and not entry.is_empty() and inventory.held.is_empty():
		if stash_open:
			_stored_on(Save.bag_to_stash(entry, _stash_page))
		elif not entry.item.known:
			if Save.use_supply("scrolls"):
				entry.item.known = true
				inventory.changed.emit()
			else:
				show_message(Lang.t("item.no_scrolls"))
		elif not inventory.quick_wear(entry):
			show_message(_why_not(entry.item))


func _why_not(item: Dictionary) -> String:
	if not item.known:
		return Lang.t("item.identify_first")
	if Items.can_wear(item, Save.inventory.hero):
		return Items.requirement_text(item)
	return Lang.t("item.cannot_wear")


func _click_stash(mouse: Vector2, button: MouseButton) -> void:
	if button == MOUSE_BUTTON_WHEEL_DOWN or button == MOUSE_BUTTON_WHEEL_UP:
		var rows := ceili(_shown.size() / float(STASH_COLUMNS))
		_scroll = clampi(_scroll + (1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, maxi(rows - STASH_ROWS, 0))
		return
	if button not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if not Save.inventory.held.is_empty():
		_stored_on(Save.held_to_stash(_stash_page))
	else:
		var item := _stash_item_at(mouse)
		if not item.is_empty() and not Save.stash_to_bag(item):
			show_message(Lang.t("loot.full"))
	_refresh_stash()


func _refresh_stash() -> void:
	if not stash_open:
		return
	_stash_page = clampi(_stash_page, 0, Save.pages.size() - 1)
	_page_list.clear()
	for i in Save.pages.size():
		_page_list.add_item("%s (%d/%d)" % [_page_title(i), Save.pages[i].items.size(), Save.PAGE_SIZE])
	_page_list.select(_stash_page)
	var wanted := _search.text.strip_edges().to_lower()
	if wanted.is_empty():
		_shown = Save.pages[_stash_page].items.duplicate()
	else:
		_shown = Save.stash.filter(func(item: Dictionary) -> bool:
			return wanted in Items.display_name(item).to_lower() or wanted in Lang.t("item." + item.base).to_lower() \
					or wanted in Lang.t("slot." + Items.BASES[item.base].slot).to_lower())
	var rows := ceili(_shown.size() / float(STASH_COLUMNS))
	_scroll = clampi(_scroll, 0, maxi(rows - STASH_ROWS, 0))


# --- Layout ------------------------------------------------------------------------

## Where the inventory window is, for the small map that moves below it.
func inventory_area() -> Rect2:
	return _inventory_rect()


func _inventory_rect() -> Rect2:
	var panel := Vector2(Inventory.COLUMNS * CELL + PAD * 2, (DOLL_ROWS + Inventory.ROWS) * CELL + 132)
	return _placed("inventory", panel, Vector2(size.x - panel.x - 24, maxf((size.y - panel.y) / 2.0 - 30, 8)))


func _stash_rect() -> Rect2:
	var panel := Vector2(STASH_COLUMNS * STASH_CELL + PAD * 2, STASH_ROWS * STASH_CELL + STASH_TOP + 34)
	return _placed("stash", panel, Vector2(SHEET_SIZE.x + 40, maxf((size.y - panel.y) / 2.0 - 30, 8)))


func _sheet_rect() -> Rect2:
	return _placed("sheet", SHEET_SIZE, Vector2(24, maxf((size.y - SHEET_SIZE.y) / 2.0 - 60, 8)))


## Beside the person, unless the player moved the window somewhere else.
func _dialog_rect() -> Rect2:
	if partner.is_empty():
		return Rect2()
	var page: Dictionary = Dialogs.PEOPLE[partner.kind][_page]
	var height: float = UiStyle.TEXT_FONT.get_multiline_string_size(Lang.t(page.text, _page_values), HORIZONTAL_ALIGNMENT_CENTER,
			DIALOG_WIDTH - PAD * 2, 18).y + page.options.size() * 28 + 92
	var panel := Vector2(DIALOG_WIDTH, height)
	var head := world.camera.unproject_position(partner.pos + Vector3.UP * 1.6)
	return _placed("dialog", panel, head + Vector2(56, -panel.y * 0.4))


func _option_rect(index: int, count: int) -> Rect2:
	var area := _dialog_rect()
	return Rect2(area.position.x + PAD, area.end.y - 16 - (count - index) * 28, area.size.x - PAD * 2, 27)


func _menu_rect(window: String) -> Rect2:
	var rows: Array = MENUS[window]
	var gaps := rows.count("")
	# Under the rows of the Esc menu there is a line about the pause.
	var panel := Vector2(OPTIONS_WIDTH, 74 + (rows.size() - gaps) * MENU_ROW + gaps * MENU_GAP + (32 if window == "options" else 4))
	return _placed(window, panel, (size - panel) / 2.0 - Vector2(0, 50))


func _menu_row(window: String, option: String) -> Rect2:
	var area := _menu_rect(window)
	var before: Array = MENUS[window].slice(0, MENUS[window].find(option))
	var gaps := before.count("")
	return Rect2(area.position.x + PAD + 6, area.position.y + 62 + (before.size() - gaps) * MENU_ROW + gaps * MENU_GAP, area.size.x - PAD * 2 - 12, 35)


func _dev_area() -> Rect2:
	var panel := Vector2(500, 76 + ceili(DevTools.ACTIONS.size() / 2.0) * 42)
	return _placed("dev", panel, Vector2(size.x - panel.x - 24, 60))


func _dev_rect(index: int) -> Rect2:
	var area := _dev_area()
	return Rect2(area.position.x + PAD + (index % 2) * 234, area.position.y + 62 + (index / 2) * 42, 228, 35)


func _skills_rect() -> Rect2:
	return _placed("skills", SKILLS_SIZE, (size - SKILLS_SIZE) / 2.0 - Vector2(0, 60))


func _skill_rect(branch: int, place: int) -> Rect2:
	var area := _skills_rect()
	return Rect2(area.position.x + SKILLS_SIZE.x * (branch + 0.5) / 3.0 - 32, area.position.y + 140 + place * 102, 64, 64)


## Existing skill under the mouse in the open skill window, or "".
func _skill_at(mouse: Vector2) -> String:
	if not skills_open or Save.inventory == null or _window_at(mouse) != "skills":
		return ""
	var branches: Dictionary = Progress.BRANCHES[Save.character.hero]
	for branch in 3:
		for place in 3:
			if _skill_rect(branch, place).has_point(mouse):
				return branches.values()[branch][place]
	return ""


## Away from the plus buttons, to avoid clicking it by mistake.
func _reset_stats_rect() -> Rect2:
	var area := _sheet_rect()
	return Rect2(area.position.x + PAD, area.position.y + 97, 62, 24)


func _reset_skills_rect() -> Rect2:
	var area := _skills_rect()
	return Rect2(area.get_center().x - 60, area.end.y - 42, 120, 28)


func _draw_reset(place: Rect2, mouse: Vector2) -> void:
	var hovered := place.has_point(mouse)
	UiStyle.draw_slot(self, place, UiStyle.GOLD if hovered else UiStyle.GOLD_DIM, Color(0.17, 0.135, 0.1, 0.95) if hovered else Color(0.1, 0.085, 0.075, 0.92))
	_text(Vector2(place.get_center().x, place.get_center().y + 6), Lang.t("build.reset"), TEXT, 16, HORIZONTAL_ALIGNMENT_CENTER)


func _plus_rect(index: int) -> Rect2:
	var area := _sheet_rect()
	return Rect2(area.end.x - PAD - 22, area.position.y + 125 + index * 27, 22, 22)


func _keys_rect() -> Rect2:
	return _placed("keys", KEYS_SIZE, (size - KEYS_SIZE) / 2.0 - Vector2(0, 40))


func _key_rect(row: int, index: int) -> Rect2:
	var area := _keys_rect()
	return Rect2(area.position.x + 270 + index * 158, area.position.y + 76 + row * KEY_ROW, 150, KEY_ROW - 4)


func _reset_rect() -> Rect2:
	var area := _keys_rect()
	return Rect2(area.get_center().x - 130, area.end.y - 50, 260, 32)


func _bag_sort_rect() -> Rect2:
	var grid := _grid_rect()
	return Rect2(grid.get_center().x - 45, grid.end.y + 9, 90, 25)


func _close_rect(area: Rect2) -> Rect2:
	return Rect2(area.end.x - 34, area.position.y + 12, 22, 22)


func _change_option(option: String) -> void:
	match option:
		"hide_helmet":
			Settings.hide_helmet = not Settings.hide_helmet
			world.send_gear()
		"gore": Settings.gore = not Settings.gore
		"show_numbers": Settings.show_numbers = not Settings.show_numbers
		"show_fps": Settings.show_fps = not Settings.show_fps
		"keys":
			keys_open = true
			_raise("keys")
		"resume": options_open = false
		"settings":
			options_open = false
			settings_open = true
			_raise("settings")
		"back":
			go_back()
			return
		"camera_menu", "display_menu", "map_menu":
			settings_open = false
			submenu = SUBMENUS[option]
			_raise(submenu)
		"vsync":
			Settings.vsync = not Settings.vsync
			Settings.apply_display()
		"labels_hold":
			Settings.labels_hold = not Settings.labels_hold
			Settings.labels_shown = true
		"minimap": Settings.minimap = not Settings.minimap
		"map_overlay": Settings.map_overlay = not Settings.map_overlay
		"camera": world.camera.reset()
		"defaults":
			Settings.reset_options()
			world.camera.distance = GameCamera.DEFAULT_DISTANCE
			world.send_gear()
		"code":
			if DevTools.unlocked:
				options_open = false
				dev_open = true
				_raise("dev")
			else:
				_code.text = ""
				_code.show()
				_code.grab_focus()
		"leave":
			Net.leave()
			return
		"quit":
			# Leaving the session also writes the character and the stash.
			Net.leave()
			get_tree().quit()
			return
		_:
			if option in STEPPED:
				_step_option(option, 1)
				return
	Settings.save()


func _step_option(option: String, step: int) -> void:
	match option:
		"view":
			var mode := (2 if Settings.behind_centered else 1) if Settings.third_person else 0
			var wanted := posmod(mode + step, 3)
			if wanted == 0:
				world.camera.toggle_view(Settings.behind_centered)
			else:
				world.camera.toggle_view(wanted == 2)
		"sensitivity": Settings.mouse_sensitivity = clampf(snappedf(Settings.mouse_sensitivity + step * 0.1, 0.1), 0.2, 3.0)
		"shoulder_aim": Settings.shoulder_aim = clampf(snappedf(Settings.shoulder_aim + step * 0.02, 0.01), 0.0, 0.4)
		"center_aim": Settings.center_aim = clampf(snappedf(Settings.center_aim + step * 0.02, 0.01), 0.0, 0.4)
		"shoulder_tilt": Settings.shoulder_tilt = clampf(Settings.shoulder_tilt + step * 2.0, 0.0, 40.0)
		"center_tilt": Settings.center_tilt = clampf(Settings.center_tilt + step * 2.0, 0.0, 40.0)
		"fps_limit":
			var index := Settings.FPS_LIMITS.find(Settings.fps_limit) + step
			Settings.fps_limit = Settings.FPS_LIMITS[posmod(index, Settings.FPS_LIMITS.size())]
		"window_mode": Settings.window_mode = posmod(Settings.window_mode + step, Settings.WINDOW_MODES.size())
		"resolution":
			var index := Settings.RESOLUTIONS.find(Settings.resolution) + step
			Settings.resolution = Settings.RESOLUTIONS[posmod(index, Settings.RESOLUTIONS.size())]
		"quality": Settings.quality = posmod(Settings.quality + step, Settings.QUALITIES.size())
		"render_scale": Settings.render_scale = clampf(snappedf(Settings.render_scale + step * 0.05, 0.05), 0.5, 1.0)
		"minimap_opacity": Settings.minimap_opacity = clampf(snappedf(Settings.minimap_opacity + step * 0.05, 0.05), 0.1, 1.0)
		"minimap_dim": Settings.minimap_dim = clampf(snappedf(Settings.minimap_dim + step * 0.05, 0.05), 0.1, 1.0)
		"map_opacity": Settings.map_opacity = clampf(snappedf(Settings.map_opacity + step * 0.05, 0.05), 0.1, 1.0)
	if option in ["fps_limit", "window_mode", "resolution", "quality", "render_scale"]:
		Settings.apply_display()
	Settings.save()


## Value shown after the name of an option with steps.
func _option_value(option: String) -> String:
	match option:
		"view": return Lang.t("options.view_" + (("center" if Settings.behind_centered else "shoulder") if Settings.third_person else "normal"))
		"sensitivity": return "%.1f" % Settings.mouse_sensitivity
		"shoulder_aim": return "%d%%" % roundi(Settings.shoulder_aim * 100.0)
		"center_aim": return "%d%%" % roundi(Settings.center_aim * 100.0)
		"shoulder_tilt": return "%d°" % roundi(Settings.shoulder_tilt)
		"center_tilt": return "%d°" % roundi(Settings.center_tilt)
		"fps_limit": return str(Settings.fps_limit) if Settings.fps_limit > 0 else Lang.t("options.no_limit")
		"window_mode": return Lang.t("options.mode_" + str(Settings.WINDOW_MODES[Settings.window_mode]))
		"resolution": return "%d × %d" % [Settings.resolution.x, Settings.resolution.y]
		"quality": return Lang.t("options.quality_" + str(Settings.QUALITIES[Settings.quality]))
		"render_scale": return "%d%%" % roundi(Settings.render_scale * 100.0)
		"minimap_opacity": return "%d%%" % roundi(Settings.minimap_opacity * 100.0)
		"minimap_dim": return "%d%%" % roundi(Settings.minimap_dim * 100.0)
		"map_opacity": return "%d%%" % roundi(Settings.map_opacity * 100.0)
	return ""


func _rect(window: String) -> Rect2:
	match window:
		"inventory": return _inventory_rect()
		"stash": return _stash_rect()
		"dialog": return _dialog_rect()
		"options", "settings", "camera", "display", "map": return _menu_rect(window)
		"keys": return _keys_rect()
		"skills": return _skills_rect()
		"dev": return _dev_area()
	return _sheet_rect()


## Window at its remembered or default place, always fully on the screen.
func _placed(window: String, panel: Vector2, default: Vector2) -> Rect2:
	var pos: Vector2 = Settings.windows.get(window, default)
	return Rect2(pos.clamp(Vector2.ZERO, (size - panel).max(Vector2.ZERO)), panel)


func _slot_rect(slot: String) -> Rect2:
	var place: Rect2 = DOLL[slot]
	return Rect2(_inventory_rect().position + Vector2(PAD, 54) + place.position * CELL, place.size * CELL)


func _grid_rect() -> Rect2:
	var area := _inventory_rect()
	return Rect2(area.position + Vector2(PAD, 62 + DOLL_ROWS * CELL), Vector2(Inventory.COLUMNS, Inventory.ROWS) * CELL)


## Grid cell of the top left corner of the held item.
func _held_cell(mouse: Vector2) -> Vector2i:
	var item_size := Vector2(Inventory.size_of(Save.inventory.held)) * CELL
	return Vector2i(((mouse - item_size / 2.0 - _grid_rect().position) / CELL).round())


func _stash_cell_rect(index: int) -> Rect2:
	var cell := Vector2(index % STASH_COLUMNS, index / STASH_COLUMNS - _scroll)
	return Rect2(_stash_rect().position + Vector2(PAD, STASH_TOP) + cell * STASH_CELL, Vector2.ONE * (STASH_CELL - 3))


func _stash_item_at(mouse: Vector2) -> Dictionary:
	for index in range(_scroll * STASH_COLUMNS, mini((_scroll + STASH_ROWS) * STASH_COLUMNS, _shown.size())):
		if _stash_cell_rect(index).has_point(mouse):
			return _shown[index]
	return {}


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	if Save.inventory == null:
		return
	var mouse := get_local_mouse_position()
	var hovered := {}
	var top := _window_at(mouse)
	for window in _order:
		if not _is_window_open(window):
			continue
		# Windows below another one do not react to the mouse.
		var pointer := mouse if window == top else Vector2.INF
		var found := {}
		match window:
			"inventory": found = _draw_inventory(pointer)
			"stash": found = _draw_stash(pointer)
			"sheet": _draw_sheet(pointer)
			"dialog": _draw_dialog(pointer)
			"options", "settings", "camera", "display", "map": _draw_menu(window, pointer)
			"keys": _draw_keys(pointer)
			"skills": _draw_skills(pointer)
			"dev": _draw_dev(pointer)
		_draw_close(_rect(window), pointer)
		if not found.is_empty():
			hovered = found
	if _message_left > 0.0:
		_text(Vector2(size.x / 2.0, size.y * 0.72), _message, Color("e8b070"), 22, HORIZONTAL_ALIGNMENT_CENTER)
	var held := Save.inventory.held
	if not held.is_empty():
		var held_size := Vector2(Inventory.size_of(held)) * CELL
		_draw_item(held, Rect2(mouse - held_size / 2.0, held_size))
	elif not hovered.is_empty():
		_draw_tooltip(hovered, mouse)
	elif not _skill_at(mouse).is_empty():
		_draw_cards([{"lines": Progress.describe(_skill_at(mouse), Save.character.build, world.local_player().totals), "worn": false}], mouse)


func _draw_stash(mouse: Vector2) -> Dictionary:
	var area := _stash_rect()
	_panel(area, Lang.t("stash.title", {"count": Save.stash.size()}))
	var hovered := {}
	for cell in STASH_COLUMNS * STASH_ROWS:
		var index := _scroll * STASH_COLUMNS + cell
		var place := _stash_cell_rect(index)
		UiStyle.draw_slot(self, place)
		if index < _shown.size():
			_draw_item(_shown[index], place)
			if place.has_point(mouse):
				hovered = _shown[index]
				draw_style_box(UiStyle.box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.25), 5, 1), place)
	_text(area.position + Vector2(area.size.x / 2.0, area.size.y - 14), Lang.t("stash.hint"), HINT, 16,
			HORIZONTAL_ALIGNMENT_CENTER)
	return hovered


func _draw_inventory(mouse: Vector2) -> Dictionary:
	var inventory := Save.inventory
	var area := _inventory_rect()
	_panel(area, Lang.t("inventory.title"))
	var hovered := {}
	for slot: String in DOLL:
		var place := _slot_rect(slot)
		UiStyle.draw_slot(self, place)
		if inventory.equipment.has(slot):
			_draw_item(inventory.equipment[slot], place)
			if not Items.works(inventory.equipment[slot], slot, inventory.equipment, Save.character.build):
				draw_rect(place.grow(-2), Color(0.8, 0.08, 0.05, 0.3))
			if place.has_point(mouse):
				hovered = inventory.equipment[slot]
		elif place.size.x > CELL:
			_text(place.get_center() + Vector2(0, 5), Lang.t("slot." + slot), Color(1, 1, 1, 0.28), 14, HORIZONTAL_ALIGNMENT_CENTER)
		if not inventory.held.is_empty() and slot in Items.slots_for(inventory.held):
			draw_rect(place, Color(0.3, 0.9, 0.3, 0.12) if inventory.can_put_on(inventory.held) else Color(0.9, 0.2, 0.2, 0.15))
	var grid := _grid_rect()
	for x in Inventory.COLUMNS:
		for y in Inventory.ROWS:
			var cell := Rect2(grid.position + Vector2(x, y) * CELL, Vector2.ONE * (CELL - 1))
			UiStyle.draw_slot(self, cell, Color(EDGE, 0.35))
	for entry: Dictionary in inventory.bag:
		var place := Rect2(grid.position + Vector2(entry.x, entry.y) * CELL, Vector2(Inventory.size_of(entry.item)) * CELL - Vector2.ONE)
		_draw_item(entry.item, place)
		if place.has_point(mouse):
			hovered = entry.item
	if not inventory.held.is_empty() and grid.has_point(mouse):
		var corner := _held_cell(mouse)
		if inventory.is_inside(inventory.held, corner.x, corner.y):
			var allowed := inventory.overlapping(inventory.held, corner.x, corner.y).size() <= 1
			draw_rect(Rect2(grid.position + Vector2(corner) * CELL, Vector2(Inventory.size_of(inventory.held)) * CELL),
					Color(0.3, 0.9, 0.3, 0.2) if allowed else Color(0.9, 0.2, 0.2, 0.25))
	var supplies := [
		[Lang.t("stats.gold", {"value": Save.character.gold}), Color("e3c04f")],
		[Lang.t("stats.scrolls", {"count": Save.character.scrolls, "max": Data.SCROLL_LIMIT}), Color("d8cfa8")],
	]
	var sort_place := _bag_sort_rect()
	UiStyle.draw_slot(self, sort_place, UiStyle.GOLD if sort_place.has_point(mouse) else UiStyle.GOLD_DIM, Color(0.1, 0.085, 0.075, 0.92))
	_text(Vector2(sort_place.get_center().x, sort_place.end.y - 7), Lang.t("stash.sort"), TEXT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	for i in supplies.size():
		_text(Vector2(grid.position.x + grid.size.x * (0.17 + i * 0.66), grid.end.y + 26), supplies[i][0], supplies[i][1], 18, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(grid.get_center().x, grid.end.y + 52), Lang.t("inventory.hint"), HINT, 15, HORIZONTAL_ALIGNMENT_CENTER)
	return hovered


func _draw_dialog(mouse: Vector2) -> void:
	var area := _dialog_rect()
	var page: Dictionary = Dialogs.PEOPLE[partner.kind][_page]
	_panel(area, Lang.t("person." + partner.kind))
	draw_multiline_string(UiStyle.TEXT_FONT, area.position + Vector2(PAD, 70), Lang.t(page.text, _page_values),
			HORIZONTAL_ALIGNMENT_CENTER, area.size.x - PAD * 2, 18, -1, TEXT)
	for i: int in page.options.size():
		var option: Dictionary = page.options[i]
		var place := _option_rect(i, page.options.size())
		var hovered := place.has_point(mouse)
		if hovered:
			draw_style_box(UiStyle.box(Color(1, 0.85, 0.5, 0.1), Color(UiStyle.GOLD, 0.4), 6, 1), place)
		# Topics that were already read are grey.
		var color := Color("f0d890") if hovered else UiStyle.GOLD
		if Save.character.seen.has(Dialogs.topic(partner.kind, option)):
			color = Color("a09788") if hovered else Color("6f685d")
		_text(Vector2(place.get_center().x, place.position.y + 20), Lang.t(option.text), color, 18, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_menu(window: String, mouse: Vector2) -> void:
	var area := _menu_rect(window)
	_panel(area, Lang.t(MENU_TITLES[window]))
	for option: String in MENUS[window]:
		if option.is_empty():
			continue
		var place := _menu_row(window, option)
		var hovered := place.has_point(mouse)
		draw_style_box(UiStyle.box(Color(0.17, 0.135, 0.1, 0.95) if hovered else Color(0.1, 0.085, 0.075, 0.9),
				UiStyle.GOLD if hovered else UiStyle.GOLD_DIM, 7, 1), place)
		var text := Lang.t("options." + option)
		if option == "code" and DevTools.unlocked:
			text = Lang.t("dev.title")
		if option in SWITCHES:
			text += ": " + Lang.t("options.on" if Settings.get(option) else "options.off")
		elif option in STEPPED:
			text += ": " + _option_value(option)
		_text(Vector2(place.get_center().x, place.position.y + 25), text, Color("f3e2b5") if hovered else TEXT, 18, HORIZONTAL_ALIGNMENT_CENTER)
	if window != "options":
		return
	var y := _menu_row("options", "quit").end.y + 25
	if not Net.online:
		_text(Vector2(area.get_center().x, y), Lang.t("pause.paused"), HINT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	elif Net.is_host():
		_text(Vector2(area.get_center().x, y), Lang.t("pause.host_warning"), Color("d08a60"), 16, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_dev(mouse: Vector2) -> void:
	_panel(_dev_area(), Lang.t("dev.title"))
	for i in DevTools.ACTIONS.size():
		var tool: String = DevTools.ACTIONS[i]
		var place := _dev_rect(i)
		var is_on: bool = tool in DevTools.FLAGS and world.combat.dev.get(tool, false)
		draw_style_box(UiStyle.box(Color(0.12, 0.26, 0.12, 0.95) if is_on else Color(0.1, 0.085, 0.075, 0.95),
				UiStyle.GOLD if place.has_point(mouse) else UiStyle.GOLD_DIM, 7, 1), place)
		var text := Lang.t("dev." + tool)
		if tool in DevTools.FLAGS:
			text += ": " + Lang.t("options.on" if is_on else "options.off")
		_text(Vector2(place.get_center().x, place.position.y + 23), text, TEXT, 17, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_keys(mouse: Vector2) -> void:
	var area := _keys_rect()
	_panel(area, Lang.t("options.keys"))
	for i in 2:
		_text(Vector2(_key_rect(0, i).get_center().x, area.position.y + 68), Lang.t("keys.main" if i == 0 else "keys.alternative"), HINT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	var actions := Settings.DEFAULT_KEYS.keys()
	for row in actions.size():
		var action: String = actions[row]
		_text(Vector2(area.position.x + PAD + 6, _key_rect(row, 0).end.y - 6), Lang.t("action." + action), TEXT, 17)
		for i in 2:
			var place := _key_rect(row, i)
			var waiting := _capturing == [action, i]
			UiStyle.draw_slot(self, place, UiStyle.GOLD if waiting or place.has_point(mouse) else Color(UiStyle.GOLD_DIM, 0.7))
			var text := Lang.t("keys.press") if waiting else Settings.binding_label(Settings.keys[action][i])
			_text(Vector2(place.get_center().x, place.end.y - 6), text if not text.is_empty() else "-", Color("f0d890") if waiting else TEXT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	var reset := _reset_rect()
	UiStyle.draw_slot(self, reset, UiStyle.GOLD if reset.has_point(mouse) else UiStyle.GOLD_DIM)
	_text(Vector2(reset.get_center().x, reset.end.y - 10), Lang.t("keys.reset"), TEXT, 17, HORIZONTAL_ALIGNMENT_CENTER)


## Small cross in the corner of a window.
func _draw_close(area: Rect2, mouse: Vector2) -> void:
	var place := _close_rect(area)
	var hovered := place.has_point(mouse)
	if hovered:
		draw_style_box(UiStyle.box(Color(0.35, 0.1, 0.07, 0.8), Color(UiStyle.GOLD, 0.6), 11, 1), place)
	var color := Color("f3e2b5") if hovered else Color(UiStyle.GOLD, 0.65)
	for side: float in [-1.0, 1.0]:
		draw_line(place.get_center() + Vector2(-4.5 * side, -4.5), place.get_center() + Vector2(4.5 * side, 4.5), color, 1.6, true)


func _draw_skills(mouse: Vector2) -> void:
	var area := _skills_rect()
	var build: Dictionary = Save.character.build
	_panel(area, Lang.t("skills.title"))
	var points := Progress.free_skill_points(build)
	_text(Vector2(area.get_center().x, area.position.y + 70), Lang.t("skills.points", {"count": points}),
			Color("ffcf5a") if points > 0 else HINT, 18, HORIZONTAL_ALIGNMENT_CENTER)
	if not build.skills.is_empty():
		_draw_reset(_reset_skills_rect(), mouse)
	var branches: Dictionary = Progress.BRANCHES[Save.character.hero]
	for branch in 3:
		var column := _skill_rect(branch, 0).get_center().x
		UiStyle.draw_text(self, Vector2(column, area.position.y + 112), Lang.t("branch." + branches.keys()[branch]), UiStyle.GOLD, 19, true, UiStyle.TITLE_FONT)
		for place in 3:
			var cell := _skill_rect(branch, place)
			var id: String = branches.values()[branch][place]
			if place > 0:
				draw_line(Vector2(column, cell.position.y - 13), Vector2(column, cell.position.y - 2), Color(UiStyle.GOLD_DIM, 0.5), 2.0)
			if id.is_empty():
				UiStyle.draw_slot(self, cell, Color(UiStyle.GOLD_DIM, 0.35))
				_text(cell.get_center() + Vector2(0, 7), "?", Color(1, 1, 1, 0.16), 24, HORIZONTAL_ALIGNMENT_CENTER)
				continue
			var rank: int = build.skills.get(id, 0)
			var can_learn := points > 0 and rank < Progress.MAX_RANK
			UiStyle.draw_slot(self, cell, UiStyle.GOLD if cell.has_point(mouse) or can_learn else UiStyle.GOLD_DIM, Color(0, 0, 0, 0.6))
			SkillIcons.draw(self, id, cell.grow(-7), SkillIcons.color(id) if rank > 0 else Color(0.36, 0.35, 0.33))
			_text(Vector2(cell.get_center().x, cell.end.y + 18), str(rank), TEXT if rank > 0 else HINT, 17, HORIZONTAL_ALIGNMENT_CENTER)
			for action: String in Save.character.skill_bar:
				if Save.character.skill_bar[action] == id:
					_text(cell.position + Vector2(5, 15), Settings.key_label(action), Color("f0dca8"), 14)


func _draw_sheet(mouse: Vector2) -> void:
	var player := world.local_player()
	if player == null:
		return
	var area := _sheet_rect()
	_panel(area, Save.character.name)
	_text(area.position + Vector2(area.size.x / 2.0, 66), Lang.t("sheet.level", {"hero": Lang.t("hero." + Save.character.hero), "level": Save.character.build.level}), HINT, 17,
			HORIZONTAL_ALIGNMENT_CENTER)
	var build: Dictionary = Save.character.build
	_text(area.position + Vector2(area.size.x / 2.0, 88), Lang.t("sheet.xp", {"xp": roundi(Save.character.xp), "needed": roundi(Progress.xp_needed(build.level))}),
			HINT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	var points := Progress.free_stat_points(build)
	_text(area.position + Vector2(area.size.x / 2.0, 114), Lang.t("sheet.points", {"count": points}), Color("ffcf5a") if points > 0 else HINT, 17, HORIZONTAL_ALIGNMENT_CENTER)
	if not build.stats.is_empty():
		_draw_reset(_reset_stats_rect(), mouse)
	var hovered_stat := ""
	for i in Progress.STATS.size():
		var plus := _plus_rect(i)
		var stat := Progress.STATS[i]
		_text(Vector2(area.position.x + PAD, plus.end.y - 5), Lang.t("stat." + stat), TEXT, 18)
		_text(Vector2(plus.position.x - 34, plus.end.y - 5), str(build.stats.get(stat, 0)), TEXT, 18, HORIZONTAL_ALIGNMENT_CENTER)
		if points > 0:
			UiStyle.draw_slot(self, plus, UiStyle.GOLD, Color(0.17, 0.13, 0.08, 0.95) if plus.has_point(mouse) else Color(0.1, 0.08, 0.06, 0.9))
			draw_line(plus.get_center() - Vector2(5, 0), plus.get_center() + Vector2(5, 0), Color("ffcf5a"), 2.0)
			draw_line(plus.get_center() - Vector2(0, 5), plus.get_center() + Vector2(0, 5), Color("ffcf5a"), 2.0)
		if Rect2(area.position.x, plus.position.y, area.size.x, 25).has_point(mouse):
			hovered_stat = stat
	UiStyle.draw_ornament(self, Vector2(area.get_center().x, area.position.y + 241), area.size.x * 0.36)
	var sum: Dictionary = player.totals
	var primary := Items.attack_damage(player.stats.primary, sum)
	var secondary := Items.attack_damage(player.stats.secondary, sum)
	var blocks: bool = player.stats.secondary.type == "block"
	var shield: bool = player.equipment.has("offhand") and Items.BASES[player.equipment.offhand.base].slot == "offhand"
	var rows: Array[Array] = [
		["life", "%d / %d" % [ceili(player.life), roundi(sum.max_life)]],
		[player.stats.resource, "%d / %d" % [player.resource, roundi(sum.max_resource)]],
		["armor", "%d" % roundi(sum.armor)],
		["reduction", "%d%%" % roundi((1.0 - Items.damage_taken(sum.armor, world.combat.area_level())) * 100.0)],
		["primary", "%d-%d" % [primary[0], primary[1]]],
		["block", "%d%%" % roundi((Data.BLOCK_SHIELD if shield else Data.BLOCK_BARE) * 100.0)] if blocks else
				["secondary", "%d-%d" % [secondary[0], secondary[1]] if not secondary.is_empty() else "-"],
		["crit", "%d%%" % roundi(Data.BASE_CRIT + sum.crit)],
		["attack_speed", "+%d%%" % roundi(sum.attack_speed)],
		["crit_damage", "+%d%%" % roundi(Data.BASE_CRIT_DAMAGE + sum.crit_damage)],
		["life_on_hit", "%d" % roundi(sum.life_on_hit)],
		["life_leech", "%d%%" % roundi(sum.life_leech)],
		["life_regen", "%d" % roundi(sum.life_regen)],
		["resource_on_hit", "%d" % roundi(sum.resource_on_hit)],
		["resource_regen", "%d" % roundi(sum.resource_regen + (Data.FOCUS_REGEN * sum.resource_factor if player.stats.resource == "focus" else 0.0))],
		["speed", "+%d%%" % roundi(sum.speed)],
		["potion", "+%d%%" % roundi(sum.potion)],
		["gold_find", "+%d%%" % roundi(sum.gold)],
	]
	for i in rows.size():
		var y := area.position.y + 264 + i * 25
		_text(Vector2(area.position.x + PAD, y), Lang.t("stats." + rows[i][0]), HINT, 18)
		var width := UiStyle.text_width(rows[i][1], 18)
		_text(Vector2(area.end.x - PAD - width, y), rows[i][1], TEXT, 18)
	if not hovered_stat.is_empty():
		var lines: Array[Array] = [[Lang.t("stat." + hovered_stat), Color("e6d3a3")]]
		var text := Lang.t("stat_text." + hovered_stat, {"main": Lang.t("stat.main") if player.stats.main_stat == hovered_stat else ""})
		for line in text.split("\n", false):
			lines.append([line, TEXT])
		_draw_cards([{"lines": lines, "worn": false}], mouse)


func _draw_item(item: Dictionary, place: Rect2) -> void:
	draw_style_box(UiStyle.box(Color(Items.color(item), 0.12 if item.rarity > 0 else 0.04), Color(Items.color(item), 0.6 if item.rarity > 0 else 0.22), 5, 1), place)
	if item.rarity == Items.Rarity.UNIQUE:
		# A second frame and a slow glow: this one is special.
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 700.0)
		draw_rect(place.grow(-3), Color(1.0, 0.55, 0.12, 0.1 + 0.1 * pulse))
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0), Items.LEGENDARY_TEXT, 5, 2), place)
	var icon := ItemIcons.get_icon(item.base)
	if icon:
		var inner := place.grow(-3)
		var factor := minf(inner.size.x / icon.get_width(), inner.size.y / icon.get_height())
		var shown := icon.get_size() * factor
		draw_texture_rect(icon, Rect2(inner.get_center() - shown / 2.0, shown), false, Color.WHITE if item.known else Color(0.75, 0.55, 0.55))
	if not item.known:
		_text(place.position + Vector2(5, 18), "?", Color("e06050"), 17)


## Description of the item under the mouse. What is worn now is shown next to it,
## further from the cursor and clearly marked.
func _draw_tooltip(item: Dictionary, mouse: Vector2) -> void:
	var hero := Save.inventory.hero
	var equipment := Save.inventory.equipment
	var is_worn := equipment.values().any(func(worn: Dictionary) -> bool: return worn.uid == item.uid)
	var cards: Array[Dictionary] = [{"lines": Items.describe(item, hero, Save.character.build), "worn": is_worn, "legendary": item.rarity == Items.Rarity.UNIQUE}]
	if not is_worn:
		for slot in Items.slots_for(item):
			if equipment.has(slot):
				cards.append({"lines": Items.describe(equipment[slot], hero, Save.character.build), "worn": true})
	_draw_cards(cards, mouse)


func _draw_cards(cards: Array[Dictionary], mouse: Vector2) -> void:
	var total := Vector2.ZERO
	for card in cards:
		var width := UiStyle.text_width(Lang.t("item.worn"), 17)
		for line: Array in card.lines:
			width = maxf(width, UiStyle.text_width(line[0], 18))
		card.size = Vector2(width + 28, card.lines.size() * 22 + (44 if card.worn else 18))
		total = Vector2(total.x + card.size.x + 8, maxf(total.y, card.size.y))
	var pos := mouse + Vector2(20, 12)
	if pos.x + total.x > size.x:
		# On the left side of the cursor the order is reversed, so the hovered item stays closest.
		pos.x = maxf(mouse.x - total.x - 12, 4)
		cards.reverse()
	pos.y = clampf(pos.y, 4, maxf(size.y - total.y - 4, 4))
	for card in cards:
		var area := Rect2(pos, card.size)
		draw_style_box(UiStyle.box(Color(0.03, 0.07, 0.035, 0.97), WORN_COLOR, 8, 2, 8) if card.worn \
				else UiStyle.box(Color(0.03, 0.028, 0.025, 0.97), Color("b09a70"), 8, 2, 8), area)
		if card.get("legendary", false):
			draw_style_box(UiStyle.box(Color(0.5, 0.24, 0.04, 0.16), Items.LEGENDARY_TEXT, 8, 3), area)
			draw_style_box(UiStyle.box(Color(0, 0, 0, 0), Color(Items.LEGENDARY_TEXT, 0.35), 5, 1), area.grow(-6))
		var top := 24.0
		if card.worn:
			draw_rect(Rect2(pos + Vector2(6, 5), Vector2(card.size.x - 12, 23)), WORN_COLOR.darkened(0.55))
			_text(pos + Vector2(card.size.x / 2.0, 22), Lang.t("item.worn"), WORN_COLOR.lightened(0.5), 17, HORIZONTAL_ALIGNMENT_CENTER)
			top = 48.0
		for i: int in card.lines.size():
			_text(pos + Vector2(card.size.x / 2.0, top + i * 22), card.lines[i][0], card.lines[i][1], 18, HORIZONTAL_ALIGNMENT_CENTER)
		pos.x += card.size.x + 8


func _panel(area: Rect2, title: String) -> void:
	UiStyle.draw_panel(self, area, title)


func _text(pos: Vector2, text: String, color: Color, font_size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	UiStyle.draw_text(self, pos, text, color, font_size, align == HORIZONTAL_ALIGNMENT_CENTER)
