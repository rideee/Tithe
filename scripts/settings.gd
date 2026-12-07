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
	"inventory": ["I", "V"], "character": ["K", "Shift+C"], "skills": ["N", ""], "town": ["B", ""],
	"map": ["Tab", ""], "region_map": ["M", ""], "quests": ["J", ""], "labels": ["Alt", ""], "view": ["F9", ""], "view_center": ["F10", ""], "reset_camera": ["F11", ""],
	"reset_layout": ["F12", ""],
}
## Window modes: window, full screen without borders, exclusive full screen.
## "centered": full screen without a frame, the picture at the chosen size in the middle.
const WINDOW_MODES := ["window", "borderless", "centered"]
## Common sizes; the list offered is the ones that fit the screen, plus the screen itself.
## Godot cannot ask the system for its display modes.
const COMMON_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 900),
		Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1080),
		Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 1080), Vector2i(3840, 1600),
		Vector2i(3840, 2160), Vector2i(5120, 1440), Vector2i(5120, 2160)]
## Size of the project's base interface, see project.godot.
const BASE_SIZE := Vector2i(1600, 900)
const QUALITIES := ["low", "medium", "high"]
## 0 = no limit.
const FPS_MIN := 30
const FPS_MAX := 240
const FPS_STEP := 10
const MODIFIER_KEYS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

## Lets the world switch fog and shading for the chosen quality.
signal quality_changed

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
## View from behind the hero, aimed with the mouse: over the shoulder, or with the
## hero in the middle and the crosshair above the head. Off by default: the game
## starts in the view from above (author, 2026-12-07); F9/F10 turn it on.
var third_person := false
var behind_centered := true
var mouse_sensitivity := 1.0
## Each view from behind: crosshair raised by this part of the screen height, and
## the camera tilted down by this many degrees.
var shoulder_aim := 0.0
var shoulder_tilt := 0.0
var center_aim := 0.12
var center_tilt := 14.0
## Names of items on the ground: Alt switches them, or (hold) they show only while Alt is held.
var labels_hold := false
var labels_shown := true
## Not saved: the large map is open (Tab).
var map_shown := false
var minimap := true
var minimap_opacity := 0.85
## Opacity of the small map while the inventory pushes it down.
var minimap_dim := 0.45
## Tab: map drawn over the game (true) or in a window.
var map_overlay := true
var map_opacity := 0.75
## Volumes 0..1: everything, effects, surroundings (fire, forest), interface, music.
const VOLUMES := {"volume_master": 0.8, "volume_effects": 1.0, "volume_ambience": 0.7, "volume_interface": 0.7, "volume_music": 0.6}
var volume_master := 0.8
var volume_effects := 1.0
var volume_ambience := 0.7
var volume_interface := 0.7
var volume_music := 0.6
var window_mode := 0
var resolution := Vector2i(1600, 900)
var quality := 2
## Part of the screen resolution used for the 3D picture.
var render_scale := 1.0
## Not saved: direction of the view from behind, and whether the mouse turns it now.
var behind_yaw := GameCamera.YAW
var mouse_captured := false
## Frame limit: on or off, the value of the slider and a typed value (0 = none) that wins.
var fps_limited := false
var fps_limit := 60
var fps_custom := 0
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
	behind_centered = bool(cfg.get_value("ui", "behind_centered", behind_centered))
	mouse_sensitivity = clampf(_finite(cfg.get_value("ui", "mouse_sensitivity", mouse_sensitivity), 1.0), 0.2, 3.0)
	shoulder_aim = clampf(_finite(cfg.get_value("ui", "shoulder_aim", shoulder_aim), 0.0), 0.0, 0.4)
	shoulder_tilt = clampf(_finite(cfg.get_value("ui", "shoulder_tilt", shoulder_tilt), 0.0), 0.0, 40.0)
	center_aim = clampf(_finite(cfg.get_value("ui", "center_aim", center_aim), 0.12), 0.0, 0.4)
	center_tilt = clampf(_finite(cfg.get_value("ui", "center_tilt", center_tilt), 14.0), 0.0, 40.0)
	labels_hold = bool(cfg.get_value("ui", "labels_hold", labels_hold))
	minimap = bool(cfg.get_value("ui", "minimap", minimap))
	minimap_opacity = clampf(_finite(cfg.get_value("ui", "minimap_opacity", minimap_opacity), 0.85), 0.1, 1.0)
	minimap_dim = clampf(_finite(cfg.get_value("ui", "minimap_dim", minimap_dim), 0.45), 0.1, 1.0)
	map_overlay = bool(cfg.get_value("ui", "map_overlay", map_overlay))
	map_opacity = clampf(_finite(cfg.get_value("ui", "map_opacity", map_opacity), 0.75), 0.1, 1.0)
	for field: String in VOLUMES:
		set(field, clampf(_finite(cfg.get_value("sound", field, get(field)), VOLUMES[field]), 0.0, 1.0))
	window_mode = clampi(int(_finite(cfg.get_value("display", "window_mode", window_mode), 0)), 0, WINDOW_MODES.size() - 1)
	var size: Variant = cfg.get_value("display", "resolution", resolution)
	resolution = size if size is Vector2i and size.x >= 640 and size.y >= 480 and size.x <= 7680 and size.y <= 4320 else BASE_SIZE
	quality = clampi(int(_finite(cfg.get_value("display", "quality", quality), 2)), 0, QUALITIES.size() - 1)
	render_scale = clampf(_finite(cfg.get_value("display", "render_scale", render_scale), 1.0), 0.5, 1.0)
	vsync = bool(cfg.get_value("ui", "vsync", vsync))
	var limit: Variant = cfg.get_value("ui", "fps_limit", fps_limit)
	var old_limit: bool = limit is int and limit > 0
	fps_limited = bool(cfg.get_value("ui", "fps_limited", old_limit))
	fps_limit = clampi(snappedi(limit, FPS_STEP), FPS_MIN, FPS_MAX) if old_limit else 60
	var custom: Variant = cfg.get_value("ui", "fps_custom", 0)
	fps_custom = clampi(custom, 0, 1000) if custom is int else 0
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
	cfg.set_value("ui", "behind_centered", behind_centered)
	cfg.set_value("ui", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("ui", "shoulder_aim", shoulder_aim)
	cfg.set_value("ui", "shoulder_tilt", shoulder_tilt)
	cfg.set_value("ui", "center_aim", center_aim)
	cfg.set_value("ui", "center_tilt", center_tilt)
	cfg.set_value("ui", "labels_hold", labels_hold)
	cfg.set_value("ui", "minimap", minimap)
	cfg.set_value("ui", "minimap_opacity", minimap_opacity)
	cfg.set_value("ui", "minimap_dim", minimap_dim)
	cfg.set_value("ui", "map_overlay", map_overlay)
	cfg.set_value("ui", "map_opacity", map_opacity)
	for field: String in VOLUMES:
		cfg.set_value("sound", field, get(field))
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "render_scale", render_scale)
	cfg.set_value("ui", "vsync", vsync)
	cfg.set_value("ui", "fps_limit", fps_limit)
	cfg.set_value("ui", "fps_limited", fps_limited)
	cfg.set_value("ui", "fps_custom", fps_custom)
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
	mouse_sensitivity = 1.0
	shoulder_aim = 0.0
	shoulder_tilt = 0.0
	center_aim = 0.12
	center_tilt = 14.0
	save()


