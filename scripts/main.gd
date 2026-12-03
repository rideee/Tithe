class_name Main
extends Node
## Switches between the main menu and the game world.

var menu: MainMenu
var world: World
var hud: Hud


func _ready() -> void:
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


func _show_menu(reason_key: String) -> void:
	get_tree().paused = false
	if world:
		world.queue_free()
		hud.queue_free()
		world = null
		hud = null
	if menu == null:
		menu = MainMenu.new()
		add_child(menu)
	menu.show_result(reason_key)
