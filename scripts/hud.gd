class_name Hud
extends CanvasLayer
## In-game interface: action bar, windows, names on the ground and session info.

## Seconds in a new area before its name shows, and before the same name may
## show again.
const REGION_SETTLE := 0.4
const REGION_QUIET := 25.0
## Middle top of the area name, as parts of the screen: centred, near the top.
const REGION_SPOT := Vector2(0.5, 0.07)

var world: World
var windows: ItemWindows
var loot_labels: LootOverlay
var health: HealthOverlay
var bar: ActionBar
var minimap: Minimap
var big_map: Minimap
var chat: Chat
var quests: QuestPanel
var effects: EffectBar
var tracker: QuestTracker
var region_map: RegionMap

var _info: Label
var _fps: Label
var _death: DeathScreen
var _banner: VBoxContainer
var _banner_tween: Tween
## The name of an area, shown on entering it.
var _region: VBoxContainer
var _region_tween: Tween
var _area := ""
var _area_left := 0.0
## area -> time (s) it was last announced, so walking along a border is quiet.
var _announced := {}
## Darkness that clears after going through a portal.
var _fade: ColorRect
var _fade_tween: Tween
var _addresses := ""


func _ready() -> void:
	_addresses = _lan_addresses()
	# The interface must keep working while the solo game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.theme()
	add_child(root)
	var overlay := HealthOverlay.new()
	overlay.world = world
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)
	health = overlay
	loot_labels = LootOverlay.new()
	loot_labels.world = world
	loot_labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	loot_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(loot_labels)
	minimap = _map(false)
	root.add_child(minimap)
	big_map = _map(true)
	root.add_child(big_map)
	_info = _label(17)
	_info.position = Vector2(20, 14)
	root.add_child(_info)
	_fps = _label(17)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps.offset_right = -20
	_fps.offset_top = 14
	root.add_child(_fps)
	_death = DeathScreen.new()
	root.add_child(_death)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.material = ShaderMaterial.new()
	(_fade.material as ShaderMaterial).shader = preload("res://shaders/portal_fade.gdshader")
	_fade.hide()
	root.add_child(_fade)
	world.local_teleported.connect(_through_portal)
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 130
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(_label(64))
	_banner.add_child(_label(24))
	(_banner.get_child(0) as Label).add_theme_font_override("font", UiStyle.TITLE_FONT)
	(_banner.get_child(0) as Label).add_theme_color_override("font_color", Color("ffd977"))
	_banner.hide()
	root.add_child(_banner)
	# In the middle near the top edge, off the hero and the way ahead.
	_region = VBoxContainer.new()
	_region.anchor_left = REGION_SPOT.x
	_region.anchor_right = REGION_SPOT.x
	_region.anchor_top = REGION_SPOT.y
	_region.anchor_bottom = REGION_SPOT.y
	_region.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region.add_theme_constant_override("separation", 2)
	_region.add_child(_label(46))
	_region.add_child(_label(19))
	(_region.get_child(0) as Label).add_theme_font_override("font", UiStyle.TITLE_FONT)
	(_region.get_child(0) as Label).add_theme_color_override("font_color", Color("e9dcb8"))
	(_region.get_child(1) as Label).add_theme_color_override("font_color", Color("b9a27a"))
	for label: Label in _region.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		label.add_theme_constant_override("outline_size", 8)
	_region.hide()
	root.add_child(_region)
	Save.leveled_up.connect(_show_level)

	bar = ActionBar.new()
	bar.world = world
	root.add_child(bar)
	# The tracked quest lies under the windows.
	tracker = QuestTracker.new()
	tracker.minimap = minimap
	tracker.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(tracker)
	effects = EffectBar.new()
	effects.world = world
	effects.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(effects)
	windows = ItemWindows.new()
	windows.world = world
	root.add_child(windows)
	bar.windows = windows
	windows.bar = bar
	loot_labels.windows = windows
	overlay.windows = windows
	minimap.windows = windows
	big_map.windows = windows
	quests = QuestPanel.new()
	quests.world = world
	bar.quests = quests
	quests.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(quests)
	region_map = RegionMap.new()
	region_map.world = world
	region_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(region_map)
	loot_labels.region_map = region_map
	world.greeted.connect(func(person: Dictionary, page: String) -> void:
		if not windows.is_open() and not region_map.shown and not quests.log_open:
			Save.character.seen[person.kind + "/met"] = true
			Save.mark_dirty()
			windows.talk_to(person, page, Village.GREETING_REACH))
	world.notice.connect(windows.show_message)
	chat = Chat.new()
	chat.windows = windows
	chat.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Under the windows, so an open window covers the messages.
	root.add_child(chat)
	root.move_child(chat, windows.get_index())
	windows.chat = chat


