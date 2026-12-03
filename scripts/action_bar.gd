class_name ActionBar
extends Control
## Compact bar at the bottom: life globe, potion and dodge, eight skill slots,
## four small buttons and the globe of fury or focus.

const ORB := 124.0
const SLOT := 50.0
const GAP := 5.0
const SMALL := 30.0
const REDRAW_INTERVAL := 0.05
const SKILLS := ["attack_primary", "attack_secondary", "Q", "E", "R", "Z", "X", "C"]
const BUTTONS := ["town", "inventory", "character", "options"]
const BUTTON_KEYS := {"town": "T", "inventory": "I", "character": "K", "options": "Esc"}

var world: World
var windows: ItemWindows

var _life: ColorRect
var _resource: ColorRect
var _redraw_in := 0.0
var _shown_life := 1.0
var _shown_resource := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life = _orb(Color("8f1512"))
	var fury: bool = Data.HEROES[Net.players[Net.my_id()].hero].resource == "fury"
	_resource = _orb(Color("b86a12") if fury else Color("1f7a66"))


func owns_mouse() -> bool:
	return _bar_rect().has_point(get_global_mouse_position()) or _life_rect().has_point(get_global_mouse_position()) \
			or _resource_rect().has_point(get_global_mouse_position())


func _process(delta: float) -> void:
	if not Net.active:
		return
	var player := world.local_player()
	if player:
		_shown_life = lerpf(_shown_life, player.life / float(player.totals.max_life), minf(delta * 8.0, 1.0))
		_shown_resource = lerpf(_shown_resource, player.resource / float(player.totals.max_resource), minf(delta * 10.0, 1.0))
	(_life.material as ShaderMaterial).set_shader_parameter("level", clampf(_shown_life, 0.0, 1.0))
	(_resource.material as ShaderMaterial).set_shader_parameter("level", clampf(_shown_resource, 0.0, 1.0))
	_life.position = _life_rect().position
	_resource.position = _resource_rect().position
	# Redrawing the slots every frame costs almost a millisecond.
	_redraw_in -= delta
	if _redraw_in <= 0.0:
		_redraw_in = REDRAW_INTERVAL
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or windows.owns_mouse():
		return
	for i in BUTTONS.size():
		if _button_rect(i).has_point(button.position):
			get_viewport().set_input_as_handled()
			press(BUTTONS[i])
			return
	if _slot_rect(0).has_point(button.position):
		get_viewport().set_input_as_handled()
		world.local_player().drink_potion()


func press(button: String) -> void:
	match button:
		"town": world.local_player().start_town_return()
		"inventory": windows.toggle_inventory()
		"character": windows.toggle_sheet()
		"options": windows.toggle_options()


# --- Layout: potion, dodge, skills, buttons between the two globes ---------------

func _bar_rect() -> Rect2:
	var width := (SKILLS.size() + 2) * (SLOT + GAP) + 24.0 + SMALL * 2 + GAP * 3 + 26.0
	return Rect2((size.x - width) / 2.0, size.y - SLOT - 34.0, width, SLOT + 24.0)


func _life_rect() -> Rect2:
	var bar := _bar_rect()
	return Rect2(bar.position.x - ORB + 12, size.y - ORB - 8, ORB, ORB)


func _resource_rect() -> Rect2:
	var bar := _bar_rect()
	return Rect2(bar.end.x - 12, size.y - ORB - 8, ORB, ORB)


## 0 = potion, 1 = dodge, then the skills.
func _slot_rect(index: int) -> Rect2:
	var bar := _bar_rect()
	var x := bar.position.x + 20.0 + index * (SLOT + GAP) + (10.0 if index >= 2 else 0.0)
	return Rect2(x, bar.position.y + 12.0, SLOT, SLOT)


