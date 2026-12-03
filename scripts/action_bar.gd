class_name ActionBar
extends Control
## Compact bar at the bottom: life globe, two potions and dodge, eight skill slots,
## four small buttons and the globe of fury or focus.

const ORB := 124.0
const SLOT := 50.0
const GAP := 5.0
const SMALL := 30.0
const REDRAW_INTERVAL := 0.05
## Slots before the skills.
const FIRST_SKILL := 3
const SKILLS := ["attack_primary", "attack_secondary", "skill_1", "skill_2", "skill_3", "skill_4", "skill_5", "skill_6"]
const BUTTONS := ["town", "inventory", "character", "options", "skills"]
const LIFE_COLOR := Color("9c1512")
const FURY_COLOR := Color("c06c12")
const FOCUS_COLOR := Color("1f8a74")

var world: World
var windows: ItemWindows

var _life: ColorRect
var _resource: ColorRect
var _flasks: Array[ColorRect] = []
## Numbers and cooldowns, drawn above globes and flasks.
var _front: Control
## Hints, drawn above everything including windows.
var _hints: Control
var _redraw_in := 0.0
var _shown_life := 1.0
var _shown_resource := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var resource_color := resource_color_of(Net.players[Net.my_id()].hero)
	_life = _shaded("orb", LIFE_COLOR, ORB)
	_resource = _shaded("orb", resource_color, ORB)
	for orb: ColorRect in [_life, _resource]:
		(orb.material as ShaderMaterial).set_shader_parameter("clouds", UiStyle.clouds())
	_flasks = [_shaded("flask", LIFE_COLOR, SLOT - 10), _shaded("flask", resource_color, SLOT - 10)]
	_front = _layer(_draw_front)
	_hints = _layer(_draw_hints)
	_hints.z_index = 10


static func resource_color_of(hero: String) -> Color:
	return FURY_COLOR if Data.HEROES[hero].resource == "fury" else FOCUS_COLOR


func owns_mouse() -> bool:
	var mouse := get_global_mouse_position()
	return _bar_rect().has_point(mouse) or _life_rect().has_point(mouse) or _resource_rect().has_point(mouse)


func _process(delta: float) -> void:
	if not Net.active or Save.inventory == null:
		return
	var player := world.local_player()
	if player == null:
		return
	_shown_life = lerpf(_shown_life, player.life / float(player.totals.max_life), minf(delta * 8.0, 1.0))
	_shown_resource = lerpf(_shown_resource, player.resource / float(player.totals.max_resource), minf(delta * 10.0, 1.0))
	(_life.material as ShaderMaterial).set_shader_parameter("level", clampf(_shown_life, 0.0, 1.0))
	(_resource.material as ShaderMaterial).set_shader_parameter("level", clampf(_shown_resource, 0.0, 1.0))
	_life.position = _life_rect().position
	_resource.position = _resource_rect().position
	for i in 2:
		_flasks[i].position = _slot_rect(i).position + Vector2(5, 6)
	# Redrawing the slots every frame costs almost a millisecond.
	_redraw_in -= delta
	if _redraw_in <= 0.0:
		_redraw_in = REDRAW_INTERVAL
		for i in 2:
			var part: float = Save.character[["potions", "tonics"][i]] / float(Items.max_potions(player.totals))
			(_flasks[i].material as ShaderMaterial).set_shader_parameter("level", clampf(part, 0.0, 1.0))
		queue_redraw()
		_front.queue_redraw()
		_hints.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or windows.owns_mouse():
		return
	for i in BUTTONS.size():
		if _button_rect(i).has_point(button.position):
			get_viewport().set_input_as_handled()
			press(BUTTONS[i])
			return
	for i in 2:
		if _slot_rect(i).has_point(button.position):
			get_viewport().set_input_as_handled()
			if i == 0:
				world.local_player().drink_potion()
			else:
				world.local_player().drink_tonic()


func press(button: String) -> void:
	match button:
		"town": world.local_player().start_portal()
		"inventory": windows.toggle_inventory()
		"character": windows.toggle_sheet()
		"options": windows.toggle_options()
		"skills": windows.toggle_skills()


# --- Layout ---------------------------------------------------------------------------

func _bar_rect() -> Rect2:
	var width := (SKILLS.size() + FIRST_SKILL) * (SLOT + GAP) + 24.0 + SMALL * 3 + GAP * 4 + 26.0
	return Rect2((size.x - width) / 2.0, size.y - SLOT - 34.0, width, SLOT + 24.0)


