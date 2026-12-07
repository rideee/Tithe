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
const OPTIONS_WIDTH := 520.0
const KEYS_SIZE := Vector2(600, 136 + 27 * 24)
const KEY_ROW := 24
const DOLL_ROWS := 7.1
const DIALOG_REACH := 5.5
## The dialog keeps this far from the speaker's head; the marker floats this
## high over the ground where the speaker stands.
const SPEAKER_GAP := 70.0
const SPEAKER_FREE := 24.0
const SPEAKER_HEIGHT := 2.05
const WORN_COLOR := Color("69b06a")
const STASH_CELL := 62
const STASH_COLUMNS := 8
const STASH_ROWS := 9
## Space for the two rows of controls above the stash items.
const STASH_TOP := 138
## Trade window: rows of goods, where they start, the supply buttons above them.
const SHOP_ROWS := 5
const SHOP_TOP := 112
const SHOP_SUPPLY := Vector2(160, 34)
const SORT_ORDERS := ["kind", "rarity", "level"]
const EDGE := Color("5a4a38")
const TEXT := UiStyle.TEXT
const HINT := UiStyle.TEXT_DIM
## Rows of the menu under Esc and of the options; an empty text is a gap.
const MENUS := {
	"options": ["resume", "", "settings", "camera_menu", "display_menu", "map_menu", "sound_menu", "keys", "", "leave", "quit"],
	"settings": ["hide_helmet", "gore", "show_numbers", "show_fps", "labels_hold", "", "defaults", "back"],
	"camera": ["view", "sensitivity", "", "shoulder_aim", "shoulder_tilt", "", "center_aim", "center_tilt", "", "camera", "back"],
	"display": ["window_mode", "resolution", "", "fps_limit", "vsync", "", "quality", "render_scale", "", "back"],
	"map": ["minimap", "minimap_opacity", "minimap_dim", "", "map_overlay", "map_opacity", "", "back"],
	"sound": ["volume_master", "volume_music", "volume_effects", "volume_ambience", "volume_interface", "", "back"],
}
## Sub-windows opened from the Esc menu and the option that opens each.
const SUBMENUS := {"camera_menu": "camera", "display_menu": "display", "map_menu": "map", "sound_menu": "sound"}
const MENU_TITLES := {"options": "options.title", "settings": "options.settings", "camera": "options.camera_menu",
		"display": "options.display_menu", "map": "options.map_menu", "sound": "options.sound_menu"}
## Options set with a slider: [lowest, highest, step]. The field in Settings has the
## same name unless SLIDER_FIELDS says otherwise. The wheel moves them one step.
const SLIDERS := {
	"sensitivity": [0.2, 3.0, 0.1], "shoulder_aim": [0.0, 0.4, 0.01], "shoulder_tilt": [0.0, 40.0, 1.0],
	"center_aim": [0.0, 0.4, 0.01], "center_tilt": [0.0, 40.0, 1.0], "render_scale": [0.5, 1.0, 0.05],
	"minimap_opacity": [0.1, 1.0, 0.05], "minimap_dim": [0.1, 1.0, 0.05], "map_opacity": [0.1, 1.0, 0.05],
	"fps_limit": [30.0, 240.0, 10.0], "volume_master": [0.0, 1.0, 0.05], "volume_effects": [0.0, 1.0, 0.05],
	"volume_ambience": [0.0, 1.0, 0.05], "volume_interface": [0.0, 1.0, 0.05], "volume_music": [0.0, 1.0, 0.05],
}
const DEV_SLIDER_ROW := 34
const DEV_WIDTH := 540.0
const DEV_BUTTON := Vector2(160, 28)
const DEV_GROUP_TITLE := 24.0
## List of legendary items of the testing tools: rows per page and the window.
const LEGEND_ROWS := 10
const LEGEND_ROW := 30.0
const LEGEND_SIZE := Vector2(460, 196 + LEGEND_ROWS * LEGEND_ROW)
const SLIDER_FIELDS := {"sensitivity": "mouse_sensitivity"}
const PERCENT_SLIDERS := ["shoulder_aim", "center_aim", "render_scale", "minimap_opacity", "minimap_dim", "map_opacity",
		"volume_master", "volume_effects", "volume_ambience", "volume_interface", "volume_music"]
## Options chosen with buttons side by side, and the start of their texts.
const CHOICES := {"view": ["normal", "shoulder", "center"], "window_mode": ["window", "borderless", "centered"],
		"quality": ["low", "medium", "high"]}
const CHOICE_TEXTS := {"view": "options.view_", "window_mode": "options.mode_", "quality": "options.quality_"}
const MENU_ROW := 42
## Rows with a slider or buttons: the name above, the control below.
const TALL_ROW := 68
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
## Kind of the person whose goods are shown, "" when trade is closed.
var shop := ""
var _shop_pos := Vector3.ZERO
var _dialog_reach := DIALOG_REACH
var sheet_open := false
var options_open := false
var settings_open := false
## Open sub-window of the settings: "camera", "display", "map", "sound" or "".
var submenu := ""
var keys_open := false
var skills_open := false
var dev_open := false
## List of legendary items opened from the testing tools.
var legends_open := false
var chat: Chat
## The person being talked to: an entry of World.interactables, {} for nobody.
var partner: Dictionary = {}

var _search: LineEdit
## Controls of the screen window: list of resolutions and the typed frame limit.
var _resolution_pick: OptionButton
var _resolutions: Array[Vector2i] = []
var _fps_field: LineEdit
## Filter of the legendary list: typed name, chosen kind ("" for all), page.
var _legend_filter: LineEdit
var _legend_type := ""
var _legend_page := 0
## Typed multipliers of the testing tools, one per slider.
var _dev_fields: Dictionary = {}
## Slider being dragged: [window, option], [] for none.
var _sliding: Array = []
## Testing tool slider being dragged.
var _dev_sliding := ""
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
var _order: Array[String] = ["sheet", "stash", "shop", "inventory", "dialog", "options", "settings", "camera", "display", "map", "sound", "keys", "skills", "dev", "legends"]
## Binding that waits for a key: [action, index], [] for none.
var _capturing: Array = []
## The pressed key must not act in the game right after it was bound.
var _capture_pause := 0.0
var _page := "start"
var _page_values: Dictionary = {}
## "person/page" shown last, and the pages already said aloud in this game:
## each is said once, so coming back to a greeting stays silent.
var _voiced := ""
var _said: Dictionary = {}
var _dragged := ""
var _drag_offset := Vector2.ZERO
var _message := ""
var _message_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_build_stash_controls()
	_build_display_controls()
	Save.inventory.changed.connect(_refresh_stash)
	add_child(ItemIcons.new())
	_update_visibility()


func _build_display_controls() -> void:
	_resolution_pick = OptionButton.new()
	_resolution_pick.item_selected.connect(_pick_resolution)
	_resolution_pick.hide()
	add_child(_resolution_pick)
	_fps_field = LineEdit.new()
	_fps_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_field.max_length = 4
	_fps_field.placeholder_text = Lang.t("options.fps_custom")
	_fps_field.text_changed.connect(_type_fps)
	_fps_field.text_submitted.connect(func(_text: String) -> void: _fps_field.release_focus())
	_fps_field.hide()
	add_child(_fps_field)
	_legend_filter = LineEdit.new()
	_legend_filter.placeholder_text = Lang.t("dev.legend_filter")
	_legend_filter.text_changed.connect(func(_text: String) -> void: _legend_page = 0)
	_legend_filter.text_submitted.connect(func(_text: String) -> void: _legend_filter.release_focus())
	_legend_filter.hide()
	add_child(_legend_filter)


