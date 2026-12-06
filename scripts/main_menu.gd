class_name MainMenu
extends Control
## Title screen: solo, host, join, name and language.

var _character_option: OptionButton
var _delete: Button
var _confirm: ConfirmationDialog
## Only shown while creating a new character.
var _new_fields: VBoxContainer
var _name_edit: LineEdit
var _address_edit: LineEdit
var _port_edit: SpinBox
var _hero_option: OptionButton
var _gore: CheckBox
var _status: Label
var _form: VBoxContainer
var _cancel: Button
var _status_key := ""
var _status_args := {}
## Control -> language key, refreshed when the language changes.
var _texts: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	var background := ColorRect.new()
	background.color = Color("0d0c0e")
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 420
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	var title := Label.new()
	title.text = "TITHE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiStyle.TITLE_FONT)
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color("b3372c"))
	column.add_child(title)
	_label(column, "menu.subtitle").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 10)
	column.add_child(_form)
	_label(_form, "menu.character")
	var row := HBoxContainer.new()
	_form.add_child(row)
	_character_option = OptionButton.new()
	_character_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_character_option.item_selected.connect(func(_index: int) -> void: _refresh())
	row.add_child(_character_option)
	_delete = _button(row, "menu.delete", _ask_delete)
	_confirm = ConfirmationDialog.new()
	_confirm.confirmed.connect(_delete_chosen)
	add_child(_confirm)
	_new_fields = VBoxContainer.new()
	_new_fields.add_theme_constant_override("separation", 10)
	_form.add_child(_new_fields)
	_label(_new_fields, "menu.name")
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_new_fields.add_child(_name_edit)
	_label(_new_fields, "menu.hero")
	_hero_option = OptionButton.new()
	for hero: String in Data.HEROES:
		_hero_option.add_item(hero)
		_hero_option.set_item_metadata(_hero_option.item_count - 1, hero)
		if hero == Settings.hero:
			_hero_option.select(_hero_option.item_count - 1)
	_new_fields.add_child(_hero_option)
	_list_characters()
	_label(_form, "menu.port")
	_port_edit = SpinBox.new()
	_port_edit.min_value = 1024
	_port_edit.max_value = 65535
	_port_edit.value = Settings.port
	_form.add_child(_port_edit)
	_button(_form, "menu.solo", _on_solo)
	_button(_form, "menu.host", _on_host)
	_form.add_child(HSeparator.new())
	_label(_form, "menu.address")
	_address_edit = LineEdit.new()
	_address_edit.text = Settings.address
	_form.add_child(_address_edit)
	_button(_form, "menu.join", _on_join)
	_form.add_child(HSeparator.new())
	_label(_form, "menu.language")
	var languages := OptionButton.new()
	for code: String in Lang.codes():
		languages.add_item(Lang.display_name(code))
		languages.set_item_metadata(languages.item_count - 1, code)
		if code == Lang.current:
			languages.select(languages.item_count - 1)
	languages.item_selected.connect(func(index: int) -> void:
		Lang.select(languages.get_item_metadata(index)))
	_form.add_child(languages)
	_gore = CheckBox.new()
	_gore.button_pressed = Settings.gore
	_gore.toggled.connect(func(on: bool) -> void:
		Settings.gore = on
		Settings.save())
	_texts[_gore] = "menu.gore"
	_form.add_child(_gore)
	_button(_form, "menu.intro", func() -> void: add_child(IntroScreen.new()))
	_button(_form, "menu.quit", func() -> void: get_tree().quit())

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("e0a060"))
	column.add_child(_status)
	_cancel = _button(column, "menu.cancel", func() -> void: Net.leave())
	_cancel.hide()
	Lang.changed.connect(_refresh)
	_refresh()


func _ask_delete() -> void:
	var chosen: Dictionary = _character_option.get_selected_metadata()
	if chosen.is_empty():
		return
	_confirm.title = Lang.t("menu.delete_title")
	_confirm.dialog_text = Lang.t("menu.delete_question", {"name": chosen.name})
	_confirm.ok_button_text = Lang.t("menu.delete")
	_confirm.cancel_button_text = Lang.t("menu.cancel")
	_confirm.popup_centered()


