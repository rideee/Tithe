extends Node
## Player preferences (user://settings.cfg) and input bindings.

## Changed only by tests.
var path := "user://settings.cfg"

var language := ""
var player_name := ""
var address := "127.0.0.1"
var port := 24565
var hero := "warrior"
## Blood and severed limbs.
var gore := true
## Helmets keep their bonuses but are not shown on the own hero.
var hide_helmet := false
## Window name -> position of its corner, for windows moved by the player.
var windows: Dictionary = {}
## Id of the character played last.
var character := ""


func _ready() -> void:
	_bind_key("move_up", KEY_W)
	_bind_key("move_down", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("dodge", KEY_SPACE)
	_bind_key("pause", KEY_ESCAPE)
	_bind_key("potion", KEY_1)
	_bind_key("interact", KEY_F)
	_bind_key("inventory", KEY_I)
	_bind_key("inventory", KEY_V)
	_bind_key("character", KEY_K)
	_bind_key("town", KEY_T)
	# LMB, RMB, Q, E, R, Z, X and C are reserved for skills.
	_bind_mouse("attack_primary", MOUSE_BUTTON_LEFT)
	_bind_mouse("attack_secondary", MOUSE_BUTTON_RIGHT)
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	language = str(cfg.get_value("game", "language", language))
	player_name = str(cfg.get_value("game", "player_name", player_name))
	hero = str(cfg.get_value("game", "hero", hero))
	if not Data.HEROES.has(hero):
		hero = "warrior"
	character = str(cfg.get_value("game", "character", character))
	gore = bool(cfg.get_value("game", "gore", gore))
	hide_helmet = bool(cfg.get_value("game", "hide_helmet", hide_helmet))
	var saved: Variant = cfg.get_value("ui", "windows", {})
	if saved is Dictionary:
		for window: Variant in saved:
			if window is String and saved[window] is Vector2 and saved[window].is_finite():
				windows[window] = saved[window]
	address = str(cfg.get_value("net", "address", address))
	port = clampi(int(cfg.get_value("net", "port", port)), 1024, 65535)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", language)
	cfg.set_value("game", "player_name", player_name)
	cfg.set_value("game", "hero", hero)
	cfg.set_value("game", "gore", gore)
	cfg.set_value("game", "character", character)
	cfg.set_value("game", "hide_helmet", hide_helmet)
	cfg.set_value("ui", "windows", windows)
	cfg.set_value("net", "address", address)
	cfg.set_value("net", "port", port)
	if cfg.save(path) != OK:
		push_warning("Could not save settings")


func _bind_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _bind_mouse(action: String, button: MouseButton) -> void:
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)
