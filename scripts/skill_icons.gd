class_name SkillIcons
## Simple drawn pictures of skills, sharp at every size.


static func draw(on: CanvasItem, id: String, area: Rect2, color: Color) -> void:
	var c := area.get_center()
	var s := area.size.x / 50.0
	match id:
		"whirlwind":
			for i in 3:
				on.draw_arc(c, (8 + i * 5) * s, i * 2.1, i * 2.1 + 4.4, 24, Color(color, 1.0 - i * 0.22), (3.4 - i * 0.6) * s, true)
			on.draw_circle(c, 3.0 * s, color)
		"war_cry":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -4) * s, c + Vector2(-9, -4) * s, c + Vector2(1, -12) * s,
					c + Vector2(1, 12) * s, c + Vector2(-9, 4) * s, c + Vector2(-17, 4) * s]), color)
			for i in 3:
				on.draw_arc(c + Vector2(1, 0) * s, (7 + i * 5) * s, -0.75, 0.75, 14, Color(color, 1.0 - i * 0.25), 2.6 * s, true)
		"leap":
			var path := PackedVector2Array()
			for i in 15:
				var part := i / 14.0
				path.append(c + Vector2(-17 + part * 31, 10 - sin(part * PI) * 23) * s)
			on.draw_polyline(path, color, 3.2 * s, true)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(7, 8) * s, c + Vector2(20, 5) * s, c + Vector2(16, 17) * s]), color)
			on.draw_line(c + Vector2(-19, 17) * s, c + Vector2(8, 17) * s, Color(color, 0.5), 2.0 * s, true)
		"multishot":
			for i in 3:
				var out := Vector2.UP.rotated((i - 1) * 0.5)
				var from := c + Vector2(0, 17) * s
				on.draw_line(from, from + out * 28 * s, color, 2.4 * s, true)
				var tip := from + out * 34 * s
				var side := out.orthogonal() * 4.5 * s
				on.draw_colored_polygon(PackedVector2Array([tip, tip - out * 10 * s + side, tip - out * 10 * s - side]), color)
		"lunge":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(18, -15) * s, c + Vector2(0, 8) * s, c + Vector2(-5, 3) * s]), color)
			on.draw_line(c + Vector2(-9, 0) * s, c + Vector2(3, 12) * s, color, 3.0 * s, true)
			on.draw_line(c + Vector2(-3, 6) * s, c + Vector2(-11, 14) * s, color, 4.0 * s, true)
			for i in 2:
				on.draw_line(c + Vector2(-18, -2 - i * 8) * s, c + Vector2(-6 + i * 5, -10 - i * 5) * s, Color(color, 0.45), 2.0 * s, true)
		"poison_cloud":
			for blob: Vector3 in [Vector3(-9, 5, 9), Vector3(8, 6, 10), Vector3(0, -3, 11), Vector3(-1, 8, 9)]:
				on.draw_circle(c + Vector2(blob.x, blob.y) * s, blob.z * s, color)
			for eye: float in [-1.0, 1.0]:
				on.draw_circle(c + Vector2(eye * 4.5, 0) * s, 2.6 * s, Color(0.05, 0.05, 0.04))
			on.draw_line(c + Vector2(-4, 9) * s, c + Vector2(4, 9) * s, Color(0.05, 0.05, 0.04), 2.2 * s, true)


static func color(id: String) -> Color:
	return {
		"whirlwind": Color("d9a35a"), "war_cry": Color("e0c068"), "leap": Color("d07a4a"),
		"multishot": Color("b8c88a"), "lunge": Color("b9c0cc"), "poison_cloud": Color("7fae4e"),
	}.get(id, UiStyle.GOLD)