func _button_rect(index: int) -> Rect2:
	var start := _slot_rect(SKILLS.size() + 1).end.x + 14.0
	var cell := (SLOT - 4.0) / 2.0
	return Rect2(start + (index % 2) * (SMALL + GAP), _bar_rect().position.y + 12.0 + (index / 2) * (cell + 4.0), SMALL, cell)


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	var player := world.local_player()
	if player == null or Save.inventory == null:
		return
	var mouse := get_local_mouse_position()
	draw_style_box(UiStyle.box(Color(0.045, 0.04, 0.042, 0.82), UiStyle.GOLD_DIM, 12, 2, 10), _bar_rect())

	var count: int = Save.character.potions
	_slot(0, ItemIcons.get_icon("@potion"), "1", player.potion_cooldown / Data.POTION_COOLDOWN, count > 0)
	var corner := _slot_rect(0).end
	_text(Vector2(corner.x - 10, corner.y - 5), str(count), Color.WHITE if count > 0 else Color("d05548"), 18)
	_slot(1, ItemIcons.get_icon("strapped_boots"), "", player.dodge_cooldown / Player.DODGE_COOLDOWN, true)
	for i in SKILLS.size():
		var icon: Texture2D = null
		var usable := false
		var label: String = ["LMB", "RMB"][i] if i < 2 else SKILLS[i]
		if i < 2:
			var attack: Dictionary = player.stats[["primary", "secondary"][i]]
			var worn: Dictionary = player.equipment.get(attack.weapon, {})
			icon = ItemIcons.get_icon(worn.base) if not worn.is_empty() else null
			usable = player.resource >= attack.cost and not Items.attack_damage(attack, player.totals).is_empty()
			label = Lang.t("key." + label)
		_slot(i + 2, icon, label, 0.0, usable)

	for i in BUTTONS.size():
		var area := _button_rect(i)
		var hovered := area.has_point(mouse)
		UiStyle.draw_slot(self, area, UiStyle.GOLD if hovered else Color(UiStyle.GOLD_DIM, 0.8), Color(0.13, 0.1, 0.08, 0.9))
		_symbol(BUTTONS[i], area.get_center(), Color("f0dca8") if hovered else UiStyle.GOLD)
		if hovered:
			_hint(area, "%s (%s)" % [Lang.t("button." + BUTTONS[i]), BUTTON_KEYS[BUTTONS[i]]])
	if _slot_rect(0).has_point(mouse):
		_hint(_slot_rect(0), Lang.t("hud.potions", {"count": count, "max": Items.max_potions(player.totals)}))
	elif _slot_rect(1).has_point(mouse):
		_hint(_slot_rect(1), Lang.t("hud.dodge"))
	if _life_rect().has_point(mouse):
		_hint(_life_rect(), "%s: %d / %d" % [Lang.t("hud.life"), ceili(player.life), roundi(player.totals.max_life)])
	elif _resource_rect().has_point(mouse):
		_hint(_resource_rect(), "%s: %d / %d" % [Lang.t("hud." + str(player.stats.resource)), player.resource, roundi(player.totals.max_resource)])

	if player.town_progress > 0.0:
		var bar := Rect2(size.x / 2.0 - 130, size.y - 180, 260, 12)
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.75), UiStyle.GOLD_DIM, 6, 1), bar)
		draw_style_box(UiStyle.box(Color("5c86b8"), Color("5c86b8"), 6, 0),
				Rect2(bar.position, Vector2(maxf(bar.size.x * player.town_progress, 12), bar.size.y)))
		_text(Vector2(size.x / 2.0, bar.position.y - 8), Lang.t("hud.town"), UiStyle.TEXT, 18)


func _slot(index: int, icon: Texture2D, key: String, cooldown: float, usable: bool) -> void:
	var area := _slot_rect(index)
	UiStyle.draw_slot(self, area, Color(UiStyle.GOLD_DIM, 0.9), Color(0, 0, 0, 0.6))
	if icon:
		var inner := area.grow(-4)
		var factor := minf(inner.size.x / icon.get_width(), inner.size.y / icon.get_height())
		var shown := icon.get_size() * factor
		var slanted := index >= 2 and icon.get_height() > icon.get_width()
		if slanted:
			# Long weapons are drawn across the slot, so they can be larger.
			shown *= 1.25
			draw_set_transform(inner.get_center(), PI / 4.0)
			draw_texture_rect(icon, Rect2(-shown / 2.0, shown), false, Color.WHITE if usable else Color(0.35, 0.33, 0.33))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect(icon, Rect2(inner.get_center() - shown / 2.0, shown), false, Color.WHITE if usable else Color(0.35, 0.33, 0.33))
	if cooldown > 0.0:
		var height := (area.size.y - 2) * clampf(cooldown, 0.0, 1.0)
		draw_rect(Rect2(area.position.x + 1, area.end.y - 1 - height, area.size.x - 2, height), Color(0, 0, 0, 0.65))
	if not key.is_empty():
		UiStyle.draw_text(self, area.position + Vector2(5, 14), key, UiStyle.TEXT_DIM if icon == null else UiStyle.TEXT, 13)


func _hint(over: Rect2, text: String) -> void:
	var width := UiStyle.text_width(text, 17) + 22
	var area := Rect2(clampf(over.get_center().x - width / 2.0, 4, size.x - width - 4), over.position.y - 36, width, 28)
	draw_style_box(UiStyle.box(Color(0.03, 0.028, 0.025, 0.96), UiStyle.GOLD_DIM, 6, 1), area)
	_text(Vector2(area.get_center().x, area.position.y + 20), text, UiStyle.TEXT, 17)


func _text(pos: Vector2, text: String, color: Color, font_size: int) -> void:
	UiStyle.draw_text(self, pos, text, color, font_size, true)


## Small drawn pictures, so they stay sharp at every size.
func _symbol(kind: String, c: Vector2, color: Color) -> void:
	match kind:
		"town":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(0, -8), c + Vector2(9, 0)]), color)
			draw_rect(Rect2(c + Vector2(-6, 0), Vector2(4, 7)), color)
			draw_rect(Rect2(c + Vector2(2, 0), Vector2(4, 7)), color)
			draw_rect(Rect2(c + Vector2(-2, 0), Vector2(4, 2)), color)
		"inventory":
			# Tied sack.
			draw_circle(c + Vector2(0, 3), 6.5, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -2), c + Vector2(-5, -8), c + Vector2(0, -6),
					c + Vector2(5, -8), c + Vector2(2, -2)]), color)
			draw_line(c + Vector2(-4, -2.5), c + Vector2(4, -2.5), Color(0.1, 0.08, 0.06), 1.5)
		"character":
			draw_circle(c + Vector2(0, -4), 4.0, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 8), c + Vector2(-5, 2), c + Vector2(5, 2), c + Vector2(8, 8)]), color)
		"options":
			for i in 8:
				var out := Vector2.RIGHT.rotated(i * TAU / 8.0)
				draw_line(c + out * 5.0, c + out * 8.5, color, 3.0)
			draw_arc(c, 4.8, 0, TAU, 20, color, 3.0, true)


func _orb(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.size = Vector2.ONE * ORB
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/orb.gdshader")
	material.set_shader_parameter("liquid", color)
	rect.material = material
	add_child(rect)
	return rect
