extends Main
## Multi-process session test, started by tests/run_net_test.sh.
## Binds to 127.0.0.1 only, so it never triggers a firewall prompt.

const PORT := 24599

var _failed := false
var _reason := "none"


func _ready() -> void:
	super()
	Net.session_ended.connect(func(reason: String) -> void: _reason = reason)
	var args := OS.get_cmdline_user_args()
	var role: String = args[0]
	Settings.player_name = role
	match role:
		"host": await _host()
		"mover": await _mover()
		"watcher", "watcher2": await _watcher()
		"extra": await _expect_rejection("error.full")
		"oldversion":
			ProjectSettings.set_setting("application/config/version", "0.0.0")
			await _expect_rejection("error.version")
		"solo": await _solo()
		"shot": await _shot(args[1])
		_: _check(false, "unknown role")
	print("%s: %s" % [role, "FAILED" if _failed else "OK"])
	get_tree().quit(1 if _failed else 0)


func _host() -> void:
	_check(Net.host(PORT, "127.0.0.1") == OK, "server starts")
	await _until(func() -> bool: return Net.players.size() == 4, 20.0, "four players join")
	var mover := _find("mover")
	if mover == null:
		return
	var start := mover.global_position
	await _until(func() -> bool: return mover.global_position.distance_to(start) > 3.0, 15.0, "host sees movement")
	await _until(func() -> bool: return mover.dodging, 10.0, "host sees dodge")
	await _until(func() -> bool: return Net.players.size() == 3, 15.0, "host notices a player leaving")
	_check(world.players.size() == 3, "left player is removed")
	await _wait(2.0)
	Net.leave()
	await _wait(0.5)


func _mover() -> void:
	await _join_and_fill()
	# Let the "extra" client try to enter the full server first.
	await _wait(5.0)
	var player := world.local_player()
	var start := player.global_position
	Input.action_press("move_right")
	await _wait(1.0)
	var walked := player.global_position.distance_to(start)
	_check(walked > 4.0 and walked < 7.0, "walks at run speed (%.1f m)" % walked)
	_press_dodge()
	await _wait(0.15)
	_check(player.dodging, "dodge starts")
	await _wait(0.4)
	_check(not player.dodging and player.dodge_cooldown > 1.0, "dodge ends and cools down")
	Input.action_release("move_right")
	_press_dodge()
	await _wait(0.1)
	_check(not player.dodging, "dodge is blocked by its cooldown")
	await _wait(2.0)
	Net.leave()
	await _wait(0.5)
	_check(menu != null and world == null, "leaving returns to the menu")


func _watcher() -> void:
	await _join_and_fill()
	var mover := _find("mover")
	if mover == null:
		return
	var start := mover.global_position
	await _until(func() -> bool: return mover.global_position.distance_to(start) > 3.0, 15.0, "client sees another client move")
	await _until(func() -> bool: return _reason != "none", 25.0, "host shutdown is noticed")
	_check(_reason == "error.disconnected", "reason is disconnected, got " + _reason)


func _expect_rejection(expected: String) -> void:
	Net.join("127.0.0.1", PORT)
	await _until(func() -> bool: return _reason != "none", 10.0, "rejected")
	_check(_reason == expected, "reason is %s, got %s" % [expected, _reason])


func _solo() -> void:
	for code: String in Lang.codes():
		for key: String in Lang.languages["en"]:
			_check(Lang.languages[code].has(key), "%s.txt has %s" % [code, key])
	var parsed: Dictionary = Lang.parse("﻿# c\nbroken line\na.b = x = y\n")
	_check(parsed == {"a.b": "x = y"}, "language parser skips broken lines")
	_check(Lang.t("no.such.key") == "no.such.key", "missing key is shown as is")
	Net.start_solo()
	await _wait(0.5)
	var player := world.local_player()
	_check(player != null and player.is_on_floor(), "solo player stands on the ground")
	# Run towards the map border: the player must stay inside.
	Input.action_press("move_right")
	await _wait(9.0)
	var pos := player.global_position
	_check(maxf(absf(pos.x), absf(pos.z)) < World.HALF_SIZE, "player stays on the map")
	_check(pos.y > -0.1, "player does not fall")


## Saves menu and game screenshots to a folder. Needs a real window.
func _shot(folder: String) -> void:
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("menu.png"))
	Net.start_solo()
	Net.players[2] = {"name": "Druh", "slot": 1}
	Net.player_joined.emit(2)
	await _wait(3.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("game.png"))
	print("fps: ", Engine.get_frames_per_second())


func _join_and_fill() -> void:
	Net.join("127.0.0.1", PORT)
	await _until(func() -> bool: return Net.active and Net.players.size() == 4, 15.0, "joined, four players")


func _find(player_name: String) -> Player:
	for id: int in Net.players:
		if Net.players[id].name == player_name:
			return world.players[id]
	_check(false, "player %s exists" % player_name)
	return null


func _press_dodge() -> void:
	Input.action_press("dodge")
	get_tree().create_timer(0.1).timeout.connect(Input.action_release.bind("dodge"))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(condition: Callable, timeout: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			_check(false, what)
			return
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("  FAIL: ", what)
