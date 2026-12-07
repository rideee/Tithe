class_name IntroScreen
extends CanvasLayer
## The story before the game: painted boards with a line of text each, slowly
## drifting. A click or Space shows the next board, Esc skips the rest.
## Shown on the first entry of a new character and from the main menu.

signal finished

const BOARDS := 5
const FADE := 1.2
## Seconds on a board: a base plus time to read the text.
const BASE_TIME := 3.0
const READ_TIME := 0.065
const MIN_TIME := 7.0
## How much the picture grows over one board.
const ZOOM := 0.07

var _pictures: Array[TextureRect] = []
## The boards keep 16:9 at most: black bars fill the rest of the screen.
var _frame: Control
var _shade: ColorRect
var _text: Label
var _hint: Label
var _board := -1
var _time := 0.0
var _length := 0.0
var _ending := false
## Each board drifts its own way: x, y in -1..1.
var _drift := [Vector2(0.6, -0.3), Vector2(-0.5, 0.2), Vector2(0.4, 0.4), Vector2(0.0, -0.6), Vector2(-0.4, -0.2)]


func _ready() -> void:
	layer = 50
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(black)
	_frame = Control.new()
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame)
	_fit_frame()
	for i in 2:
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.modulate.a = 0.0
		_frame.add_child(picture)
		_pictures.append(picture)
	# Darker at the bottom, so the text reads on any picture.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0, 0, 0, 0.85))
	var fall := GradientTexture2D.new()
	fall.gradient = gradient
	fall.fill_from = Vector2(0, 0)
	fall.fill_to = Vector2(0, 1)
	var bottom := TextureRect.new()
	bottom.texture = fall
	bottom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom.stretch_mode = TextureRect.STRETCH_SCALE
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 0.62
	bottom.anchor_bottom = 1.0
	_frame.add_child(bottom)
	_text = Label.new()
	_text.add_theme_font_override("font", UiStyle.TEXT_FONT)
	_text.add_theme_font_size_override("font_size", 28)
	_text.add_theme_color_override("font_color", UiStyle.TEXT)
	_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_text.add_theme_constant_override("shadow_offset_x", 2)
	_text.add_theme_constant_override("shadow_offset_y", 2)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.anchor_left = 0.18
	_text.anchor_right = 0.82
	_text.anchor_top = 0.76
	_text.anchor_bottom = 0.95
	_frame.add_child(_text)
	_hint = Label.new()
	_hint.add_theme_font_override("font", UiStyle.TEXT_FONT)
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.anchor_left = 0.5
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_top = -36
	_hint.offset_right = -24
	_hint.text = Lang.t("intro.hint")
	_frame.add_child(_hint)
	_shade = ColorRect.new()
	_shade.color = Color.BLACK
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_shade)
	_next()


func _next() -> void:
	if _board + 1 >= BOARDS:
		_end()
		return
	_board += 1
	_time = 0.0
	var text := Lang.t("intro.%d" % (_board + 1))
	_length = maxf(MIN_TIME, BASE_TIME + text.length() * READ_TIME)
	# Read aloud in Polish: the board stays until the voice is done.
	var spoken := Sound.say("intro.%d" % (_board + 1))
	if spoken > 0.0:
		_length = maxf(_length, spoken + 1.5)
	var picture := _pictures[_board % 2]
	picture.texture = load("res://assets/intro/intro_%d.jpg" % (_board + 1))
	picture.modulate.a = 0.0
	# Above the last board, which stays under it until the fade ends.
	picture.get_parent().move_child(picture, 1)
	_text.text = text


func _end() -> void:
	if _ending:
		return
	_ending = true
	_time = 0.0
	Sound.stop_voice()


func _process(delta: float) -> void:
	_time += delta
	if _ending:
		_shade.color.a = minf(1.0, _time / FADE)
		_text.modulate.a = 1.0 - _shade.color.a
		if _time >= FADE:
			finished.emit()
			queue_free()
		return
	_fit_frame()
	var screen := _frame.size
	var current := _pictures[_board % 2]
	var last := _pictures[(_board + 1) % 2]
	var fade := minf(1.0, _time / FADE)
	current.modulate.a = fade
	if _board == 0:
		_shade.color.a = 1.0 - fade
		last.modulate.a = 0.0
	elif fade >= 1.0:
		last.modulate.a = 0.0
	_place(current, screen, _time / _length, _drift[_board])
	_text.modulate.a = clampf((_time - 0.5) / 0.8, 0.0, 1.0)
	if _time >= _length:
		_next()


## The largest 16:9 area in the middle of the screen.
func _fit_frame() -> void:
	var screen := get_viewport().get_visible_rect().size
	var width := minf(screen.x, screen.y * 16.0 / 9.0)
	_frame.size = Vector2(width, width * 9.0 / 16.0)
	_frame.position = (screen - _frame.size) / 2.0


func _enter_tree() -> void:
	Sound.hush_ambience(true)


func _exit_tree() -> void:
	Sound.hush_ambience(false)


## Grows the picture a little and drifts it, so the still board feels alive.
func _place(picture: TextureRect, screen: Vector2, progress: float, drift: Vector2) -> void:
	var grow := 1.0 + ZOOM * smoothstep(0.0, 1.0, minf(progress, 1.2))
	picture.size = screen * grow
	var room := picture.size - screen
	picture.position = -room / 2.0 + room / 2.0 * drift * (progress * 2.0 - 1.0)


func _input(event: InputEvent) -> void:
	if _ending:
		return
	if event.is_action_pressed("ui_cancel"):
		_end()
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or event.is_action_pressed("ui_accept"):
		# Not on the click that started it, and not mid-fade.
		if _time > 0.6:
			_next()
	else:
		return
	get_viewport().set_input_as_handled()