func _pick_resolution(index: int) -> void:
	if index >= 0 and index < _resolutions.size():
		Settings.resolution = _resolutions[index]
		Settings.apply_display()
		Settings.save()


## Only digits; an empty field gives the slider its say again.
func _type_fps(text: String) -> void:
	var digits := ""
	for c in text:
		if c >= "0" and c <= "9":
			digits += c
	if digits != text:
		_fps_field.text = digits
		_fps_field.caret_column = digits.length()
	Settings.fps_custom = clampi(int(digits), 10, 1000) if not digits.is_empty() else 0
	Settings.apply_display()
	Settings.save()


## Shows the real controls of the screen window over its rows, unless another window covers them.
func _place_display_controls() -> void:
	var shown := submenu == "display" and not _covered("display", _menu_rect("display"))
	var with_size: bool = Settings.WINDOW_MODES[Settings.window_mode] != "borderless"
	_resolution_pick.visible = shown and with_size
	_fps_field.visible = shown
	if not shown:
		if _fps_field.has_focus():
			_fps_field.release_focus()
		return
	var row := _menu_row("display", "resolution")
	_resolution_pick.position = Vector2(row.get_center().x - 20, row.position.y + 2)
	_resolution_pick.size = Vector2(row.size.x / 2.0 + 14, row.size.y - 4)
	var sizes := Settings.resolutions()
	if not Settings.resolution in sizes:
		sizes.append(Settings.resolution)
	if sizes != _resolutions:
		_resolutions = sizes
		_resolution_pick.clear()
		for option in sizes:
			_resolution_pick.add_item("%d × %d" % [option.x, option.y])
	_resolution_pick.select(_resolutions.find(Settings.resolution))
	var fps := _menu_row("display", "fps_limit")
	_fps_field.position = Vector2(fps.end.x - 102, fps.position.y + 2)
	_fps_field.size = Vector2(80, 30)
	_fps_field.editable = Settings.fps_limited
	if not _fps_field.has_focus():
		_fps_field.text = str(Settings.fps_custom) if Settings.fps_custom > 0 else ""


## True when a window raised above the given one overlaps the area.
func _covered(window: String, area: Rect2) -> bool:
	for other in _order.slice(_order.find(window) + 1):
		if _is_window_open(other) and _rect(other).intersects(area):
			return true
	return false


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
	return inventory_open or stash_open or not shop.is_empty() or sheet_open or menu_open() or skills_open or dev_open or not partner.is_empty()


## The Esc menu or any of the settings windows; solo is paused while one is open.
func menu_open() -> bool:
	return options_open or settings_open or keys_open or not submenu.is_empty()


func is_typing() -> bool:
	return _search.has_focus() or _page_name.has_focus() or _fps_field.has_focus() or _legend_filter.has_focus() or _dev_fields.values().any(func(field: LineEdit) -> bool: return field.has_focus()) or (chat != null and chat.is_typing()) or not _capturing.is_empty() or _capture_pause > 0.0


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
	return {"inventory": inventory_open, "stash": stash_open, "shop": not shop.is_empty(), "sheet": sheet_open, "dialog": not partner.is_empty(), "options": options_open, "settings": settings_open, "keys": keys_open, "skills": skills_open, "dev": dev_open, "legends": legends_open,
			"camera": submenu == "camera", "display": submenu == "display", "map": submenu == "map", "sound": submenu == "sound"}[window]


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


## Starts a conversation, normally at its first page. A person who calls out
## to a passing hero keeps talking from further away (`reach`).
func talk_to(person: Dictionary, page := "start", reach := DIALOG_REACH) -> void:
	partner = person
	_dialog_reach = reach
	_page = page
	_page_values = {}
	_raise("dialog")


func _choose(option: Dictionary) -> void:
	if option.get("action", "") == "trade":
		open_shop(partner)
		partner = {}
	elif option.has("action"):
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
## Home opens the testing tools once their word was typed in the chat.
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
		options_open = true
		_raise("options")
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
	legends_open = false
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


## Goods of a person of the village next to the bag.
func open_shop(person: Dictionary) -> void:
	shop = person.kind
	_shop_pos = person.pos
	stash_open = false
	inventory_open = true
	_raise("shop")
	_raise("inventory")
	_update_visibility()


## Closes the inventory, the stash and trade.
func close() -> void:
	_stop_drag()
	inventory_open = false
	stash_open = false
	shop = ""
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
		"shop":
			shop = ""
		"stash":
			stash_open = false
			_update_visibility()
		"sheet": sheet_open = false
		"options": options_open = false
		"settings": settings_open = false
		"camera", "display", "map", "sound": submenu = ""
		"skills": skills_open = false
		"dev":
			dev_open = false
			legends_open = false
		"legends": legends_open = false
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


func show_message(text: String) -> void:
	_message = text
	_message_left = 3.0


func _process(delta: float) -> void:
	_message_left -= delta
	_capture_pause = maxf(_capture_pause - delta, 0.0)
	var player := world.local_player()
	if not partner.is_empty() and (player == null or player.downed or player.global_position.distance_to(partner.pos) > _dialog_reach):
		partner = {}
	var voiced := "" if partner.is_empty() else "%s/%s" % [partner.kind, _page]
	if voiced != _voiced:
		_voiced = voiced
		Sound.stop_voice()
		if not voiced.is_empty() and not _said.has(voiced):
			_said[voiced] = true
			Sound.say(Dialogs.PEOPLE[partner.kind][_page].text)
	if not shop.is_empty() and (player == null or player.downed or player.global_position.distance_to(_shop_pos) > DIALOG_REACH):
		close()
	if not _dragged.is_empty():
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			Settings.windows[_dragged] = get_local_mouse_position() - _drag_offset
			# Store the position that is really shown, not one outside the screen.
			Settings.windows[_dragged] = _rect(_dragged).position
		else:
			_stop_drag()
	if not _dev_sliding.is_empty():
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and dev_open:
			_dev_slide_to(_dev_sliding, get_local_mouse_position().x)
		else:
			_dev_sliding = ""
	if not _sliding.is_empty():
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and submenu == _sliding[0]:
			_slide_to(_sliding[0], _sliding[1], get_local_mouse_position().x)
		else:
			_end_slide()
	if stash_open:
		var area := _stash_rect()
		_stash_controls.position = area.position + Vector2(PAD, 54)
		# These controls are drawn above everything, so hide them under other windows.
		_stash_controls.visible = not _covered("stash", Rect2(_stash_controls.position, _stash_controls.size))
	_place_display_controls()
	_place_dev_fields()
	_place_legend_filter()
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
	_fps_field.release_focus()
	_legend_filter.release_focus()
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
	elif window == "shop":
		_click_shop(mouse, button.button_index)
	elif window == "inventory":
		_click_inventory(mouse, button.button_index, button.ctrl_pressed)
	elif window == "dialog" and button.button_index == MOUSE_BUTTON_LEFT:
		var options: Array = Dialogs.options(partner.kind, _page)
		for i in options.size():
			if _option_rect(i, options.size()).has_point(mouse):
				_choose(options[i])
				break
	elif MENUS.has(window):
		for option: String in MENUS[window]:
			if not option.is_empty() and _menu_row(window, option).has_point(mouse):
				if button.button_index == MOUSE_BUTTON_LEFT:
					Sound.play("ui_click", -4.0)
				_click_option(window, option, mouse, button.button_index)
				break
	elif window == "dev":
		_click_dev_slider(mouse, button.button_index)
		for i in DevTools.ACTIONS.size():
			if button.button_index == MOUSE_BUTTON_LEFT and _dev_rect(i).has_point(mouse):
				if DevTools.ACTIONS[i] in DevTools.HOST_ONLY and not Net.is_host():
					show_message(Lang.t("dev.host_only"))
				elif DevTools.ACTIONS[i] == "legendary":
					# One item at a time, chosen from a list.
					legends_open = not legends_open
					if legends_open:
						_raise("legends")
				else:
					DevTools.run(DevTools.ACTIONS[i], world)
	elif window == "legends":
		_click_legends(mouse, button.button_index)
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
		if not shop.is_empty():
			inventory.take(entry)
			_sell_held()
		elif stash_open:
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