## Red over an enemy, gold over what a click would use, bronze otherwise.
func _pick_cursor() -> void:
	var kind := "normal"
	if Settings.mouse_captured or windows.owns_mouse():
		kind = "normal"
	elif loot_labels.owns_mouse():
		kind = "talk"
	elif health.aimed():
		kind = "attack"
	UiCursor.show(kind)


func _process(delta: float) -> void:
	# The session may have ended earlier in this frame.
	if not Net.active:
		return
	world.elder_listened = windows.partner.get("kind", "") == "elder"
	_pick_cursor()
	_watch_area(delta)
	_fps.visible = Settings.show_fps
	if Settings.show_fps:
		_fps.text = "FPS: %d" % Engine.get_frames_per_second()
	var lines: PackedStringArray = []
	if Net.online:
		lines.append(Lang.t("hud.players", {"count": Net.players.size(), "max": Net.MAX_PLAYERS}))
		if Net.is_host():
			lines.append(Lang.t("hud.hosting", {"addresses": _addresses, "port": Settings.port}))
		else:
			lines.append(Lang.t("hud.ping", {"ms": Net.ping()}))
	var here: Player = world.local_player()
	if here:
		var spot := here.visual_position()
		var area := world.map.area_at(spot)
		lines.append(Lang.t("hud.camp") if World.in_camp(spot) else Lang.t("hud." + ("cellar" if area == "cellar" else "fields" if area == "fields" else "forest")))
	_info.text = "\n".join(lines)
	# Session info and frames per second stand in the corners of the 16:9 strip
	# on wide screens.
	var side := UiStyle.frame((_info.get_parent() as Control).size).position.x
	_info.position.x = side + 20.0
	_fps.offset_right = -side - 20.0
	get_tree().paused = not Net.online and windows.menu_open()
	var player := world.local_player()
	# The chat frees the mouse so its messages can be moved.
	_capture_mouse(Settings.third_person and player != null and not player.downed and not windows.is_open() and not chat.is_typing() 			and not quests.log_open and not region_map.shown \
			and not bar.is_picking() and Save.inventory != null and Save.inventory.held.is_empty())
	if player:
		_death.visible = player.downed
		# A click that began on a window or item name never attacks, even if that
		# window or name is gone before the button is released. An attack that is
		# already going on is not interrupted by names under the mouse.
		var pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if Settings.mouse_captured:
			player.mouse_blocked = false
		elif not pressed:
			player.mouse_blocked = windows.owns_mouse() or loot_labels.owns_mouse() or bar.owns_mouse() or minimap.owns_mouse() or chat.owns_mouse() 					or quests.owns_mouse() or tracker.owns_mouse() or effects.owns_mouse() or region_map.owns_mouse()
		player.input_enabled = not windows.is_typing() and not world.intro_playing


