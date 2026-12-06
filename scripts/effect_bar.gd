class_name EffectBar
extends Control
## Icons of the effects on the hero (the aura of the monk's ring, the war cry),
## in a row under the life globe's corner by default. Hovering an icon tells
## what it does; the row can be dragged like the chat and the quest tracker,
## its place is kept in Settings.windows.effects.

const ICON := 42.0
const GAP := 8.0
const PLACE_KEY := "effects"

var world: World

var _dragging := false
var _grab := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if Net.active:
		queue_redraw()


## Ids of the effects now on the local hero.
func effects() -> Array[String]:
	var result: Array[String] = []
	var me := world.local_player() if world else null
	if me == null:
		return result
	if me.totals.powers.has("monks_ring"):
		result.append("aura")
	if me.buff_left > 0.0:
		result.append("war_cry")
	return result


func corner() -> Vector2:
	var spot: Vector2 = Settings.windows.get(PLACE_KEY, Vector2(UiStyle.frame(size).position.x + 18, 90))
	return spot.clamp(Vector2.ZERO, (size - Vector2(ICON, ICON)).max(Vector2.ZERO))


func icon_rect(index: int) -> Rect2:
	return Rect2(corner() + Vector2(index * (ICON + GAP), 0), Vector2(ICON, ICON))


func _area() -> Rect2:
	var count := effects().size()
	if count == 0:
		return Rect2()
	return icon_rect(0).merge(icon_rect(count - 1))


func owns_mouse() -> bool:
	return not Settings.mouse_captured and (_dragging or _area().has_point(get_local_mouse_position()))


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and not Settings.mouse_captured and _area().has_point(button.position):
			_dragging = true
			_grab = button.position - corner()
			get_viewport().set_input_as_handled()
		elif not button.pressed and _dragging:
			_dragging = false
			Settings.save()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and _dragging:
		Settings.windows[PLACE_KEY] = event.position - _grab
		get_viewport().set_input_as_handled()


## Name and what the effect does, for the hint.
func describe(effect: String) -> Array[String]:
	var me := world.local_player()
	match effect:
		"aura":
			return [Lang.t("aura.light"), Lang.t("power_text.monks_ring")]
		"war_cry":
			var text := Lang.t("skill_text.war_cry")
			if me.buff_power > 0.0:
				text += "\n" + Lang.t("skill.buff", {"power": roundi(me.buff_power), "time": ceili(me.buff_left)})
			else:
				text += "\n" + Lang.t("effect.left", {"time": ceili(me.buff_left)})
			return [Lang.t("skill.war_cry"), text]
	return [effect, ""]


func _draw() -> void:
	if not Net.active or Save.inventory == null:
		return
	var list := effects()
	if list.is_empty():
		return
	var mouse := get_local_mouse_position()
	if _dragging or (_area().has_point(mouse) and not Settings.mouse_captured):
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.3), UiStyle.GOLD_DIM, 6, 1), _area().grow(5))
	var me := world.local_player()
	for i in list.size():
		var area := icon_rect(i)
		match list[i]:
			"aura": _draw_sun(area)
			"war_cry":
				UiStyle.draw_slot(self, area, UiStyle.GOLD, Color(0, 0, 0, 0.65))
				SkillIcons.draw(self, "war_cry", area.grow(-4), SkillIcons.color("war_cry"))
				UiStyle.draw_text(self, area.end - Vector2(7, 3), str(ceili(me.buff_left)), Color.WHITE, 15, true)
	if _dragging or Settings.mouse_captured:
		return
	for i in list.size():
		if icon_rect(i).has_point(mouse):
			_draw_hint(icon_rect(i), describe(list[i]))


## A small sun while the ring of the monk heals everyone around.
func _draw_sun(area: Rect2) -> void:
	var center := area.get_center()
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 400.0)
	draw_circle(center, 21, Color(0, 0, 0, 0.6))
	draw_circle(center, 18, Color(0.95, 0.75, 0.35, 0.25 * pulse))
	for i in 10:
		var direction := Vector2.RIGHT.rotated(i * TAU / 10.0)
		draw_line(center + direction * 8.0, center + direction * 15.0 * pulse, Color(1.0, 0.86, 0.5), 2.0, true)
	draw_circle(center, 6.5, Color(1.0, 0.93, 0.7))
	draw_arc(center, 20, 0, TAU, 28, UiStyle.GOLD, 1.5, true)


func _draw_hint(over: Rect2, lines: Array[String]) -> void:
	var width := 320.0
	var body := UiStyle.TEXT_FONT.get_multiline_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, width - 24, 16).y
	var area := Rect2(over.position + Vector2(0, over.size.y + 8), Vector2(width, 44 + body))
	area.position = area.position.clamp(Vector2(4, 4), (size - area.size - Vector2(4, 4)).max(Vector2(4, 4)))
	draw_style_box(UiStyle.box(Color(0.03, 0.028, 0.025, 0.96), UiStyle.GOLD_DIM, 6, 1), area)
	UiStyle.draw_text(self, area.position + Vector2(12, 24), lines[0], Color("f0d890"), 18)
	draw_multiline_string(UiStyle.TEXT_FONT, area.position + Vector2(12, 46), lines[1], HORIZONTAL_ALIGNMENT_LEFT, width - 24, 16, -1, UiStyle.TEXT)