func _life_rect() -> Rect2:
	var bar := _bar_rect()
	return Rect2(bar.position.x - ORB + 12, size.y - ORB - 8, ORB, ORB)


func _resource_rect() -> Rect2:
	var bar := _bar_rect()
	return Rect2(bar.end.x - 12, size.y - ORB - 8, ORB, ORB)


## 0 = life potion, 1 = resource potion, 2 = dodge, then the skills.
func _slot_rect(index: int) -> Rect2:
	var bar := _bar_rect()
	var x := bar.position.x + 20.0 + index * (SLOT + GAP) + (10.0 if index >= FIRST_SKILL else 0.0)
	return Rect2(x, bar.position.y + 12.0, SLOT, SLOT)


func _button_rect(index: int) -> Rect2:
	var start := _slot_rect(SKILLS.size() + FIRST_SKILL - 1).end.x + 14.0
	var cell := (SLOT - 4.0) / 2.0
	return Rect2(start + (index % 3) * (SMALL + GAP), _bar_rect().position.y + 12.0 + (index / 3) * (cell + 4.0), SMALL, cell)


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	var player := world.local_player()
	if player == null or Save.inventory == null:
		return
	draw_style_box(UiStyle.box(Color(0.045, 0.04, 0.042, 0.82), UiStyle.GOLD_DIM, 12, 1, 10), _bar_rect())
	for i in 2:
		UiStyle.draw_slot(self, _slot_rect(i), Color(UiStyle.GOLD_DIM, 0.9), Color(0, 0, 0, 0.6))
	_icon_slot(2, ItemIcons.get_icon("strapped_boots"), true)
	for i in SKILLS.size():
		var icon: Texture2D = null
		var usable := false
		if i < 2:
			var attack: Dictionary = player.stats[["primary", "secondary"][i]]
			var worn: Dictionary = player.equipment.get(attack.weapon, {})
			icon = ItemIcons.get_icon(worn.base) if not worn.is_empty() else null
			usable = player.resource >= attack.cost and not Items.attack_damage(attack, player.totals).is_empty()
		_icon_slot(i + FIRST_SKILL, icon, usable)
		var skill: String = Save.character.skill_bar.get(SKILLS[i], "")
		if not skill.is_empty():
			SkillIcons.draw(self, skill, _slot_rect(i + FIRST_SKILL).grow(-5), SkillIcons.color(skill) if player.can_use(skill) \
					or player.skill_cooldowns.get(skill, 0.0) > 0.0 else Color(0.3, 0.29, 0.28))
	var mouse := get_local_mouse_position()
	for i in BUTTONS.size():
		var area := _button_rect(i)
		var hovered := area.has_point(mouse) and not windows.owns_mouse()
		UiStyle.draw_slot(self, area, UiStyle.GOLD if hovered else Color(UiStyle.GOLD_DIM, 0.8), Color(0.13, 0.1, 0.08, 0.9))
		_symbol(BUTTONS[i], area.get_center(), Color("f0dca8") if hovered else UiStyle.GOLD)
		# Unspent points make the button shine.
		var build: Dictionary = Save.character.build
		if (BUTTONS[i] == "skills" and Progress.free_skill_points(build) > 0) or (BUTTONS[i] == "character" and Progress.free_stat_points(build) > 0):
			draw_circle(area.position + Vector2(area.size.x - 4, 4), 4.0, Color("ffcf5a"))
	# Experience along the upper edge.
	var bar_area := _bar_rect()
	var track := Rect2(bar_area.position + Vector2(14, 3), Vector2(bar_area.size.x - 28, 4))
	draw_rect(track, Color(0, 0, 0, 0.8))
	draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(Save.character.xp / Progress.xp_needed(Save.character.build.level), 0.0, 1.0), 4)), Color("c9a24a"))

	if player.portal_progress > 0.0:
		var bar := Rect2(size.x / 2.0 - 130, size.y - 180, 260, 12)
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.75), UiStyle.GOLD_DIM, 6, 1), bar)
		draw_style_box(UiStyle.box(Color("5c86b8"), Color("5c86b8"), 6, 0),
				Rect2(bar.position, Vector2(maxf(bar.size.x * player.portal_progress, 12), bar.size.y)))
		UiStyle.draw_text(self, Vector2(size.x / 2.0, bar.position.y - 8), Lang.t("hud.town"), UiStyle.TEXT, 18, true)


