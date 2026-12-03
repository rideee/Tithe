extends Main
## Multi-process session test, started by tests/run_net_test.sh.
## Binds to 127.0.0.1 only, so it never triggers a firewall prompt.

const PORT := 24599

var _failed := false
var _reason := "none"


func _ready() -> void:
	super()
	Combat.waves_enabled = false
	Net.session_ended.connect(func(reason: String) -> void: _reason = reason)
	var args := OS.get_cmdline_user_args()
	var role: String = args[0]
	Settings.player_name = role
	Settings.hero = "rogue" if role in ["mover", "combat"] else "warrior"
	match role:
		"host": await _host()
		"mover": await _mover()
		"watcher", "watcher2": await _watcher()
		"extra": await _expect_rejection("error.full")
		"oldversion":
			ProjectSettings.set_setting("application/config/version", "0.0.0")
			await _expect_rejection("error.version")
		"solo": await _solo()
		"combat": await _combat()
		"waves": await _waves()
		"smooth": await _smooth()
		"look": await _look(args[1])
		"models": await _models(args[1])
		"crowd": await _crowd(args[1])
		"neck": await _neck(args[1])
		"zoom": await _zoom(args[1])
		"feet": await _feet()
		"trees": await _tree_fade(args[1])
		"shot": await _shot(args[1])
		_: _check(false, "unknown role")
	print("%s: %s" % [role, "FAILED" if _failed else "OK"])
	get_tree().quit(1 if _failed else 0)


func _host() -> void:
	_check(Net.host(PORT, "127.0.0.1") == OK, "server starts")
	# Present before anyone joins, so late joiners must receive it.
	var enemy_id := world.combat.spawn_enemy("thug", Vector3(20, 0.1, -20))
	await _until(func() -> bool: return Net.players.size() == 4, 20.0, "four players join")
	var mover := _find("mover")
	if mover == null:
		return
	var start := mover.global_position
	await _until(func() -> bool: return mover.global_position.distance_to(start) > 3.0, 15.0, "host sees movement")
	await _until(func() -> bool: return mover.dodging, 10.0, "host sees dodge")
	await _until(func() -> bool: return world.combat.enemies[enemy_id].life < 45.0, 10.0, "host accepts a client's arrow")
	var watcher := _find("watcher")
	world.combat.damage_player(watcher.id, 999.0)
	_check(watcher.downed, "player falls at zero life")
	await _until(func() -> bool: return not watcher.downed, 8.0, "watcher respawns on request")
	var fallen := _find("watcher2")
	world.combat.damage_player(fallen.id, 999.0)
	await _wait(0.5)
	_check(fallen.downed, "second watcher stays down without help")
	world.local_player().global_position = fallen.sim_position + Vector3(1, 0, 0)
	Input.action_press("interact")
	await _wait(3.0)
	Input.action_release("interact")
	_check(fallen.downed, "ordinary allies cannot revive")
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
	_check(not player.dodging and player.dodge_cooldown > 0.1, "dodge ends and cools down")
	Input.action_release("move_right")
	_press_dodge()
	await _wait(0.1)
	_check(not player.dodging, "dodge is blocked by its cooldown")
	_check(world.combat.enemies.size() == 1, "late joiner sees the enemy")
	var enemy: Enemy = world.combat.enemies.values()[0]
	# Walk up to the enemy and shoot until it is wounded.
	player.global_position = Vector3(12, 0.1, -20)
	var before := enemy.life
	Input.action_press("attack_secondary")
	var end := Time.get_ticks_msec() + 6000
	while enemy.life >= before and Time.get_ticks_msec() < end:
		var offset := enemy.global_position - player.global_position
		player.aim_override = atan2(-offset.x, -offset.z)
		await get_tree().process_frame
	Input.action_release("attack_secondary")
	_check(enemy.life < before, "client's arrow wounds the enemy")
	player.global_position = Vector3(0, 0.1, 4)
	await _wait(8.0)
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
	if world.local_player() and Settings.player_name == "watcher":
		await _until(func() -> bool: return world.local_player().downed, 15.0, "client sees its own fall")
		Input.action_press("interact")
		await _wait(0.2)
		Input.action_release("interact")
		await _until(func() -> bool: return not world.local_player().downed, 3.0, "client stands up in camp")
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


