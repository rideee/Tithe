extends Node
## Player preferences (user://settings.cfg) and input bindings.

const PATH := "user://settings.cfg"

var language := ""
var player_name := ""
var address := "127.0.0.1"
var port := 24565


func _ready() -> void:
	_bind_key("move_up", KEY_W)
	_bind_key("move_down", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("dodge", KEY_SPACE)
	_bind_key("pause", KEY_ESCAPE)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	language = str(cfg.get_value("game", "language", language))
	player_name = str(cfg.get_value("game", "player_name", player_name))
	address = str(cfg.get_value("net", "address", address))
	port = clampi(int(cfg.get_value("net", "port", port)), 1024, 65535)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", language)
	cfg.set_value("game", "player_name", player_name)
	cfg.set_value("net", "address", address)
	cfg.set_value("net", "port", port)
	if cfg.save(PATH) != OK:
		push_warning("Could not save settings")


func _bind_key(action: String, key: Key) -> void:
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)
