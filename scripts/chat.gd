class_name Chat
extends Control
## Chat for everyone in the session. Enter opens the line, Enter again sends it.
## Messages go through the host, which adds the author's name. Typing the testing
## tools' word (`/` + DevTools.CODE) unlocks them locally and is never sent.

const MAX_LENGTH := 200
const KEPT := 8
## Seconds a message stays on screen, then it fades out.
const SHOWN := 12.0
const FADE := 2.0
const FONT_SIZE := 16
const WIDTH := 460.0
## Default distance of the newest line from the bottom of the screen, above the left globe.
const BOTTOM := 250.0
## The messages can be dragged (no frame); the place is kept in Settings.windows.chat.
const PLACE_KEY := "chat"

var windows: ItemWindows

var _line: LineEdit
## Area of the shown messages, where the chat can be grabbed.
var _area := Rect2()
var _dragging := false
var _grab := Vector2.ZERO
## { "name": String, "text": String, "age": float, "own": bool }
var _messages: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = LineEdit.new()
	_line.max_length = MAX_LENGTH
	_line.placeholder_text = Lang.t("chat.placeholder")
	_line.text_submitted.connect(_send)
	_line.focus_exited.connect(_close)
	_line.hide()
	add_child(_line)
	Net.event_received.connect(_on_event)
	Net.request_received.connect(_on_request)


func is_typing() -> bool:
	return _line.has_focus()


func owns_mouse() -> bool:
	return not Settings.mouse_captured and (_dragging or _area.has_point(get_local_mouse_position()))


## Left end of the newest line.
func _anchor() -> Vector2:
	var spot: Vector2 = Settings.windows.get(PLACE_KEY, Vector2(UiStyle.frame(size).position.x + 20, size.y - BOTTOM))
	var top := UiStyle.TEXT_FONT.get_height(FONT_SIZE) * 3.0
	return spot.clamp(Vector2(0, top), (size - Vector2(WIDTH + 10, 50)).max(Vector2(0, top)))


func open() -> void:
	_line.text = ""
	_line.show()
	_line.grab_focus()


func _close() -> void:
	_line.hide()
	if _line.has_focus():
		_line.release_focus()


func _input(event: InputEvent) -> void:
	# Esc only closes the line, it does not open the menu as well.
	var key := event as InputEventKey
	if key and key.pressed and key.physical_keycode == KEY_ESCAPE and _line.has_focus():
		_close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and not Settings.mouse_captured and _area.has_point(button.position):
			_dragging = true
			_grab = button.position - _anchor()
			get_viewport().set_input_as_handled()
		elif not button.pressed and _dragging:
			_dragging = false
			Settings.save()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and _dragging:
		Settings.windows[PLACE_KEY] = event.position - _grab
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode not in [KEY_ENTER, KEY_KP_ENTER]:
		return
	if not Net.active or windows.is_typing():
		return
	open()
	get_viewport().set_input_as_handled()


func _send(text: String) -> void:
	_close()
	text = text.strip_edges()
	if text.is_empty():
		return
	if text.to_lower() == "/" + DevTools.CODE:
		DevTools.unlocked = true
		add_message("", Lang.t("chat.dev_unlocked"))
		return
	Net.send_request("chat", [text])


## Host: passes the message on to everyone with the author's name.
func _on_request(id: int, request: String, args: Array) -> void:
	if request != "chat" or args.size() != 1 or not args[0] is String or not Net.players.has(id):
		return
	var text := Net.clean_name(args[0]).left(MAX_LENGTH)
	if not text.is_empty():
		Net.send_event("chat", [Net.players[id].name, text])


func _on_event(event: String, args: Array) -> void:
	if event == "chat" and args.size() == 2 and args[0] is String and args[1] is String:
		add_message(args[0], args[1])


func add_message(author: String, text: String) -> void:
	_messages.append({"name": author, "text": text, "age": 0.0})
	if _messages.size() > KEPT:
		_messages.pop_front()


func _process(delta: float) -> void:
	for message in _messages:
		message.age += delta
	_line.position = _anchor() + Vector2(-2, 6)
	_line.size = Vector2(WIDTH, 34)
	queue_redraw()


func _draw() -> void:
	var typing := _line.has_focus()
	var anchor := _anchor()
	var y := anchor.y
	var font := UiStyle.TEXT_FONT
	var spacing := font.get_height(FONT_SIZE)
	# While typing, the empty room above the line can be grabbed too.
	var highest := anchor.y - KEPT * spacing if typing else INF
	for i in range(_messages.size() - 1, -1, -1):
		var message: Dictionary = _messages[i]
		var alpha := 1.0 if typing else clampf((SHOWN + FADE - message.age) / FADE, 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var name: String = message.name
		var line: String = (name + ": " if not name.is_empty() else "") + message.text
		var height := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, FONT_SIZE).y
		var lines := maxi(roundi(height / spacing), 1)
		var top := Vector2(anchor.x + 2, y - (lines - 1) * spacing)
		highest = minf(highest, top.y - spacing)
		var color := UiStyle.TEXT if not name.is_empty() else Color("9fd0ff")
		draw_multiline_string_outline(font, top, line, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, FONT_SIZE, -1, 4, Color(0, 0, 0, 0.8 * alpha))
		draw_multiline_string(font, top, line, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, FONT_SIZE, -1, Color(color, alpha))
		if not name.is_empty():
			# The author in gold over the start of the first line.
			draw_string(font, top, name + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(UiStyle.GOLD, alpha))
		y -= lines * spacing + 3.0
	_area = Rect2(anchor.x - 4, highest, WIDTH + 8, anchor.y + 6 - highest) if is_finite(highest) else Rect2()