## Single-process combat rules: damage, resource, dodge, potion, respawn, enemy AI.
func _combat() -> void:
	Net.start_solo()
	await _wait(0.3)
	# The scripted fights need a strip of open ground.
	while world.scenery.obstacles.any(func(o: Vector3) -> bool:
			return absf(o.x) < 4.0 and o.z < -3.0 and o.z > -23.0):
		Net.leave()
		await _wait(0.1)
		Net.start_solo()
		await _wait(0.3)
	var combat := world.combat
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, -12)
	player.aim_override = 0.0
	var id := combat.spawn_enemy("knifer", Vector3(0, 0.1, -13.3))
	var behind := combat.spawn_enemy("knifer", Vector3(0, 0.1, -5))
	Input.action_press("attack_primary")
	await _until(func() -> bool: return not combat.enemies.has(id), 4.0, "daggers kill an enemy in front")
	Input.action_release("attack_primary")
	_check(combat.enemies.has(behind), "enemy out of reach survives")
	await _until(func() -> bool: return player.life < 90.0, 8.0, "enemy walks up and wounds the player")
	for enemy: Enemy in combat.enemies.values():
		combat._damage_enemy(enemy, 999.0, Vector3.FORWARD, 0.0, 1)
	_check(combat.enemies.is_empty(), "enemies die at zero life")

	player.sim_dodging = true
	var life := player.life
	combat.damage_player(1, 10.0)
	_check(player.life == life, "dodge avoids damage")
	player.sim_dodging = false
	combat.damage_player(1, 20.0)
	life = player.life
	Net.send_request("potion", [])
	await _wait(2.3)
	_check(player.life > life + 5.0 and player.potion_cooldown > 5.0, "potion heals and cools down")

	Input.action_press("attack_secondary")
	await _wait(2.0)
	Input.action_release("attack_secondary")
	_check(player.resource < 90.0, "bow uses focus (%.0f)" % player.resource)
	await _wait(3.0)
	_check(player.resource > 90.0, "focus comes back")

	combat.spawn_enemy("crossbowman", Vector3(0, 0.1, -20))
	life = player.life
	await _until(func() -> bool: return player.life < life, 12.0, "crossbow bolt hits a standing player")
	# A shooter must find a clear line when a tree stands in the way.
	for enemy: Enemy in combat.enemies.values():
		combat._damage_enemy(enemy, 999.0, Vector3.FORWARD, 0.0, 1)
	# Away from the safe camp and the map edge, with open ground around the tree.
	var candidates := world.scenery.trees.filter(func(entry: Dictionary) -> bool:
		var spot: Vector3 = entry.base
		var near := world.scenery.obstacles.filter(func(o: Vector3) -> bool: return Vector2(o.x - spot.x, o.z - spot.z).length() < 4.0)
		return spot.length() > 11.0 and maxf(absf(spot.x), absf(spot.z)) < 23.0 and near.size() == 1)
	if candidates.is_empty():
		print("  no lone tree on this map, skipped")
		candidates = [{"base": Vector3(0, 0, -14)}]
	var tree: Vector3 = candidates[0].base
	var outward := Vector3(tree.x, 0, tree.z).normalized()
	outward = outward.rotated(Vector3.UP, PI / 2.0)
	player.global_position = Vector3(tree.x, 0.1, tree.z) - outward * 1.5
	await _wait(0.2)
	combat._vitals[1].life = 90.0
	combat.spawn_enemy("crossbowman", Vector3(tree.x, 0.1, tree.z) - outward * 1.5 + outward.rotated(Vector3.UP, 0.02) * 5.0)
	await _until(func() -> bool: return combat._vitals[1].life < 90.0, 15.0, "crossbowman walks around a tree to shoot")
	combat.damage_player(1, 999.0)
	_check(player.downed, "player falls")
	for bad: Array in [[], ["primary"], ["life", 0.0], ["primary", NAN], [1, 2], ["primary", "x"]]:
		Net.send_request("attack", bad)
	Net.send_request("respawn", [])
	await _wait(0.3)
	_check(not player.downed and World.in_camp(player.global_position), "respawn returns to camp")

	_check(Data.enemy_life("thug", 1, 0) == 45.0, "base life")
	_check(Data.enemy_life("thug", 3, 1) == 135.0, "life scales with players and NG+")