func _draw_front() -> void:
	var player := world.local_player()
	if player == null or Save.inventory == null:
		return
	var cooldowns: Array[float] = [player.potion_cooldown / Data.POTION_COOLDOWN, player.tonic_cooldown / Data.POTION_COOLDOWN,
			player.dodge_cooldown / Player.DODGE_COOLDOWN]
	for i in 3:
		var area := _slot_rect(i)
		if cooldowns[i] > 0.0:
			var height := (area.size.y - 2) * clampf(cooldowns[i], 0.0, 1.0)
			_front.draw_rect(Rect2(area.position.x + 1, area.end.y - 1 - height, area.size.x - 2, height), Color(0, 0, 0, 0.62))
		_key(area, ["potion", "tonic", "dodge"][i])
	for i in 2:
		var count: int = Save.character[["potions", "tonics"][i]]
		var corner := _slot_rect(i).end
		UiStyle.draw_text(_front, corner - Vector2(9, 5), str(count), Color.WHITE if count > 0 else Color("d05548"), 18, true)
	for i in SKILLS.size():
		var skill: String = Save.character.skill_bar.get(SKILLS[i], "")
		if player.skill_cooldowns.get(skill, 0.0) > 0.0:
			var slot := _slot_rect(i + FIRST_SKILL)
			var height: float = (slot.size.y - 2) * clampf(player.skill_cooldowns[skill] / Progress.SKILLS[skill].cooldown, 0.0, 1.0)
			_front.draw_rect(Rect2(slot.position.x + 1, slot.end.y - 1 - height, slot.size.x - 2, height), Color(0, 0, 0, 0.62))
		_key(_slot_rect(i + FIRST_SKILL), SKILLS[i])
	if player.buff_left > 0.0:
		var place := Rect2(_bar_rect().position.x + 20, _bar_rect().position.y - 42, 34, 34)
		UiStyle.draw_slot(_front, place, UiStyle.GOLD, Color(0, 0, 0, 0.65))
		SkillIcons.draw(_front, "war_cry", place.grow(-3), SkillIcons.color("war_cry"))
		UiStyle.draw_text(_front, place.end - Vector2(6, 2), str(ceili(player.buff_left)), Color.WHITE, 15, true)
	if Settings.show_numbers:
		for entry: Array in [[_life_rect(), player.life, player.totals.max_life], [_resource_rect(), player.resource, player.totals.max_resource]]:
			var text := "%d / %d" % [ceili(entry[1]), roundi(entry[2])]
			_front.draw_string(UiStyle.TEXT_FONT, entry[0].get_center() + Vector2(-UiStyle.text_width(text, 18) / 2.0, 6), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.96, 0.88, 0.8))


func _draw_hints() -> void:
	var player := world.local_player()
	if player == null or Save.inventory == null or windows.owns_mouse():
		return
	var mouse := get_local_mouse_position()
	for i in BUTTONS.size():
		if _button_rect(i).has_point(mouse):
			var key := "Esc" if BUTTONS[i] == "options" else Settings.key_label(BUTTONS[i])
			_hint(_button_rect(i), Lang.t("button." + BUTTONS[i]) + ("" if key.is_empty() else " (%s)" % key))
	var limit := Items.max_potions(player.totals)
	if _slot_rect(0).has_point(mouse):
		_hint(_slot_rect(0), Lang.t("hud.potions", {"count": Save.character.potions, "max": limit}))
	elif _slot_rect(1).has_point(mouse):
		_hint(_slot_rect(1), Lang.t("hud.tonics_" + player.stats.resource, {"count": Save.character.tonics, "max": limit}))
	elif Rect2(_bar_rect().position, Vector2(_bar_rect().size.x, 10)).has_point(mouse):
		_hint(Rect2(mouse, Vector2.ZERO), Lang.t("hud.xp", {"level": Save.character.build.level, "xp": roundi(Save.character.xp),
				"needed": roundi(Progress.xp_needed(Save.character.build.level))}))
	elif _slot_rect(2).has_point(mouse):
		_hint(_slot_rect(2), Lang.t("hud.dodge"))
	for i in SKILLS.size():
		var skill: String = Save.character.skill_bar.get(SKILLS[i], "")
		if not skill.is_empty() and _slot_rect(i + FIRST_SKILL).has_point(mouse):
			_hint(_slot_rect(i + FIRST_SKILL), Lang.t("skill." + skill))
	if Settings.show_numbers:
		return
	if _life_rect().has_point(mouse):
		_hint(_life_rect(), "%s: %d / %d" % [Lang.t("hud.life"), ceili(player.life), roundi(player.totals.max_life)])
	elif _resource_rect().has_point(mouse):
		_hint(_resource_rect(), "%s: %d / %d" % [Lang.t("hud." + str(player.stats.resource)), player.resource, roundi(player.totals.max_resource)])


