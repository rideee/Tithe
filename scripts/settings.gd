extends Node
## Player preferences (user://settings.cfg) and key bindings.

## Action -> [main binding, alternative binding]. A binding is a text such as "W",
## "Shift+C" or "Mouse1"; an empty text means none. Esc is fixed.
const DEFAULT_KEYS := {
	"move_up": ["W", ""], "move_down": ["S", ""], "move_left": ["A", ""], "move_right": ["D", ""],
	"dodge": ["Space", ""], "attack_primary": ["Mouse1", ""], "attack_secondary": ["Mouse2", ""],
	"skill_1": ["Q", ""], "skill_2": ["E", ""], "skill_3": ["R", ""],
	"skill_4": ["Z", ""], "skill_5": ["X", ""], "skill_6": ["C", ""],
	"potion": ["1", ""], "tonic": ["2", ""], "interact": ["F", ""],
	"inventory": ["I", "V"], "character": ["K", "Shift+C"], "skills": ["N", ""], "town": ["T", ""], "view": ["F9", ""],
}
## 0 = no limit.
const FPS_LIMITS: Array[int] = [0, 30, 60, 75, 90, 120, 144, 165, 240]
const MODIFIER_KEYS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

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
## Life and resource are always written on the globes.
var show_numbers := false
var show_fps := false
## Chosen with the middle mouse button.
var camera_yaw := GameCamera.YAW
var camera_pitch := GameCamera.PITCH
var camera_distance := GameCamera.DEFAULT_DISTANCE
## View from behind the hero, aimed with the mouse.
var third_person := false
## Not saved: direction of the view from behind, and whether the mouse turns it now.
var behind_yaw := GameCamera.YAW
var mouse_captured := false
var fps_limit := 0
var vsync := true
## Window name -> position of its corner, for windows moved by the player.
var windows: Dictionary = {}
## Id of the character played last.
var character := ""
## Same shape as DEFAULT_KEYS.
var keys: Dictionary = DEFAULT_KEYS.duplicate(true)


func _ready() -> void:
	InputMap.add_action("pause")
	InputMap.action_add_event("pause", decode("Escape"))
	_load()
	apply_keys()
	apply_display()


func _load() -> void:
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
	show_numbers = bool(cfg.get_value("ui", "show_numbers", show_numbers))
	show_fps = bool(cfg.get_value("ui", "show_fps", show_fps))
	camera_yaw = _finite(cfg.get_value("ui", "camera_yaw", camera_yaw), GameCamera.YAW)
	camera_pitch = clampf(_finite(cfg.get_value("ui", "camera_pitch", camera_pitch), GameCamera.PITCH), GameCamera.MIN_PITCH, GameCamera.MAX_PITCH)
	camera_distance = clampf(_finite(cfg.get_value("ui", "camera_distance", camera_distance), GameCamera.DEFAULT_DISTANCE), GameCamera.MIN_DISTANCE, GameCamera.MAX_DISTANCE)
	third_person = bool(cfg.get_value("ui", "third_person", third_person))
	vsync = bool(cfg.get_value("ui", "vsync", vsync))
	var limit: Variant = cfg.get_value("ui", "fps_limit", fps_limit)
	fps_limit = limit if limit is int and limit in FPS_LIMITS else 0
	var saved: Variant = cfg.get_value("ui", "windows", {})
	if saved is Dictionary:
		for window: Variant in saved:
			if window is String and saved[window] is Vector2 and saved[window].is_finite():
				windows[window] = saved[window]
	for action: String in DEFAULT_KEYS:
		var pair: Variant = cfg.get_value("keys", action, [])
		if pair is Array and pair.size() == 2:
			for i in 2:
				# The middle button turns the camera.
				if pair[i] is String and pair[i] != "Mouse3" and (pair[i].is_empty() or decode(pair[i]) != null):
					keys[action][i] = pair[i]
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
	cfg.set_value("ui", "show_numbers", show_numbers)
	cfg.set_value("ui", "show_fps", show_fps)
	cfg.set_value("ui", "camera_yaw", camera_yaw)
	cfg.set_value("ui", "camera_pitch", camera_pitch)
	cfg.set_value("ui", "camera_distance", camera_distance)
	cfg.set_value("ui", "third_person", third_person)
	cfg.set_value("ui", "vsync", vsync)
	cfg.set_value("ui", "fps_limit", fps_limit)
	cfg.set_value("ui", "windows", windows)
	for action: String in keys:
		cfg.set_value("keys", action, keys[action])
	cfg.set_value("net", "address", address)
	cfg.set_value("net", "port", port)
	if cfg.save(path) != OK:
		push_warning("Could not save settings")


