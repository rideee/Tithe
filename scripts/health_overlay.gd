class_name HealthOverlay
extends Control
## Draws small health bars over wounded enemies and other players.

const SIZE := Vector2(56, 6)

var world: World


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for enemy: Enemy in world.combat.enemies.values():
		if enemy.life < enemy.max_life:
			_bar(enemy.global_position + Vector3.UP * 2.1, enemy.life / enemy.max_life, Color("b3261e"))
	for player: Player in world.players.values():
		if not player.is_local:
			_bar(player.global_position + Vector3.UP * 1.95, player.life / float(player.stats.life), Color("3f9a4a"))
		if player.revive_progress > 0.0:
			_bar(player.global_position + Vector3.UP * 1.2, player.revive_progress / Data.REVIVE_TIME, Color("e6d08a"))


func _bar(pos: Vector3, part: float, color: Color) -> void:
	if world.camera.is_position_behind(pos):
		return
	var corner := world.camera.unproject_position(pos) - SIZE / 2.0
	draw_rect(Rect2(corner - Vector2.ONE, SIZE + Vector2(2, 2)), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(corner, Vector2(SIZE.x * clampf(part, 0.0, 1.0), SIZE.y)), color)
