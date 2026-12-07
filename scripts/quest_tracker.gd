class_name QuestTracker
extends Control
## Name and goal of the tracked quest. It lies under the windows (the bag or the
## sheet cover it) and can be dragged like the chat; the place is kept in
## Settings.windows.quest_tracker. By default it stands under the minimap.

const WIDTH := 290.0
const PLACE_KEY := "quest_tracker"

## Set by the hud: the minimap, to stay below it by default.
var minimap: Minimap

var _dragging := false
var _grab := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if Net.active:
		queue_redraw()


func owns_mouse() -> bool:
	return not Settings.mouse_captured and (_dragging or (_shown() and _area().has_point(get_local_mouse_position())))


func _shown() -> bool:
	var id: String = Save.character.get("tracked", "") if not Save.character.is_empty() else ""
	return not id.is_empty() and Quests.stage(id) in [1, Quests.KILLED]


## Top left corner of the tracker.
func corner() -> Vector2:
	var top := 290.0
	if minimap and minimap.visible:
		top = minimap.frame().end.y + 18.0
	var spot: Vector2 = Settings.windows.get(PLACE_KEY, Vector2(UiStyle.frame(size).end.x - WIDTH - 20.0, top))
	return spot.clamp(Vector2.ZERO, (size - Vector2(WIDTH, 70)).max(Vector2.ZERO))


func _goal_text() -> String:
	return "• " + Lang.t(Quests.goal(Save.character.tracked))


## Where it can be grabbed: the title and the goal.
func _area() -> Rect2:
	var lines := UiStyle.TEXT_FONT.get_multiline_string_size(_goal_text(), HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 16).y
	return Rect2(corner(), Vector2(WIDTH, 30 + lines))


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and not Settings.mouse_captured and _shown() and _area().has_point(button.position):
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


func _draw() -> void:
	if not Net.active or Save.inventory == null or not _shown():
		return
	var at := corner()
	if _dragging or _area().has_point(get_local_mouse_position()) and not Settings.mouse_captured:
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.35), UiStyle.GOLD_DIM, 6, 1), _area().grow(6))
	UiStyle.draw_text(self, at + Vector2(0, 18), Lang.t("quest.%s.title" % Save.character.tracked), Color("e6c47a"), 19, false, UiStyle.TITLE_FONT)
	var goal := _goal_text()
	draw_multiline_string_outline(UiStyle.TEXT_FONT, at + Vector2(0, 42), goal, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 16, -1, 4, Color(0, 0, 0, 0.8))
	draw_multiline_string(UiStyle.TEXT_FONT, at + Vector2(0, 42), goal, HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 16, -1, UiStyle.TEXT)
