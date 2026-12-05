class_name QuestPanel
extends Control
## Quests on the screen: the short goal of the tracked quest on the right, the
## quest log (key J) with all quests, and the icon of the aura while the ring
## of the monk is worn.

const LOG_SIZE := Vector2(720, 440)
const LIST_WIDTH := 240.0
const ROW := 34.0
const TRACKER_WIDTH := 290.0

var world: World
## Set by the hud: the minimap, to stay below it.
var minimap: Minimap
var log_open := false

var _chosen := ""


func _process(_delta: float) -> void:
	if not Net.active:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP if log_open and not Settings.mouse_captured else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func toggle_log() -> void:
	log_open = not log_open
	_chosen = Save.character.get("tracked", "")


func owns_mouse() -> bool:
	return log_open and _log_rect().has_point(get_local_mouse_position())


func _log_rect() -> Rect2:
	return Rect2((size - LOG_SIZE) / 2.0 - Vector2(0, 40), LOG_SIZE)


func _quests() -> Array[String]:
	var result := Quests.active()
	for id: String in Quests.LIST:
		if Quests.stage(id) == Quests.DONE:
			result.append(id)
	return result


func _row_rect(index: int) -> Rect2:
	var area := _log_rect()
	return Rect2(area.position + Vector2(18, 64 + index * (ROW + 4)), Vector2(LIST_WIDTH - 24, ROW))


func _track_rect() -> Rect2:
	var area := _log_rect()
	return Rect2(Vector2(area.end.x - 190, area.end.y - 52), Vector2(170, 34))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if not log_open or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var quests := _quests()
	for i in quests.size():
		if _row_rect(i).has_point(button.position):
			_chosen = quests[i]
			Sound.play("ui_click", -4.0)
			return
	if not _chosen.is_empty() and Quests.stage(_chosen) == 1 and _track_rect().has_point(button.position):
		Save.character.tracked = "" if Save.character.get("tracked", "") == _chosen else _chosen
		Save.mark_dirty()
		Sound.play("ui_click", -4.0)
	elif not _log_rect().has_point(button.position):
		log_open = false


func _draw() -> void:
	if not Net.active or Save.inventory == null:
		return
	_draw_tracker()
	_draw_aura()
	if log_open:
		_draw_log()


## Name and goal of the tracked quest, under the minimap on the right.
func _draw_tracker() -> void:
	var id: String = Save.character.get("tracked", "")
	if id.is_empty() or Quests.stage(id) != 1:
		return
	var top := 290.0
	if minimap and minimap.visible:
		top = minimap.frame().end.y + 18.0
	var left := size.x - TRACKER_WIDTH - 20.0
	UiStyle.draw_text(self, Vector2(left, top + 18), Lang.t("quest.%s.title" % id), Color("e6c47a"), 19, false, UiStyle.TITLE_FONT)
	var goal := Lang.t(Quests.goal(id))
	draw_multiline_string_outline(UiStyle.TEXT_FONT, Vector2(left, top + 42), "• " + goal, HORIZONTAL_ALIGNMENT_LEFT, TRACKER_WIDTH, 16, -1, 4, Color(0, 0, 0, 0.8))
	draw_multiline_string(UiStyle.TEXT_FONT, Vector2(left, top + 42), "• " + goal, HORIZONTAL_ALIGNMENT_LEFT, TRACKER_WIDTH, 16, -1, UiStyle.TEXT)


## A small sun while the ring of the monk heals everyone around.
func _draw_aura() -> void:
	var me := world.local_player()
	if me == null or not me.totals.powers.has("monks_ring"):
		return
	var center := Vector2(38, 112)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 400.0)
	draw_circle(center, 21, Color(0, 0, 0, 0.6))
	draw_circle(center, 18, Color(0.95, 0.75, 0.35, 0.25 * pulse))
	for i in 10:
		var direction := Vector2.RIGHT.rotated(i * TAU / 10.0)
		draw_line(center + direction * 8.0, center + direction * 15.0 * pulse, Color(1.0, 0.86, 0.5), 2.0, true)
	draw_circle(center, 6.5, Color(1.0, 0.93, 0.7))
	draw_arc(center, 20, 0, TAU, 28, UiStyle.GOLD, 1.5, true)
	UiStyle.draw_text(self, center + Vector2(28, 6), Lang.t("aura.light"), Color("f0d890"), 15)


func _draw_log() -> void:
	var area := _log_rect()
	UiStyle.draw_panel(self, area, Lang.t("quest.log"))
	var mouse := get_local_mouse_position()
	var quests := _quests()
	if quests.is_empty():
		UiStyle.draw_text(self, area.get_center(), Lang.t("quest.none"), UiStyle.TEXT_DIM, 18, true)
		return
	if not _chosen in quests:
		_chosen = quests[0]
	for i in quests.size():
		var row := _row_rect(i)
		var done := Quests.stage(quests[i]) == Quests.DONE
		var picked: bool = quests[i] == _chosen
		draw_style_box(UiStyle.box(Color(1, 0.85, 0.5, 0.12) if picked else Color(0, 0, 0, 0.35),
				UiStyle.GOLD if picked or row.has_point(mouse) else UiStyle.GOLD_DIM, 6, 1), row)
		UiStyle.draw_text(self, row.position + Vector2(12, 23), Lang.t("quest.%s.title" % quests[i]), UiStyle.TEXT_DIM if done else UiStyle.TEXT, 17)
		if quests[i] == Save.character.get("tracked", ""):
			draw_circle(row.position + Vector2(row.size.x - 14, row.size.y / 2.0), 4.0, Color("e6c47a"))
	var left := area.position.x + LIST_WIDTH + 14
	var width := area.end.x - left - 22
	draw_line(Vector2(left - 8, area.position.y + 60), Vector2(left - 8, area.end.y - 20), Color(UiStyle.GOLD_DIM, 0.6), 1.0)
	UiStyle.draw_text(self, Vector2(left, area.position.y + 86), Lang.t("quest.%s.title" % _chosen), Color("e6c47a"), 22, false, UiStyle.TITLE_FONT)
	draw_multiline_string(UiStyle.TEXT_FONT, Vector2(left, area.position.y + 118), Lang.t("quest.%s.text" % _chosen),
			HORIZONTAL_ALIGNMENT_LEFT, width, 17, -1, UiStyle.TEXT)
	var done := Quests.stage(_chosen) == Quests.DONE
	UiStyle.draw_text(self, Vector2(left, area.end.y - 92), Lang.t("quest.goal"), UiStyle.GOLD, 16)
	draw_multiline_string(UiStyle.TEXT_FONT, Vector2(left, area.end.y - 70), Lang.t(Quests.goal(_chosen)),
			HORIZONTAL_ALIGNMENT_LEFT, width - 200, 16, -1, UiStyle.TEXT_DIM if done else Color("f0d890"))
	if not done:
		var button := _track_rect()
		var tracked: bool = Save.character.get("tracked", "") == _chosen
		draw_style_box(UiStyle.box(Color(0.17, 0.135, 0.1, 0.95) if button.has_point(mouse) else Color(0.1, 0.085, 0.075, 0.9),
				UiStyle.GOLD if button.has_point(mouse) else UiStyle.GOLD_DIM, 7, 1), button)
		UiStyle.draw_text(self, Vector2(button.get_center().x, button.position.y + 23),
				Lang.t("quest.untrack" if tracked else "quest.track"), UiStyle.TEXT, 16, true)