func _waves() -> void:
	Combat.waves_enabled = true
	Net.start_solo()
	await _wait(2.0)
	var combat := world.combat
	_check(combat.wave == 1 and combat.enemies.size() == 8, "first wave has 8 enemies")
	await _wait(6.0)
	for enemy: Enemy in combat.enemies.values():
		var pos := enemy.global_position
		_check(pos.y > -0.2 and pos.y < 0.5 and not World.in_camp(pos), "enemy stands on the ground outside camp %s" % pos)
	_check(world.local_player().life == 140.0, "camp is safe")
	for enemy: Enemy in combat.enemies.values():
		combat._damage_enemy(enemy, 999.0, Vector3.FORWARD, 0.0, 1)
	await _wait(Combat.WAVE_DELAY + 0.5)
	_check(combat.wave == 2 and combat.enemies.size() == 10, "second wave is larger")


## Screenshots of a hero and an enemy behind a tree, and of a raised weapon.
func _look(folder: String) -> void:
	Net.start_solo()
	await _wait(0.5)
	var player := world.local_player()
	var tree: Dictionary = world.scenery.trees[0]
	# Straight behind the tree as seen from the camera.
	var away := -Vector3(world.camera.global_basis.z.x, 0, world.camera.global_basis.z.z).normalized()
	player.global_position = Vector3(tree.base.x, 0.1, tree.base.z) + away * 1.8
	player.aim_override = 0.0
	await _wait(0.8)
	_check(tree.faded and tree.amount > 0.7, "tree hiding the hero fades")
	get_viewport().get_texture().get_image().save_png(folder.path_join("tree.png"))
	player.global_position = Vector3(0, 0.1, -9)
	await _wait(0.8)
	_check(not tree.faded or tree.base.distance_to(player.global_position) < 8.0, "tree comes back")
	world.camera.distance = 9.0
	for i in 3:
		var id := world.combat.spawn_enemy(["thug", "knifer", "crossbowman"][i], Vector3(i * 1.6 - 1.6, 0.1, -11.5))
		world.combat.enemies[id].set_physics_process(false)
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("idle.png"))
	for enemy: Enemy in world.combat.enemies.values():
		enemy.play_attack(PI)
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("windup.png"))


## Frame rate with a full screen of fighting enemies. Needs a real window.
func _crowd(folder: String) -> void:
	var began := Time.get_ticks_msec()
	Net.start_solo()
	print("world loads in %d ms" % (Time.get_ticks_msec() - began))
	await _wait(1.0)
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, -10)
	began = Time.get_ticks_msec()
	for i in 30:
		var pos := Vector3(4 + (i % 3), 0.1, 0).rotated(Vector3.UP, i * TAU / 30) + player.global_position
		world.combat.spawn_enemy(["thug", "knifer", "crossbowman"][i % 3], pos)
	print("30 enemies appear in %d ms" % (Time.get_ticks_msec() - began))
	Input.action_press("attack_primary")
	var slowest := 0.0
	await _wait(0.3)
	var frames := 0
	began = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 4000:
		await get_tree().process_frame
		slowest = maxf(slowest, get_process_delta_time())
		frames += 1
		world.combat._vitals[1].life = 140.0
		if frames == 200:
			get_viewport().get_texture().get_image().save_png(folder.path_join("crowd.png"))
		elif frames == 205:
			# Ignore the time spent on saving the screenshot.
			slowest = 0.0
	print("average fps %d, slowest frame %.1f ms" % [frames / 4, slowest * 1000.0])


