class_name UiStyle
## Shared look of the whole interface: fonts, colours, panels, slots and controls.

const TITLE_FONT := preload("res://assets/fonts/title.tres")
const TEXT_FONT := preload("res://assets/fonts/text.tres")
const GOLD := Color("c9a968")
const GOLD_DIM := Color("6e5a3c")
const TEXT := Color("d8cfbc")
const TEXT_DIM := Color("988d7a")
const PANEL := Color(0.045, 0.04, 0.042, 0.9)

static var _boxes: Dictionary = {}


## Rounded box, created once for each combination.
## Area for the default places of the interface: the whole screen up to 16:9,
## on wider screens a 16:9 strip in the middle, so nothing sits far at the sides.
static func frame(screen: Vector2) -> Rect2:
	var width := minf(screen.x, screen.y * 16.0 / 9.0)
	return Rect2((screen.x - width) / 2.0, 0.0, width, screen.y)


static func box(fill: Color, border: Color, radius := 8, width := 1, shadow := 0) -> StyleBoxFlat:
	var key := [fill, border, radius, width, shadow]
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		style.corner_detail = 8
		style.shadow_size = shadow
		style.shadow_color = Color(0, 0, 0, 0.5)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		_boxes[key] = style
	return _boxes[key]


static var _clouds: NoiseTexture2D


## Smooth seamless noise shared by globes and portals.
static func clouds() -> NoiseTexture2D:
	if _clouds == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.012
		noise.fractal_octaves = 2
		_clouds = NoiseTexture2D.new()
		_clouds.width = 256
		_clouds.height = 256
		_clouds.seamless = true
		_clouds.seamless_blend_skirt = 0.3
		_clouds.generate_mipmaps = true
		_clouds.noise = noise
	return _clouds


## Window background with a double edge and an ornament under the title.
static func draw_panel(on: CanvasItem, area: Rect2, title := "") -> void:
	on.draw_style_box(box(PANEL, GOLD_DIM, 12, 2, 16), area)
	on.draw_style_box(box(Color(0, 0, 0, 0), Color(GOLD_DIM, 0.35), 8, 1), area.grow(-5))
	if title.is_empty():
		return
	var center := area.position.x + area.size.x / 2.0
	draw_text(on, Vector2(center, area.position.y + 30), title, Color("e6d3a3"), 23, true, TITLE_FONT)
	draw_ornament(on, Vector2(center, area.position.y + 41), area.size.x * 0.36)


## Thin line fading to both sides from a small diamond.
static func draw_ornament(on: CanvasItem, center: Vector2, reach: float) -> void:
	for side: float in [-1.0, 1.0]:
		on.draw_polyline_colors(
				PackedVector2Array([center + Vector2(side * 9, 0), center + Vector2(side * reach, 0)]),
				PackedColorArray([Color(GOLD, 0.8), Color(GOLD, 0.0)]), 1.5, true)
	on.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -4), center + Vector2(5, 0),
			center + Vector2(0, 4), center + Vector2(-5, 0)]), GOLD)


static func draw_slot(on: CanvasItem, area: Rect2, border := Color(GOLD_DIM, 0.55), fill := Color(0, 0, 0, 0.5)) -> void:
	on.draw_style_box(box(fill, border, 5, 1), area)


static func text_width(text: String, font_size: int, font: Font = TEXT_FONT) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## `pos` is the baseline; with `centered` it is the middle of the text.
static func draw_text(on: CanvasItem, pos: Vector2, text: String, color: Color, font_size: int,
		centered := false, font: Font = TEXT_FONT) -> void:
	if centered:
		pos.x -= text_width(text, font_size, font) / 2.0
	on.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.75))
	on.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Theme for ordinary controls: buttons, fields and lists.
static func theme() -> Theme:
	var result := Theme.new()
	result.default_font = TEXT_FONT
	result.default_font_size = 18
	for type: String in ["Button", "OptionButton"]:
		result.set_stylebox("normal", type, box(Color(0.1, 0.085, 0.075, 0.92), GOLD_DIM, 7, 1))
		result.set_stylebox("hover", type, box(Color(0.17, 0.135, 0.1, 0.95), GOLD, 7, 1))
		result.set_stylebox("pressed", type, box(Color(0.07, 0.055, 0.05, 1.0), GOLD, 7, 1))
		result.set_stylebox("disabled", type, box(Color(0.06, 0.06, 0.06, 0.7), Color(GOLD_DIM, 0.4), 7, 1))
		result.set_stylebox("focus", type, box(Color(0, 0, 0, 0), Color(GOLD, 0.5), 7, 1))
		result.set_color("font_color", type, TEXT)
		result.set_color("font_hover_color", type, Color("f3e2b5"))
	for state: String in ["normal", "focus"]:
		result.set_stylebox(state, "LineEdit", box(Color(0, 0, 0, 0.55), GOLD if state == "focus" else GOLD_DIM, 7, 1))
	result.set_color("font_color", "LineEdit", TEXT)
	result.set_color("font_color", "Label", TEXT)
	result.set_color("font_color", "CheckBox", TEXT)
	result.set_stylebox("panel", "PopupMenu", box(Color(0.06, 0.05, 0.05, 0.98), GOLD_DIM, 7, 1))
	return result