## Buys what was clicked; an item held by the mouse is sold instead.
func _click_shop(mouse: Vector2, button: MouseButton) -> void:
	if button not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if not Save.inventory.held.is_empty():
		_sell_held()
		return
	var failed := ""
	var bought := false
	for i in _shop_supplies().size():
		if _supply_rect(i).has_point(mouse):
			var kind: String = _shop_supplies()[i]
			var limit := Data.SCROLL_LIMIT if kind == "scrolls" else Items.max_potions(world.local_player().totals)
			failed = Shop.buy_supply(kind, limit)
			bought = failed.is_empty()
	var item := _good_at(mouse)
	if not item.is_empty():
		failed = Shop.buy(shop, item)
		bought = failed.is_empty()
	if not failed.is_empty():
		show_message(Lang.t(failed))
		Sound.play("ui_error", -6.0)
	elif bought:
		Sound.play("gold", -4.0)


func _sell_held() -> void:
	var inventory := Save.inventory
	var item := inventory.held
	inventory.held = {}
	Shop.sell(shop, item)
	inventory.changed.emit()
	show_message(Lang.t("shop.sold", {"value": Shop.sell_price(item)}))
	Sound.play("gold", -4.0)


func _shop_supplies() -> Array:
	return Shop.SUPPLIES.keys() if shop == "merchant" else []


func _good_at(mouse: Vector2) -> Dictionary:
	var goods := Shop.goods(shop)
	for i in mini(goods.size(), SHOP_ROWS * STASH_COLUMNS):
		if _good_rect(i).has_point(mouse):
			return goods[i]
	return {}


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
	return _placed("inventory", panel, Vector2(UiStyle.frame(size).end.x - panel.x - 24, maxf((size.y - panel.y) / 2.0 - 30, 8)))


func _stash_rect() -> Rect2:
	var panel := Vector2(STASH_COLUMNS * STASH_CELL + PAD * 2, STASH_ROWS * STASH_CELL + STASH_TOP + 34)
	return _placed("stash", panel, Vector2(UiStyle.frame(size).position.x + SHEET_SIZE.x + 40, maxf((size.y - panel.y) / 2.0 - 30, 8)))


func _shop_rect() -> Rect2:
	var panel := Vector2(STASH_COLUMNS * STASH_CELL + PAD * 2, SHOP_ROWS * STASH_CELL + SHOP_TOP + 34)
	return _placed("shop", panel, Vector2(UiStyle.frame(size).position.x + SHEET_SIZE.x + 40, maxf((size.y - panel.y) / 2.0 - 30, 8)))


func _good_rect(index: int) -> Rect2:
	var cell := Vector2(index % STASH_COLUMNS, index / STASH_COLUMNS)
	return Rect2(_shop_rect().position + Vector2(PAD, SHOP_TOP) + cell * STASH_CELL, Vector2.ONE * (STASH_CELL - 3))


func _supply_rect(index: int) -> Rect2:
	var area := _shop_rect()
	var gap := (area.size.x - PAD * 2 - SHOP_SUPPLY.x * 3) / 2.0
	return Rect2(area.position + Vector2(PAD + index * (SHOP_SUPPLY.x + gap), 58), SHOP_SUPPLY)


func _sheet_rect() -> Rect2:
	return _placed("sheet", SHEET_SIZE, Vector2(UiStyle.frame(size).position.x + 24, maxf((size.y - SHEET_SIZE.y) / 2.0 - 60, 8)))


## Beside the person on the side away from the hero, never over the person's
## head, unless the player moved the window somewhere else.
func _dialog_rect() -> Rect2:
	if partner.is_empty():
		return Rect2()
	var page: Dictionary = Dialogs.PEOPLE[partner.kind][_page]
	var height: float = UiStyle.TEXT_FONT.get_multiline_string_size(Lang.t(page.text, _page_values), HORIZONTAL_ALIGNMENT_CENTER,
			DIALOG_WIDTH - PAD * 2, 18).y + Dialogs.options(partner.kind, _page).size() * 28 + 92
	var panel := Vector2(DIALOG_WIDTH, height)
	var head := _speaker_head()
	if head == Vector2.INF or Settings.windows.has("dialog"):
		return _placed("dialog", panel, (size - panel) / 2.0)
	var me := world.local_player()
	var hero := world.camera.unproject_position(me.visual_position() + Vector3.UP * 1.2) if me else head
	var right := head.x >= hero.x
	var places: Array[Vector2] = [
		head + Vector2(SPEAKER_GAP, -panel.y * 0.5),
		head + Vector2(-SPEAKER_GAP - panel.x, -panel.y * 0.5),
		head + Vector2(-panel.x / 2.0, -panel.y - SPEAKER_GAP),
		head + Vector2(-panel.x / 2.0, SPEAKER_GAP * 2.0),
	]
	if not right:
		places = [places[1], places[0], places[2], places[3]]
	for place: Vector2 in places:
		var area := Rect2(place.clamp(Vector2.ZERO, (size - panel).max(Vector2.ZERO)), panel)
		if not area.grow(SPEAKER_FREE).has_point(head) and not area.grow(SPEAKER_FREE).has_point(hero):
			return area
	return Rect2(places[0].clamp(Vector2.ZERO, (size - panel).max(Vector2.ZERO)), panel)


## Top of the head of the person talking, on screen, or INF when it is not in view.
func _speaker_head() -> Vector2:
	if partner.is_empty():
		return Vector2.INF
	var top: Vector3 = partner.pos + Vector3.UP * SPEAKER_HEIGHT
	if world.camera.is_position_behind(top):
		return Vector2.INF
	var head := world.camera.unproject_position(top)
	return head if Rect2(Vector2.ZERO, size).has_point(head) else Vector2.INF