## Height of the lowest boot point for every character, standing and running.
func _feet() -> void:
	menu.hide()
	for entry: Dictionary in [Data.HEROES, Data.ENEMIES]:
		for kind: String in entry:
			var model := CharacterModel.new()
			add_child(model)
			model.build(entry[kind].look)
			for running: bool in [false, true]:
				var lowest := INF
				for frame in 260:
					model.animate(Vector3(0, 0, -5.5 if running else 0.0) * get_process_delta_time(), get_process_delta_time(), false)
					await get_tree().process_frame
					if frame < 160 or frame % 4 != 0:
						continue
					for mesh in model._meshes:
						if "Feet" in mesh.name:
							var baked := mesh.bake_mesh_from_current_skeleton_pose()
							var box := mesh.global_transform * baked.get_aabb()
							lowest = minf(lowest, box.position.y)
				print("%s %s: lowest boot point %.3f m" % [kind, "running" if running else "standing", lowest])
				_check(absf(lowest) < 0.03, "%s feet touch the ground" % kind)
			model.queue_free()


## Every kind of tree, solid (top row) and faded (bottom row).
func _tree_fade(folder: String) -> void:
	menu.hide()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("8a939c")
	add_child(holder)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(19, 7, 48)
	add_child(camera)
	camera.make_current()
	var scenery := Scenery.new()
	add_child(scenery)
	var column := 0
	for entry: Dictionary in Scenery.TREES:
		for variant in entry.names.size():
			for row in 2:
				var chance := 0.1 if entry == Scenery.TREES[0] else (0.7 if entry == Scenery.TREES[1] else 0.99)
				scenery._tree(Vector3(column * 3.2, 9.0 - row * 9.0, 0), chance, variant, 0.5, 0.0)
			scenery.fade_tree(scenery.trees[-1], World.TREE_FADE)
			column += 1
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("trees.png"))


## The same hero at several zoom levels, facing the camera.
func _zoom(folder: String) -> void:
	for hero: String in Data.HEROES:
		Settings.hero = hero
		Net.start_solo()
		await _wait(0.5)
		var player := world.local_player()
		player.global_position = Vector3(2.5, 0.1, 2.5)
		player.aim_override = GameCamera.YAW + PI - 0.3
		for zoom: float in [9.0, 6.5, GameCamera.MIN_DISTANCE]:
			world.camera.distance = zoom
			await _wait(1.2)
			get_viewport().get_texture().get_image().save_png(folder.path_join("z_%s_%d.png" % [hero, zoom]))
		Net.leave()


## Necks of all characters from the front and from above, as seen in the game.
func _neck(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 200, 0)
	sun.light_energy = 1.5
	stage.add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("ff00ff")
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color.WHITE
	holder.environment.ambient_light_energy = 0.7
	stage.add_child(holder)
	var camera := Camera3D.new()
	camera.fov = 22.0
	stage.add_child(camera)
	camera.make_current()
	var looks: Array = [Data.HEROES.warrior.look, Data.HEROES.rogue.look, Data.ENEMIES.thug.look,
			Data.ENEMIES.knifer.look, Data.ENEMIES.crossbowman.look]
	for i in looks.size():
		var model := CharacterModel.new()
		model.position.x = 1.4 - i * 0.7
		stage.add_child(model)
		model.build(looks[i])
	for view: Array in [["front", Vector3(0, 1.9, -5)], ["above", Vector3(0, 5, -4)], ["back", Vector3(0, 4, 4.5)]]:
		camera.position = view[1]
		camera.look_at(Vector3(0, 1.5, 0))
		await _wait(0.4)
		get_viewport().get_texture().get_image().save_png(folder.path_join("n_%s.png" % view[0]))