func _icon_slot(index: int, icon: Texture2D, usable: bool) -> void:
	var area := _slot_rect(index)
	UiStyle.draw_slot(self, area, Color(UiStyle.GOLD_DIM, 0.9), Color(0, 0, 0, 0.6))
	if icon == null:
		return
	var inner := area.grow(-4)
	var shown := icon.get_size() * minf(inner.size.x / icon.get_width(), inner.size.y / icon.get_height())
	var color := Color.WHITE if usable else Color(0.35, 0.33, 0.33)
	if index >= FIRST_SKILL and icon.get_height() > icon.get_width():
		# Long weapons are drawn across the slot, so they can be larger.
		shown *= 1.25
		draw_set_transform(inner.get_center(), PI / 4.0)
		draw_texture_rect(icon, Rect2(-shown / 2.0, shown), false, color)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(icon, Rect2(inner.get_center() - shown / 2.0, shown), false, color)


func _key(area: Rect2, action: String) -> void:
	var text := Settings.key_label(action)
	# Long names such as "Shift+Page Down" shrink to fit the slot.
	var font_size := 13
	while font_size > 8 and UiStyle.text_width(text, font_size) > area.size.x - 8:
		font_size -= 1
	UiStyle.draw_text(_front, area.position + Vector2(5, 14), text, UiStyle.TEXT_DIM, font_size)


func _hint(over: Rect2, text: String) -> void:
	var width := UiStyle.text_width(text, 17) + 22
	var area := Rect2(clampf(over.get_center().x - width / 2.0, 4, size.x - width - 4), over.position.y - 36, width, 28)
	_hints.draw_style_box(UiStyle.box(Color(0.03, 0.028, 0.025, 0.96), UiStyle.GOLD_DIM, 6, 1), area)
	UiStyle.draw_text(_hints, Vector2(area.get_center().x, area.position.y + 20), text, UiStyle.TEXT, 17, true)


## Small drawn pictures, so they stay sharp at every size.
func _symbol(kind: String, c: Vector2, color: Color) -> void:
	match kind:
		"town":
			# Oval gate with a swirl.
			var oval := PackedVector2Array()
			for i in 25:
				oval.append(c + Vector2(cos(i * TAU / 24.0) * 6.0, sin(i * TAU / 24.0) * 9.0))
			draw_polyline(oval, color, 2.0, true)
			var swirl := PackedVector2Array()
			for i in 16:
				var part := i / 15.0
				swirl.append(c + Vector2(cos(part * TAU * 1.15) * 3.6, sin(part * TAU * 1.15) * 5.6) * (1.0 - part * 0.85))
			draw_polyline(swirl, color, 1.5, true)
		"inventory":
			# Tied sack.
			draw_circle(c + Vector2(0, 3), 6.5, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -2), c + Vector2(-5, -8), c + Vector2(0, -6),
					c + Vector2(5, -8), c + Vector2(2, -2)]), color)
			draw_line(c + Vector2(-4, -2.5), c + Vector2(4, -2.5), Color(0.1, 0.08, 0.06), 1.5)
		"character":
			draw_circle(c + Vector2(0, -4), 4.0, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 8), c + Vector2(-5, 2), c + Vector2(5, 2), c + Vector2(8, 8)]), color)
		"skills":
			# Three linked points.
			draw_polyline(PackedVector2Array([c + Vector2(-7, 6), c + Vector2(0, -6), c + Vector2(7, 6)]), color, 1.8, true)
			for point: Vector2 in [Vector2(-7, 6), Vector2(0, -6), Vector2(7, 6)]:
				draw_circle(c + point, 3.2, color)
		"options":
			for i in 8:
				var out := Vector2.RIGHT.rotated(i * TAU / 8.0)
				draw_line(c + out * 5.0, c + out * 8.5, color, 3.0)
			draw_arc(c, 4.8, 0, TAU, 20, color, 3.0, true)


func _shaded(shader: String, color: Color, side: float) -> ColorRect:
	var rect := ColorRect.new()
	rect.size = Vector2.ONE * side
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % shader)
	material.set_shader_parameter("liquid", color)
	rect.material = material
	add_child(rect)
	return rect


func _layer(painter: Callable) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(painter)
	add_child(layer)
	return layer
