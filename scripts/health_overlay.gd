class_name HealthOverlay
extends Control
## Small health bars over wounded enemies and other players, the enemy being aimed
## at (top of the screen) and the crosshair of the view from behind.

const SIZE := Vector2(42, 4)

const TARGET_SIZE := Vector2(250, 6)
## The target stays shown for a moment, so it does not flicker.
const TARGET_HOLD := 0.35

var world: World
var windows: ItemWindows

var _target: Enemy
var _target_left := 0.0


func _process(delta: float) -> void:
	if not Net.active:
		return
	_target_left -= delta
	var aimed := _find_target()
	if aimed:
		_target = aimed
		_target_left = TARGET_HOLD
	elif _target_left <= 0.0:
		_target = null
	queue_redraw()


## Enemy under the mouse or the crosshair.
func _find_target() -> Enemy:
	var player := world.local_player()
	if player == null or player.downed or (windows and windows.owns_mouse()):
		return null
	var point := GameCamera.aim_point(size) if Settings.third_person else get_local_mouse_position()
	var best: Enemy = null
	var best_distance := INF
	for enemy: Enemy in world.combat.enemies.values():
		var feet := enemy.visual_position()
		if world.camera.is_position_behind(feet):
			continue
		var low := world.camera.unproject_position(feet + Vector3.UP * 0.2)
		var high := world.camera.unproject_position(feet + Vector3.UP * 1.75)
		if Geometry2D.get_closest_point_to_segment(point, low, high).distance_to(point) > low.distance_to(high) * 0.25 + 6.0:
			continue
		# Of several one behind another, the closest to the camera.
		var distance := world.camera.global_position.distance_to(feet)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _draw_target() -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion() or _target.life <= 0.0:
		return
	var center := Vector2(size.x / 2.0, 14)
	draw_style_box(UiStyle.box(Color(0.03, 0.028, 0.028, 0.72), Color(UiStyle.GOLD_DIM, 0.7), 8, 1), Rect2(center.x - 142, center.y, 284, 46))
	UiStyle.draw_text(self, center + Vector2(0, 21), Lang.t("enemy." + _target.kind), Color("eadfc6"), 18, true)
	var bar := Rect2(center.x - TARGET_SIZE.x / 2.0, center.y + 31, TARGET_SIZE.x, TARGET_SIZE.y)
	draw_style_box(UiStyle.box(Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 3, 0), bar.grow(1))
	var width := TARGET_SIZE.x * clampf(_target.life / _target.max_life, 0.0, 1.0)
	draw_style_box(UiStyle.box(Color(0.66, 0.16, 0.12), Color(0, 0, 0, 0), 3, 0), Rect2(bar.position, Vector2(maxf(width, 5.0), bar.size.y)))
	var text := "%d / %d" % [mini(ceili(_target.life), roundi(_target.max_life)), roundi(_target.max_life)]
	UiStyle.draw_text(self, Vector2(bar.end.x - UiStyle.text_width(text, 14), center.y + 20), text, Color("b9ad97"), 14)


func _draw() -> void:
	if not Net.active:
		return
	_draw_target()
	var me := world.local_player()
	if Settings.third_person and Settings.mouse_captured and me and not me.downed:
		var cross := GameCamera.aim_point(size)
		draw_arc(cross, 9.0, 0.0, TAU, 32, Color(1, 1, 1, 0.22), 1.2, true)
		draw_circle(cross, 3.4, Color(0, 0, 0, 0.45), true, -1.0, true)
		draw_circle(cross, 2.1, Color("ff8a6a") if _target else Color(0.95, 0.92, 0.85, 0.85), true, -1.0, true)
	for enemy: Enemy in world.combat.enemies.values():
		if enemy.life < enemy.max_life:
			_bar(enemy.visual_position() + Vector3.UP * 2.1, enemy.life / enemy.max_life, Color(0.66, 0.16, 0.12, 0.85))
	for player: Player in world.players.values():
		if not player.is_local:
			_bar(player.visual_position() + Vector3.UP * 1.95, player.life / float(player.totals.max_life), Color(0.27, 0.56, 0.3, 0.85))


func _bar(pos: Vector3, part: float, color: Color) -> void:
	if world.camera.is_position_behind(pos):
		return
	var corner := world.camera.unproject_position(pos) - SIZE / 2.0
	draw_style_box(UiStyle.box(Color(0, 0, 0, 0.38), Color(0, 0, 0, 0), 3, 0), Rect2(corner - Vector2.ONE, SIZE + Vector2(2, 2)))
	if part > 0.0:
		draw_style_box(UiStyle.box(color, Color(0, 0, 0, 0), 2, 0), Rect2(corner, Vector2(maxf(SIZE.x * minf(part, 1.0), SIZE.y), SIZE.y)))