## Close-ups of every character in difficult poses.
func _models(folder: String) -> void:
	var stage := Node3D.new()
	add_child(stage)
	menu.hide()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	stage.add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("4a4f57")
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color.WHITE
	holder.environment.ambient_light_energy = 0.6
	stage.add_child(holder)
	var camera := Camera3D.new()
	camera.fov = 32.0
	camera.position = Vector3(0, 2.2, -9)
	camera.rotation = Vector3(-0.13, PI, 0)
	stage.add_child(camera)
	camera.make_current()
	var looks: Array = [Data.HEROES.warrior.look, Data.HEROES.rogue.look, Data.ENEMIES.thug.look,
			Data.ENEMIES.knifer.look, Data.ENEMIES.crossbowman.look]
	for shot: String in ["stand", "run", "strafe", "roll", "attack", "shoot", "dead"]:
		var models: Array[CharacterModel] = []
		for i in looks.size():
			var model := CharacterModel.new()
			model.position.x = 3.2 - i * 1.6
			stage.add_child(model)
			model.build(looks[i])
			models.append(model)
		if shot == "dead":
			for model in models:
				model.set_fallen(true)
				var limb := model.sever()
				limb.freeze = true
				limb.position.y += 0.6
				model.add_child(limb)
		for frame in 60:
			var delta := get_process_delta_time()
			for model in models:
				var step := Vector3.ZERO
				if shot == "run":
					step = Vector3(0, 0, -6) * delta
				elif shot == "strafe" or shot == "roll":
					step = Vector3(6, 0, 0) * delta
				model.animate(step, delta, shot == "roll" and frame == 25)
				if frame == 25 and shot == "attack":
					model.attack("melee", 0.4)
				elif frame == 25 and shot == "shoot":
					model.attack("arrow", 0.2)
			await get_tree().process_frame
		if shot == "dead":
			await _wait(1.5)
		get_viewport().get_texture().get_image().save_png(folder.path_join("m_%s.png" % shot))
		for model in models:
			model.queue_free()


## Measures how much the hero shakes on screen while running. Needs a real window.
func _smooth() -> void:
	Net.start_solo()
	await _wait(1.0)
	var player := world.local_player()
	player.aim_override = 0.0
	player.global_position = Vector3(0, 0.1, 8)
	await _wait(0.5)
	Input.action_press("move_right")
	await _wait(0.6)
	var label: Label3D = player.find_children("*", "Label3D", true, false)[0]
	var low := Vector2.INF
	var high := -Vector2.INF
	var last := world.camera.global_position
	var steps: Array[float] = []
	for i in 200:
		await RenderingServer.frame_post_draw
		steps.append(world.camera.global_position.distance_to(last))
		last = world.camera.global_position
		var point := world.camera.unproject_position(label.global_position)
		low = low.min(point)
		high = high.max(point)
	Input.action_release("move_right")
	var shake := (high - low).length()
	print("name tag moves by %.2f px while running, fps %d" % [shake, Engine.get_frames_per_second()])
	steps.pop_front()
	var average: float = steps.reduce(func(a: float, b: float) -> float: return a + b) / steps.size()
	var still := steps.filter(func(s: float) -> bool: return s < average * 0.25).size()
	var jumps := steps.filter(func(s: float) -> bool: return s > average * 2.0).size()
	print("camera step %.4f m, frozen frames %d, jumps %d of %d" % [average, still, jumps, steps.size()])
	_check(still + jumps < 10, "the world scrolls evenly")
	_check(shake < 0.5, "hero stays still on screen")


## Saves menu and game screenshots to a folder. Needs a real window.
func _shot(folder: String) -> void:
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("menu.png"))
	Net.start_solo()
	# A dummy second hero, hidden from the network code.
	Net.players[2] = {"name": "Druh", "slot": 1, "hero": "rogue"}
	Net.player_joined.emit(2)
	world.combat.remove_player(2)
	Net.players.erase(2)
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, -9)
	world.players[2].global_position = Vector3(-2, 0.1, -9)
	player.aim_override = 0.0
	for i in 5:
		world.combat.spawn_enemy(["thug", "knifer", "crossbowman"][i % 3], Vector3(i - 2, 0.1, -12.5))
	Input.action_press("attack_primary")
	await _wait(1.7)
	get_viewport().get_texture().get_image().save_png(folder.path_join("game.png"))
	await _wait(2.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("game2.png"))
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