## Everything in the options window and all window positions. Keys have their own button.
func reset_options() -> void:
	gore = true
	hide_helmet = false
	show_numbers = false
	show_fps = false
	third_person = false
	behind_centered = true
	labels_hold = false
	labels_shown = true
	minimap = true
	minimap_opacity = 0.85
	minimap_dim = 0.45
	map_overlay = true
	map_opacity = 0.75
	for field: String in VOLUMES:
		set(field, VOLUMES[field])
	fps_limited = false
	fps_limit = 60
	fps_custom = 0
	vsync = true
	window_mode = 0
	resolution = BASE_SIZE
	quality = 2
	render_scale = 1.0
	apply_display()
	windows = {}
	reset_camera()


## Frames per second the game may draw, 0 = no limit.
func max_fps() -> int:
	if not fps_limited:
		return 0
	return fps_custom if fps_custom > 0 else fps_limit


## Sizes offered for the window and the picture in the middle, largest first.
func resolutions() -> Array[Vector2i]:
	var screen := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)
	var result: Array[Vector2i] = [screen]
	for option in COMMON_SIZES:
		if option.x <= screen.x and option.y <= screen.y and option != screen:
			result.append(option)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y > b.x * b.y or (a.x * a.y == b.x * b.y and a.x > b.x))
	return result


func apply_display() -> void:
	Engine.max_fps = max_fps()
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var window := get_window()
	# Share of the screen's pixels the 3D picture is computed at.
	var picture := 1.0
	# Tests run in their own window and keep it.
	if path == "user://settings.cfg":
		var centered: bool = WINDOW_MODES[window_mode] == "centered"
		# The picture in the middle keeps the shape of the chosen resolution and fills
		# the height of the screen, the sides stay black. The 3D picture is computed
		# at the chosen resolution, the interface stays sharp.
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if centered else Window.CONTENT_SCALE_ASPECT_EXPAND
		window.content_scale_size = Vector2i(roundi(resolution.x * float(BASE_SIZE.y) / resolution.y), BASE_SIZE.y) if centered else BASE_SIZE
		if centered:
			var screen := Vector2(DisplayServer.screen_get_size(window.current_screen))
			var shown := minf(screen.x / window.content_scale_size.x, screen.y / window.content_scale_size.y) * BASE_SIZE.y
			picture = clampf(resolution.y / shown, 0.25, 1.0)
		match WINDOW_MODES[window_mode]:
			"window":
				if window.mode != Window.MODE_WINDOWED:
					window.mode = Window.MODE_WINDOWED
				var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
				var wanted := Vector2i(mini(resolution.x, screen.size.x), mini(resolution.y, screen.size.y))
				if window.size != wanted:
					window.size = wanted
					window.position = screen.position + (screen.size - wanted) / 2
			"borderless", "centered":
				if window.mode != Window.MODE_FULLSCREEN:
					window.mode = Window.MODE_FULLSCREEN
	var scale := render_scale * picture
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if scale < 0.99 and quality == 2 else Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = scale
	window.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], quality > 0)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][quality])
	quality_changed.emit()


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
