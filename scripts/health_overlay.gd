class_name HealthOverlay
extends Control
## Draws small health bars over wounded enemies and other players.

const SIZE := Vector2(42, 4)

var world: World


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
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