func _option_rect(index: int, count: int) -> Rect2:
	var area := _dialog_rect()
	return Rect2(area.position.x + PAD, area.end.y - 16 - (count - index) * 28, area.size.x - PAD * 2, 27)


func _menu_rect(window: String) -> Rect2:
	# Under the rows of the Esc menu there is a line about the pause.
	var panel := Vector2(OPTIONS_WIDTH, 74 + _rows_height(MENUS[window]) + (32 if window == "options" else 4))
	return _placed(window, panel, (size - panel) / 2.0 - Vector2(0, 50))


func _row_height(option: String) -> int:
	if option.is_empty():
		return MENU_GAP
	if option == "resolution":
		# Room for the list of resolutions.
		return MENU_ROW + 6
	return TALL_ROW if option in SLIDERS or option in CHOICES else MENU_ROW


func _rows_height(rows: Array) -> int:
	var total := 0
	for option: String in rows:
		total += _row_height(option)
	return total


func _menu_row(window: String, option: String) -> Rect2:
	var area := _menu_rect(window)
	var top := _rows_height(MENUS[window].slice(0, MENUS[window].find(option)))
	return Rect2(area.position.x + PAD + 6, area.position.y + 62 + top, area.size.x - PAD * 2 - 12, _row_height(option) - 7)


## Track of a slider.
func _slider_rect(window: String, option: String) -> Rect2:
	var row := _menu_row(window, option)
	return Rect2(row.position.x + 18, row.position.y + 42, row.size.x - 36, 8)


func _choice_rect(window: String, option: String, index: int) -> Rect2:
	var row := _menu_row(window, option)
	var count: int = CHOICES[option].size()
	var width := (row.size.x - 24 - (count - 1) * 6) / count
	return Rect2(row.position.x + 12 + index * (width + 6), row.position.y + 30, width, 26)


## Box that switches the frame limit on and off.
func _check_rect(window: String, option: String) -> Rect2:
	var row := _menu_row(window, option)
	return Rect2(row.position.x + 14, row.position.y + 8, 18, 18)


## Height of the buttons with their group titles.
func _dev_buttons_height() -> float:
	var height := 0.0
	for group: String in DevTools.GROUPS:
		height += DEV_GROUP_TITLE + ceili(DevTools.GROUPS[group].size() / 3.0) * (DEV_BUTTON.y + 6)
	return height


func _dev_area() -> Rect2:
	var panel := Vector2(DEV_WIDTH, 62 + _dev_buttons_height() + DEV_GROUP_TITLE + DevTools.TUNING.size() * DEV_SLIDER_ROW + 36)
	return _placed("dev", panel, Vector2(UiStyle.frame(size).end.x - panel.x - 24, 60))


## Top of a group's title.
func _dev_group_top(group: String) -> float:
	var top := _dev_area().position.y + 58
	for other: String in DevTools.GROUPS:
		if other == group:
			break
		top += DEV_GROUP_TITLE + ceili(DevTools.GROUPS[other].size() / 3.0) * (DEV_BUTTON.y + 6)
	return top


## Button of DevTools.ACTIONS[index], three in a row under its group's title.
func _dev_rect(index: int) -> Rect2:
	var tool: String = DevTools.ACTIONS[index]
	for group: String in DevTools.GROUPS:
		var place: int = DevTools.GROUPS[group].find(tool)
		if place >= 0:
			var gap := (DEV_WIDTH - PAD * 2 - DEV_BUTTON.x * 3) / 2.0
			return Rect2(_dev_area().position.x + PAD + (place % 3) * (DEV_BUTTON.x + gap),
					_dev_group_top(group) + DEV_GROUP_TITLE + (place / 3) * (DEV_BUTTON.y + 6), DEV_BUTTON.x, DEV_BUTTON.y)
	return Rect2()


## Row of a testing tool slider, below the buttons.
func _dev_slider_row(index: int) -> Rect2:
	var area := _dev_area()
	var top := area.position.y + 58 + _dev_buttons_height() + DEV_GROUP_TITLE
	return Rect2(area.position.x + PAD, top + index * DEV_SLIDER_ROW, area.size.x - PAD * 2, DEV_SLIDER_ROW - 4)


func _dev_track(index: int) -> Rect2:
	var row := _dev_slider_row(index)
	return Rect2(row.position.x + 175, row.position.y + 13, row.size.x - 175 - 150, 8)


## Field for typing the multiplier, right of the slider.
func _dev_field_rect(index: int) -> Rect2:
	var track := _dev_track(index)
	return Rect2(track.end.x + 14, track.position.y - 11, 66, 28)


func _place_dev_fields() -> void:
	var keys := DevTools.TUNING.keys()
	for i in keys.size():
		var key: String = keys[i]
		if not _dev_fields.has(key):
			var field := LineEdit.new()
			field.alignment = HORIZONTAL_ALIGNMENT_CENTER
			field.max_length = 6
			field.add_theme_font_size_override("font_size", 14)
			field.text_submitted.connect(func(_text: String) -> void: field.release_focus())
			field.focus_exited.connect(func() -> void: _type_dev_value(key, field.text))
			field.hide()
			add_child(field)
			_dev_fields[key] = field
		var field: LineEdit = _dev_fields[key]
		var place := _dev_field_rect(i)
		field.visible = dev_open and not _covered("dev", place)
		if not field.visible:
			if field.has_focus():
				field.release_focus()
			continue
		field.position = place.position
		field.size = place.size
		field.editable = Net.is_host()
		if not field.has_focus():
			field.text = String.num(DevTools.tuning[key], 2)


func _type_dev_value(key: String, text: String) -> void:
	var cleaned := text.replace(",", ".").replace("×", "").replace("x", "").strip_edges()
	if cleaned.is_valid_float() and Net.is_host():
		DevTools.tune(key, cleaned.to_float())


func _click_dev_slider(mouse: Vector2, button: MouseButton) -> void:
	var keys := DevTools.TUNING.keys()
	for i in keys.size():
		if not _dev_slider_row(i).has_point(mouse):
			continue
		if not Net.is_host():
			show_message(Lang.t("dev.host_only"))
		elif button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var now: float = maxf(DevTools.tuning[keys[i]], DevTools.SLIDER_LOW)
			DevTools.tune(keys[i], now * (1.1 if button == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1))
		elif button == MOUSE_BUTTON_RIGHT:
			DevTools.tune(keys[i], 1.0)
		elif button == MOUSE_BUTTON_LEFT and _dev_track(i).grow_individual(10, 14, 10, 14).has_point(mouse):
			_dev_sliding = keys[i]
			_dev_slide_to(keys[i], mouse.x)


func _dev_slide_to(key: String, x: float) -> void:
	var track := _dev_track(DevTools.TUNING.keys().find(key))
	DevTools.tune(key, DevTools.slider_value(key, clampf((x - track.position.x) / track.size.x, 0.0, 1.0)))


