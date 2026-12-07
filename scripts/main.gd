class_name Main
extends Node
## Switches between the main menu and the game world.

var menu: MainMenu
var world: World
var hud: Hud
## Off in tests: the intro waits for the player.
static var intro := true
var _intro: IntroScreen


func _ready() -> void:
	UiCursor.show("normal")
	Net.session_started.connect(_show_world)
	Net.session_ended.connect(_show_menu)
	_show_menu("")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Net.leave()


func _show_world() -> void:
	if menu:
		menu.queue_free()
		menu = null
	world = World.new()
	add_child(world)
	hud = Hud.new()
	hud.world = world
	add_child(hud)
	if not Save.character.seen.has("intro"):
		# A new hero starts in the default view from above.
		Settings.third_person = false
		Settings.save()
		if intro:
			_play_intro()


## The story boards on the first entry of a character. The world runs on
## behind them, but the hero stands still and nobody greets them yet.
func _play_intro() -> void:
	var screen := IntroScreen.new()
	_intro = screen
	world.intro_playing = true
	screen.finished.connect(func() -> void:
		Save.character.seen["intro"] = true
		Save.mark_dirty()
		if is_instance_valid(world):
			world.intro_playing = false)
	add_child(screen)


func _show_menu(reason_key: String) -> void:
	get_tree().paused = false
	UiCursor.show("normal")
	if is_instance_valid(_intro):
		_intro.queue_free()
	if world:
		world.queue_free()
		hud.queue_free()
		world = null
		hud = null
	if menu == null:
		menu = MainMenu.new()
		add_child(menu)
	menu.show_result(reason_key)