static func _finite(value: Variant, default: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else default


func reset_camera() -> void:
	camera_yaw = GameCamera.YAW
	camera_pitch = GameCamera.PITCH
	camera_distance = GameCamera.DEFAULT_DISTANCE
	save()


## Everything in the options window and all window positions. Keys have their own button.
func reset_options() -> void:
	gore = true
	hide_helmet = false
	show_numbers = false
	show_fps = false
	third_person = false
	fps_limit = 0
	vsync = true
	apply_display()
	windows = {}
	reset_camera()


func apply_display() -> void:
	Engine.max_fps = fps_limit
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


## Direction of the current view, for movement and everything that faces the camera.
func view_yaw() -> float:
	return behind_yaw if third_person else camera_yaw


# --- Key bindings ---------------------------------------------------------------------

func apply_keys() -> void:
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		Input.action_release(action)
		InputMap.action_erase_events(action)
		for binding: String in keys[action]:
			var event := decode(binding)
			if event:
				InputMap.action_add_event(action, event)


## A key can serve one action only, so it is taken away from any other.
func bind(action: String, index: int, binding: String) -> void:
	if not binding.is_empty():
		for other: String in keys:
			for i in 2:
				if keys[other][i] == binding:
					keys[other][i] = ""
	keys[action][index] = binding
	apply_keys()
	save()


func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate(true)
	apply_keys()
	save()


## Text of a pressed key or mouse button, "" for events that cannot be bound.
static func encode(event: InputEvent) -> String:
	var button := event as InputEventMouseButton
	var key := event as InputEventKey
	var prefix := ""
	if button:
		if button.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return ""
		return "Mouse%d" % button.button_index
	if key == null:
		return ""
	if key.physical_keycode not in MODIFIER_KEYS:
		prefix = ("Ctrl+" if key.ctrl_pressed else "") + ("Alt+" if key.alt_pressed else "") + ("Shift+" if key.shift_pressed else "")
	var key_name := OS.get_keycode_string(key.physical_keycode)
	return "" if key_name.is_empty() else prefix + key_name


static func decode(binding: String) -> InputEvent:
	if binding.begins_with("Mouse"):
		var button := InputEventMouseButton.new()
		button.button_index = binding.substr(5).to_int() as MouseButton
		return button if button.button_index > 0 else null
	var parts := binding.split("+")
	var key := InputEventKey.new()
	key.physical_keycode = OS.find_keycode_from_string(parts[-1])
	key.ctrl_pressed = "Ctrl" in parts.slice(0, -1)
	key.alt_pressed = "Alt" in parts.slice(0, -1)
	key.shift_pressed = "Shift" in parts.slice(0, -1)
	return key if key.physical_keycode != KEY_NONE else null


## Binding as shown to the player, in the player's own keyboard layout.
func binding_label(binding: String) -> String:
	match binding:
		"": return ""
		"Mouse1": return Lang.t("key.LMB")
		"Mouse2": return Lang.t("key.RMB")
		"Space": return Lang.t("key.Space")
	var parts := binding.split("+")
	var code := OS.find_keycode_from_string(parts[-1])
	if code != KEY_NONE and DisplayServer.get_name() != "headless":
		parts[-1] = OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code))
	return "+".join(parts)


## First usable binding of an action.
func key_label(action: String) -> String:
	return binding_label(keys[action][0] if not keys[action][0].is_empty() else keys[action][1])
