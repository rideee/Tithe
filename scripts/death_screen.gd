class_name DeathScreen
extends Control
## Shown while the local hero is dead: a skull, a title and a button.

var _button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button = Button.new()
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(320, 46)
	_button.pressed.connect(func() -> void: Net.send_request("respawn", []))
	add_child(_button)
	hide()


func _process(_delta: float) -> void:
	if visible:
		_button.text = "%s (%s)" % [Lang.t("death.respawn"), Settings.key_label("interact")]
		_button.position = Vector2(size.x / 2.0 - _button.size.x / 2.0, size.y * 0.56)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.0, 0.0, 0.5))
	var center := Vector2(size.x / 2.0, size.y * 0.3)
	_skull(center, 1.0)
	UiStyle.draw_text(self, Vector2(center.x, size.y * 0.5), Lang.t("death.title"), Color("c23a2c"), 64, true, UiStyle.TITLE_FONT)


func _skull(c: Vector2, s: float) -> void:
	var bone := Color("cfc4ad")
	var dark := Color(0.06, 0.02, 0.02)
	# Cranium, cheeks and jaw.
	draw_circle(c + Vector2(0, -12) * s, 56 * s, bone)
	draw_circle(c + Vector2(-34, 12) * s, 22 * s, bone)
	draw_circle(c + Vector2(34, 12) * s, 22 * s, bone)
	draw_style_box(UiStyle.box(bone, Color(0, 0, 0, 0), 10, 0), Rect2(c + Vector2(-29, 18) * s, Vector2(58, 48) * s))
	for side: float in [-1.0, 1.0]:
		var eye := PackedVector2Array()
		for i in 20:
			eye.append(c + (Vector2(side * 23, -2) + Vector2(cos(i * TAU / 20.0) * 16, sin(i * TAU / 20.0) * 18).rotated(side * 0.35)) * s)
		draw_colored_polygon(eye, dark)
		draw_circle(c + Vector2(side * 22, 0) * s, 2.5 * s, Color("c23a2c"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 14) * s, c + Vector2(8, 31) * s, c + Vector2(0, 28) * s, c + Vector2(-8, 31) * s]), dark)
	for i in 5:
		var x := (i - 2) * 11.0
		draw_line(c + Vector2(x, 45) * s, c + Vector2(x, 64) * s, dark, 2.5 * s, true)
	draw_line(c + Vector2(-25, 44) * s, c + Vector2(25, 44) * s, dark, 2.0 * s, true)
	# Crack in the bone.
	draw_polyline(PackedVector2Array([c + Vector2(14, -66) * s, c + Vector2(8, -52) * s, c + Vector2(17, -42) * s, c + Vector2(11, -30) * s]), dark, 2.2 * s, true)