## Every moved window and interface element goes back to its default place.
func reset_layout() -> void:
	Settings.windows = {}
	Settings.save()
	for item: CanvasItem in find_children("*", "CanvasItem", true, false):
		item.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Exact matches: Shift+C must not also count as C.
	if event.is_action_pressed("pause"):
		if bar.close_picker():
			return
		if windows.go_back():
			return
		if region_map.shown or quests.log_open:
			region_map.shown = false
			quests.log_open = false
		elif windows.is_open():
			windows.close_all()
		else:
			windows.toggle_options()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_HOME 			and DevTools.unlocked and not windows.is_typing():
		windows.toggle_dev()
	elif event.is_action_pressed("view", false, true):
		world.camera.toggle_view(false)
	elif event.is_action_pressed("view_center", false, true):
		world.camera.toggle_view(true)
	elif event.is_action_pressed("reset_camera", false, true):
		world.camera.reset()
	elif event.is_action_pressed("reset_layout", false, true):
		reset_layout()
	elif event.is_action_pressed("map", false, true):
		Settings.map_shown = not Settings.map_shown
	elif event.is_action_pressed("region_map", false, true):
		region_map.toggle()
	elif event.is_action_pressed("quests", false, true):
		quests.toggle_log()
	elif event.is_action_pressed("labels") and not Settings.labels_hold:
		Settings.labels_shown = not Settings.labels_shown
	elif event.is_action_pressed("inventory", false, true):
		windows.toggle_inventory()
	elif event.is_action_pressed("character", false, true):
		windows.toggle_sheet()
	elif event.is_action_pressed("skills", false, true):
		windows.toggle_skills()
	elif event.is_action_pressed("interact") and not world.local_player().downed:
		loot_labels.interact()


## In the view from behind the mouse turns the camera unless a window needs it.
func _capture_mouse(capture: bool) -> void:
	if capture == Settings.mouse_captured:
		return
	Settings.mouse_captured = capture
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	_capture_mouse(false)
	Settings.map_shown = false


func _through_portal() -> void:
	var material := _fade.material as ShaderMaterial
	if _fade_tween:
		_fade_tween.kill()
	_fade.show()
	_fade_tween = create_tween()
	_fade_tween.tween_method(func(value: float) -> void: material.set_shader_parameter("amount", value), 1.0, 0.0, 0.8) 			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_tween.tween_callback(_fade.hide)


func _show_level(level: int) -> void:
	(_banner.get_child(0) as Label).text = Lang.t("level_up", {"level": level})
	(_banner.get_child(1) as Label).text = Lang.t("level_up_points", {"stats": Progress.STAT_POINTS})
	_banner.modulate.a = 0.0
	_banner.show()
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(3.0)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)
	_banner_tween.tween_callback(_banner.hide)


## Announces the area the local hero walks into once they have stayed in it for
## a moment. The first area of a session is not announced.
func _watch_area(delta: float) -> void:
	var me := world.local_player()
	if me == null or world.intro_playing:
		return
	var area := world.map.area_at(me.global_position) if world.map.area_at(me.global_position) == "cellar" else "village" if World.in_camp(me.global_position) else world.map.area_at(me.global_position)
	if _area.is_empty():
		_area = area
		_announced[area] = Time.get_ticks_msec() / 1000.0
		return
	if area == _area:
		_area_left = REGION_SETTLE
		return
	_area_left -= delta
	if _area_left > 0.0:
		return
	_area = area
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_announced.get(area, -INF)) > REGION_QUIET:
		_announced[area] = now
		show_region(area)


func show_region(area: String) -> void:
	(_region.get_child(0) as Label).text = Lang.t("region." + area)
	var levels := {
		"forest": [1, ForestMap.MAX_LEVEL],
		"fields": [ForestMap.FIELD_LEVEL, ForestMap.FIELD_MAX_LEVEL],
		"cellar": [ForestMap.FIELD_LEVEL, ForestMap.FIELD_MAX_LEVEL],
	}
	(_region.get_child(1) as Label).text = Lang.t("region.levels", {"from": levels[area][0], "to": levels[area][1]}) \
			if levels.has(area) else Lang.t("region.safe")
	_region.modulate.a = 0.0
	_region.show()
	if _region_tween:
		_region_tween.kill()
	_region_tween = create_tween()
	_region_tween.tween_property(_region, "modulate:a", 1.0, 0.7)
	_region_tween.tween_interval(2.6)
	_region_tween.tween_property(_region, "modulate:a", 0.0, 1.3)
	_region_tween.tween_callback(_region.hide)


## Text of the area name on screen, or "" when none is shown (for tests).
func region_shown() -> String:
	return (_region.get_child(0) as Label).text if _region.visible else ""


func _map(large: bool) -> Minimap:
	var map := Minimap.new()
	map.world = world
	map.large = large
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return map


func _lan_addresses() -> String:
	var result: PackedStringArray = []
	for address in IP.get_local_addresses():
		if "." in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return "127.0.0.1" if result.is_empty() else ", ".join(result)


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if font_size > 20 else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	return label