## For drops the chance per enemy that the multiplier gives, like "6%".
func _dev_value_text(key: String) -> String:
	var base: float = {"drop_items": Loot.ITEM_CHANCE, "drop_gold": Loot.GOLD_CHANCE,
			"drop_potions": Loot.POTION_CHANCE, "drop_scrolls": Loot.SCROLL_CHANCE}.get(key, 0.0)
	if base <= 0.0:
		return ""
	return "%s%%" % String.num(minf(base * DevTools.tuning[key], 1.0) * 100.0, 2)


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
		"camera_menu", "display_menu", "map_menu", "sound_menu":
			options_open = false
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
		"leave":
			Net.leave()
			return
		"quit":
			# Leaving the session also writes the character and the stash.
			Net.leave()
			get_tree().quit()
			return
	Settings.save()


func _click_option(window: String, option: String, mouse: Vector2, button: MouseButton) -> void:
	if option in SLIDERS:
		if option == "fps_limit" and mouse.y < _menu_row(window, option).position.y + 30:
			if button == MOUSE_BUTTON_LEFT:
				Settings.fps_limited = not Settings.fps_limited
				Settings.apply_display()
				Settings.save()
		elif not _slider_active(option):
			pass
		elif button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step: float = SLIDERS[option][2] * (1.0 if button == MOUSE_BUTTON_WHEEL_UP else -1.0)
			_set_slider(option, _slider_value(option) + step)
			_end_slide(option)
		elif button == MOUSE_BUTTON_LEFT and _slider_rect(window, option).grow_individual(10, 14, 10, 12).has_point(mouse):
			_sliding = [window, option]
			_slide_to(window, option, mouse.x)
	elif option in CHOICES:
		for i in CHOICES[option].size():
			if button == MOUSE_BUTTON_LEFT and _choice_rect(window, option, i).has_point(mouse):
				_choose_value(option, i)
	elif option != "resolution" and button == MOUSE_BUTTON_LEFT:
		_change_option(option)


func _slider_active(option: String) -> bool:
	return option != "fps_limit" or (Settings.fps_limited and Settings.fps_custom == 0)


func _slider_value(option: String) -> float:
	return float(Settings.get(SLIDER_FIELDS.get(option, option)))


func _set_slider(option: String, value: float) -> void:
	var limits: Array = SLIDERS[option]
	value = clampf(snappedf(value, limits[2]), limits[0], limits[1])
	if option == "fps_limit":
		Settings.fps_limit = roundi(value)
	else:
		Settings.set(SLIDER_FIELDS.get(option, option), value)
	if option.begins_with("volume_"):
		Sound.apply_volumes()


func _slide_to(window: String, option: String, x: float) -> void:
	var track := _slider_rect(window, option)
	var limits: Array = SLIDERS[option]
	_set_slider(option, lerpf(limits[0], limits[1], clampf((x - track.position.x) / track.size.x, 0.0, 1.0)))


## Applies and stores the value once the slider is let go.
func _end_slide(option: String = "") -> void:
	if option.is_empty() and not _sliding.is_empty():
		option = _sliding[1]
	_sliding = []
	if option in ["render_scale", "fps_limit"]:
		Settings.apply_display()
	Settings.save()


func _choice_index(option: String) -> int:
	match option:
		"view": return (2 if Settings.behind_centered else 1) if Settings.third_person else 0
		"window_mode": return Settings.window_mode
		"quality": return Settings.quality
	return 0


func _choose_value(option: String, index: int) -> void:
	if index == _choice_index(option):
		return
	match option:
		"view":
			world.camera.toggle_view(Settings.behind_centered if index == 0 else index == 2)
		"window_mode": Settings.window_mode = index
		"quality": Settings.quality = index
	if option != "view":
		Settings.apply_display()
	Settings.save()


## Text of the value after the name of a slider.
func _slider_text(option: String) -> String:
	if option == "fps_limit":
		return str(Settings.max_fps()) if Settings.max_fps() > 0 else Lang.t("options.no_limit")
	var value := _slider_value(option)
	if option in PERCENT_SLIDERS:
		return "%d%%" % roundi(value * 100.0)
	if option.ends_with("_tilt"):
		return "%d°" % roundi(value)
	return "%.1f" % value


func _rect(window: String) -> Rect2:
	match window:
		"inventory": return _inventory_rect()
		"stash": return _stash_rect()
		"shop": return _shop_rect()
		"dialog": return _dialog_rect()
		"options", "settings", "camera", "display", "map", "sound": return _menu_rect(window)
		"keys": return _keys_rect()
		"skills": return _skills_rect()
		"dev": return _dev_area()
		"legends": return _legends_rect()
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
			"shop": found = _draw_shop(pointer)
			"sheet": _draw_sheet(pointer)
			"dialog": _draw_dialog(pointer)
			"options", "settings", "camera", "display", "map", "sound": _draw_menu(window, pointer)
			"keys": _draw_keys(pointer)
			"skills": _draw_skills(pointer)
			"dev": _draw_dev(pointer)
			"legends": _draw_legends(pointer)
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


