class_name Hud
extends CanvasLayer
## In-game overlay and the Esc menu. The game keeps running behind the menu.

var world: World

var _info: Label
var _life: ProgressBar
var _resource: ProgressBar
var _potion: ProgressBar
var _dodge: ProgressBar
var _downed: Label
var _pause: ColorRect
var _addresses := ""


func _ready() -> void:
	_addresses = _lan_addresses()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var overlay := HealthOverlay.new()
	overlay.world = world
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)
	_info = Label.new()
	_info.position = Vector2(20, 16)
	_outline(_info)
	root.add_child(_info)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_top = -20
	bottom.offset_bottom = -20
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var bars := HBoxContainer.new()
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	bars.add_theme_constant_override("separation", 14)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(bars)
	var local_hero: Dictionary = Data.HEROES[Net.players[Net.my_id()].hero]
	_life = _bar(bars, "hud.life", 260, Color("a3231c"))
	_potion = _bar(bars, "hud.potion", 90, Color("c46a3a"))
	_dodge = _bar(bars, "hud.dodge", 90, Color("8a8f98"))
	_resource = _bar(bars, "hud." + str(local_hero.resource), 260,
			Color("c8861e") if local_hero.resource == "fury" else Color("3f8f7a"))
	bottom.add_child(_centered_label("hud.controls"))

	_downed = _centered_label("hud.downed")
	_downed.add_theme_font_size_override("font_size", 34)
	_downed.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_downed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_downed.hide()
	root.add_child(_downed)

	_pause = ColorRect.new()
	_pause.color = Color(0, 0, 0, 0.6)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.hide()
	root.add_child(_pause)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	_button(column, "pause.resume", _toggle_pause)
	_button(column, "pause.leave", func() -> void: Net.leave())
	if Net.online and Net.is_host():
		column.add_child(_centered_label("pause.host_warning"))


func _process(_delta: float) -> void:
	var lines: PackedStringArray = []
	if Net.online:
		lines.append(Lang.t("hud.players", {"count": Net.players.size(), "max": Net.MAX_PLAYERS}))
		if Net.is_host():
			lines.append(Lang.t("hud.hosting", {"addresses": _addresses, "port": Settings.port}))
		else:
			lines.append(Lang.t("hud.ping", {"ms": Net.ping()}))
	lines.append(Lang.t("hud.enemies", {"count": world.combat.enemies.size()}))
	_info.text = "\n".join(lines)
	var player := world.local_player()
	if player:
		_life.value = player.life / float(player.stats.life)
		_resource.value = player.resource / float(player.stats.max_resource)
		_potion.value = 1.0 - player.potion_cooldown / Data.POTION_COOLDOWN
		_dodge.value = 1.0 - player.dodge_cooldown / Player.DODGE_COOLDOWN
		_downed.visible = player.downed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	_pause.visible = not _pause.visible
	var player := world.local_player()
	if player:
		player.input_enabled = not _pause.visible


func _lan_addresses() -> String:
	var result: PackedStringArray = []
	for address in IP.get_local_addresses():
		if "." in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return "127.0.0.1" if result.is_empty() else ", ".join(result)


func _bar(parent: Control, key: String, width: float, color: Color) -> ProgressBar:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	column.add_child(_centered_label(key))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 16)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.7)
	bar.add_theme_stylebox_override("background", back)
	column.add_child(bar)
	return bar


func _button(parent: Control, key: String, action: Callable) -> void:
	var button := Button.new()
	button.text = Lang.t(key)
	button.custom_minimum_size = Vector2(280, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)


func _centered_label(key: String) -> Label:
	var label := Label.new()
	label.text = Lang.t(key)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(label)
	return label


func _outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