func _delete_chosen() -> void:
	var chosen: Dictionary = _character_option.get_selected_metadata()
	if chosen.is_empty():
		return
	if Save.delete_character(chosen.id):
		_set_status("menu.deleted", {"name": chosen.name})
	else:
		_set_status("menu.delete_failed")
	_list_characters()
	_refresh()


## Returns to the form and shows why the last session ended, if there is a reason.
func show_result(reason_key: String) -> void:
	_form.show()
	_cancel.hide()
	_list_characters()
	_set_status(reason_key)


## Saved characters, followed by the entry for creating a new one.
func _list_characters() -> void:
	_character_option.clear()
	for saved in Save.list_characters():
		var index := _character_option.item_count
		_character_option.add_item(saved.name)
		_character_option.set_item_metadata(index, saved)
		_character_option.set_item_disabled(index, saved.in_use)
		if saved.id == Settings.character and not saved.in_use:
			_character_option.select(index)
	_character_option.add_item("+")
	_character_option.set_item_metadata(_character_option.item_count - 1, {})
	var chosen := _character_option.selected
	if chosen < 0 or _character_option.is_item_disabled(chosen):
		_character_option.select(_character_option.item_count - 1)


func _on_solo() -> void:
	if _store():
		Net.start_solo()


func _on_host() -> void:
	if not _store():
		return
	if Net.host(Settings.port) != OK:
		Save.close()
		_set_status("error.host", {"port": Settings.port})


func _on_join() -> void:
	if not _address_edit.text.strip_edges().is_valid_ip_address():
		_set_status("error.address")
		return
	if not _store():
		return
	if Net.join(Settings.address, Settings.port) != OK:
		Save.close()
		_set_status("error.connect")
		return
	_form.hide()
	_cancel.show()
	_set_status("menu.connecting", {"address": Settings.address})


## Saves the form and opens the chosen character. False when it is in use.
func _store() -> bool:
	_port_edit.apply()
	var chosen: Dictionary = _character_option.get_selected_metadata()
	if chosen.is_empty():
		var new_name := Net.clean_name(_name_edit.text)
		if new_name.is_empty():
			new_name = Lang.t("menu.default_name")
		Settings.character = Save.create_character(new_name, _hero_option.get_selected_metadata())
	else:
		Settings.character = chosen.id
	if not Save.open(Settings.character):
		_list_characters()
		_set_status("error.character")
		return false
	Settings.player_name = Save.character.name
	Settings.hero = Save.character.hero
	Settings.address = _address_edit.text.strip_edges()
	Settings.port = int(_port_edit.value)
	Settings.save()
	return true


func _set_status(key: String, args := {}) -> void:
	_status_key = key
	_status_args = args
	_refresh()


func _refresh() -> void:
	for control: Control in _texts:
		control.set("text", Lang.t(_texts[control]))
	for i in _hero_option.item_count:
		_hero_option.set_item_text(i, Lang.t("hero." + str(_hero_option.get_item_metadata(i))))
	for i in _character_option.item_count:
		var saved: Dictionary = _character_option.get_item_metadata(i)
		if saved.is_empty():
			_character_option.set_item_text(i, Lang.t("menu.new_character"))
		else:
			_character_option.set_item_text(i, "%s (%s)%s" % [saved.name, Lang.t("hero." + saved.hero),
					Lang.t("menu.in_use") if saved.in_use else ""])
	_new_fields.visible = _character_option.get_selected_metadata() == {}
	_delete.disabled = _character_option.get_selected_metadata() == {} or _character_option.get_selected_metadata().in_use
	_name_edit.placeholder_text = Lang.t("menu.default_name")
	_status.text = "" if _status_key.is_empty() else Lang.t(_status_key, _status_args)


func _label(parent: Control, key: String) -> Label:
	var label := Label.new()
	_texts[label] = key
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	_texts[button] = key
	parent.add_child(button)
	return button