func _draw_shop(mouse: Vector2) -> Dictionary:
	var area := _shop_rect()
	_panel(area, Lang.t("shop.title_" + shop))
	var gold := Lang.t("stats.gold", {"value": Save.character.gold})
	_text(area.position + Vector2(PAD, 40), gold, Color("e3c04f"), 16)
	var supplies := _shop_supplies()
	for i in supplies.size():
		var place := _supply_rect(i)
		var kind: String = supplies[i]
		UiStyle.draw_slot(self, place, UiStyle.GOLD if place.has_point(mouse) else UiStyle.GOLD_DIM, Color(0.1, 0.085, 0.075, 0.92))
		draw_circle(place.position + Vector2(16, place.size.y / 2.0), 7.0, ItemModel.supply_color(kind))
		_text(place.position + Vector2(30, 22), Lang.t("shop.supply_" + kind, {"value": Shop.SUPPLIES[kind]}), TEXT, 15)
	var hovered := {}
	var goods := Shop.goods(shop)
	for i in SHOP_ROWS * STASH_COLUMNS:
		var place := _good_rect(i)
		UiStyle.draw_slot(self, place)
		if i < goods.size():
			_draw_item(goods[i], place)
			var cost := Shop.price(goods[i])
			_text(place.end - Vector2(4 + UiStyle.text_width(str(cost), 13), 4), str(cost),
					Color("e3c04f") if cost <= Save.character.gold else Color("b0503c"), 13)
			if place.has_point(mouse):
				hovered = goods[i]
				draw_style_box(UiStyle.box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.25), 5, 1), place)
	_text(area.position + Vector2(area.size.x / 2.0, area.size.y - 14), Lang.t("shop.hint"), HINT, 15,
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
	_draw_speaker(area)
	_panel(area, Lang.t("person." + partner.kind))
	draw_multiline_string(UiStyle.TEXT_FONT, area.position + Vector2(PAD, 70), Lang.t(page.text, _page_values),
			HORIZONTAL_ALIGNMENT_CENTER, area.size.x - PAD * 2, 18, -1, TEXT)
	var options := Dialogs.options(partner.kind, _page)
	for i: int in options.size():
		var option: Dictionary = options[i]
		var place := _option_rect(i, options.size())
		var hovered := place.has_point(mouse)
		if hovered:
			draw_style_box(UiStyle.box(Color(1, 0.85, 0.5, 0.1), Color(UiStyle.GOLD, 0.4), 6, 1), place)
		# Topics that were already read are grey.
		var color := Color("f0d890") if hovered else UiStyle.GOLD
		if Save.character.seen.has(Dialogs.topic(partner.kind, option)):
			color = Color("a09788") if hovered else Color("6f685d")
		_text(Vector2(place.get_center().x, place.position.y + 20), Lang.t(option.text), color, 18, HORIZONTAL_ALIGNMENT_CENTER)


## A gold marker over the speaker's head and a thin line from it to the dialog,
## so it is always clear who talks.
func _draw_speaker(area: Rect2) -> void:
	var head := _speaker_head()
	if head == Vector2.INF:
		return
	var tip := head + Vector2(0, -6)
	var edge := Vector2(clampf(tip.x, area.position.x + 18, area.end.x - 18), clampf(tip.y, area.position.y + 18, area.end.y - 18))
	if absf(tip.x - edge.x) > absf(tip.y - edge.y):
		edge.x = area.position.x if tip.x < area.position.x else area.end.x
	else:
		edge.y = area.position.y if tip.y < area.position.y else area.end.y
	var bend := tip + Vector2(0, -16)
	draw_polyline(PackedVector2Array([edge, bend, tip + Vector2(0, -14)]), Color(0, 0, 0, 0.55), 4.0, true)
	draw_polyline(PackedVector2Array([edge, bend, tip + Vector2(0, -14)]), Color(UiStyle.GOLD, 0.85), 2.0, true)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var arrow := PackedVector2Array([tip + Vector2(-9, -14), tip + Vector2(9, -14), tip])
	draw_colored_polygon(arrow, Color(0, 0, 0, 0.6))
	draw_colored_polygon(PackedVector2Array([arrow[0] + Vector2(2, 1.5), arrow[1] + Vector2(-2, 1.5), arrow[2] + Vector2(0, -2.5)]),
			Color("ffd27a").lerp(Color("fff2c8"), pulse))


func _draw_menu(window: String, mouse: Vector2) -> void:
	var area := _menu_rect(window)
	_panel(area, Lang.t(MENU_TITLES[window]))
	for option: String in MENUS[window]:
		if option.is_empty():
			continue
		var place := _menu_row(window, option)
		var hovered := place.has_point(mouse)
		var plain := not (option in SLIDERS or option in CHOICES or option == "resolution")
		draw_style_box(UiStyle.box(Color(0.17, 0.135, 0.1, 0.95) if hovered and plain else Color(0.1, 0.085, 0.075, 0.9),
				UiStyle.GOLD if hovered else UiStyle.GOLD_DIM, 7, 1), place)
		var text := Lang.t("options." + option)
		if plain and option in SWITCHES:
			var box := Rect2(place.position + Vector2(14, place.size.y / 2.0 - 9), Vector2(18, 18))
			draw_style_box(UiStyle.box(Color(0.05, 0.045, 0.04, 0.95), UiStyle.GOLD, 4, 1), box)
			if Settings.get(option):
				draw_style_box(UiStyle.box(UiStyle.GOLD, Color(0, 0, 0, 0), 2, 0), box.grow(-4))
			_text(place.position + Vector2(42, 25), text, Color("f3e2b5") if hovered else TEXT, 17)
		elif plain:
			_text(Vector2(place.get_center().x, place.position.y + 25), text, Color("f3e2b5") if hovered else TEXT, 18, HORIZONTAL_ALIGNMENT_CENTER)
		elif option in SLIDERS:
			_draw_slider(window, option, place)
		elif option in CHOICES:
			_text(place.position + Vector2(16, 22), text, TEXT, 17)
			for i in CHOICES[option].size():
				var button := _choice_rect(window, option, i)
				var chosen: bool = i == _choice_index(option)
				var over := button.has_point(mouse)
				draw_style_box(UiStyle.box(Color(0.36, 0.27, 0.13, 0.95) if chosen else (Color(0.2, 0.16, 0.11, 0.95) if over else Color(0.06, 0.05, 0.045, 0.9)),
						UiStyle.GOLD if chosen or over else UiStyle.GOLD_DIM, 5, 1), button)
				_text(Vector2(button.get_center().x, button.position.y + 19), Lang.t(CHOICE_TEXTS[option] + CHOICES[option][i]),
						Color("fff0c8") if chosen else TEXT, 15, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_text(place.position + Vector2(16, 27), text, TEXT, 17)
			if Settings.WINDOW_MODES[Settings.window_mode] == "borderless":
				var native := Lang.t("options.native")
				_text(Vector2(place.end.x - 16 - UiStyle.text_width(native, 16), place.position.y + 27), native, HINT, 16)
	if window != "options":
		return
	var y := _menu_row("options", "quit").end.y + 25
	if not Net.online:
		_text(Vector2(area.get_center().x, y), Lang.t("pause.paused"), HINT, 16, HORIZONTAL_ALIGNMENT_CENTER)
	elif Net.is_host():
		_text(Vector2(area.get_center().x, y), Lang.t("pause.host_warning"), Color("d08a60"), 16, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_slider(window: String, option: String, place: Rect2) -> void:
	var active := _slider_active(option)
	var left := 16.0
	if option == "fps_limit":
		var box := _check_rect(window, option)
		draw_style_box(UiStyle.box(Color(0.05, 0.045, 0.04, 0.95), UiStyle.GOLD, 4, 1), box)
		if Settings.fps_limited:
			draw_style_box(UiStyle.box(UiStyle.GOLD, Color(0, 0, 0, 0), 2, 0), box.grow(-4))
		left = 42.0
	_text(place.position + Vector2(left, 22), Lang.t("options." + option), TEXT, 17)
	var value := _slider_text(option)
	# The frame limit has its typed value at the right end.
	var value_end := place.end.x - (114.0 if option == "fps_limit" else 16.0)
	_text(Vector2(value_end - UiStyle.text_width(value, 17), place.position.y + 22), value, UiStyle.GOLD, 17)
	var track := _slider_rect(window, option)
	var limits: Array = SLIDERS[option]
	var part := clampf((_slider_value(option) - limits[0]) / (limits[1] - limits[0]), 0.0, 1.0)
	var fill := UiStyle.GOLD if active else Color(UiStyle.GOLD_DIM, 0.6)
	draw_style_box(UiStyle.box(Color(0.03, 0.025, 0.02, 0.95), Color(UiStyle.GOLD_DIM, 0.8), 4, 1), track)
	if part > 0.0:
		draw_style_box(UiStyle.box(Color(fill, 0.55), Color(0, 0, 0, 0), 4, 0), Rect2(track.position, Vector2(track.size.x * part, track.size.y)))
	var knob := Vector2(track.position.x + track.size.x * part, track.get_center().y)
	draw_circle(knob, 8.0, Color(0, 0, 0, 0.6), true, -1.0, true)
	draw_circle(knob, 6.5, Color("f0dca8") if active else Color("6f665a"), true, -1.0, true)


func _draw_dev(mouse: Vector2) -> void:
	var area := _dev_area()
	_panel(area, Lang.t("dev.title"))
	for group: String in DevTools.GROUPS:
		_dev_title(Lang.t("dev.group_" + group), _dev_group_top(group))
	for i in DevTools.ACTIONS.size():
		var tool: String = DevTools.ACTIONS[i]
		var place := _dev_rect(i)
		var is_on: bool = tool in DevTools.FLAGS and world.combat.dev.get(tool, false)
		draw_style_box(UiStyle.box(Color(0.12, 0.26, 0.12, 0.95) if is_on else Color(0.1, 0.085, 0.075, 0.95),
				UiStyle.GOLD if place.has_point(mouse) else UiStyle.GOLD_DIM, 6, 1), place)
		_dev_icon(tool, Vector2(place.position.x + 15, place.get_center().y))
		_text(Vector2(place.position.x + 30, place.position.y + 19), Lang.t("dev." + tool), Color("9fe39a") if is_on else TEXT, 13)
	var keys := DevTools.TUNING.keys()
	_dev_title(Lang.t("dev.group_tuning"), _dev_slider_row(0).position.y - DEV_GROUP_TITLE)
	for i in keys.size():
		var key: String = keys[i]
		var row := _dev_slider_row(i)
		_text(row.position + Vector2(4, 20), Lang.t("dev." + key), TEXT, 14)
		var value := _dev_value_text(key)
		_text(Vector2(row.end.x - 2 - UiStyle.text_width(value, 14), row.position.y + 20), value, UiStyle.GOLD, 14)
		var track := _dev_track(i)
		var part := DevTools.slider_part(key, DevTools.tuning[key])
		draw_style_box(UiStyle.box(Color(0.03, 0.025, 0.02, 0.95), Color(UiStyle.GOLD_DIM, 0.8), 4, 1), track)
		if part > 0.0:
			draw_style_box(UiStyle.box(Color(UiStyle.GOLD, 0.55), Color(0, 0, 0, 0), 4, 0), Rect2(track.position, Vector2(track.size.x * part, track.size.y)))
		# Mark where ×1 is.
		var one: float = track.position.x + track.size.x * DevTools.slider_part(key, 1.0)
		draw_line(Vector2(one, track.position.y - 4), Vector2(one, track.end.y + 4), Color(UiStyle.GOLD_DIM, 0.9), 1.0)
		var knob := Vector2(track.position.x + track.size.x * part, track.get_center().y)
		draw_circle(knob, 7.0, Color(0, 0, 0, 0.6), true, -1.0, true)
		draw_circle(knob, 5.5, Color("f0dca8"), true, -1.0, true)
	var hint_y := _dev_slider_row(keys.size() - 1).end.y + 20
	_text(Vector2(area.get_center().x, hint_y), Lang.t("dev.tuning_hint"), HINT, 13, HORIZONTAL_ALIGNMENT_CENTER)


func _dev_title(text: String, top: float) -> void:
	var area := _dev_area()
	_text(Vector2(area.position.x + PAD + 2, top + 17), text, UiStyle.GOLD, 14)
	var start := area.position.x + PAD + 10 + UiStyle.text_width(text, 14)
	draw_line(Vector2(start, top + 12), Vector2(area.end.x - PAD, top + 12), Color(UiStyle.GOLD_DIM, 0.5), 1.0)


## Small drawn sign of what a testing tool does.
func _dev_icon(tool: String, c: Vector2) -> void:
	var gold := Color("e8c66a")
	var red := Color("e0574a")
	match tool:
		"god":
			var shield := PackedVector2Array([c + Vector2(-7, -8), c + Vector2(7, -8), c + Vector2(7, 0), c + Vector2(0, 9), c + Vector2(-7, 0)])
			draw_colored_polygon(shield, Color("6fa8ff"))
			draw_polyline(shield + PackedVector2Array([shield[0]]), Color.BLACK, 1.0, true)
		"resource":
			draw_circle(c + Vector2(0, 2), 6.0, Color("5fb0ff"), true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(0, -9), c + Vector2(5, 0)]), Color("5fb0ff"))
		"cooldown":
			draw_arc(c, 8.0, 0, TAU, 20, gold, 2.0, true)
			draw_line(c, c + Vector2(0, -6), gold, 2.0, true)
			draw_line(c, c + Vector2(4, 2), gold, 2.0, true)
		"level", "level10", "stronger":
			var color := red if tool == "stronger" else Color("8fe08a")
			for step in (2 if tool != "level" else 1):
				var y := 4.0 - step * 6.0 + (3.0 if tool == "level" else 0.0)
				draw_polyline(PackedVector2Array([c + Vector2(-7, y + 3), c + Vector2(0, y - 4), c + Vector2(7, y + 3)]), color, 2.5, true)
		"skill_points", "legendary":
			var points := PackedVector2Array()
			for k in 10:
				points.append(c + Vector2.UP.rotated(k * TAU / 10.0) * (9.0 if k % 2 == 0 else 4.0))
			draw_colored_polygon(points, Color("ffa040") if tool == "legendary" else gold)
		"stat_points":
			draw_rect(Rect2(c - Vector2(7, 2), Vector2(14, 4)), Color("8fe08a"))
			draw_rect(Rect2(c - Vector2(2, 7), Vector2(4, 14)), Color("8fe08a"))
		"restore":
			draw_arc(c, 7.0, -PI * 0.2, PI * 1.4, 16, gold, 2.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(4, -9), c + Vector2(10, -4), c + Vector2(3, -2)]), gold)
		"spawn":
			draw_circle(c + Vector2(0, -5), 3.5, red, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 9), c + Vector2(-4, 0), c + Vector2(4, 0), c + Vector2(6, 9)]), red)
		"kill":
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), red, 3.0, true)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), red, 3.0, true)
		"items":
			draw_rect(Rect2(c + Vector2(-7, -3), Vector2(14, 11)), Color("b08a5a"))
			draw_arc(c + Vector2(0, -3), 4.0, PI, TAU, 8, Color("b08a5a"), 2.0, true)
		"supplies":
			draw_circle(c + Vector2(0, 3), 6.0, red, true, -1.0, true)
			draw_rect(Rect2(c + Vector2(-2, -9), Vector2(4, 7)), Color("c8b89a"))
		"gold":
			draw_circle(c, 7.5, gold, true, -1.0, true)
			draw_arc(c, 4.5, 0, TAU, 14, Color("8a6a20"), 1.5, true)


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
	var rows: Array[Array] = [
		["life", "%d / %d" % [mini(ceili(player.life), roundi(sum.max_life)), roundi(sum.max_life)]],
		[player.stats.resource, "%d / %d" % [player.resource, roundi(sum.max_resource)]],
		["armor", "%d" % roundi(sum.armor)],
		["reduction", "%d%%" % roundi((1.0 - Items.damage_taken(sum.armor, world.combat.area_level(world.local_player().global_position))) * 100.0)],
		["primary", "%d-%d" % [primary[0], primary[1]]],
		["block", "%d%%" % roundi(Data.BLOCK_SHIELD * 100.0) if Items.has_shield(player.equipment) else "-"] if blocks else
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
	var icon := ItemIcons.icon_for(item)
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
	if not shop.is_empty():
		if Shop.goods(shop).has(item):
			cards[0].lines.append([Lang.t("shop.price", {"value": Shop.price(item)}), Color("e3c04f")])
		elif Save.inventory.bag.any(func(entry: Dictionary) -> bool: return entry.item.uid == item.uid):
			cards[0].lines.append([Lang.t("shop.sell", {"value": Shop.sell_price(item)}), Color("e3c04f")])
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


# --- Legendary items of the testing tools ------------------------------------------

## Left of the testing tools by default.
func _legends_rect() -> Rect2:
	var dev := _dev_area()
	return _placed("legends", LEGEND_SIZE, Vector2(dev.position.x - LEGEND_SIZE.x - 12, dev.position.y))


func _legend_filter_rect() -> Rect2:
	var area := _legends_rect()
	return Rect2(area.position.x + PAD, area.position.y + 54, area.size.x - PAD * 2, 32)


## Filter buttons: "all" first, then every kind that some legendary item has.
func _legend_kinds() -> Array[String]:
	var kinds: Array[String] = [""]
	for kind: String in DevTools.ITEM_TYPES:
		if not DevTools.legendary_list("", kind).is_empty():
			kinds.append(kind)
	return kinds


func _legend_kind_rect(index: int, count: int) -> Rect2:
	var area := _legends_rect()
	var width := (area.size.x - PAD * 2 - (count - 1) * 6) / count
	return Rect2(area.position.x + PAD + index * (width + 6), area.position.y + 94, width, 28)


func _legend_row(index: int) -> Rect2:
	var area := _legends_rect()
	return Rect2(area.position.x + PAD, area.position.y + 132 + index * LEGEND_ROW, area.size.x - PAD * 2, LEGEND_ROW - 3)


func _legend_arrow(next: bool) -> Rect2:
	var area := _legends_rect()
	var y := area.position.y + 136 + LEGEND_ROWS * LEGEND_ROW
	return Rect2(area.get_center().x + (40 if next else -72), y, 32, 28)


func _legend_shown() -> Array[String]:
	return DevTools.legendary_list(_legend_filter.text, _legend_type)


func _legend_pages() -> int:
	return maxi(1, ceili(_legend_shown().size() / float(LEGEND_ROWS)))


func _place_legend_filter() -> void:
	var place := _legend_filter_rect()
	_legend_filter.visible = legends_open and not _covered("legends", place)
	if not _legend_filter.visible:
		if _legend_filter.has_focus():
			_legend_filter.release_focus()
		return
	_legend_filter.position = place.position
	_legend_filter.size = place.size


func _click_legends(mouse: Vector2, button: MouseButton) -> void:
	_legend_page = clampi(_legend_page, 0, _legend_pages() - 1)
	if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_legend_page = clampi(_legend_page + (1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _legend_pages() - 1)
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	var kinds := _legend_kinds()
	for i in kinds.size():
		if _legend_kind_rect(i, kinds.size()).has_point(mouse):
			_legend_type = kinds[i]
			_legend_page = 0
			Sound.play("ui_click", -4.0)
			return
	for next: bool in [false, true]:
		if _legend_arrow(next).has_point(mouse):
			_legend_page = clampi(_legend_page + (1 if next else -1), 0, _legend_pages() - 1)
			Sound.play("ui_click", -4.0)
			return
	var shown := _legend_shown()
	for i in LEGEND_ROWS:
		var index := _legend_page * LEGEND_ROWS + i
		if index < shown.size() and _legend_row(i).has_point(mouse):
			pick_legendary(shown[index])
			return


## Drops one chosen legendary item next to the hero (host only).
func pick_legendary(unique: String) -> void:
	if not Net.is_host():
		show_message(Lang.t("dev.host_only"))
		return
	Sound.play("ui_click", -4.0)
	Net.send_request("dev", ["legendary", unique])
	show_message(Lang.t("dev.legend_dropped").format({"name": Lang.t("unique." + unique)}))


func _draw_legends(mouse: Vector2) -> void:
	var area := _legends_rect()
	_panel(area, Lang.t("dev.legend_title"))
	var kinds := _legend_kinds()
	for i in kinds.size():
		var place := _legend_kind_rect(i, kinds.size())
		var chosen := kinds[i] == _legend_type
		draw_style_box(UiStyle.box(Color(0.22, 0.17, 0.08, 0.95) if chosen else Color(0.1, 0.085, 0.075, 0.95),
				UiStyle.GOLD if chosen or place.has_point(mouse) else UiStyle.GOLD_DIM, 6, 1), place)
		var label := Lang.t("dev.type_all") if kinds[i].is_empty() else Lang.t("dev.type." + kinds[i])
		_text(Vector2(place.get_center().x, place.position.y + 19), label, UiStyle.GOLD if chosen else TEXT, 13, HORIZONTAL_ALIGNMENT_CENTER)
	var shown := _legend_shown()
	_legend_page = clampi(_legend_page, 0, _legend_pages() - 1)
	if shown.is_empty():
		_text(Vector2(area.get_center().x, _legend_row(1).position.y + 18), Lang.t("dev.legend_none"), HINT, 15, HORIZONTAL_ALIGNMENT_CENTER)
	var hero: String = Save.character.get("hero", "")
	for i in LEGEND_ROWS:
		var index := _legend_page * LEGEND_ROWS + i
		if index >= shown.size():
			break
		var unique := shown[index]
		var row := _legend_row(i)
		var hovered := row.has_point(mouse)
		draw_style_box(UiStyle.box(Color(1, 0.85, 0.5, 0.1) if hovered else Color(0, 0, 0, 0.3),
				UiStyle.GOLD if hovered else Color(UiStyle.GOLD_DIM, 0.5), 5, 1), row)
		var name := Lang.t("unique." + unique)
		_text(row.position + Vector2(10, 19), name, Color("e6a03c"), 15)
		var kind := " [%s]" % Lang.t("dev.type." + DevTools.item_type(Items.UNIQUES[unique].base))
		_text(row.position + Vector2(10 + UiStyle.text_width(name, 15), 19), kind, HINT, 14)
		# Items only the other hero can use are marked on the right.
		var owner: String = Items.BASES[Items.UNIQUES[unique].base].get("hero", "")
		if not owner.is_empty() and owner != hero:
			var who := Lang.t("hero." + owner)
			_text(Vector2(row.end.x - 10 - UiStyle.text_width(who, 13), row.position.y + 19), who, Color(HINT, 0.8), 13)
	for next: bool in [false, true]:
		var arrow := _legend_arrow(next)
		var usable := (_legend_page < _legend_pages() - 1) if next else _legend_page > 0
		draw_style_box(UiStyle.box(Color(0.1, 0.085, 0.075, 0.95), UiStyle.GOLD if usable and arrow.has_point(mouse) else UiStyle.GOLD_DIM, 6, 1), arrow)
		_text(Vector2(arrow.get_center().x, arrow.position.y + 20), "›" if next else "‹", TEXT if usable else Color(HINT, 0.5), 18, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(area.get_center().x, _legend_arrow(false).position.y + 20), "%d / %d" % [_legend_page + 1, _legend_pages()], TEXT, 14, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(area.get_center().x, area.end.y - 16), Lang.t("dev.legend_hint"), HINT, 13, HORIZONTAL_ALIGNMENT_CENTER)
