extends Main
## Multi-process session test, started by tests/run_net_test.sh.
## Binds to 127.0.0.1 only, so it never triggers a firewall prompt.

const PORT := 24599
const OPEN_GROUND := Rect2(-5, -24, 10, 21)
## The network and solo checks walk and fight around the camp: no forest walls there.
const TEST_GROUND := Rect2(-24, -30, 48, 40)
const QUIT_FOLDER := "user://test_save_quit"

var _failed := false
var _reason := "none"


func _ready() -> void:
	# Window positions of the player must not change the layout, nor be saved over.
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	Settings.reset_options()
	Settings.map_shown = false
	Settings.windows = {}
	Settings.show_numbers = false
	Settings.show_fps = false
	Settings.camera_yaw = GameCamera.YAW
	Settings.camera_pitch = GameCamera.PITCH
	Settings.camera_distance = GameCamera.DEFAULT_DISTANCE
	Settings.third_person = false
	Settings.fps_limited = false
	Settings.vsync = true
	Settings.apply_display()
	# Starting up applied the real settings of the person running the tests: the
	# clicks of the tests need the window at the base size of the interface.
	var window := get_window()
	if DisplayServer.get_name() != "headless":
		window.mode = Window.MODE_WINDOWED
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		window.content_scale_size = Settings.BASE_SIZE
		window.size = Settings.BASE_SIZE
	Settings.hide_helmet = false
	Settings.keys = Settings.DEFAULT_KEYS.duplicate(true)
	Settings.apply_keys()
	# Never touch the real saves of the person running the tests.
	Save.folder = "user://test_save_%d" % OS.get_process_id()
	super()
	Combat.packs_enabled = false
	Data.enemy_life_scale = 1.0
	Data.enemy_damage_scale = 1.0
	Net.session_ended.connect(func(reason: String) -> void: _reason = reason)
	var args := OS.get_cmdline_user_args()
	var role: String = args[0]
	if role in ["host", "mover", "watcher", "watcher2", "extra", "oldversion", "solo", "skills", "quit_write", "quit_check"]:
		Scenery.clear_area = TEST_GROUND
	# The scripted fights happen near the fire, so only its square counts as the safe village.
	if role not in ["packs", "forest", "village", "chests", "welcome", "welcome_look", "field_foes", "cellar"]:
		var fire := Village.campfire()
		World.camp_area = Rect2(fire.x - 6.0, fire.z - 6.0, 12, 12)
	# The monk at the gate would start talking in the middle of other tests.
	World.greetings = role in ["village", "welcome", "welcome_look"]
	Main.intro = role == "welcome"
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
		"items": await _items()
		"skills": await _skills()
		"check_saves":
			# Loads a COPY of real saves (folder user://test_save_copy) and reports what is in it.
			_delete_folder(Save.folder)
			Save.folder = "user://test_save_copy"
			for saved in Save.list_characters():
				var raw := Save._read(Save._character_path(saved.id))
				_check(Save.open(saved.id), "character opens")
				_check(Save.inventory.equipment.size() == raw.equipment.size(), "all worn items are kept")
				_check(Save.inventory.bag.size() == raw.bag.size() + (0 if raw.get("held", {}).is_empty() else 1), "all bag items are kept")
				print("%s: level %d, worn %d, bag %d, stash %d, stats %s" % [saved.hero, Save.character.build.level, Save.inventory.equipment.size(), Save.inventory.bag.size(), Save.stash.size(), Save.character.build.stats])
				for slot: String in Save.inventory.equipment:
					var item: Dictionary = Save.inventory.equipment[slot]
					print("  %s %s level %d needs %s, %s" % [slot, item.base, item.level, Items.requirement(item), "ok" if Items.meets(item, Save.character.build) else "INACTIVE"])
		"legend": await _legend(args[1])
		"thrust": await _thrust(args[1])
		"skill_look": await _skill_look(args[1])
		"quit_write": await _quit_write()
		"quit_check":
			_delete_folder(Save.folder)
			Save.folder = QUIT_FOLDER
			_check(Save.list_characters().size() == 1 and Save.open(Save.list_characters()[0].id), "character was saved on quitting")
			_check(Save.character.get("gold", 0) == 77 and Save.stash.size() == 1, "gold and stash were saved on quitting")
			# Deleting: never the character in use; a deleted one leaves the list.
			var kept: String = Save.character.id
			_check(not Save.delete_character(kept), "the character in use cannot be deleted")
			var spare := Save.create_character("Spare", "rogue")
			_check(Save.list_characters().size() == 2 and Save.delete_character(spare), "a character can be deleted")
			_check(Save.list_characters().size() == 1 and Save.list_characters()[0].id == kept, "the deleted character is gone")
		"windows": await _windows(args[1])
		"packs": await _packs()
		"cellar": await _cellar(args[1] if args.size() > 1 else "")
		"chests": await _chests(args[1] if args.size() > 1 else "")
		"village": await _village(args[1] if args.size() > 1 else "")
		"welcome": await _welcome()
		"welcome_look": await _welcome_look(args[1])
		"field_foes": await _field_foes(args[1])
		"village_look": await _village_look(args[1])
		"smooth": await _smooth()
		"look": await _look(args[1])
		"models": await _models(args[1])
		"beasts": await _beasts(args[1])
		"legend_look": await _legend_look(args[1])
		"daggers": await _daggers(args[1] if args.size() > 1 else "")
		"grips": await _grips(args[1] if args.size() > 1 else "")
		"crowd": await _crowd(args[1])
		"details": await _details(args[1])
		"shimmer": await _shimmer(args[1])
		"fireside": await _fireside(args[1])
		"twist": await _twist(args[1])
		"neck": await _neck(args[1])
		"zoom": await _zoom(args[1])
		"feet": await _feet()
		"trees": await _tree_fade(args[1])
		"shot": await _shot(args[1])
		"forest": await _forest(args[1])
		"sky": await _sky(args[1])
		"perf": await _perf(Vector3.INF)
		"swarm": await _swarm()
		_: _check(false, "unknown role")
	print("%s: %s" % [role, "FAILED" if _failed else "OK"])
	Save.close()
	_delete_folder(Save.folder)
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)
	get_tree().quit(1 if _failed else 0)


func _exit_tree() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))


func _delete_folder(path: String) -> void:
	if not path.begins_with("user://test_save_") or not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_delete_folder_content(path.path_join(sub))
	_delete_folder_content(path)


func _delete_folder_content(path: String) -> void:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _host() -> void:
	_check(Net.host(PORT, "127.0.0.1") == OK, "server starts")
	# Present before anyone joins, so late joiners must receive it.
	var enemy_id := world.combat.spawn_enemy("thug", Vector3(20, 0.1, -20))
	await _until(func() -> bool: return Net.players.size() == 4, 20.0, "four players join")
	var mover := _find("mover")
	if mover == null:
		return
	var start := mover.global_position
	# The host's own portal must be visible to clients and usable by them.
	Net.send_event("portal_open", [1, Vector3(5, 0, -12), Vector3(4, 0.1, -12), Village.campfire() + Portals.CAMP_SPOTS[0]])
	world.loot.place(Items.create("war_axe"), Vector3(0, 0, 3), 0)
	world.loot.place(Items.create("silver_ring"), Vector3(0, 0, 3.5), mover.id)
	_check(world.loot.visible_items.size() == 1, "host does not see another player's loot")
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
	await _until(func() -> bool: return world.loot.visible_items.is_empty(), 20.0, "shared item disappears when taken")
	await _until(func() -> bool: return mover.equipment.has("ring"), 5.0, "host sees the ring put on by the mover")
	await _until(func() -> bool: return mover.build.level > 1 and mover.build.skills.has("multishot"), 5.0, "host sees the level and skill of a client")
	await _until(func() -> bool: return world.combat._vitals[mover.id].skill_ready.has("multishot"), 5.0, "host accepts a client's skill")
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
	_check(world.portals.has_portal(1), "client sees the host's portal")
	player.global_position = Vector3(5, 0.1, -11)
	await _wait(0.5)
	world.portals.use(1, false)
	await _until(func() -> bool: return World.in_camp(player.global_position), 3.0, "client uses the host's portal")
	await _wait(0.4)
	world.portals.use(1, true)
	await _until(func() -> bool: return player.global_position.z < -10.0, 3.0, "client returns through it")
	_check(world.portals.has_portal(1), "somebody else's return does not close it")
	player.global_position = Vector3(0, 0.1, 4)
	await _wait(0.6)
	_check(world.loot.visible_items.size() == 2, "mover sees shared and private loot")
	for id: int in world.loot.visible_items.keys():
		world.loot.take(id)
	await _until(func() -> bool: return Save.inventory.bag.size() == 2, 3.0, "both items reach the bag")
	for entry: Dictionary in Save.inventory.bag.duplicate():
		Save.inventory.quick_wear(entry)
	_check(Save.inventory.equipment.has("ring"), "ring is worn")
	_check(Save.inventory.equipment.weapon.base != "war_axe", "rogue cannot wear an axe")
	Save.add_xp(200.0)
	Save.spend_skill("multishot")
	await _wait(0.4)
	_check(player.build.skills.has("multishot"), "host confirms the skill")
	world.local_player().resource = 100.0
	_check(player.use_skill("multishot"), "client uses a skill")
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
	_check(world.loot.visible_items.size() == 1, "watcher sees only the shared item")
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
	_check(world.map.bounds().has_point(Vector2(pos.x, pos.z)), "player stays on the map")
	_check(pos.y > -0.1, "player does not fall")


## Single-process combat rules: damage, resource, dodge, potion, respawn, enemy AI.
func _combat() -> void:
	# The scripted fights need a strip of open ground.
	Scenery.clear_area = OPEN_GROUND
	Net.start_solo()
	await _wait(0.3)
	var combat := world.combat
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, -12)
	player.aim_override = 0.0
	var id := combat.spawn_enemy("knifer", Vector3(0, 0.1, -13.3))
	var behind := combat.spawn_enemy("knifer", Vector3(0, 0.1, -5))
	# The rogue is a woman: shouts about her say "her", not "him".
	for attempt in 12:
		combat.say(combat.enemies[id], "shout.alarm", Net.my_id())
		await get_tree().process_frame
		var heard: String = combat.enemies[id]._speech.text
		_check(heard != Lang.t("shout.alarm_4") and not heard.contains(" go!"), "a shout about the rogue does not call her him: " + heard)
	# Polish dialogs speak to her as a woman.
	var language := Lang.current
	Lang.current = "pl"
	_check(Lang.t("dialog.smith.hello").ends_with("trafiłaś."), "the smith greets the rogue as a woman")
	_check(Lang.t("dialog.monk.returned", {"gold": 5}).begins_with("Wróciłaś."), "the monk thanks the rogue as a woman")
	Lang.current = language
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
	_check(player.life > life + 5.0 and player.potion_cooldown > 1.0, "potion heals and cools down")

	Input.action_press("attack_secondary")
	await _wait(2.0)
	Input.action_release("attack_secondary")
	_check(player.resource < 90.0, "bow uses focus (%.0f)" % player.resource)
	var focus_before := player.resource
	await _wait(3.0)
	_check(player.resource > focus_before + 8.0, "focus comes back")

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
		var walls := world.scenery.walls.filter(func(wall: Array) -> bool:
			return Geometry3D.get_closest_point_to_segment(Vector3(spot.x, 0, spot.z), wall[0], wall[1]).distance_to(Vector3(spot.x, 0, spot.z)) < 3.5)
		return spot.length() > 11.0 and spot.length() < 45.0 and near.size() == 1 and walls.is_empty())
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


## The forest layout and its enemy groups, woken by a hero coming near.
func _packs() -> void:
	Combat.packs_enabled = true
	Net.start_solo()
	await _wait(0.5)
	var map := world.map
	_check(map.depth.size() == map.kinds.size(), "every part of the forest can be reached from the village")
	_check(map.path.back().y >= ForestMap.MIN_ROWS and map.kinds[map.path.back()] == "end", "the path leads north to its end")
	var again := ForestMap.new(_seeded(Net.world_seed))
	_check(again.gaps == map.gaps and again.kinds == map.kinds, "the same seed gives the same forest")
	_check(map.levels_at(Vector3.ZERO) == Vector2i(1, 1), "the village is level 1")
	var deepest: Vector2i = map.path.back()
	_check(map.levels_at(ForestMap.center(deepest)) == map.levels_at(ForestMap.center(map.path[1])) and map.levels_at(ForestMap.center(deepest)) == Vector2i(1, ForestMap.MAX_LEVEL),
			"the whole forest shares its enemy levels")
	var rolled := {}
	for i in 200:
		rolled[world.combat.place_level(ForestMap.center(map.path[1]))] = true
	_check(rolled.keys().all(func(level: int) -> bool: return level >= 1 and level <= ForestMap.MAX_LEVEL) and rolled.size() == ForestMap.MAX_LEVEL,
			"enemies by the village may roll any level of the forest: %s" % [rolled.keys()])
	# The fields lie beyond the end of the path, behind a fence with a gap.
	var field_cells := map.all_cells().filter(func(cell: Vector2i) -> bool: return map.area[cell] == "fields")
	_check(field_cells.size() >= ForestMap.FIELD_ROWS * 2, "the fields have parts: %d" % field_cells.size())
	_check(map.joined(deepest, map.field_entry) and map.area[map.field_entry] == "fields", "the end of the path opens to the fields")
	_check(again.area == map.area and again.barn == map.barn, "the same seed gives the same fields")
	_check(again.cellar.rooms == map.cellar.rooms and again.cellar.doors == map.cellar.doors, "the same seed gives the same cellar")
	_check(map.cellar.rooms.size() >= DungeonMap.ROOMS[0] and map.cellar.rooms.size() <= DungeonMap.ROOMS[1], "the cellar has five or six rooms")
	_check(map.cellar.has_point(map.cellar.entrance) and map.cellar.has_point(map.cellar.ledger), "the cellar entrance and ledger stand inside rooms")
	_check(map.kinds[map.barn] == "barn" and map.barn.y == ForestMap.ROWS + ForestMap.FIELD_ROWS - 1, "the tithe barn stands in the far row")
	_check(map.road.front() == Vector2i.ZERO and map.road.back() == map.barn, "the trail leads to the barn")
	_check(field_cells.all(func(cell: Vector2i) -> bool: return map.levels_at(ForestMap.center(cell)) == Vector2i(ForestMap.FIELD_LEVEL, ForestMap.FIELD_MAX_LEVEL)),
			"all the fields have enemies of level 4 to 6")
	_check(map.area_at(ForestMap.center(map.barn)) == "fields" and map.area_at(ForestMap.center(deepest)) == "forest", "places know their area")
	_check(map.waypoints().any(func(point: Dictionary) -> bool: return point.id == "fields"), "the fields have a waypoint")
	_check(not map.fences().is_empty(), "fences part the fields")
	var collector_packs := map.packs.filter(func(pack: Dictionary) -> bool: return pack.get("style", "") == "collector")
	_check(collector_packs.size() == 1 and collector_packs[0].cell == map.barn, "the tax collector waits at the barn")
	_check(map.packs.all(func(pack: Dictionary) -> bool: return pack == collector_packs[0] or pack.get("cellar", false) or pack.pos.distance_to(map.barn_spot) > ForestMap.BARN_QUIET), "no other group stands near the collector")
	_check(collector_packs[0].size == 1 and ForestMap.pack_kinds(collector_packs[0], 1) == ["collector"], "the collector waits alone")
	# Groups wait in the big parts of the forest, none of them in the camp.
	var gate := ForestMap.GATE + Vector3(0, 0.1, 2.5)
	world.local_player().global_position = gate
	await _wait(1.0)
	_check(world.local_player().life == world.local_player().totals.max_life, "camp is safe")
	# Deep in, groups of the forest and the fields wake at once: the hero must live to see them.
	world.combat.dev["god"] = true
	# The map is random, so the nearest group may be farther than the gate's reach:
	# walk towards it until it is just within reach.
	var open := map.packs.filter(func(pack: Dictionary) -> bool: return pack.get("style", "") != "ambush")
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_to(gate) < b.pos.distance_to(gate))
	var nearest: Dictionary = open[0]
	var reach := Combat.WAKE_RANGE - 4.0
	if nearest.pos.distance_to(gate) > reach:
		var toward: Vector3 = (gate - nearest.pos) * Vector3(1, 0, 1)
		world.local_player().global_position = nearest.pos + toward.normalized() * reach + Vector3(0, 0.1, 0)
	var combat := world.combat
	await _until(func() -> bool: return not combat.enemies.is_empty(), 3.0, "groups next to the camp wake up")
	_check(nearest.spawned, "the nearest group wakes up")
	for enemy: Enemy in combat.enemies.values():
		_check(enemy.global_position.distance_to(Vector3.ZERO) > 12.0, "groups stand outside the camp")
	# Hidden groups only jump out at a hero who comes close.
	var far := map.packs.filter(func(pack: Dictionary) -> bool: return pack.cell == deepest and pack.get("style", "") != "ambush")
	_check(far.all(func(pack: Dictionary) -> bool: return not pack.spawned), "far groups sleep")
	var player := world.local_player()
	player.global_position = ForestMap.center(deepest) + Vector3(0, 0.1, 0)
	await _wait(4.0)
	_check(far.all(func(pack: Dictionary) -> bool: return pack.spawned), "groups wake up when a hero comes")
	_check(combat.enemies.values().all(func(enemy: Enemy) -> bool:
			var levels := map.levels_at(enemy.global_position)
			return enemy.level >= levels.x and enemy.level <= levels.y), "enemies have the levels of their area")
	for enemy: Enemy in combat.enemies.values():
		var pos := enemy.global_position
		_check(pos.y > -0.2 and pos.y < 0.6, "enemy stands on the ground %s" % pos)
	# Enemies far from every hero sleep and wake when one comes back.
	await _wait(1.2)
	var behind := combat.enemies.values().filter(func(enemy: Enemy) -> bool:
			return enemy.global_position.distance_to(player.global_position) > Enemy.SLEEP_DISTANCE + 5.0)
	var by_hero := combat.enemies.values().filter(func(enemy: Enemy) -> bool:
			return enemy.global_position.distance_to(player.global_position) < 30.0)
	_check(not behind.is_empty() and behind.all(func(enemy: Enemy) -> bool: return enemy.asleep and not enemy._model.visible),
			"enemies left far behind sleep: %s" % [behind.map(func(enemy: Enemy) -> String:
				return "%s asleep %s shown %s" % [enemy.kind, enemy.asleep, enemy._model.visible])])
	_check(not by_hero.is_empty() and by_hero.all(func(enemy: Enemy) -> bool: return not enemy.asleep), "enemies by the hero are awake")
	_check(not behind.is_empty() and not hud.minimap._sees(behind[0]), "the map does not show enemies far away")
	if not behind.is_empty():
		var sleeper: Enemy = behind[0]
		# Close, so no fence of the fields stands between them.
		player.global_position = sleeper.global_position + Vector3(0, 0.1, 4)
		await _wait(1.2)
		_check(not is_instance_valid(sleeper) or (not sleeper.asleep and sleeper._model.visible), "a sleeper wakes when the hero comes back")
		await _until(func() -> bool: return not is_instance_valid(sleeper) or hud.minimap._sees(sleeper), 2.5, "the map shows an enemy in sight near the hero")
	# The tax collector wakes alone before the barn.
	player.global_position = collector_packs[0].pos + Vector3(0, 0.1, 10)
	await _until(func() -> bool: return combat.enemies.values().any(func(enemy: Enemy) -> bool: return enemy.kind == "collector"), 4.0, "the tax collector comes out")
	var collector: Array = combat.enemies.values().filter(func(enemy: Enemy) -> bool: return enemy.kind == "collector")
	_check(not collector.is_empty() and collector[0].level >= ForestMap.FIELD_LEVEL, "the collector is a field enemy")
	await _wait(0.5)
	_check(not collector.is_empty() and combat.enemies.values().all(func(enemy: Enemy) -> bool: return enemy == collector[0] or enemy.pack != collector[0].pack),
			"no escort comes out with the collector")
	if not collector.is_empty():
		# His fire aura burns a hero near him, through a raised shield too; his
		# whirlwind hits all around him but not far.
		var boss: Enemy = collector[0]
		var v: Dictionary = combat._vitals[1]
		v.life = v.totals.max_life
		var god: bool = combat.dev.get("god", false)
		combat.dev.god = false
		player.sim_position = boss.global_position + Vector3(1.5, 0, 0)
		v.blocking = true
		combat._burn_left = 0.0
		combat._burn_by_auras(0.0)
		v.blocking = false
		_check(v.life < v.totals.max_life, "the collector's fire aura burns a hero near him")
		var burned: float = v.life
		player.sim_position = boss.global_position + Vector3(6.0, 0, 0)
		combat._burn_left = 0.0
		combat._burn_by_auras(0.0)
		combat.enemy_whirl_hit(boss)
		_check(v.life == burned, "neither his aura nor his whirlwind reach far")
		player.sim_position = boss.global_position + Vector3(0, 0, 2.0)
		combat.enemy_whirl_hit(boss)
		_check(v.life < burned, "his whirlwind hits a hero near him")
		boss.play_spin(0.8)
		_check(boss._model._spin_left > 0.0, "the collector spins like a warrior")
		_check(Lang.has("shout.collector_1") and Lang.has("shout.collector_taunt_1"), "the collector has his own words")
		v.life = v.totals.max_life
		combat.dev.god = god
		DevTools.tune("drop_items", 100.0)
		for i in 20:
			combat._drop_worn(collector[0], collector[0].global_position)
		_check(world.loot._ground.values().any(func(entry: Dictionary) -> bool: return entry.item.get("unique", "") == "tithe_taker"),
				"the collector's own legendary sword can fall from him")
		DevTools.tuning = DevTools.defaults()
	var field_packs := map.packs.filter(func(pack: Dictionary) -> bool: return pack.get("fields", false) and pack.style == "group")
	_check(field_packs.is_empty() or range(40).any(func(_i: int) -> bool: return "soldier" in ForestMap.pack_kinds(field_packs[0], 4)),
			"groups of the fields have men-at-arms")
	_check(ForestMap.pack_kinds({"style": "bulls"}, 2).all(func(kind: String) -> bool: return kind == "bull"), "bulls run in ones and twos")
	await _wait(0.8)
	_check(hud._announced.has("fields") and hud._announced.has("forest"), "entering the forest and the fields shows their names: %s" % [hud._announced.keys()])
	world.combat.dev["god"] = false


## The first modular dungeon: deterministic layout, real entry/exit requests,
## enemies below ground and the persistent ledger clue. A folder adds screenshots.
func _cellar(folder: String) -> void:
	var layouts_ok := true
	for seed in 64:
		var layout := DungeonMap.new(seed * 7919, Vector3(120, 0, -360))
		var reached := {Vector2i.ZERO: true}
		var queue: Array[Vector2i] = [Vector2i.ZERO]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			for step: Vector2i in DungeonMap.STEPS:
				var next := cell + step
				if layout.doors.has(DungeonMap._key(cell, next)) and not reached.has(next):
					reached[next] = true
					queue.append(next)
		layouts_ok = layouts_ok and reached.size() == layout.rooms.size() and layout.exit.is_finite() \
				and layout.has_point(layout.entrance) and layout.has_point(layout.ledger)
	_check(layouts_ok, "64 cellar seeds connect every room and keep their destinations finite")
	Combat.packs_enabled = true
	Net.start_solo()
	await _wait(0.6)
	var player := world.local_player()
	player.global_position = world.map.cellar.outside
	await _wait(0.2)
	Net.send_request("cellar", [true])
	await _wait(0.8)
	_check(world.map.area_at(player.global_position) == "cellar" and absf(player.global_position.y + DungeonMap.DEPTH) < 1.0,
			"the barn hatch takes the hero below ground")
	_check(world.dungeon.walls == world.map.cellar.walls and not world.dungeon.walls.is_empty(), "cellar walls are built from the layout")
	_check(hud.health._nearby_boss() == null, "a boss on the surface has no bar in the cellar")
	# Walk the real CharacterBody3D through both sides of every doorway. Enemies
	# are not obstacles in this geometry check; walls and furniture still are.
	world.combat.dev["god"] = true
	player.collision_mask = 1
	player.set_physics_process(false)
	player.floor_snap_length = 0.3
	var passages_ok := true
	for key: String in world.map.cellar.doors:
		var cells := key.split("|")
		var a := DungeonScenery._cell(cells[0])
		var b := DungeonScenery._cell(cells[1])
		var from := world.map.cellar.center(a)
		var to := world.map.cellar.center(b)
		var direction := (to - from).normalized()
		var middle := (from + to) / 2.0
		for sign_value in [-1.0, 1.0]:
			player.global_position = middle - direction * 2.6 * sign_value + Vector3.UP * 0.1
			player.velocity = Vector3.ZERO
			await get_tree().physics_frame
			for step in 84:
				player.velocity = direction * sign_value * 4.0 + Vector3.DOWN
				player.move_and_slide()
				await get_tree().physics_frame
			var expected: Vector3 = to if sign_value > 0.0 else from
			var crossed: bool = Vector2(player.global_position.x - expected.x, player.global_position.z - expected.z).length() < 4.0
			if not crossed:
				print("Blocked doorway %s direction %s: %s -> %s" % [key, sign_value, middle, player.global_position])
				for hit in player.get_slide_collision_count():
					var collision := player.get_slide_collision(hit)
					var body := collision.get_collider() as StaticBody3D
					var box := body.get_child(0).shape as BoxShape3D
					print("  collider: %s at %s, body %s, rotation %s, size %s" % [body.get_path(), collision.get_position(), body.global_position, body.rotation, box.size if box else Vector3.INF])
			passages_ok = passages_ok and crossed
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	_check(passages_ok, "the hero can physically cross every cellar doorway in both directions")
	player.global_position = world.map.cellar.entrance
	player.collision_mask = 1 | 4
	hud.loot_labels._use({"kind": "ledger", "pos": world.map.cellar.ledger, "reach": 2.5, "height": 0.7})
	_check(player._action_block_left > 0.0 and player._attack_cooldown <= 0.0, "an interaction consumes its click without starting an attack")
	if not folder.is_empty():
		get_viewport().get_texture().get_image().save_png(folder.path_join("cellar_entry.png"))
	player.global_position = world.map.cellar.ledger + Vector3(0, 0.05, 1.4)
	await _wait(1.5)
	_check(world.combat.enemies.values().any(func(enemy: Enemy) -> bool: return enemy.global_position.y < -DungeonMap.DEPTH / 2.0),
			"the cellar guards wake below ground")
	var guards := world.combat.enemies.values().filter(func(enemy: Enemy) -> bool: return enemy.global_position.y < -DungeonMap.DEPTH / 2.0)
	if not guards.is_empty():
		var guard: Enemy = guards[0]
		Input.warp_mouse(world.camera.unproject_position(guard.visual_position() + Vector3.UP * 0.9))
		hud.health._process(0.0)
		_check(hud.health._target == guard, "an ordinary enemy's top health bar appears under the pointer")
		Input.warp_mouse(Vector2(2, 2))
		await _wait(0.5)
		_check(hud.health._target == null and not hud.health.aimed(), "an ordinary enemy's top health bar disappears after aiming away")
	Net.send_request("ledger", [])
	await _wait(0.3)
	_check(Save.character.seen.has("tithe_ledger"), "reading the ledger saves the clue")
	_check(hud.windows.partner.get("kind", "") == "ledger" and hud.windows._page == "note" and Lang.has("dialog.ledger.note"),
			"the ledger opens as a readable document about the inflated tithe and the Order's army")
	hud.windows._choose({"text": "dialog.ledger.close"})
	_check(Quests.goal("collector") == "quest.collector.goal_kill", "the ledger advances the collector's goal")
	Save.character.quests["collector"] = Quests.KILLED
	world.read_ledger()
	_check(Quests.goal("collector") == "quest.collector.goal_return", "reading the clue after killing the collector never reverses his quest")
	# The reward chest is a real interaction and pays this hero only once.
	player.global_position = world.map.cellar.reward + Vector3(0, 0.1, 1.5)
	await _wait(0.3)
	var gold_before: int = Save.character.gold
	var loot_before: int = world.loot._ground.size()
	hud.loot_labels._use({"kind": "cellar_chest", "pos": world.map.cellar.reward, "reach": 2.4, "height": 1.2})
	_check(player._action_block_left > 0.0 and player._attack_cooldown <= 0.0, "clicking the cellar chest consumes the attack press")
	await _wait(0.3)
	_check(not world.interactables.any(func(target: Dictionary) -> bool: return target.kind == "cellar_chest") \
			and world.dungeon._reward_chest.has_meta("open"), "using the cellar chest opens its lid and removes the repeated prompt")
	_check(world.loot._ground.size() == loot_before + 3 and Save.character.gold > gold_before, "the cellar chest gives three items and gold")
	var paid_gold: int = Save.character.gold
	world.combat._open_cellar_chest(1)
	_check(world.loot._ground.size() == loot_before + 3 and Save.character.gold == paid_gold, "the same hero cannot open the cellar chest twice")
	# Ground items use the same passage guard as supplies, including player drops.
	var clear_loot := true
	for key: String in world.map.cellar.doors:
		var pair := key.split("|")
		var middle := (world.map.cellar.center(DungeonMap._cell(pair[0])) + world.map.cellar.center(DungeonMap._cell(pair[1]))) / 2.0
		var id := world.loot.place(Items.roll(5, _seeded(100)), middle, 1)
		var moved: Vector3 = world.loot._ground[id].pos
		clear_loot = clear_loot and Vector2(moved.x - middle.x, moved.z - middle.z).length() >= 2.5
	var ladder := world.map.cellar.entrance - Vector3(0, 0.1, 2.0)
	var ladder_id := world.loot.place(Items.roll(5, _seeded(101)), ladder, 1)
	var ladder_drop: Vector3 = world.loot._ground[ladder_id].pos
	clear_loot = clear_loot and Vector2(ladder_drop.x - ladder.x, ladder_drop.z - ladder.z).length() >= 2.0
	_check(clear_loot, "every cellar ground item is moved out of doorways and away from the ladder")
	if not folder.is_empty():
		get_viewport().get_texture().get_image().save_png(folder.path_join("cellar_ledger.png"))
	player.global_position = world.map.cellar.entrance - Vector3(0, 0.1, 2.0)
	await _wait(0.2)
	Net.send_request("cellar", [false])
	await _wait(0.5)
	_check(world.map.area_at(player.global_position) == "fields" and player.global_position.y > -0.5,
			"the ladder returns the hero to the fields")
	var exit_offset := Vector2(player.global_position.x - world.map.cellar.exit.x, player.global_position.z - world.map.cellar.exit.z).length()
	if exit_offset >= 1.5:
		print("Unexpected surface exit: %s instead of a safe spot near %s" % [player.global_position, world.map.cellar.exit])
	_check(exit_offset < 1.5, "the ladder uses the canonical safe surface exit")
	player.begin_transition()
	var frozen := player.global_position
	player.velocity = Vector3.RIGHT * 8.0
	player._simulate(0.1)
	_check(player.transitioning and player.global_position == frozen and player.velocity == Vector3.ZERO,
			"a pending area change freezes the hero and all actions")
	player.end_transition()
	_check(DevTools.GROUPS.travel == ["teleport"] and not DevTools.ACTIONS.any(func(action: String) -> bool: return action.begins_with("tp_")),
			"the main testing panel has only one teleport button")
	hud.windows.toggle_dev()
	await _wait(0.1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = hud.windows._dev_rect(DevTools.ACTIONS.find("teleport")).get_center()
	Input.warp_mouse(click.position)
	if not hud.windows.owns_mouse():
		print("Teleport click is outside the testing UI: %s dev=%s rect=%s mouse=%s paused=%s windows=%s" % [click.position, hud.windows.dev_open, hud.windows._dev_rect(DevTools.ACTIONS.find("teleport")), hud.windows.get_local_mouse_position(), get_tree().paused, hud.windows._order])
	hud.windows._unhandled_input(click)
	_check(hud.windows.travel_open and hud.windows._is_window_open("travel"), "the teleport button opens its destination window")
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = hud.windows._travel_row(0).get_center()
	Input.warp_mouse(click.position)
	hud.windows._unhandled_input(click)
	await _wait(0.2)
	_check(not hud.windows.travel_open and not hud.windows.dev_open and player.global_position.distance_to(World.spawn_point(0)) < 0.3,
			"choosing a destination teleports and closes both testing windows")
	var destinations := ["camp", "gate", "end", "fields", "barn", "cellar", "ledger"]
	var travel_ok := true
	for destination: String in destinations:
		DevTools.run("tp_" + destination, world)
		await _wait(0.2)
		var expected := Vector3.INF
		match destination:
			"camp": expected = World.spawn_point(0)
			"gate": expected = ForestMap.GATE + Vector3(0, 0.1, 2.5)
			"end": expected = ForestMap.center(world.map.path.back()) + Vector3(0, 0.1, 0)
			"fields": expected = ForestMap.center(world.map.field_entry) + Vector3(0, 0.1, 0)
			"barn": expected = world.map.cellar.exit
			"cellar": expected = world.map.cellar.entrance
			"ledger": expected = world.map.cellar.ledger + Vector3(0, 0.05, 1.4)
		var tolerance := 1.5 if destination == "barn" else 0.3
		var arrived: bool = not player.transitioning and Vector2(player.global_position.x - expected.x, player.global_position.z - expected.z).length() < tolerance
		if not arrived:
			print("Developer travel %s: %s instead of %s" % [destination, player.global_position, expected])
		travel_ok = travel_ok and arrived
	_check(travel_ok, "all seven developer destinations complete and release the hero")


## Forest chests: Kimi's models (mossy near the village, bound in iron deeper
## in) whose lid opens. With a folder, screenshots of a chest closed and open.
func _chests(folder: String) -> void:
	# Chests are random: pick a forest with both kinds (the seed of the world is
	# the first random number of the session).
	var pick := 0
	for attempt in 500:
		seed(attempt)
		var test_map := ForestMap.new(_seeded(randi()))
		var levels := test_map.pois.filter(func(poi: Dictionary) -> bool: return poi.kind == "chest") 				.map(func(poi: Dictionary) -> bool: return test_map.level_at(poi.pos) >= Scenery.HEAVY_CHEST_LEVEL)
		if levels.has(true) and levels.has(false):
			pick = attempt
			break
	seed(pick)
	Net.start_solo()
	await _wait(0.5)
	var map := world.map
	var indices := range(map.pois.size()).filter(func(i: int) -> bool: return map.pois[i].kind == "chest")
	_check(not indices.is_empty(), "the forest has chests")
	for i: int in indices:
		var model: Node3D = world.scenery.chests.get(i)
		var heavy := map.level_at(map.pois[i].pos) >= Scenery.HEAVY_CHEST_LEVEL
		_check(model != null and model.scene_file_path.contains("Heavy" if heavy else "Mossy"),
				"chest %d is the %s forest chest" % [i, "heavy" if heavy else "mossy"])
	if indices.is_empty():
		return
	# The one nearest the village: mossy.
	indices.sort_custom(func(a: int, b: int) -> bool: return map.pois[a].pos.length() < map.pois[b].pos.length())
	var index: int = indices[0]
	var pos: Vector3 = map.pois[index].pos
	var lid: Node3D = world.scenery.chests[index].find_child("Lid_Pivot", true, false)
	_check(lid != null, "the chest has a lid")
	var player := world.local_player()
	player.global_position = pos + Vector3(0, 0.1, 2.2)
	world.camera.distance = 7.0
	await _wait(0.8)
	if not folder.is_empty():
		get_viewport().get_texture().get_image().save_png(folder.path_join("chest_closed.png"))
	var closed := lid.global_basis
	Net.send_request("chest", [index])
	await _wait(1.8)
	_check(lid.global_basis.z.angle_to(closed.z) > deg_to_rad(60.0), "the lid of an opened chest lifts")
	_check(not world.interactables.any(func(entry: Dictionary) -> bool: return entry.kind == "chest" and entry.index == index),
			"an opened chest cannot be used again")
	if not folder.is_empty():
		get_viewport().get_texture().get_image().save_png(folder.path_join("chest_open.png"))


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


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


## Heads with helmets and hoods from all sides, potions and blood on the ground.
func _details(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	stage.add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("6a7078")
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color.WHITE
	holder.environment.ambient_light_energy = 0.6
	stage.add_child(holder)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	for entry: Array in [["warrior", "iron_cap", 0], ["warrior", "hood", 1], ["rogue", "iron_cap", 2], ["rogue", "hood", 3]]:
		for turn in 4:
			var model := CharacterModel.new()
			model.position = Vector3(turn * 0.62 + (entry[2] % 2) * 2.6, 0.0 if entry[2] >= 2 else 0.95, 0.0 if entry[2] >= 2 else -1.5)
			model.rotation.y = turn * PI / 2.0 + PI
			stage.add_child(model)
			var equipment := Items.starting_equipment(entry[0])
			equipment.erase("weapon")
			equipment.erase("offhand")
			equipment["head"] = Items.create(entry[1])
			var look := Items.look(entry[0], equipment)
			look.idle = "Idle_Loop"
			model.build(look)
	camera.fov = 26.0
	camera.look_at_from_position(Vector3(2.2, 2.35, 6.2), Vector3(2.2, 1.95, 0))
	await _wait(0.8)
	get_viewport().get_texture().get_image().save_png(folder.path_join("d_heads.png"))
	stage.queue_free()
	Net.start_solo()
	await _wait(0.5)
	hud.hide()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	for i in 3:
		var supply := ItemModel.supply(["potions", "tonics", "scrolls"][i])
		supply.position = Vector3(1.8 + i * 0.6, 0, 1.9)
		world.add_child(supply)
	camera.fov = 30.0
	camera.look_at_from_position(Vector3(2.4, 2.4, 5.4), Vector3(2.4, 0.1, 1.9))
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png(folder.path_join("d_potions.png"))
	for i in 3:
		Fx.blood_pool(world, Vector3(-3 + i * 3, 0, 2.2))
		Fx.blood(world, Vector3(-3 + i * 3, 1.2, 3.6), Vector3.RIGHT, 30)
	camera.fov = 45.0
	camera.look_at_from_position(Vector3(0, 9, 10), Vector3(0, 0, 2))
	await _wait(0.18)
	get_viewport().get_texture().get_image().save_png(folder.path_join("d_blood_air.png"))
	await _wait(2.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("d_blood.png"))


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
			if entry == Data.ENEMIES and entry[kind].look.has("animal"):
				continue
			var model := CharacterModel.new()
			add_child(model)
			model.build(Items.look(kind, Items.starting_equipment(kind)) if entry == Data.HEROES else entry[kind].look)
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
		Save.close()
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
	var looks: Array = [Items.look("warrior", Items.starting_equipment("warrior")), Items.look("rogue", Items.starting_equipment("rogue")), Data.ENEMIES.thug.look,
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


## The rogue's daggers seen from above: the edge, not the flat, faces up, and
## while running the tips lean a little away from the body, never into it.
## Warriors holding a plain sword and the legendary one-handed sword: the
## middle of its leather handle must sit in the fist. With a folder, close-ups
## of the right fist from the front and from outside.
func _grips(folder: String) -> void:
	# Name, base or legendary in the right hand, the same for the left hand.
	const WEAPONS := [["sword", "broad_sword", "", "", ""], ["tithe_taker", "", "tithe_taker", "", ""],
			["dual", "broad_sword", "", "", "tithe_taker"], ["axes", "hatchet", "", "hatchet", ""]]
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 205, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 22.0
	stage.add_child(camera)
	camera.make_current()
	var warriors: Array[CharacterModel] = []
	for i in WEAPONS.size():
		var gear := Items.starting_equipment("warrior")
		gear.weapon = Items.create_unique(WEAPONS[i][2], 8) if WEAPONS[i][2] != "" else Items.create(WEAPONS[i][1], 8)
		if Items.BASES[gear.weapon.base].get("two_handed", false):
			gear.erase("offhand")
		if WEAPONS[i][3] != "" or WEAPONS[i][4] != "":
			gear.offhand = Items.create_unique(WEAPONS[i][4], 8) if WEAPONS[i][4] != "" else Items.create(WEAPONS[i][3], 8)
		var warrior := CharacterModel.new()
		warrior.position = Vector3(i * 2.5, 0, 0)
		stage.add_child(warrior)
		warrior.build(Items.look("warrior", gear))
		warriors.append(warrior)
	for frame in 40:
		for warrior in warriors:
			warrior.animate(Vector3.ZERO, get_process_delta_time(), false)
		await get_tree().process_frame
	for i in warriors.size():
		for weapon: Node3D in warriors[i]._melee_weapons:
			var left: bool = weapon.get_parent().bone_name == "hand_l"
			var name: String = "%s_%s" % [WEAPONS[i][0], "left" if left else "right"]
			# The middle of the closed fist must lie on the line of the handle.
			var fist: Vector3 = weapon.get_parent().global_transform * (WeaponGrip.FIST * Vector3(-1.0 if left else 1.0, 1.0, 1.0))
			var axis: Vector3 = weapon.global_basis.y.normalized()
			var off := fist - weapon.global_position
			var from_line := (off - axis * off.dot(axis)).length()
			_check(from_line < 0.015, "%s: the handle passes through the fist (%.3f m off)" % [name, from_line])
			var handle := _handle_center(weapon)
			if handle.is_finite():
				_check(handle.distance_to(fist) < 0.035, "%s: the middle of the handle is in the fist (%.3f m off)" % [name, handle.distance_to(fist)])
			if folder.is_empty():
				continue
			var side := -1.0 if left else 1.0
			for view: Array in [["front", Vector3(0, 0.1, -0.8)], ["out", Vector3(-0.8 * side, 0.1, -0.2)], ["in", Vector3(0.8 * side, 0.1, 0.2)]]:
				camera.look_at_from_position(fist + view[1].rotated(Vector3.UP, warriors[i].global_rotation.y), fist)
				await _wait(0.1)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(folder.path_join("grip_%s_%s.png" % [name, view[0]]))
		if folder.is_empty():
			continue
		# The whole warrior: how the wrists carry the blades.
		var middle := warriors[i].global_position + Vector3(0, 1.0, 0)
		camera.look_at_from_position(middle + Vector3(0.8, 0.3, -3.2), middle)
		await _wait(0.1)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("grip_%s_body.png" % WEAPONS[i][0]))


## Middle of the leather handle of an own model, INF without one.
func _handle_center(weapon: Node3D) -> Vector3:
	var box := AABB()
	var found := false
	for mesh: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material and material.resource_name.contains("Leather") and not material.resource_name.contains("Seam"):
				var part := mesh.global_transform * mesh.get_aabb()
				box = part if not found else box.merge(part)
				found = true
	return box.get_center() if found else Vector3.INF


func _daggers(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 205, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.look_at_from_position(Vector3(-0.7, 6.0, -1.0), Vector3(-0.7, 0.9, 0), Vector3.FORWARD)
	camera.make_current()
	# Kimi's curved legendary daggers, which have their own model, stand beside.
	var legendary := CharacterModel.new()
	legendary.position = Vector3(-1.4, 0, 0)
	stage.add_child(legendary)
	var gear := Items.starting_equipment("rogue")
	gear.weapon = Items.create_unique("plague_sisters", 5)
	legendary.build(Items.look("rogue", gear))
	var model := CharacterModel.new()
	stage.add_child(model)
	model.build(Items.look("rogue", Items.starting_equipment("rogue")))
	var rogues: Array[CharacterModel] = [model, legendary]
	for frame in 40:
		for rogue in rogues:
			rogue.animate(Vector3.ZERO, get_process_delta_time(), false)
		await get_tree().process_frame
	for rogue in rogues:
		_check(rogue._melee_weapons.size() == 2, "a rogue holds two daggers")
		for blade: Node3D in rogue._melee_weapons:
			# Kimi's curved blades are wide across their curve, so only the
			# straight plain daggers are measured; their own models turn the same way.
			if rogue == model:
				var flat := _blade_flat(blade)
				_check(absf(flat.y) < 0.5, "seen from above a standing dagger shows its edge, not its flat (%.2f)" % flat.y)
			_check(not _dagger_claw(blade), "a standing dagger leaves the fist on the thumb side, not along the fingers")
			# Standing, the dagger sits in the fist as held: no sideways tilt.
			_check(blade.quaternion.is_equal_approx(Quaternion(Vector3.RIGHT, PI / 2)), "a standing dagger is not tilted sideways")
	if not folder.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("daggers_stand.png"))
		# Close to the fists, to see that the handle sits in the hand.
		camera.fov = 20.0
		for rogue in rogues:
			for side in 2:
				var hand: Node3D = rogue._melee_weapons[side].get_parent()
				var at := hand.global_position
				for view: Array in [["front", Vector3(0, 0.15, -0.9)], ["out", Vector3(0.9 if side == 1 else -0.9, 0.15, -0.2)]]:
					camera.look_at_from_position(at + view[1], at)
					await _wait(0.1)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(folder.path_join("daggers_hand_%s_%d_%s.png" % ["plain" if rogue == model else "legend", side, view[0]]))
		# The legendary rogue from the side, as the game camera sees her.
		for view: Array in [["left", Vector3(-2.6, 1.6, -1.6)], ["right", Vector3(2.6, 1.6, -1.6)]]:
			camera.look_at_from_position(legendary.global_position + view[1], legendary.global_position + Vector3(0, 0.95, 0))
			await _wait(0.1)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join("daggers_legend_%s.png" % view[0]))
		camera.fov = 30.0
		camera.look_at_from_position(Vector3(-0.7, 6.0, -1.0), Vector3(-0.7, 0.9, 0), Vector3.FORWARD)
	# Running: the tips lean outwards from the body, so a longer blade would
	# never reach the head.
	var inward := [[], [], [], []]
	for frame in 150:
		var delta := get_process_delta_time()
		for rogue in rogues:
			rogue.animate(Vector3.FORWARD * 6.0 * delta, delta, false)
		await get_tree().process_frame
		if frame > 30:
			for side in 4:
				var rogue: CharacterModel = rogues[side / 2]
				var blade: Node3D = rogue._melee_weapons[side % 2]
				if frame == 60:
					_check(_dagger_claw(blade), "a running dagger follows the fingers, away from the head")
				var to_body := rogue.global_position - blade.global_position
				to_body.y = 0.0
				var along := blade.global_basis.y.normalized()
				along.y = 0.0
				inward[side].append(along.dot(to_body.normalized()))
		if frame == 100 and not folder.is_empty():
			get_viewport().get_texture().get_image().save_png(folder.path_join("daggers_run.png"))
	for side in 4:
		print("running dagger %d leans towards the body by %.2f..%.2f" % [side, inward[side].min(), inward[side].max()])
		_check(inward[side].max() < 0.1, "a running dagger's tip never turns into the body (%.2f)" % inward[side].max())
	# The bow follows the running fingers, so neither limb crosses the head.
	for rogue in rogues:
		_check(rogue._carried_bow.rotation.x < 0.05, "a running bow is upright in the fist")
		rogue._ranged_weapon.show()
		for blade in rogue._melee_weapons:
			blade.hide()
	if not folder.is_empty():
		camera.fov = 35.0
		for view: Array in [["back", Vector3(0.7, 1.7, 3.6)], ["side", Vector3(3.5, 1.6, 0.5)]]:
			camera.look_at_from_position(view[1], Vector3(-0.7, 0.95, 0))
			for frame in 12:
				var delta := get_process_delta_time()
				for rogue in rogues:
					rogue.animate(Vector3.FORWARD * 6.0 * delta, delta, false)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join("bow_run_%s.png" % view[0]))
	# Aiming must restore the original cross-palm grip even while running.
	model.attack("ranged", 0.4)
	for frame in 40:
		var delta := get_process_delta_time()
		model.animate(Vector3.FORWARD * 6.0 * delta, delta, false)
		await get_tree().process_frame
	_check(model._pose.aim > 0.9 and model._carried_bow.rotation.x > 1.5, "aiming restores the bow's shooting grip")
	# The other legendary dagger uses a different blade but the same grip convention.
	var stiletto := CharacterModel.new()
	stiletto.position = Vector3(-2.8, 0, 0)
	stage.add_child(stiletto)
	gear.weapon = Items.create_unique("last_confession", 5)
	stiletto.build(Items.look("rogue", gear))
	for frame in 40:
		stiletto.animate(Vector3.ZERO, get_process_delta_time(), false)
		await get_tree().process_frame
	if not folder.is_empty():
		camera.fov = 20.0
		for side in 2:
			var hand: Node3D = stiletto._melee_weapons[side].get_parent()
			var at := hand.global_position
			for view: Array in [["front", Vector3(0, 0.15, -0.9)], ["out", Vector3(0.9 if side == 1 else -0.9, 0.15, -0.2)]]:
				camera.look_at_from_position(at + view[1], at)
				await _wait(0.1)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(folder.path_join("daggers_hand_stiletto_%d_%s.png" % [side, view[0]]))
	stage.queue_free()


## A blade leaving the hand along the fingers looks like a claw.
func _dagger_claw(blade: Node3D) -> bool:
	var hand: Basis = blade.get_parent().global_basis.orthonormalized()
	return absf(blade.global_basis.y.normalized().dot(hand.y)) > 0.5


## Normal of a blade's flat side: the thinnest direction of its mesh.
func _blade_flat(blade: Node3D) -> Vector3:
	for mesh: MeshInstance3D in blade.find_children("*", "MeshInstance3D", true, false):
		var size := mesh.get_aabb().size
		var thin := 0 if size.x <= size.y and size.x <= size.z else (1 if size.y <= size.z else 2)
		return mesh.global_basis[thin].normalized()
	return Vector3.ZERO


## Running in eight directions while looking at the camera, without and with an attack.
func _twist(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 205, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.look_at_from_position(Vector3(0, 4.5, -15), Vector3(0, 0.6, 0))
	camera.make_current()
	for attacking: bool in [false, true]:
		var models: Array[CharacterModel] = []
		for i in 8:
			var model := CharacterModel.new()
			model.position = Vector3(5.2 - i * 1.5, 0, 0)
			stage.add_child(model)
			model.build(Items.look("warrior", Items.starting_equipment("warrior")))
			models.append(model)
		var since := 0.0
		for frame in 200:
			var delta := get_process_delta_time()
			since += delta
			for i in 8:
				models[i].animate(Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 6.0 * delta, delta, false)
				if attacking and since > 0.4:
					models[i].attack("melee", 0.12)
			if attacking and since > 0.4:
				since = 0.0
			await get_tree().process_frame
		for i in 8:
			var pose := models[i]._pose
			if not attacking:
				_check(absf(pose.twist) <= CharacterModel.CHEST_LIMIT + 0.02, "chest stays within its limit")
			else:
				var facing := wrapf(models[i]._rig.rotation.y - PI + pose.twist, -PI, PI)
				_check(absf(facing) < 0.05, "attack faces the target, off by %.2f" % facing)
		get_viewport().get_texture().get_image().save_png(folder.path_join("t_%s.png" % ("attack" if attacking else "run")))
		for model in models:
			model.queue_free()


## A hero standing still by the fire. Apart from the brightness of the flames, the
## picture must not change: spots that jump on their own are shadow errors.
func _fireside(folder: String) -> void:
	Net.start_solo()
	await _wait(1.0)
	var player := world.local_player()
	player.global_position = Vector3(1.7, 0.1, 1.7)
	player.aim_override = GameCamera.YAW
	world.camera.distance = 6.0
	await _wait(1.5)
	player._model._tree.active = false
	var images: Array[Image] = []
	for i in 16:
		await _wait(0.07)
		await RenderingServer.frame_post_draw
		images.append(get_viewport().get_texture().get_image())
	images[0].save_png(folder.path_join("fireside.png"))
	player._model._tree.active = true
	player.aim_override = GameCamera.YAW + PI - 0.3
	world.camera.distance = GameCamera.MIN_DISTANCE
	await _wait(1.2)
	var closeup := get_viewport().get_texture().get_image().get_region(Rect2i(620, 170, 360, 400))
	closeup.resize(1080, 1200, Image.INTERPOLATE_NEAREST)
	closeup.save_png(folder.path_join("fireside_back.png"))
	var center := Vector2i(world.camera.unproject_position(player.visual_position() + Vector3.UP * 1.1))
	var jumps := 0.0
	var count := 0
	for x in range(center.x - 60, center.x + 60, 2):
		for y in range(center.y - 90, center.y + 110, 2):
			count += 1
			for i in range(1, images.size()):
				# Contrast against a neighbour a few pixels away cancels the flicker of the fire.
				var now := images[i].get_pixel(x, y).get_luminance() - images[i].get_pixel(x + 3, y + 3).get_luminance()
				var before := images[i - 1].get_pixel(x, y).get_luminance() - images[i - 1].get_pixel(x + 3, y + 3).get_luminance()
				jumps += absf(now - before)
	print("local light jumps %.5f" % (jumps / count / (images.size() - 1)))


## How much clothes flicker while the camera glides by fractions of a pixel.
## Smooth surfaces change little between frames, badly filtered ones a lot.
func _shimmer(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color.BLACK
	stage.add_child(holder)
	var light := OmniLight3D.new()
	light.position = Vector3(2, 1.3, -2)
	light.light_energy = 8.0
	light.omni_range = 12.0
	stage.add_child(light)
	var model := CharacterModel.new()
	stage.add_child(model)
	model.build(Data.ENEMIES.crossbowman.look)
	model._tree.active = false
	var camera := Camera3D.new()
	camera.fov = 45.0
	stage.add_child(camera)
	camera.make_current()
	var images: Array[Image] = []
	for i in 14:
		# About a third of a pixel per step at the usual game distance.
		camera.look_at_from_position(Vector3(i * 0.004, 10, -11), Vector3(i * 0.004, 1, 0))
		await _wait(0.06)
		await RenderingServer.frame_post_draw
		images.append(get_viewport().get_texture().get_image())
	images[0].save_png(folder.path_join("shimmer.png"))
	var change := 0.0
	var count := 0
	var center := Vector2i(camera.unproject_position(Vector3(0, 1, 0)))
	for x in range(center.x - 40, center.x + 40):
		for y in range(center.y - 70, center.y + 70):
			if images[0].get_pixel(x, y).get_luminance() < 0.02:
				continue
			count += 1
			for i in range(1, images.size() - 1):
				# Second difference: steady gliding gives little, flicker a lot.
				change += absf(images[i - 1].get_pixel(x, y).get_luminance() - 2.0 * images[i].get_pixel(x, y).get_luminance()
						+ images[i + 1].get_pixel(x, y).get_luminance())
	print("flicker %.4f over %d pixels" % [change / maxf(count, 1) / 12.0, count])
	stage.queue_free()


## Close-ups of every character in difficult poses.
## Animals facing the camera (forward is -Z), standing, walking, attacking and dead.
func _beasts(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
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
	camera.fov = 40.0
	camera.position = Vector3(0, 2.0, -9)
	camera.rotation = Vector3(-0.15, PI, 0)
	stage.add_child(camera)
	camera.make_current()
	var looks: Array = [Data.ENEMIES.wolf.look, Data.ENEMIES.bear.look, Data.ENEMIES.bear_cub.look]
	for animal: String in Village.ANIMALS:
		looks.append(Village.ANIMALS[animal])
	var person := CharacterModel.new()
	person.position.x = 7.0
	stage.add_child(person)
	person.build(Data.ENEMIES.thug.look)
	for shot: String in ["stand", "walk", "run", "attack", "dead", "near_wild", "near_tame"]:
		# Close looks at the fur: the wolf and the bears, then the cattle.
		if shot == "near_wild":
			camera.position = Vector3(2.8, 1.1, -3.6)
		elif shot == "near_tame":
			camera.position = Vector3(-3.8, 1.3, -4.2)
		var models: Array[AnimalModel] = []
		for i in looks.size():
			var model := AnimalModel.new()
			model.position.x = 5.0 - i * 2.2
			stage.add_child(model)
			model.build(looks[i])
			models.append(model)
		if shot == "attack":
			for model in models:
				model.attack("melee", 0.5)
		if shot == "dead":
			for model in models:
				model.set_fallen(true)
		# The attack is caught mid-blow (the bear rears up).
		for frame in (20 if shot == "attack" else 50):
			var delta := get_process_delta_time()
			for model in models:
				var step := Vector3.ZERO
				if shot == "walk":
					step = Vector3(0, 0, -1.4) * delta
				elif shot == "run":
					step = Vector3(0, 0, -6) * delta
				model.animate(step, delta, false)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("beasts_%s.png" % shot))
		for model in models:
			model.queue_free()
	stage.queue_free()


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
	var looks: Array = [Items.look("warrior", Items.starting_equipment("warrior")), Items.look("rogue", Items.starting_equipment("rogue")), Data.ENEMIES.thug.look,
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


## Items, inventory, saving and solo loot.
func _items() -> void:
	# Falling items: a quiet sound by material, legendary ones their bell.
	for sound in ["item_drop", "drop_metal", "drop_jewel", "drop_glass", "drop_legendary"]:
		_check(Sound._streams.has(sound), "drop sound %s is loaded" % sound)
	_check(Loot.drop_sound(Items.create("broad_sword", 3)) == "drop_metal" and Loot.drop_sound(Items.create("wooden_shield", 3)) == "item_drop",
			"weapons fall with metal, shields with the soft drop")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rarities := [0, 0, 0, 0]
	var heroes := {}
	for i in 6000:
		var item := Items.roll(8, rng)
		rarities[item.rarity] += 1
		heroes[Items.BASES[item.base].get("hero", "any")] = true
		var copy := Items.sanitize(JSON.parse_string(JSON.stringify(item)))
		if copy != item:
			_check(false, "item survives JSON: %s vs %s" % [item, copy])
			break
	_check(rarities[0] > rarities[1] and rarities[1] > rarities[2] and rarities[2] > rarities[3] and rarities[3] > 8, "rarities %s" % [rarities])
	var plain := Items.rarity_weights()
	_check(range(4).all(func(i: int) -> bool: return is_equal_approx(plain[i], Items.RARITY_WEIGHTS[i])), "the default chances are the game's: %s" % plain)
	var lucky := Items.rarity_weights(200.0)
	_check(lucky[1] > plain[1] * 2.9 and lucky[2] > plain[2] * 2.0 and lucky[3] > plain[3] * 1.5 and lucky[3] < plain[3] * 3.0, "magic find raises better items, legendary ones least: %s" % lucky)
	_check(Items.rarity_weights(0.0, 0.0)[0] > 0.0 and Items.rarity_weights(0.0, 0.0)[3] == 0.0, "rarity 0% gives only normal items")
	_check(Lang.has("affix.magic_find") and Lang.has("stats.magic_find") and Lang.has("suffix.magic_find"), "magic find has its texts")
	_check(heroes.size() == 3, "loot for every class drops")
	for bad: Variant in [null, 5, {}, {"base": "nope", "rarity": 0, "level": 1}, {"base": "hood", "rarity": "x", "level": 1},
			{"base": "hood", "rarity": 3, "level": 1}, {"base": "hood", "rarity": 0, "level": NAN}]:
		_check(Items.sanitize(bad).is_empty(), "bad item is refused: %s" % [bad])
	var cheat := Items.sanitize({"base": "hood", "rarity": 1, "level": 1, "known": true, "affixes": [["life", 1e12], ["x", 1], 3]})
	_check(cheat.affixes.size() == 1 and cheat.affixes[0][1] < 1000, "absurd values are cut")
	_check(Items.damage(Items.create("rusty_sword", 11))[0] > 28, "items grow with level")
	for key: String in Items.BASES:
		_check(Lang.languages.en.has("item." + key), "text for item." + key)
	for key: String in Items.UNIQUES:
		_check(Lang.languages.en.has("unique." + key) and Lang.languages.en.has("power_text." + key), "texts for unique." + key)
		var special := Items.create_unique(key, 3)
		_check(Items.sanitize(JSON.parse_string(JSON.stringify(special))) == special, "legendary item survives JSON: " + key)
	for key: String in Items.AFFIXES:
		_check(Lang.languages.en.has("affix." + key) and Lang.languages.en.has("suffix." + key), "text for affix " + key)

	# Two characters share one stash; everything survives a restart.
	var first := Save.create_character("Ala", "warrior")
	var second := Save.create_character("Ola", "rogue")
	_check(Save.list_characters().size() == 2, "characters are listed")
	_check(Save.open(first), "character opens")
	var bow := Items.create("long_bow")
	_check(Save.inventory.add(bow), "bow fits")
	_check(not Save.inventory.quick_wear(Save.inventory.bag[0]), "warrior cannot wear a bow")
	_check(Save.bag_to_stash(Save.inventory.bag[0]) == 0, "bow goes to the stash")
	Save.add_gold(55)
	for i in 30:
		if not Save.inventory.add(Items.create("leather_jerkin")):
			break
	_check(Save.inventory.bag.size() == 10, "bag holds ten 2x3 items, got %d" % Save.inventory.bag.size())
	Save.inventory.take(Save.inventory.bag[0])
	_check(Save.open(second), "second character opens")
	_check(Save.stash.size() == 1 and Save.stash[0].base == "long_bow", "stash is shared")
	_check(Save.stash_to_bag(Save.stash[0]), "bow leaves the stash")
	_check(Save.inventory.quick_wear(Save.inventory.bag[0]), "rogue wears the bow")
	_check(Save.inventory.bag.size() == 1 and Save.inventory.bag[0].item.base == "hunting_bow", "old bow is in the bag")
	Save.open(first)
	_check(Save.character.gold == 55 and Save.stash.is_empty(), "gold kept, stash empty")
	_check(Save.inventory.bag.size() == 10 and Save.inventory.held.is_empty(), "item held by the mouse is not lost")

	# Damaged file: the previous version is used.
	Save.add_gold(5)
	Save.flush()
	Save.close()
	var path := Save._character_path(first)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	_check(Save.open(first) and Save.character.gold in [55, 60], "backup replaces a damaged file")
	# Crash in the middle of a transfer: the journal finishes it.
	Save.inventory.identify_all()
	var before := Save.inventory.bag.size()
	var journal := {"id": first, "character": Save._character_data(), "stash": {"items": [Items.create("silver_ring")]}}
	journal.character.bag = journal.character.bag.slice(1)
	Save.close()
	Save._write(Save._journal_path(), journal)
	Save.open(first)
	_check(Save.inventory.bag.size() == before - 1 and Save.stash.size() == 1, "interrupted transfer is completed")
	_check(not FileAccess.file_exists(Save._journal_path()), "journal is removed")
	# Pages: overflow, names, sorting, removing, the old format.
	for i in 150:
		Save._store(Items.roll(5, rng), 0)
	_check(Save.pages.size() == 3 and Save.pages[0].items.size() == Save.PAGE_SIZE, "full pages continue on new ones")
	var total: int = Save.stash.size()
	Save.rename_page(1, "  Łuki i sztylety  ")
	Save.sort_page(1, "rarity")
	var sorted: Array = Save.pages[1].items
	_check(range(1, sorted.size()).all(func(i: int) -> bool: return sorted[i - 1].rarity >= sorted[i].rarity), "page is sorted by rarity")
	_check(not Save.remove_page(1), "a page with items cannot be removed")
	Save.add_page()
	Save._write_stash()
	Save.open(first)
	_check(Save.pages.size() == 4 and Save.pages[1].name == "Łuki i sztylety" and Save.stash.size() == total, "pages survive a restart")
	_check(Save.remove_page(3) and Save.pages.size() == 3, "an empty page can be removed")
	_check(not Save.stash_to_bag(Items.create("hood")), "an item that is not stored cannot be taken")
	var old_items: Array = Save.stash
	Save.close()
	Save._write(Save._stash_path(), {"items": old_items})
	Save.open(first)
	_check(Save.stash == old_items and Save.pages.size() == 3, "old stash is divided into pages without losses")
	_check(FileAccess.file_exists(Save.folder.path_join("stash_old_format.json")), "old stash is kept as a copy")
	Save.inventory.bag.clear()
	for i in 14:
		Save.inventory.add(Items.roll(5, rng))
	var uids: Array = Save.inventory.bag.map(func(e: Dictionary) -> String: return e.item.uid)
	Save.inventory.sort_bag()
	var after: Array = Save.inventory.bag.map(func(e: Dictionary) -> String: return e.item.uid)
	uids.sort()
	after.sort()
	_check(uids == after, "sorting the bag keeps every item")
	for e: Dictionary in Save.inventory.bag:
		_check(Save.inventory.is_inside(e.item, e.x, e.y) and Save.inventory.overlapping(e.item, e.x, e.y).size() == 1, "sorted items do not overlap")
	Save.inventory.bag.clear()
	# Another running game.
	Save.close()
	for lock: String in [first, "stash"]:
		var other := FileAccess.open(Save._lock_path(lock), FileAccess.WRITE)
		other.store_string("othergame %f" % Time.get_unix_time_from_system())
	_check(not Save.open(first), "character in use cannot be opened")
	_check(Save.open(second) and not Save.stash_open, "stash in use stays closed")
	_check(FileAccess.file_exists(Save._lock_path("stash")), "foreign lock is kept")
	Save.close()
	for lock: String in [first, "stash"]:
		DirAccess.remove_absolute(Save._lock_path(lock))

	# In the game: drops, picking up, identifying, wearing, dying.
	Save.open(second)
	Save.inventory.build = Progress.new_build()
	var strong := Items.create("linen_trousers", 10)
	Save.inventory.bag.clear()
	Save.inventory.add(strong)
	_check(not Save.inventory.quick_wear(Save.inventory.bag[0]), "missing strength stops a beginner")
	Save.character.build.level = 50
	Save.character.build.stats = {"strength": 60, "dexterity": 60, "energy": 60, "vitality": 60}
	Save.inventory.build = Save.character.build
	_check(Save.inventory.quick_wear(Save.inventory.bag[0]), "experienced hero wears it")
	Save.inventory.bag.clear()
	Save.inventory.add(Items.create("hatchet"))
	Settings.hero = "rogue"
	Net.start_solo()
	await _wait(0.4)
	var player := world.local_player()
	var ring := Items.roll(5, rng)
	while ring.base != "copper_ring" or ring.rarity != Items.Rarity.MAGIC or ring.affixes[0][0] != "life":
		ring = Items.roll(5, rng)
	world.loot.place(ring, player.global_position + Vector3(0.5, 0, 0), 1)
	var bag := Save.inventory.bag.size()
	_press("interact")
	await _wait(0.4)
	_check(Save.inventory.bag.size() == bag + 1, "F picks up an item")
	var entry: Dictionary = Save.inventory.bag[-1]
	_check(not Save.inventory.quick_wear(entry), "unknown ring cannot be worn")
	for target in world.interactables:
		if target.kind == "monk":
			player.global_position = target.pos + Vector3(0, 0.1, 1.5)
	await _wait(0.2)
	_press("interact")
	await _wait(0.4)
	_check(hud.windows.partner.get("kind", "") == "monk" and not entry.item.known, "F opens a conversation")
	for page: String in Dialogs.PEOPLE.monk:
		_check(Lang.languages.en.has(Dialogs.PEOPLE.monk[page].text), "text of page " + page)
		for option: Dictionary in Dialogs.PEOPLE.monk[page].options:
			_check(Lang.languages.en.has(option.text), "text of option " + option.text)
			_check(not option.has("goto") or Dialogs.PEOPLE.monk.has(option.goto), "option leads somewhere")
	hud.windows._choose({"goto": "who"})
	_check(Save.character.seen.has("monk/who") and not Save.character.seen.has("monk/order"), "read topics are remembered")
	hud.windows._choose({"goto": "start"})
	_check(Save.character.seen.size() == 1, "going back is not a topic")
	hud.windows._choose({"action": "identify"})
	_check(entry.item.known and hud.windows._page == "identified", "monk identifies for free")
	hud.windows._choose({"action": "identify"})
	_check(hud.windows._page == "nothing", "nothing left to identify")
	var spot := player.global_position
	player.global_position += Vector3(0, 0, 7)
	await _wait(0.2)
	_check(hud.windows.partner.is_empty(), "walking away ends the conversation")
	player.global_position = spot
	var life: float = player.totals.max_life
	Save.inventory.quick_wear(entry)
	await _wait(0.3)
	_check(player.totals.max_life > life, "ring adds life")
	var second_ring := Items.create("silver_ring")
	Save.inventory.add(second_ring)
	Save.inventory.quick_wear(Save.inventory.bag[-1])
	_check(Save.inventory.equipment.has("ring") and Save.inventory.equipment.has("ring2"), "two rings are worn")
	await _wait(0.2)
	_check(world.local_player().equipment.has("ring2"), "host accepts the second ring")
	Save.inventory.take(Save.inventory.bag[0])
	var thrown: Dictionary = Save.inventory.held
	Save.inventory.held = {}
	world.loot.drop(thrown)
	_check(world.loot.visible_items.size() == 1, "thrown item lies on the ground")
	# Potions and scrolls: counted, limited, collected by walking.
	Save.character.potions = 4
	for i in 3:
		Net.send_event_private(1, "supply", ["potions", player.global_position])
	await _wait(0.2)
	_check(Save.character.potions == 5 and world.loot.pickups.size() == 2, "potions stop at the limit")
	Save.inventory.equipment["amulet"] = Items.create("bone_amulet")
	Save.inventory.equipment["amulet"].affixes = [["potion_slots", 2]]
	world.send_gear()
	await _wait(0.3)
	_check(Save.character.potions == 7 and world.loot.pickups.is_empty(), "items raise the potion limit")
	world.combat._vitals[1].life = player.totals.max_life
	await _wait(0.2)
	var full: int = Save.character.potions
	player.drink_potion()
	_check(Save.character.potions == full, "no potion is wasted at full life")
	world.combat.damage_player(1, 40.0)
	await _wait(0.2)
	player.drink_potion()
	player.drink_potion()
	_check(Save.character.potions == full - 1, "one press uses one potion")
	Save.character.potions = 0
	player.potion_cooldown = 0.0
	player.drink_potion()
	_check(Save.character.potions == 0 and player.potion_cooldown == 0.0, "no potion, no healing")
	var hooded := Save.inventory.equipment.duplicate()
	hooded["head"] = Items.create("iron_cap")
	_check(Items.look("rogue", hooded).get("cap", false) and not Items.look("rogue", hooded, true).get("cap", false), "helmet can be hidden")
	_check(Items.totals("rogue", hooded).armor > Items.totals("rogue", Save.inventory.equipment).armor, "hidden helmet still protects")
	# Resource potions, regeneration and leech.
	Save.character.tonics = 1
	world.combat._vitals[1].resource = 10.0
	await _wait(0.15)
	player.drink_tonic()
	await _wait(0.2)
	_check(Save.character.tonics == 0 and player.resource > 50.0, "resource potion restores half")
	world.combat._vitals[1].healing = 0.0
	world.combat._vitals[1].life = 30.0
	await _wait(0.5)
	_check(absf(player.life - 30.0) < 0.1, "no free regeneration, got %.1f" % player.life)
	world.combat._vitals[1].totals.life_regen = 4.0
	await _wait(0.5)
	_check(player.life > 31.0 and player.life < 34.0, "regeneration from items works, got %.1f" % player.life)
	world.combat._vitals[1].totals.life_regen = 0.0
	var leecher: Dictionary = world.combat._vitals[1].totals
	leecher.life_leech = 10.0
	leecher.resource_on_hit = 5.0
	world.combat._vitals[1].life = 30.0
	world.combat._vitals[1].resource = 10.0
	var victim: Enemy = world.combat.enemies[world.combat.spawn_enemy("thug", Vector3(0, 0.1, -20))]
	victim.life = 1000.0
	world.combat._player_hits(victim, 100.0, Vector3.FORWARD, 0.0, 1)
	_check(world.combat._vitals[1].life >= 40.0 and world.combat._vitals[1].resource >= 15.0, "leech gives life and resource")
	world.combat._damage_enemy(victim, 9999.0, Vector3.FORWARD, 0.0, 1)
	# Portal: needs standing still, leads both ways, closes after the owner's return.
	var field := Vector3(0, 0.1, -15)
	player.global_position = field
	await _wait(1.3)
	player.start_portal()
	await _wait(0.3)
	_check(player.portal_progress > 0.0, "portal starts")
	Input.action_press("move_right")
	await _wait(0.3)
	Input.action_release("move_right")
	_check(player.portal_progress == 0.0, "moving interrupts it")
	await _wait(0.4)
	field = player.global_position
	player.start_portal()
	await _wait(Data.PORTAL_CAST_TIME + 0.4)
	_check(world.portals.has_portal(1) and not World.in_camp(player.global_position), "portal is open, hero did not move")
	world.portals.use(1, false)
	await _wait(0.3)
	_check(World.in_camp(player.global_position) and world.portals.has_portal(1), "portal leads to the camp and stays")
	world.portals.use(1, true)
	await _wait(0.3)
	_check(player.global_position.distance_to(field) < 1.0, "portal leads back to the same place")
	_check(not world.portals.has_portal(1), "portal closes after its owner returned")
	_check(world.interactables.all(func(target: Dictionary) -> bool: return target.kind != "portal"), "nothing left to click")
	Save.character.gold = 100
	world.combat.damage_player(1, 99999.0)
	_check(Save.character.gold == 90, "death costs a tenth of the gold")
	Net.send_request("respawn", [])
	# About 24 of 400 (6%); wide bounds, the rolls are random.
	for i in 400:
		world.loot.drop_from_enemy(Vector3(10, 0, 10), 3)
	_check(world.loot.visible_items.size() > 10 and world.loot.visible_items.size() < 60, "enemies drop some items: %d" % world.loot.visible_items.size())
	for junk: Array in [[], [1, 2], [{}, "x"], [{"head": {"base": "hood", "rarity": 0, "level": 1, "known": 3}}, true], ["x"], [NAN], [-5], [{}]]:
		for request: String in ["take", "drop", "gear", "portal_use"]:
			if request != "gear" or not junk.is_empty():
				Net.send_request(request, junk)
	await _wait(0.2)
	_check(player.totals.max_life > 0.0, "junk requests do no harm")


func _click(pos: Vector2, button: MouseButton, with_ctrl := false) -> void:
	get_viewport().warp_mouse(pos)
	await _wait(0.1)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = button
		event.ctrl_pressed = with_ctrl
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.08)


func _key_press(code: Key, with_shift: bool) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.shift_pressed = with_shift
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.08)


func _drag(from: Vector2, to: Vector2) -> void:
	get_viewport().warp_mouse(from)
	await _wait(0.1)
	for pressed: bool in [true, false]:
		var pos := from if pressed else to
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.1)
		get_viewport().warp_mouse(to)
		await _wait(0.15)


## Experience, attributes, requirements and every skill against real enemies.
func _skills() -> void:
	Scenery.clear_area = OPEN_GROUND
	for hero: String in Data.HEROES:
		for branch: String in Progress.BRANCHES[hero]:
			_check(Lang.languages.en.has("branch." + branch), "text of branch " + branch)
	for id: String in Progress.SKILLS:
		_check(Lang.languages.en.has("skill." + id) and Lang.languages.en.has("skill_text." + id), "text of skill " + id)
	var cheat := Progress.sanitize({"level": 2, "stats": {"strength": 500}, "skills": {"leap": 9, "lunge": 1}}, "warrior")
	_check(cheat.stats.is_empty() and cheat.skills.is_empty() and cheat.level == 2, "unearned points are refused")
	for junk: Variant in [null, 4, [], {"level": "x"}, {"level": NAN, "stats": 3, "skills": [1]}, {"stats": {"strength": -5}}]:
		_check(Progress.sanitize(junk, "rogue") == Progress.new_build(), "junk build becomes a beginner")
	for hero: String in Data.HEROES:
		Settings.hero = hero
		var saved := Save.create_character("Ala " + hero, hero)
		Save.open(saved)
		Net.start_solo()
		await _wait(0.4)
		var player := world.local_player()
		var combat := world.combat
		# Killing gives experience, levels give points (level 1 enemy in the camp's part).
		var victim := combat.spawn_enemy("thug", Vector3(0, 0.1, -10))
		combat._damage_enemy(combat.enemies[victim], 999.0, Vector3.FORWARD, 0.0, 1)
		_check(absf(Save.character.xp - 12.0) < 0.1, "a kill gives experience")
		Save.add_xp(5000.0)
		await _wait(0.2)
		var level: int = Save.character.build.level
		_check(level > 5 and player.build.level == level, "levels reach the host")
		_check(Progress.free_skill_points(Save.character.build) == level, "skill points")
		var life: float = player.totals.max_life
		Save.spend_stat("vitality", 5)
		await _wait(0.1)
		_check(absf(player.totals.max_life - life - 10.0) < 0.1, "vitality gives life")
		var damage: float = Items.attack_damage(player.stats.primary, player.totals)[0]
		Save.spend_stat(Data.HEROES[hero].main_stat, 10)
		await _wait(0.1)
		_check(Items.attack_damage(player.stats.primary, player.totals)[0] > damage * 1.05, "main attribute gives damage")
		for branch: Array in Progress.BRANCHES[hero].values():
			_check(Save.spend_skill(branch[0]), "skill is learned")
		_check(Progress.BRANCHES[hero].values().all(func(b: Array) -> bool: return b[0] in Save.character.skill_bar.values()), "skills go to the bar")
		_check(not Save.spend_skill("lunge" if hero == "warrior" else "leap"), "foreign skills are refused")
		await _wait(0.2)
		for branch: Array in Progress.BRANCHES[hero].values():
			var id: String = branch[0]
			for enemy: Enemy in combat.enemies.values():
				combat._damage_enemy(enemy, 99999.0, Vector3.FORWARD, 0.0, 1)
			player.global_position = Vector3(0, 0.1, -10)
			player.aim_override = 0.0
			await _wait(0.3)
			var distance: float = {"leap": 5.0, "lunge": 6.0, "poison_cloud": 5.0, "multishot": 6.0}.get(id, 1.8)
			var enemy_id := combat.spawn_enemy("thug", Vector3(0, 0.1, -10 - distance))
			var enemy: Enemy = combat.enemies[enemy_id]
			enemy.life = 5000.0
			enemy.set_physics_process(false)
			combat._vitals[1].resource = 100.0
			combat._vitals[1].life = 9999.0
			await _wait(0.2)
			var action: String = Save.character.skill_bar.find_key(id)
			Input.action_press(action)
			await _wait(0.1)
			Input.action_release(action)
			# The cyclone has no cooldown, it only keeps the hero busy for one spin.
			var waits: bool = Progress.SKILLS[id].cooldown > 0.0
			_check(player.skill_cooldowns.get(id, 0.0) > 0.0 if waits else player._skill_lock > 0.2, "%s starts" % id)
			if id == "war_cry":
				var cry: Dictionary = Progress.SKILLS.war_cry
				_check(cry.cost == 0.0 and cry.gain > 0.0 and cry.cooldown == cry.time - 2.0, "war cry gives fury, cooldown 2 s shorter than the buff")
			else:
				_check(player.resource < 99.0, "%s costs" % id)
			_check(not player.use_skill(id) if waits else player.can_use(id), "%s has a cooldown, or none" % id)
			await _wait(1.2)
			if id == "war_cry":
				_check(player.buff_left > 5.0 and combat._vitals[1].buff_left > 5.0, "war cry strengthens")
			else:
				_check(enemy.life < 5000.0, "%s hurts" % id)
			if id == "multishot":
				_check(Progress.arrow_count(1) == 3 and Progress.arrow_count(5) == 7 and Progress.arrow_count(20) == 12, "more arrows with each rank, up to 12")
			if id == "lunge":
				# Thrusts pierce a line: those beside it are safe, only three fall to the basic one.
				for other: Enemy in combat.enemies.values():
					combat._damage_enemy(other, 99999.0, Vector3.FORWARD, 0.0, 1)
				for spot: Vector3 in [Vector3(0, 0.1, -11.2), Vector3(0.1, 0.1, -11.7), Vector3(0, 0.1, -12.2), Vector3(0, 0.1, -12.6), Vector3(1.6, 0.1, -11.5)]:
					combat.enemies[combat.spawn_enemy("thug", spot)].set_physics_process(false)
				_check(combat._enemies_in_line(Vector3(0, 0.1, -10), Vector3.FORWARD, 2.6, 0.3, 3).size() == 3, "thrust hits three at most")
				_check(combat._enemies_in_line(Vector3(0, 0.1, -10), Vector3.FORWARD, 7.0, 0.45, 99).size() == 4, "lunge pierces the line only")
			if id in ["leap", "lunge"]:
				_check(player.global_position.z < -14.0, "%s moves the hero: %s" % [id, player.global_position])
		if hero == "warrior":
			_check(Progress.reach("leap", 20) > Progress.reach("leap", 1) + 5.0, "leap grows with points")
			var v: Dictionary = combat._vitals[1]
			v.life = 500.0
			player.aim_override = 0.0
			Input.action_press("attack_secondary")
			await _wait(0.3)
			_check(player.blocking and v.blocking, "shield block reaches the host")
			var before: float = v.life
			combat.damage_player(1, 40.0, player.global_position + Vector3.FORWARD * 2.0)
			var blocked: float = before - v.life
			combat.damage_player(1, 40.0, player.global_position + Vector3.BACK * 2.0)
			var unblocked: float = before - blocked - v.life
			_check(blocked < 0.01 and unblocked > 0.0, "block stops blows from the front: %.1f vs %.1f" % [blocked, unblocked])
			Input.action_release("attack_secondary")
			await _wait(0.3)
			_check(not player.blocking and not v.blocking, "block ends")
			var gear := Items.starting_equipment("warrior")
			_check(Items.has_shield(gear) and not Items.has_shield({"offhand": Items.create("hatchet")}) and not Items.has_shield({}), "block needs a shield")
			var single: Array = Items.totals("warrior", gear).weapon_damage
			gear.offhand = Items.create("hatchet")
			_check(Items.totals("warrior", gear).weapon_damage[0] > single[0] + 5.0, "a second weapon adds damage")
			_check("offhand" in Items.slots_for(gear.offhand) and not "offhand" in Items.slots_for(Items.create("war_axe")), "one-handed weapons fit the second hand")
			gear.weapon = Items.create("war_axe")
			_check(not Items.works(gear.offhand, "offhand", gear, Progress.new_build()), "a two-handed weapon pushes the second hand out")
		# The host must refuse what was not learned, is on cooldown or is nonsense.
		for bad: Array in [[], ["leap"], ["nothing", 0.0, Vector3.ZERO], ["leap", NAN, Vector3.ZERO], ["leap", 0.0, Vector3.INF], ["leap", 0.0, 5], [3, 0.0, Vector3.ZERO]]:
			Net.send_request("skill", bad)
		Save.assign_skill(Progress.BRANCHES[hero].values()[0][0], "skill_6")
		Net.leave()
		await _wait(0.2)
		Save.open(saved)
		_check(Save.character.build.level == level and Save.character.build.skills.size() == 3 and Save.character.skill_bar.get("skill_6", "") == Progress.BRANCHES[hero].values()[0][0], "progress survives a restart")
		Save.close()


## Screenshots of the skill window, the sheet and every skill in use.
## Close frames of both dagger stabs, then the turned camera and the level banner.
func _thrust(folder: String) -> void:
	Scenery.clear_area = Rect2(-8, 2, 16, 16)
	Settings.hero = "rogue"
	Save.open(Save.create_character("Ala", "rogue"))
	Net.start_solo()
	await _wait(0.5)
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, 10)
	player.aim_override = PI * 0.75
	world.camera.distance = 6.5
	await _wait(1.5)
	var sheet := Image.create(1600, 800, false, Image.FORMAT_RGB8)
	for blow in 2:
		player.play_attack("primary", PI * 0.75)
		for frame in 4:
			await _wait(0.06)
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(shot.get_size() / 2 - Vector2i(200, 200), Vector2i(400, 400)), Vector2i(frame * 400, blow * 400))
		await _wait(0.6)
	sheet.save_png(folder.path_join("thrust.png"))
	world.camera.distance = 12.0
	Settings.camera_yaw = -2.0
	Settings.camera_pitch = deg_to_rad(30.0)
	for i in 3:
		var enemy_id := world.combat.spawn_enemy("thug", player.global_position + player.facing() * (1.2 + i * 0.6))
		world.combat.enemies[enemy_id].set_physics_process(false)
	await _wait(1.0)
	Save.add_xp(200.0)
	player._use_slot("primary")
	await _wait(0.4)
	_check(world.combat.enemies.values().all(func(e: Enemy) -> bool: return e.life < e.max_life), "stab pierces three enemies")
	get_viewport().get_texture().get_image().save_png(folder.path_join("turned.png"))


## Legendary items, the view from behind with the target, trails of blows.
func _legend(folder: String) -> void:
	Scenery.clear_area = Rect2(-8, 2, 16, 16)
	Settings.hero = "rogue"
	Save.open(Save.create_character("Ala", "rogue"))
	Net.start_solo()
	await _wait(0.6)
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, 10)
	# The testing tools list the legendary items one by one: "Name [Kind]",
	# filtered by name and kind, in pages; a click drops just that one.
	var windows := hud.windows
	windows.toggle_dev()
	await _wait(0.2)
	await _click(windows._dev_rect(DevTools.ACTIONS.find("legendary")).get_center(), MOUSE_BUTTON_LEFT)
	_check(windows.legends_open and world.loot.visible_items.is_empty(), "the legendary tool opens a list instead of dropping everything")
	_check(DevTools.legendary_label("tithe_taker") == "%s [%s]" % [Lang.t("unique.tithe_taker"), Lang.t("dev.type.weapon")]
			and DevTools.item_type("wooden_shield") == "armor" and DevTools.item_type("long_bow") == "weapon"
			and DevTools.item_type("silver_ring") == "jewelry" and DevTools.item_type("@potion") == "consumable", "kinds have readable names next to the item")
	var kinds: Array = windows._legend_kinds()
	await _click(windows._legend_kind_rect(kinds.find("armor"), kinds.size()).get_center(), MOUSE_BUTTON_LEFT)
	_check(windows._legend_shown().size() > 0 and windows._legend_shown().all(func(unique: String) -> bool: return DevTools.item_type(Items.UNIQUES[unique].base) == "armor"),
			"the kind filter shows only armour")
	windows._legend_filter.text = Lang.t("unique.martyrs_shield").substr(2, 5).to_upper()
	_check(windows._legend_shown() == ["martyrs_shield"], "the name filter finds an item by part of its name, any case")
	windows._legend_filter.text = ""
	await _click(windows._legend_kind_rect(0, kinds.size()).get_center(), MOUSE_BUTTON_LEFT)
	_check(windows._legend_shown().size() == Items.UNIQUES.size() and windows._legend_pages() == ceili(Items.UNIQUES.size() / float(ItemWindows.LEGEND_ROWS)), "all items in pages")
	await _wait(0.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_picker.png"))
	var first: String = windows._legend_shown()[0]
	await _click(windows._legend_row(0).get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.5)
	_check(world.loot.visible_items.size() == 1 and world.loot.visible_items.values()[0].item.unique == first, "a click drops just that item")
	_check(Sound._playing.get("drop_legendary", 0) > 0, "the dropped legendary item strikes the gong")
	var usable := Items.UNIQUES.keys().filter(func(key: String) -> bool: return Items.BASES[Items.UNIQUES[key].base].get("hero", "rogue") == "rogue" and key != first)
	for unique: String in usable:
		windows.pick_legendary(unique)
	windows.close_all()
	await _wait(1.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_ground.png"))
	_check(world.loot.visible_items.size() == usable.size() + 1, "every chosen item is dropped (%d)" % world.loot.visible_items.size())
	var bow := Items.create_unique("poachers_pride", 4)
	Save.inventory.bag.clear()
	Save.inventory.add(bow)
	hud.windows.toggle_inventory()
	await _wait(0.2)
	get_viewport().warp_mouse(hud.windows._grid_rect().position + Vector2(30, 40))
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_tooltip.png"))
	_check(not Save.inventory.quick_wear(Save.inventory.bag[0]), "dexterity is required")
	DevTools.run("stat_points", world)
	Save.spend_stat("dexterity", 20)
	_check(Save.inventory.quick_wear(Save.inventory.bag[0]), "with dexterity it can be worn")
	Save.inventory.equipment.weapon = Items.create_unique("last_confession", 4)
	Save.inventory.equipment_changed.emit()
	hud.windows.close_all()
	await _wait(0.3)
	_check(player.totals.powers.has("poachers_pride") and player.totals.powers.has("last_confession"), "powers of worn legendary items")
	Save.reset_stats()
	await _wait(0.3)
	_check(not player.totals.powers.has("poachers_pride") and Save.inventory.equipment.has("offhand"), "without attributes they stay on but do nothing")
	Save.spend_stat("dexterity", 20)
	await _wait(0.3)
	# A line of enemies: blades and piercing arrows. Beside the campfire,
	# whose stones stop arrows (it stands between z 10 and the line).
	player.global_position = Vector3(-5, 0.1, 10)
	await _wait(0.3)
	var lane := player.global_position + Vector3.UP * 1.4
	_check(world.combat._ray(lane, lane + Vector3.FORWARD * 9.0).is_empty(), "nothing stands between the archer and the line")
	var line: Array[Enemy] = []
	for i in 4:
		var enemy_id := world.combat.spawn_enemy("thug", player.global_position + Vector3(0.3 * (i % 2), 0, -4.0 - i * 1.3))
		await _wait(0.05)
		line.append(world.combat.enemies[enemy_id])
		line[-1].set_physics_process(false)
	player.aim_override = 0.0
	await _wait(0.3)
	player._use_slot("secondary")
	await _wait(0.6)
	_check(line.all(func(e: Enemy) -> bool: return e.life < e.max_life), "legendary bow pierces the whole line")
	for i in 2:
		var enemy_id := world.combat.spawn_enemy("thug", player.global_position + Vector3(0.6 * i, 0, -5.0 - i * 2.0))
		await _wait(0.05)
		world.combat.enemies[enemy_id].set_physics_process(false)
	# The over the shoulder view, whatever the default view is.
	Settings.third_person = true
	Settings.behind_centered = false
	world.camera.toggle_view()
	world.camera.toggle_view()
	player.aim_override = null
	Settings.behind_yaw = 0.0
	world.camera.behind_pitch = 0.12
	await _wait(0.5)
	_check(Settings.mouse_captured or DisplayServer.get_name() == "headless", "view from behind takes the mouse")
	player._use_slot("primary")
	await _wait(0.12)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_behind.png"))
	_check(hud.get_child(0).get_child(0)._target != null, "the aimed enemy is shown")
	Save.spend_skill("multishot")
	for i in 8:
		Save.spend_skill("multishot")
	world.combat._vitals[1].resource = 100.0
	player.use_skill("multishot")
	await _wait(0.15)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_volley.png"))
	# F10: the hero in the middle, seen a little from above, crosshair over the head.
	world.camera.toggle_view(true)
	world.camera.behind_pitch = 0.0
	await _wait(0.5)
	_check(Settings.third_person and Settings.behind_centered, "second view from behind")
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_center_view.png"))
	world.camera.toggle_view(true)
	await _wait(0.6)
	_check(not Settings.mouse_captured, "top view gives the mouse back")
	Net.leave()
	await _wait(0.2)
	Settings.hero = "warrior"
	Save.open(Save.create_character("Bor", "warrior"))
	Net.start_solo()
	await _wait(0.6)
	player = world.local_player()
	player.global_position = Vector3(0, 0.1, 10)
	player.aim_override = PI * 0.75
	world.camera.distance = 8.0
	await _wait(1.0)
	player._use_slot("primary")
	await _wait(0.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("l_slash.png"))


func _skill_look(folder: String) -> void:
	for hero: String in Data.HEROES:
		Settings.hero = hero
		Save.open(Save.create_character("Borzywoj", hero))
		Net.start_solo()
		await _wait(1.0)
		Save.add_xp(3000.0)
		for branch: Array in Progress.BRANCHES[hero].values():
			Save.spend_skill(branch[0])
		var player := world.local_player()
		player.global_position = Vector3(0, 0.1, 10)
		player.aim_override = GameCamera.YAW + PI / 2.0
		hud.windows.toggle_skills()
		hud.windows.toggle_sheet()
		await _wait(2.0)
		get_viewport().warp_mouse(hud.windows._skill_rect(0, 0).get_center())
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png(folder.path_join("s_%s_window.png" % hero))
		# Real click and real key on the hovered skill.
		var id: String = Progress.BRANCHES[hero].values()[0][0]
		await _click(hud.windows._skill_rect(0, 0).get_center(), MOUSE_BUTTON_LEFT)
		_check(Save.character.build.skills[id] == 2, "click raises the rank")
		await _key_press(KEY_X, false)
		_check(Save.character.skill_bar.get("skill_5", "") == id, "key assigns the slot")
		await _click(hud.windows._plus_rect(0).get_center(), MOUSE_BUTTON_LEFT)
		_check(Save.character.build.stats.get("strength", 0) == 1, "plus spends a point")
		get_viewport().get_texture().get_image().save_png(folder.path_join("s_%s_reset.png" % hero))
		var build: Dictionary = Save.character.build
		await _click(hud.windows._reset_stats_rect().get_center(), MOUSE_BUTTON_LEFT)
		_check(build.stats.is_empty() and Progress.free_stat_points(build) == (build.level - 1) * Progress.STAT_POINTS, "reset returns all attribute points")
		_check(player.build.stats.is_empty() and not build.skills.is_empty(), "host knows, skills are untouched")
		await _click(hud.windows._reset_skills_rect().get_center(), MOUSE_BUTTON_LEFT)
		_check(Progress.free_skill_points(build) == build.level and Save.character.skill_bar.values().all(func(v: String) -> bool: return v in ["", "primary", "secondary"]), "reset returns all skill points")
		_check(not player.use_skill(id), "forgotten skill cannot be used")
		for branch: Array in Progress.BRANCHES[hero].values():
			_check(Save.spend_skill(branch[0]), "skill can be learned again")
		hud.windows.close_all()
		for i in 4:
			var enemy_id := world.combat.spawn_enemy("thug", player.global_position + player.facing() * (2.0 + i * 0.8) + Vector3(i % 2, 0, 0))
			world.combat.enemies[enemy_id].set_physics_process(false)
		for branch: Array in Progress.BRANCHES[hero].values():
			world.combat._vitals[1].resource = 100.0
			player.global_position = Vector3(0, 0.1, 10)
			await _wait(0.5)
			player.use_skill(branch[0])
			await _wait(1.2 if branch[0] == "poison_cloud" else 0.22)
			get_viewport().get_texture().get_image().save_png(folder.path_join("s_%s.png" % branch[0]))
			await _wait(0.6)
		Net.leave()
		await _wait(0.2)


## Leaves the game through the options window. The process must end by itself.
func _quit_write() -> void:
	_delete_folder(Save.folder)
	Save.folder = QUIT_FOLDER
	_delete_folder(QUIT_FOLDER)
	Save.open(Save.create_character("Ala", "warrior"))
	Net.start_solo()
	await _wait(0.4)
	Save.add_gold(77)
	Save.inventory.add(Items.create("hood"))
	Save.bag_to_stash(Save.inventory.bag[0])
	hud.windows._change_option("quit")
	await _wait(5.0)
	_check(false, "the game did not quit")


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event.call_deferred(release)


## Screenshots of the inventory, stash, ground items and heroes in various gear.
func _windows(folder: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	Save.open(Save.create_character("Borzywoj", "warrior"))
	Settings.hero = "warrior"
	Settings.player_name = "Borzywoj"
	Net.start_solo()
	Save.character.gold = 1234
	for i in 60:
		var item := Items.roll(6, rng)
		item.known = i % 4 != 0
		Save._store(item, 0)
	for i in 14:
		var item := Items.roll(6, rng)
		item.known = i % 3 != 0
		Save.inventory.add(item)
	await _wait(2.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_fire.png"))
	var player := world.local_player()
	player.global_position = Vector3(0, 0.1, 11)
	for i in 9:
		world.loot.place(Items.roll(6, rng), player.global_position + Vector3(i % 3 * 1.5 - 1.5, 0, i / 3 * 1.3 - 1.0), 1)
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_ground.png"))
	hud.windows.open_stash()
	var slot := hud.windows._slot_rect("weapon")
	get_viewport().warp_mouse(slot.get_center())
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_stash.png"))
	# Real clicks through the input system.
	var inventory := Save.inventory
	await _click(slot.get_center(), MOUSE_BUTTON_LEFT)
	_check(inventory.held.get("base", "") == "rusty_sword" and not inventory.equipment.has("weapon"), "click takes the worn sword")
	await _click(slot.get_center(), MOUSE_BUTTON_LEFT)
	_check(inventory.equipment.has("weapon") and inventory.held.is_empty(), "click puts it back")
	var stored := Save.stash.size()
	var entry: Dictionary = inventory.bag[0]
	var cell := hud.windows._grid_rect().position + (Vector2(entry.x, entry.y) + Vector2(0.5, 0.5)) * ItemWindows.CELL
	await _click(cell, MOUSE_BUTTON_RIGHT)
	_check(Save.stash.size() == stored + 1, "right click stores an item while the stash is open")
	await _click(hud.windows._stash_cell_rect(0).get_center(), MOUSE_BUTTON_LEFT)
	_check(Save.stash.size() == stored, "click takes it from the stash")
	# Esc pauses the solo game, the middle button turns the camera, the chat unlocks the tools.
	hud.windows.toggle_options()
	await _wait(0.15)
	_check(get_tree().paused, "options pause the solo game")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_esc.png"))
	hud.windows.close_all()
	await _wait(0.1)
	await _key_press(KEY_ENTER, false)
	_check(hud.chat.is_typing() and hud.windows.is_typing(), "Enter opens the chat")
	hud.chat._line.text = "hello there"
	await _key_press(KEY_ENTER, false)
	await _wait(0.1)
	_check(not hud.chat.is_typing(), "Enter sends and closes the chat")
	var said: Dictionary = hud.chat._messages.back() if not hud.chat._messages.is_empty() else {}
	_check(said.get("name", "") == Net.players[1].name and said.get("text", "") == "hello there", "message shown with the author")
	var spot := hud.chat._area.get_center()
	_check(hud.chat._area.size.y > 10.0, "messages can be grabbed")
	await _drag(spot, spot + Vector2(300, -100))
	_check(Settings.windows.has("chat") and hud.chat._anchor().x > 250.0, "chat messages can be moved")
	await _key_press(KEY_ENTER, false)
	hud.chat._line.text = "/ignored"
	await _key_press(KEY_ESCAPE, false)
	await _wait(0.1)
	_check(not hud.chat.is_typing() and not hud.windows.options_open, "Esc closes only the chat")
	_check(hud.chat._messages.size() == 1, "closed chat sends nothing")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_chat.png"))
	_check(not DevTools.unlocked, "tools start locked")
	await _key_press(KEY_ENTER, false)
	hud.chat._line.text = " /Marvin "
	await _key_press(KEY_ENTER, false)
	_check(DevTools.unlocked and hud.chat._messages.back().name == "", "the word unlocks the tools and is not sent")
	await _key_press(KEY_HOME, false)
	await _wait(0.15)
	_check(hud.windows.dev_open and not get_tree().paused, "Home opens the tools")
	var old_level: int = Save.character.build.level
	await _click(hud.windows._dev_rect(DevTools.ACTIONS.find("level")).get_center(), MOUSE_BUTTON_LEFT)
	_check(Save.character.build.level == old_level + 1 and hud._banner.visible, "tool gives a level, banner is shown")
	await _click(hud.windows._dev_rect(DevTools.ACTIONS.find("god")).get_center(), MOUSE_BUTTON_LEFT)
	world.combat.damage_player(1, 99999.0)
	_check(not player.downed, "immortality works")
	var life_row := DevTools.TUNING.keys().find("enemy_life")
	await _click(hud.windows._dev_track(life_row).end + Vector2(0, -4), MOUSE_BUTTON_LEFT)
	_check(is_equal_approx(DevTools.tuning.enemy_life, 10000.0), "slider raises enemy life up to 10000%")
	await _click(hud.windows._dev_slider_row(life_row).get_center(), MOUSE_BUTTON_RIGHT)
	_check(is_equal_approx(DevTools.tuning.enemy_life, 100.0), "right button puts back the game's value")
	var items_row := DevTools.TUNING.keys().find("drop_items")
	await _click(hud.windows._dev_track(items_row).position + hud.windows._dev_track(items_row).size * Vector2(0.25, 0.5), MOUSE_BUTTON_LEFT)
	_check(absf(DevTools.tuning.drop_items - 25.0) < 1.0 and absf(DevTools.part("drop_items") - 0.25) < 0.01, "a quarter of the drop slider is a 25%% chance (%.1f)" % DevTools.tuning.drop_items)
	var field: LineEdit = hud.windows._dev_fields["drop_gold"]
	await _click(field.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	field.text = "3,5%"
	field.text_submitted.emit(field.text)
	await _wait(0.1)
	_check(is_equal_approx(DevTools.tuning.drop_gold, 3.5) and is_equal_approx(DevTools.part("drop_gold"), 0.035) and not hud.windows.is_typing(), "a typed 3.5% is a 3.5% chance")
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_dev.png"))
	DevTools.tuning = DevTools.defaults()
	DevTools.run("waypoints", world)
	_check(world.waypoints.all(func(point: Dictionary) -> bool: return point.id in Save.character.waypoints), "the tools unlock every waypoint")
	DevTools.run("god", world)
	DevTools.run("skill_points", world)
	_check(Progress.free_skill_points(Save.character.build) == old_level + 11, "extra skill points")
	DevTools.run("restore", world)
	_check(Save.character.build.level == old_level and Progress.free_skill_points(Save.character.build) == old_level, "changes can be undone")
	hud.windows.dev_open = false
	DevTools.unlocked = false
	var turn := InputEventMouseMotion.new()
	turn.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	turn.relative = Vector2(100, -40)
	world.camera._unhandled_input(turn)
	_check(absf(Settings.camera_yaw - GameCamera.YAW + 0.6) < 0.01 and Settings.camera_pitch < GameCamera.PITCH, "middle button turns the camera")
	await _wait(0.1)
	hud.windows._change_option("camera")
	_check(Settings.camera_yaw == GameCamera.YAW and Settings.camera_pitch == GameCamera.PITCH, "camera reset")
	# Choosing what is on a slot by clicking it.
	await _click(hud.bar._slot_rect(ActionBar.FIRST_SKILL).get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.bar.is_picking(), "click on the LMB slot opens the list")
	await _wait(0.1)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_picker.png"))
	await _click(hud.bar._choice_rect(1).get_center(), MOUSE_BUTTON_LEFT)
	_check(Save.character.skill_bar.attack_primary == "secondary" and Save.character.skill_bar.attack_secondary == "primary", "attacks swap places")
	Save.assign_skill("primary", "attack_primary")
	_check(player._attack_cooldown == 0.0, "choosing does not attack")
	# Page controls with real clicks.
	# Home closed the other windows when it opened the tools.
	hud.windows.open_stash()
	await _wait(0.1)
	var corner_of := func(index: int) -> Vector2:
		var control: Control = hud.windows._stash_controls.get_child(index)
		return control.global_position + control.size / 2.0
	await _click(corner_of.call(5), MOUSE_BUTTON_LEFT)
	_check(Save.pages.size() == 2 and hud.windows._stash_page == 1, "plus adds a page and shows it")
	await _click(corner_of.call(4), MOUSE_BUTTON_LEFT)
	_check(hud.windows._page_name.has_focus() and not player.input_enabled, "name of the page can be typed")
	hud.windows._page_name.text = "Skarby"
	await _click(corner_of.call(0), MOUSE_BUTTON_LEFT)
	_check(Save.pages[1].name == "Skarby" and hud.windows._stash_page == 0, "name is stored, arrow goes back")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_pages.png"))
	await _click(corner_of.call(9), MOUSE_BUTTON_LEFT)
	var page_items: Array = Save.pages[0].items
	_check(range(1, page_items.size()).all(func(i: int) -> bool:
		return Items.SLOTS.find(Items.BASES[page_items[i - 1].base].slot) <= Items.SLOTS.find(Items.BASES[page_items[i].base].slot)), "sort button sorts the page")
	await _click(hud.windows._bag_sort_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(player._attack_cooldown == 0.0, "sort buttons do not attack")
	await _click(slot.get_center(), MOUSE_BUTTON_LEFT)
	var lying := world.loot.visible_items.size()
	await _click(Vector2(990, 700), MOUSE_BUTTON_LEFT)
	_check(inventory.held.is_empty() and world.loot.visible_items.size() == lying + 1, "click outside throws the item away")
	_check(player._attack_cooldown == 0.0, "clicks in windows do not attack")
	var thrown: Dictionary = inventory.bag[0]
	var thrown_at := hud.windows._grid_rect().position + (Vector2(thrown.x, thrown.y) + Vector2(0.5, 0.5)) * ItemWindows.CELL
	await _click(thrown_at, MOUSE_BUTTON_LEFT, true)
	_check(not thrown in inventory.bag and world.loot.visible_items.size() == lying + 2, "ctrl click drops a bag item")
	var dropped_ids := world.loot._ground.keys()
	_check(world.loot._ground[dropped_ids[-1]].owner == 0, "dropped item belongs to everyone")
	# Comparison with worn items, near the right edge of the screen.
	for i in 2:
		var ring := Items.roll(6, rng)
		while ring.base != "silver_ring":
			ring = Items.roll(6, rng)
		ring.known = true
		inventory.equipment["ring2" if i else "ring"] = ring
	var shown_ring := Items.roll(6, rng)
	while shown_ring.base != "copper_ring":
		shown_ring = Items.roll(6, rng)
	inventory.add(shown_ring)
	for entry_shown: Dictionary in inventory.bag:
		if entry_shown.item.base.ends_with("ring"):
			entry_shown.item.known = true
			get_viewport().warp_mouse(hud.windows._grid_rect().position + (Vector2(entry_shown.x, entry_shown.y) + Vector2(0.5, 0.5)) * ItemWindows.CELL)
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_compare.png"))
	# Dragging by the title, staying on the screen and remembering the place.
	hud.windows.toggle_sheet()
	await _wait(0.1)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_sheet.png"))
	for window: String in ["sheet", "inventory", "stash"]:
		var from: Vector2 = hud.windows._rect(window).position
		await _drag(from + Vector2(60, 15), from + Vector2(60, 15) + Vector2(-70 if window == "inventory" else 90, 35))
		var moved: Vector2 = hud.windows._rect(window).position - from
		_check(moved.distance_to(Vector2(-70 if window == "inventory" else 90, 35)) < 12.0, "%s moves with the mouse: %s" % [window, moved])
	var place: Vector2 = hud.windows._rect("sheet").position
	await _drag(place + Vector2(60, 15), Vector2(5, 890))
	var corner: Rect2 = hud.windows._rect("sheet")
	_check(corner.position.x >= 0 and corner.end.y <= hud.windows.size.y, "window stays on the screen")
	var written := ConfigFile.new()
	_check(written.load(Settings.path) == OK and ["sheet", "inventory", "stash"].all(func(w: String) -> bool: return written.get_value("ui", "windows").has(w)), "positions are saved")
	_check(written.get_value("ui", "windows").sheet == corner.position, "saved position is the visible one")
	_check(player._attack_cooldown == 0.0, "dragging does not attack")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_moved.png"))
	hud.windows.close_all()
	await _wait(0.2)
	var label_id := world.loot.nearest(player.global_position, 3.5)
	inventory.bag.clear()
	await _click(hud.loot_labels._labels[label_id].get_center(), MOUSE_BUTTON_LEFT)
	_check(inventory.bag.size() == 1, "click on a name picks the item up")
	# Clicking a person starts a conversation; clicking an option answers.
	for target in world.interactables:
		if target.kind == "monk":
			player.global_position = target.pos + Vector3(0.3, 0.1, 2.2)
	await _wait(0.5)
	for target in world.interactables:
		if target.kind == "monk":
			await _click(world.camera.unproject_position(target.pos + Vector3.UP), MOUSE_BUTTON_LEFT)
	_check(hud.windows.partner.get("kind", "") == "monk", "click on the monk opens the dialog")
	_check(player._attack_cooldown == 0.0, "click on the monk does not attack")
	await _wait(0.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_dialog.png"))
	await _click(hud.windows._option_rect(1, 5).get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._option_rect(0, 2).get_center(), MOUSE_BUTTON_LEFT)
	get_viewport().warp_mouse(Vector2(300, 300))
	await _wait(0.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_dialog.png"))
	await _click(hud.windows._option_rect(2, 5).get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows._page == "order", "option opens its page")
	await _click(hud.windows._option_rect(1, 2).get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.partner.is_empty(), "farewell closes the dialog")
	# Bar buttons, scroll identification and the options window.
	for i in 4:
		await _click(hud.bar._button_rect(i).get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.inventory_open and hud.windows.sheet_open and hud.windows.options_open, "bar buttons open windows")
	await _click(hud.windows._menu_row("options", "display_menu").get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.submenu == "display" and not hud.windows.options_open and get_tree().paused, "screen settings open from the Esc menu")
	var windows := hud.windows
	await _click(windows._check_rect("display", "fps_limit").get_center(), MOUSE_BUTTON_LEFT)
	_check(Engine.max_fps == 60, "frame limit is switched on")
	var track := windows._slider_rect("display", "fps_limit")
	await _click(track.position + Vector2(track.size.x * 0.5, 4), MOUSE_BUTTON_LEFT)
	_check(Engine.max_fps == 140, "slider sets the limit in steps of 10")
	await _click(windows._fps_field.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(windows._fps_field.visible and windows.is_typing(), "own limit can be typed")
	windows._fps_field.text = "7a5"
	windows._fps_field.text_changed.emit("7a5")
	_check(Engine.max_fps == 75 and windows._fps_field.text == "75", "typed limit wins, only digits")
	await _click(track.position + Vector2(2, 4), MOUSE_BUTTON_LEFT)
	_check(Engine.max_fps == 75 and Settings.fps_limit == 140, "slider is inactive while a value is typed")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_display.png"))
	windows._fps_field.text = ""
	windows._fps_field.text_changed.emit("")
	_check(Engine.max_fps == 140, "empty field gives the slider back")
	await _click(windows._check_rect("display", "fps_limit").get_center(), MOUSE_BUTTON_LEFT)
	_check(Engine.max_fps == 0, "frame limit is removed")
	await _click(windows._choice_rect("display", "quality", 1).get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.quality == 1, "quality button")
	await _click(windows._choice_rect("display", "quality", 2).get_center(), MOUSE_BUTTON_LEFT)
	track = windows._slider_rect("display", "render_scale")
	await _click(track.position + Vector2(track.size.x * 0.6, 4), MOUSE_BUTTON_LEFT)
	_check(absf(Settings.render_scale - 0.8) < 0.01 and absf(get_window().scaling_3d_scale - 0.8) < 0.01, "3D resolution slider")
	await _click(track.end, MOUSE_BUTTON_LEFT)
	_check(windows._resolution_pick.visible and windows._resolution_pick.item_count >= 1, "resolutions listed")
	await _click(windows._choice_rect("display", "window_mode", 1).get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	_check(Settings.window_mode == 1 and not windows._resolution_pick.visible, "full screen uses the screen resolution")
	await _click(windows._choice_rect("display", "window_mode", 0).get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._menu_row("display", "back").get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.options_open and hud.windows.submenu.is_empty(), "back returns to the Esc menu")
	await _click(hud.windows._menu_row("options", "camera_menu").get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._choice_rect("camera", "view", 1).get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.third_person and not Settings.behind_centered, "camera window turns on the shoulder view")
	await _click(hud.windows._choice_rect("camera", "view", 2).get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.third_person and Settings.behind_centered, "then the view with the hero in the middle")
	track = hud.windows._slider_rect("camera", "sensitivity")
	await _click(track.position + Vector2(track.size.x * 0.7 / 2.8, 4), MOUSE_BUTTON_LEFT)
	_check(absf(Settings.mouse_sensitivity - 0.9) < 0.01, "mouse sensitivity slider")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = hud.windows._menu_row("camera", "center_tilt").get_center()
	get_viewport().warp_mouse(wheel.position)
	await _wait(0.05)
	Input.parse_input_event(wheel)
	await _wait(0.1)
	_check(absf(Settings.center_tilt - 15.0) < 0.01, "wheel moves a slider one step")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_camera.png"))
	await _click(hud.windows._menu_row("camera", "camera").get_center(), MOUSE_BUTTON_LEFT)
	_check(absf(Settings.mouse_sensitivity - 1.0) < 0.01, "camera reset restores sensitivity")
	await _click(hud.windows._choice_rect("camera", "view", 0).get_center(), MOUSE_BUTTON_LEFT)
	_check(not Settings.third_person, "and back to the view from above")
	await _click(hud.windows._menu_row("camera", "back").get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._menu_row("options", "settings").get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.settings_open and not hud.windows.options_open and get_tree().paused, "general options have their own window")
	_check(player._attack_cooldown == 0.0, "bar buttons do not attack")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_options.png"))
	await _click(hud.windows._menu_row("settings", "hide_helmet").get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.hide_helmet and player.hide_helmet, "option hides the helmet")
	await _click(hud.windows._menu_row("settings", "show_numbers").get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.show_numbers, "numbers are switched on")
	await _click(hud.windows._menu_row("settings", "show_fps").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	_check(Settings.show_fps and hud._fps.visible, "FPS counter is shown")
	# Key bindings by real key presses, conflicts are resolved.
	await _click(hud.windows._menu_row("settings", "back").get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._menu_row("options", "keys").get_center(), MOUSE_BUTTON_LEFT)
	var actions := Settings.DEFAULT_KEYS.keys()
	await _click(hud.windows._key_rect(actions.find("dodge"), 1).get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows._capturing == ["dodge", 1] and not player.input_enabled, "waiting for a key")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_keys.png"))
	await _key_press(KEY_K, false)
	_check(Settings.keys.dodge[1] == "K" and Settings.keys.character[0] == "", "key moves to the new action")
	await _click(hud.windows._key_rect(actions.find("character"), 0).get_center(), MOUSE_BUTTON_LEFT)
	await _key_press(KEY_J, true)
	_check(Settings.keys.character[0] == "Shift+J", "combinations can be bound")
	await _click(hud.windows._reset_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(Settings.keys == Settings.DEFAULT_KEYS, "defaults are restored")
	await _click(hud.windows._close_rect(hud.windows._keys_rect()).get_center(), MOUSE_BUTTON_LEFT)
	_check(not hud.windows.keys_open and hud.windows.options_open, "cross closes one window")
	await _wait(0.3)
	var sheet_was: bool = hud.windows.sheet_open
	await _key_press(KEY_C, true)
	_check(hud.windows.sheet_open != sheet_was, "Shift+C toggles the character sheet")
	await _key_press(KEY_C, false)
	_check(hud.windows.sheet_open != sheet_was, "C alone does not")
	await _click(hud.windows._menu_row("options", "sound_menu").get_center(), MOUSE_BUTTON_LEFT)
	_check(hud.windows.submenu == "sound", "sound window opens")
	_check(Sound._music_on and Sound._tracks.size() == Sound.PLAYLIST.size(), "music plays in the game")
	var volume_track: Rect2 = hud.windows._slider_rect("sound", "volume_effects")
	await _click(Vector2(volume_track.position.x - 4.0, volume_track.get_center().y), MOUSE_BUTTON_LEFT)
	var effects_bus := AudioServer.get_bus_index("Effects")
	_check(Settings.volume_effects == 0.0 and AudioServer.is_bus_mute(effects_bus), "effects volume slider mutes the effects")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_sound.png"))
	await _click(Vector2(volume_track.end.x + 4.0, volume_track.get_center().y), MOUSE_BUTTON_LEFT)
	_check(Settings.volume_effects == 1.0 and not AudioServer.is_bus_mute(effects_bus), "and turns them up again")
	await _click(hud.windows._menu_row("sound", "back").get_center(), MOUSE_BUTTON_LEFT)
	await _click(hud.windows._menu_row("options", "resume").get_center(), MOUSE_BUTTON_LEFT)
	_check(not hud.windows.options_open, "return to game closes options")
	await _key_press(KEY_TAB, false)
	await _wait(0.1)
	_check(Settings.map_shown and hud.big_map.visible and not hud.minimap.visible, "Tab shows the large map")
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_map.png"))
	await _key_press(KEY_TAB, false)
	await _wait(0.1)
	_check(not Settings.map_shown and hud.minimap.visible, "and hides it again")
	await _key_press(KEY_ALT, false)
	_check(not Settings.labels_shown, "Alt hides item names")
	await _key_press(KEY_ALT, false)
	_check(Settings.labels_shown, "and shows them again")
	inventory.bag.clear()
	var unknown := Items.roll(6, rng)
	while unknown.known:
		unknown = Items.roll(6, rng)
	inventory.add(unknown)
	Save.character.scrolls = 1
	var first_cell := hud.windows._grid_rect().position + Vector2(0.5, 0.5) * ItemWindows.CELL
	await _click(first_cell, MOUSE_BUTTON_RIGHT)
	_check(unknown.known and Save.character.scrolls == 0, "right click uses a scroll")
	hud.windows.close_all()
	world.combat.damage_player(1, 60.0)
	player.global_position = Vector3(2, 0.1, 12)
	Net.send_event("portal_open", [1, Vector3(4.5, 0, 10), Vector3(4, 0.1, 11), Village.campfire() + Portals.CAMP_SPOTS[0]])
	get_viewport().warp_mouse(hud.bar._slot_rect(0).get_center())
	for i in 3:
		Net.send_event_private(1, "supply", [["scrolls", "potions", "tonics"][i], player.global_position + Vector3(i * 1.4 - 2.6, 0, -2.2)])
	for i in 3:
		world.combat.spawn_enemy(["thug", "knifer", "crossbowman"][i], player.global_position + Vector3(i * 2 - 2, 0, -5))
	await _wait(1.0)
	var screen := get_viewport().get_texture().get_image()
	screen.save_png(folder.path_join("w_hud.png"))
	var globe := screen.get_region(Rect2i(310, 750, 330, 150))
	globe.resize(1320, 600, Image.INTERPOLATE_NEAREST)
	globe.save_png(folder.path_join("w_globe.png"))
	world.combat.damage_player(1, 99999.0)
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_death.png"))
	await _click(hud._death._button.global_position + Vector2(40, 20), MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_check(not player.downed and World.in_camp(player.global_position), "button brings the hero back")
	Net.leave()
	await _wait(0.3)
	menu._character_option.select(0)
	menu._refresh()
	await _wait(0.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_menu.png"))
	await _wait(0.2)
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 205, 0)
	stage.add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("5a6068")
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color.WHITE
	holder.environment.ambient_light_energy = 0.6
	stage.add_child(holder)
	var camera := Camera3D.new()
	camera.fov = 26.0
	stage.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.5, -10), Vector3(0, 1.0, 0))
	camera.make_current()
	var outfits := [
		["warrior", []],
		["warrior", ["hatchet", "wooden_shield", "iron_cap", "wool_tunic", "cloth_wraps", "linen_trousers", "worn_shoes"]],
		["warrior", ["great_sword", "hood", "plated_jerkin", "leather_gloves", "padded_trousers", "strapped_boots"]],
		["rogue", []],
		["rogue", ["kitchen_knives", "hood", "wool_tunic", "cloth_wraps", "linen_trousers", "worn_shoes"]],
		["rogue", ["stilettos", "long_bow", "iron_cap", "plated_jerkin", "leather_gloves", "padded_trousers", "strapped_boots"]],
	]
	for i in outfits.size():
		var equipment := {}
		for base: String in outfits[i][1]:
			equipment[Items.BASES[base].slot] = Items.create(base)
		var model := CharacterModel.new()
		model.position.x = 3.2 - i * 1.3
		stage.add_child(model)
		model.build(Items.look(outfits[i][0], equipment))
	await _wait(1.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_outfits.png"))
	camera.look_at_from_position(Vector3(0, 2.5, 10), Vector3(0, 1.0, 0))
	sun.rotation_degrees = Vector3(-30, 25, 0)
	await _wait(0.3)
	get_viewport().get_texture().get_image().save_png(folder.path_join("w_outfits_back.png"))
	stage.queue_free()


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


## Screenshots of the village: from above, the campfire as the game camera sees it,
## the huntress on her bench from the front and the side, the houses and the
## trail into the forest.
func _village_look(folder: String) -> void:
	Net.start_solo()
	await _wait(1.0)
	hud.hide()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var fire := Village.campfire()
	var hunter: Dictionary = Village.people().filter(func(person: Dictionary) -> bool: return person.kind == "hunter")[0]
	var seat: Vector3 = hunter.pos
	var ahead := Vector3(-sin(hunter.turn), 0, -cos(hunter.turn))
	var side := ahead.cross(Vector3.UP)
	for view: Array in [["above", Vector3(-2, 48, 8), Vector3(-2, 0, 6)], ["fire", fire + Vector3(7, 9, 11), fire + Vector3(0, 0.5, 0)],
			["bench", seat + ahead * 4.8 + Vector3(0, 2.2, 0), seat + Vector3(0, 0.5, 0)],
			["bench_side", seat + side * 2.4 + ahead * 0.3 + Vector3(0, 1.2, 0), seat + Vector3(0, 0.6, 0)],
			["houses", Vector3(14, 16, 22), Vector3(-12, 0, 2)],
			["trail", world.map.trail[70] + Vector3(7, 11, 9), world.map.trail[70]]]:
		camera.look_at_from_position(view[1], view[2], Vector3.FORWARD if view[0] == "above" else Vector3.UP)
		await _wait(0.4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("village_look_%s.png" % view[0]))


## A new hero: the intro boards first, then the elder waiting by the campfire
## tells about the village, and the monk still calls at the gate the first time.
func _welcome() -> void:
	# Polish has the recorded voices.
	Lang.current = "pl"
	# A view from behind left by another hero must not carry over to a new one.
	Settings.third_person = true
	Net.start_solo()
	await _wait(0.5)
	_check(Sound.is_speaking(), "the intro board is read aloud")
	var player := world.local_player()
	var spot := Village.welcome_spot()
	_check(not spot.is_empty() and world._elder_model.position.distance_to(spot.pos) < 0.01, "the elder waits by the campfire for a new hero")
	var intro := get_children().filter(func(node: Node) -> bool: return node is IntroScreen)
	_check(intro.size() == 1 and world.intro_playing, "a new character first sees the intro")
	_check(not player.input_enabled, "the hero stands still during the intro")
	_check(not Settings.third_person, "a new hero starts in the view from above")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "the campfire is not heard during the intro")
	var board: Control = intro[0]._frame
	_check(absf(board.size.x / board.size.y - 16.0 / 9.0) < 0.01 and get_viewport().get_visible_rect().grow(1.0).encloses(board.get_rect()),
			"the boards keep 16:9: %s" % board.get_rect())
	await _wait(2.0)
	_check(hud.windows.partner.is_empty(), "the elder waits for the intro to end")
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _wait(IntroScreen.FADE + 0.5)
	_check(not world.intro_playing and Save.character.seen.has("intro") and not is_instance_valid(intro[0]), "Esc skips the intro")
	_check(player.input_enabled, "the hero moves again after the intro")
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")) or Settings.volume_ambience <= 0.001, "the campfire is heard again")
	_check(hud.windows.partner.get("kind", "") == "elder" and hud.windows._page == "welcome", "the elder by the fire welcomes a new hero")
	_check(Save.character.seen.has("elder/met"), "the welcome counts as meeting the elder")
	await _wait(0.1)
	_check(Sound.is_speaking(), "the elder says his welcome aloud")
	for page in 6:
		if hud.windows.partner.is_empty():
			break
		hud.windows._choose(Dialogs.options("elder", hud.windows._page)[0])
		await _wait(0.1)
	_check(hud.windows.partner.is_empty(), "the welcome ends with the last answer")
	await _wait(0.1)
	_check(not Sound.is_speaking(), "the voice stops when the talk ends")
	# Back at the greeting after a question, he does not say it again.
	hud.windows.talk_to(world._elder)
	await _wait(0.1)
	_check(Sound.is_speaking(), "the greeting is said when the talk opens")
	hud.windows._choose(Dialogs.options("elder", "start").filter(func(option: Dictionary) -> bool: return option.has("goto"))[0])
	await _wait(0.1)
	_check(Sound.is_speaking(), "an answer is said aloud")
	hud.windows._choose({"text": "dialog.back", "goto": "start"})
	await _wait(0.1)
	_check(hud.windows._page == "start" and not Sound.is_speaking(), "going back does not repeat the greeting")
	hud.windows._choose({"text": "dialog.bye"})
	await _wait(0.1)
	hud.windows.talk_to(world._elder)
	await _wait(0.1)
	_check(not Sound.is_speaking(), "a second talk does not repeat the greeting either")
	hud.windows._choose({"text": "dialog.bye"})
	await _wait(0.5)
	_check(world._elder_model.position.distance_to(spot.pos) < 0.01, "the elder stays by the fire while the hero is in the village")
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, -6)
	await _wait(0.3)
	_check(world._elder_model.position.distance_to(world._elder_home.origin) < 0.01 and world._elder.pos == world._elder_home.origin, "the elder goes to his place while the hero is away")
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, 8)
	await _wait(0.6)
	_check(hud.windows.partner.is_empty(), "the monk keeps quiet until the hero is by the gate")
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, 3)
	await _wait(0.6)
	await _until(func() -> bool: return hud.windows.partner.get("kind", "") == "monk" and hud.windows._page == "intro", 2.0,
			"the monk calls at the gate the first time, also after the elder's welcome")
	hud.windows._choose({"text": "dialog.monk.later"})
	await _wait(0.2)
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, -6)
	await _wait(0.5)
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, 3)
	await _wait(0.6)
	_check(hud.windows.partner.is_empty(), "the monk calls only once")
	# The elder's quest: the tax collector. Asked about him, he gives it; the
	# collector's death moves it on; the elder pays with gold and his sword.
	Lang.current = "en"
	player.global_position = world._elder.pos + Vector3(1.5, 0.1, 0)
	hud.windows.talk_to(world._elder)
	await _wait(0.1)
	hud.windows._choose({"text": "dialog.elder.ask_collector", "goto": "collector"})
	await _wait(0.1)
	var accept := Dialogs.options("elder", "collector").filter(func(option: Dictionary) -> bool: return option.get("action", "") == "accept_collector")
	_check(accept.size() == 1, "asked about the collector, the elder offers his quest")
	hud.windows._choose(accept[0])
	await _wait(0.1)
	_check(Quests.stage("collector") == 1 and Save.character.tracked == "collector" and "collector" in Quests.active(), "the collector quest is in the quest log and tracked")
	_check(Lang.t(Quests.goal("collector")) == Lang.t("quest.collector.goal_find"), "its goal sends the hero to the barn")
	hud.windows._choose({"text": "dialog.bye"})
	await _wait(0.1)
	var gold_before: int = Save.character.gold
	world.combat._on_event("boss_down", ["collector", Vector3(0, 0, -20)])
	await _wait(0.1)
	_check(Quests.stage("collector") == Quests.KILLED and Lang.t(Quests.goal("collector")) == Lang.t("quest.collector.goal_return"), "the collector's death sends the hero back to the elder")
	Save.character.tracked = ""
	hud.quests._chosen = "collector"
	hud.quests.log_open = true
	hud.quests._gui_input(_mouse_button(hud.quests._track_rect().get_center(), true))
	_check(Save.character.tracked == "collector" and hud.tracker._shown() and not hud.quests.log_open, "a quest awaiting its report can be tracked and appears after the log closes")
	hud.windows.talk_to(world._elder)
	await _wait(0.1)
	var report := Dialogs.options("elder", "start").filter(func(option: Dictionary) -> bool: return option.get("action", "") == "report_collector")
	_check(report.size() == 1, "the elder hears the report")
	hud.windows._choose(report[0])
	await _wait(0.1)
	_check(Quests.stage("collector") == Quests.DONE and Save.character.gold == gold_before + Quests.LIST.collector.gold, "the elder pays the reward")
	_check(Quests.has_item("elders_sword"), "and gives his family sword")
	hud.windows._choose({"text": "dialog.bye"})


## The village: houses, fence, people with their conversations, and trade.
func _village(folder: String) -> void:
	# The elder by the fire would welcome the new hero before the monk can.
	World.greetings = false
	Net.start_solo()
	await _wait(0.5)
	var player := world.local_player()
	_check(World.in_camp(player.global_position), "heroes start in the village")
	var people := {}
	for target: Dictionary in world.interactables:
		people[target.kind] = target
	for kind: String in ["monk", "merchant", "smith", "elder", "hunter"]:
		_check(people.has(kind), "%s stands in the village" % kind)
		for language: String in ["en", "pl"]:
			_check(Lang.languages[language].has("person." + kind) and Lang.languages[language].has("interact." + kind), "%s has a name (%s)" % [kind, language])
		for page: String in Dialogs.PEOPLE[kind]:
			for language: String in ["en", "pl"]:
				_check(Lang.languages[language].has(Dialogs.PEOPLE[kind][page].text), "text of %s/%s (%s)" % [kind, page, language])
			for option: Dictionary in Dialogs.PEOPLE[kind][page].options:
				_check(Lang.languages.en.has(option.text) and Lang.languages.pl.has(option.text), "option " + option.text)
	_check(world.scenery.obstacles.all(func(spot: Vector3) -> bool:
		return not ForestMap.VILLAGE.has_point(Vector2(spot.x, spot.z))), "no forest trees inside the village")
	for house: Rect2 in Village.footprints():
		_check(ForestMap.VILLAGE.encloses(house), "house inside the fence")
		for other: Rect2 in Village.footprints():
			_check(house == other or not house.intersects(other), "houses do not overlap")
	# The fence holds everywhere except the gate.
	var space := world.get_world_3d().direct_space_state
	var blocked := func(from: Vector3, to: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP, to + Vector3.UP)).is_empty()
	var village := ForestMap.VILLAGE
	_check(blocked.call(Vector3(8, 0, village.end.y - 3), Vector3(8, 0, village.end.y + 3)), "the southern fence is closed")
	_check(blocked.call(Vector3(village.end.x - 1, 0, 15), Vector3(village.end.x + 3, 0, 15)), "the eastern fence is closed")
	_check(not blocked.call(Vector3(0, 0, -11), Vector3(0, 0, -17)), "the gate is open")
	_check(blocked.call(Vector3(-6, 0, -12), Vector3(-6, 0, -17)), "the fence beside the gate is closed")
	# The author places the houses in scenes/village.tscn; none may hide a person
	# from the game camera (south-east, GameCamera.PITCH): a roof 6.2 m high
	# covers the ground this far behind it.
	_check(Village.people().size() == 5 and Village.things().any(func(thing: Dictionary) -> bool: return thing.stash), "the village scene has its people and the stash")
	var shadow := (Village.WALL_TOP + 3.1 - 1.0) / tan(GameCamera.PITCH)
	for person: Dictionary in Village.people():
		var hidden := false
		for step in ceili(shadow / 0.5):
			var spot := Vector2(person.pos.x, person.pos.z) + Vector2(1, 1).normalized() * (0.5 + step * 0.5)
			hidden = hidden or Village.footprints().any(func(house: Rect2) -> bool: return house.has_point(spot))
		_check(not hidden, "%s is not hidden by a house" % person.kind)
	_check(world.get_children().filter(func(node: Node) -> bool: return node is Grazer).size() == 6, "animals graze in the pens")
	_check(Save.character.waypoints.has("village"), "the village waypoint is known from the start")
	# The monk greets a hero at the gate once and gives the quest of the ring.
	# A hero walking out through the gate is called and the talk stays open outside.
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, 3)
	World.greetings = true
	await _wait(0.5)
	_check(hud.windows.partner.get("kind", "") == "monk" and hud.windows._page == "intro", "the monk speaks first at the gate")
	player.global_position = ForestMap.GATE + Vector3(0, 0.1, -6)
	await _wait(0.3)
	_check(hud.windows.partner.get("kind", "") == "monk", "the talk stays open while walking out of the gate")
	hud.windows._choose(Dialogs.options("monk", "intro").filter(func(option: Dictionary) -> bool: return option.get("goto", "") == "quest")[0])
	hud.windows._choose({"text": "dialog.monk.accept", "action": "accept_ring"})
	_check(Quests.stage("ring") == 1 and Save.character.tracked == "ring", "the quest is taken and tracked")
	# The tracker lies under the windows and can be dragged like the chat.
	var tracker := hud.tracker
	_check(tracker.get_index() < hud.windows.get_index(), "the tracked quest lies under the windows")
	var grab := tracker.corner() + Vector2(20, 10)
	for event: InputEvent in [_mouse_button(grab, true), _mouse_motion(grab + Vector2(-300, 120)), _mouse_button(grab + Vector2(-300, 120), false)]:
		tracker._unhandled_input(event)
	_check(tracker.corner().distance_to(Vector2(Settings.windows.quest_tracker)) < 1.0 and tracker.corner().x < grab.x - 250.0, "the tracker is dragged")
	Settings.windows.erase("quest_tracker")
	# Effects: the aura of the monk's ring shows an icon that tells what it does
	# and can be dragged.
	var effects := hud.effects
	Save.inventory.equipment.ring = Items.create_unique("monks_ring", 2)
	Save.inventory._equipment_updated()
	await _wait(0.2)
	_check(effects.effects().has("aura"), "the aura of the ring shows as an effect")
	_check(effects.describe("aura")[1] == Lang.t("power_text.monks_ring"), "hovering the aura tells what it does")
	var start := effects.corner()
	var hold := effects.icon_rect(0).get_center()
	for event: InputEvent in [_mouse_button(hold, true), _mouse_motion(hold + Vector2(400, 200)), _mouse_button(hold + Vector2(400, 200), false)]:
		effects._unhandled_input(event)
	_check(effects.corner().distance_to(start + Vector2(400, 200)) < 1.0, "the effects are dragged")
	# F12 puts the moved parts of the interface back in their default places.
	Settings.windows["minimap"] = Vector2(300, 300)
	var f12 := InputEventKey.new()
	f12.physical_keycode = KEY_F12
	f12.pressed = true
	_check(f12.is_action_pressed("reset_layout"), "F12 resets the interface layout")
	hud._unhandled_input(f12)
	_check(Settings.windows.is_empty() and effects.corner().distance_to(start) < 1.0, "the moved interface goes back to its default places")
	# Default places keep to a 16:9 strip in the middle of wider screens.
	_check(UiStyle.frame(Vector2(1600, 900)) == Rect2(0, 0, 1600, 900) and UiStyle.frame(Vector2(1440, 900)) == Rect2(0, 0, 1440, 900),
			"up to 16:9 the interface uses the whole screen")
	_check(UiStyle.frame(Vector2(2100, 900)) == Rect2(250, 0, 1600, 900), "a wide screen keeps the interface in a 16:9 strip in the middle")
	var screen := hud.minimap.size
	for part: Control in [hud.minimap, effects, hud.tracker]:
		part.size = Vector2(2100, 900)
	_check(effects.corner().x == 268.0 and hud.minimap.frame().end.x == 1830.0 and hud.tracker.corner().x + QuestTracker.WIDTH == 1830.0,
			"on a wide screen the effects, minimap and tracker stand by the 16:9 strip, not at the edges")
	for part: Control in [hud.minimap, effects, hud.tracker]:
		part.size = screen
	Save.inventory.equipment.erase("ring")
	Save.inventory._equipment_updated()
	_check(not Dialogs.options("monk", "start").any(func(option: Dictionary) -> bool: return option.get("action", "") == "return_ring"), "no ring, nothing to give back")
	hud.windows.close_all()
	await _wait(0.6)
	_check(hud.windows.partner.is_empty(), "the monk greets only once")
	# The ring lies in a chest in the cave, guarded by the she-bear and her cubs;
	# the chest opens when she dies. A waypoint always stands near the cave.
	var cave := world.map.cave_spot
	_check(cave.is_finite() and world.map.kinds[world.map.cave] == "cave", "the forest has a cave")
	var cave_point: Array = world.waypoints.filter(func(point: Dictionary) -> bool: return point.id == "cave")
	_check(cave_point.size() == 1 and cave_point[0].pos.distance_to(cave) < 25.0, "a waypoint stands near the cave")
	var cave_chest: Node3D = world.scenery.chests.get("cave")
	_check(cave_chest != null and cave_chest.global_position.distance_to(cave) < 2.0, "a chest stands in the cave")
	var cave_lid: Node3D = cave_chest.find_child("Lid_Pivot", true, false) if cave_chest else null
	var shut := cave_lid.global_basis if cave_lid else Basis()
	var guard_pack := world.map.packs.find(world.map.packs.filter(func(pack: Dictionary) -> bool: return pack.get("style", "") == "cave")[0])
	world.map.packs[guard_pack].spawned = true
	var home: Vector3 = world.map.packs[guard_pack].pos
	var bear: Enemy = world.combat.enemies[world.combat.spawn_enemy("bear", home + Vector3(0, 0.1, 0))]
	bear.prepare({"pack": guard_pack, "leash": Combat.CAVE_LEASH})
	world.combat.dev["god"] = true
	player.global_position = cave + Vector3(1, 0.1, 1)
	await _wait(1.0)
	_check(not world.loot.visible_items.values().any(func(entry: Dictionary) -> bool: return entry.item.unique == "monks_ring"), "the she-bear guards the ring")
	# Beyond her leash she does not follow but goes back to the cave.
	var away := home + (home - cave).normalized() * (Combat.CAVE_LEASH + 8.0)
	player.global_position = away + Vector3(0, 0.1, 0)
	bear.alert(1)
	await _wait(3.0)
	_check(bear.global_position.distance_to(home) < Combat.CAVE_LEASH, "the she-bear stays by her cave")
	player.global_position = cave + Vector3(1, 0.1, 1)
	await _wait(0.3)
	world.combat._damage_enemy(bear, 99999.0, Vector3.FORWARD, 0.0, 1)
	world.combat.dev["god"] = false
	await _wait(3.6)
	_check(cave_lid != null and cave_lid.global_basis.z.angle_to(shut.z) > deg_to_rad(60.0), "the chest opens when the she-bear dies")
	var by_chest: Array = world.loot.visible_items.values().filter(func(entry: Dictionary) -> bool: return entry.node.global_position.distance_to(cave_chest.global_position) < 4.0)
	_check(by_chest.any(func(entry: Dictionary) -> bool: return entry.item.unique == "monks_ring"), "the ring lies by the chest")
	_check(by_chest.size() >= 3, "other things lie by the chest too (%d)" % by_chest.size())
	if not folder.is_empty():
		get_viewport().get_texture().get_image().save_png(folder.path_join("cave_chest.png"))
	_check(Save.character.waypoints.size() == 1, "no forest waypoint found yet")
	Save.inventory.add(Items.create_unique("monks_ring", 2))
	_check(Quests.goal("ring") == "quest.ring.goal_return", "the goal changes once the ring is found")
	Save.inventory.equipment.ring = Save.inventory.bag.filter(func(bag_entry: Dictionary) -> bool: return bag_entry.item.unique == "monks_ring")[0].item
	Save.inventory.remove(Save.inventory.bag.filter(func(bag_entry: Dictionary) -> bool: return bag_entry.item.unique == "monks_ring")[0])
	Save.inventory._equipment_updated()
	await _wait(0.4)
	_check(player.totals.powers.has("monks_ring") and player._aura != null, "the ring makes the hero shine")
	var hurt: float = world.combat._vitals[1].totals.max_life * 0.5
	world.combat._vitals[1].life = hurt
	await _wait(1.0)
	_check(world.combat._vitals[1].life > hurt + 1.0, "the aura heals")
	# Waypoints: the one of the forest is found by walking there, then both lead to each other.
	player.global_position = world.waypoints[1].pos + Vector3(2, 0.1, 0)
	await _wait(0.5)
	_check(Save.character.waypoints.has(world.waypoints[1].id), "a forest waypoint is found")
	Net.send_request("waypoint", [0])
	await _wait(0.3)
	_check(player.global_position.distance_to(world.waypoints[0].pos) < 4.0, "the waypoint takes the hero to the village")
	var gold_before: int = Save.character.gold
	hud.windows.talk_to(people.monk)
	_check(Dialogs.options("monk", "start").any(func(option: Dictionary) -> bool: return option.get("action", "") == "return_ring"), "the ring can be given back")
	hud.windows._choose({"text": "dialog.monk.give_ring", "action": "return_ring"})
	_check(Quests.stage("ring") == Quests.DONE and not Quests.has_item("monks_ring") and Save.character.gold == gold_before + Quests.LIST.ring.gold,
			"giving back the ring ends the quest with a reward")
	_check(Save.character.tracked.is_empty(), "a finished quest is not tracked")
	hud.windows.close_all()
	# Trade with the merchant.
	Save.character.gold = 5000
	player.global_position = people.merchant.pos + Vector3(1.6, 0.1, 0)
	await _wait(0.2)
	hud.windows.talk_to(people.merchant)
	hud.windows._choose({"text": "dialog.merchant.ask_trade", "action": "trade"})
	_check(hud.windows.shop == "merchant" and hud.windows.inventory_open and hud.windows.partner.is_empty(), "trade opens the goods and the bag")
	var goods := Shop.goods("merchant")
	_check(goods.size() == Shop.GOODS.merchant + Shop.GAMBLES, "merchant has goods")
	_check(goods.filter(func(item: Dictionary) -> bool: return not item.known).size() == Shop.GAMBLES, "some goods are a gamble")
	_check(goods.all(func(item: Dictionary) -> bool: return item.level <= Save.character.build.level), "goods fit the hero's level")
	var item: Dictionary = goods[0]
	var cost := Shop.price(item)
	_check(Shop.buy("merchant", item).is_empty() and Save.character.gold == 5000 - cost, "buying costs gold")
	var entry: Dictionary = {}
	for bag_entry: Dictionary in Save.inventory.bag:
		if bag_entry.item.uid == item.uid:
			entry = bag_entry
	_check(not entry.is_empty() and not Shop.goods("merchant").has(item), "bought item is in the bag")
	var gold: int = Save.character.gold
	Save.inventory.take(entry)
	hud.windows._sell_held()
	_check(Save.character.gold == gold + Shop.sell_price(item) and Shop.goods("merchant").has(item), "selling gives gold, the item can be bought back")
	_check(Shop.sell_price(item) < cost, "traders buy cheaper than they sell")
	var scrolls: int = Save.character.scrolls
	Save.character.scrolls = 0
	_check(Shop.buy_supply("scrolls", Data.SCROLL_LIMIT).is_empty() and Save.character.scrolls == 1, "merchant sells scrolls")
	Save.character.scrolls = scrolls
	Save.character.gold = 0
	_check(Shop.buy("merchant", Shop.goods("merchant")[0]) == "shop.no_gold", "no gold, no goods")
	var smith := Shop.goods("smith")
	_check(smith.all(func(thing: Dictionary) -> bool: return thing.known and Items.BASES[thing.base].slot not in ["amulet", "ring"]), "smith sells known weapons and armour")
	if not folder.is_empty():
		Save.character.gold = 800
		await _wait(0.5)
		get_viewport().get_texture().get_image().save_png(folder.path_join("village_shop.png"))
	player.global_position = Vector3(0, 0.1, 3)
	await _wait(0.3)
	_check(hud.windows.shop.is_empty(), "walking away closes trade")
	hud.bar._unhandled_input(_mouse_button(hud.bar._button_rect(ActionBar.BUTTONS.find("quests")).get_center(), true))
	_check(hud.quests.log_open, "the bar button opens the quest log")
	hud.quests.toggle_log()
	if not folder.is_empty():
		# The quest log, the tracker and the aura icon.
		Save.character.quests.ring = 1
		Save.character.tracked = "ring"
		Save.inventory.equipment.ring = Items.create_unique("monks_ring", 2)
		Save.inventory._equipment_updated()
		hud.quests.toggle_log()
		await _wait(0.5)
		get_viewport().get_texture().get_image().save_png(folder.path_join("quest_log.png"))
		hud.quests.toggle_log()
		hud.windows.talk_to(people.monk)
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png(folder.path_join("monk.png"))
		hud.windows.close_all()
		hud.windows.talk_to(people.elder)
		player.global_position = people.elder.pos + Vector3(1.8, 0.1, 0)
		await _wait(0.6)
		get_viewport().get_texture().get_image().save_png(folder.path_join("village_elder.png"))
		hud.windows.close_all()
		for spot: Vector3 in [Vector3(0, 0.1, 2), Vector3(0, 0.1, -16), Vector3(-6, 0.1, -6), Vector3(7, 0.1, -5), Vector3(17, 0.1, 13)]:
			player.global_position = spot
			await _wait(1.0)
			get_viewport().get_texture().get_image().save_png(folder.path_join("village_%d_%d.png" % [spot.x, spot.z]))
		Settings.map_shown = true
		await _wait(0.4)
		get_viewport().get_texture().get_image().save_png(folder.path_join("village_map.png"))
		Settings.map_shown = false
		print("fps in the village: ", Engine.get_frames_per_second())


## Screenshots of the forest: a group in the middle of a deep part, a wall with
## its opening, and the Tab map; frames per second with the whole forest built.
func _forest(folder: String) -> void:
	Combat.packs_enabled = true
	Net.start_solo()
	await _wait(0.5)
	var map := world.map
	var cell: Vector2i = map.path.back()
	var player := world.local_player()
	player.global_position = ForestMap.center(cell) + Vector3(0, 0.1, 10)
	world.combat.dev["god"] = true
	await _wait(4.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_group.png"))
	# Averaged without vsync: a single reading right after a jump or a
	# screenshot only shows that hitch.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _measure("among %d enemies" % world.combat.enemies.size())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var gap: Vector3 = map.openings(cell)[0]
	world.combat.dev["god"] = true
	player.global_position = gap.lerp(ForestMap.center(cell), 0.25) + Vector3.UP * 0.1
	await _wait(1.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_gap.png"))
	Settings.map_shown = true
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_map.png"))
	Settings.map_shown = false
	# The cave with the she-bear, the things to find and the maps of a seen forest.
	player.global_position = map.cave_spot + Vector3(11, 0.1, 11)
	await _wait(3.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_cave.png"))
	print("cave guards: ", world.combat.enemies.values().filter(func(enemy: Enemy) -> bool: return enemy.kind.begins_with("bear")).size())
	var shown := {}
	for poi: Dictionary in map.pois:
		if shown.has(poi.kind):
			continue
		shown[poi.kind] = true
		player.global_position = poi.pos + Vector3(5, 0.1, 5)
		await _wait(1.2)
		get_viewport().get_texture().get_image().save_png(folder.path_join("forest_%s.png" % poi.kind))
	# The fields: crops, fences and the tax collector before the barn.
	var crop_cells := map.all_cells().filter(func(c: Vector2i) -> bool: return map.kinds[c] == "field")
	if not crop_cells.is_empty():
		player.global_position = ForestMap.center(crop_cells[0]) + Vector3(6, 0.1, 6)
		await _wait(1.5)
		get_viewport().get_texture().get_image().save_png(folder.path_join("fields_crops.png"))
	player.global_position = ForestMap.center(map.field_entry) + Vector3(0, 0.1, 14)
	await _wait(1.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("fields_entry.png"))
	player.global_position = map.barn_spot + Vector3(0, 0.1, 15)
	await _wait(3.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("fields_collector.png"))
	Settings.map_shown = true
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_map_seen.png"))
	Settings.map_shown = false
	hud.region_map.toggle()
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png(folder.path_join("region_map.png"))
	hud.region_map.toggle()
	world.camera.toggle_view(false)
	player.global_position = gap.lerp(ForestMap.center(cell), 0.25) + Vector3.UP * 0.1
	await _wait(1.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("forest_behind.png"))
	world.camera.toggle_view(false)
	player.global_position = Vector3(0, 0.1, 3)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _measure("in the camp, %d enemies alive" % world.combat.enemies.size())
	Combat.packs_enabled = false
	for enemy: Enemy in world.combat.enemies.values():
		world.combat._damage_enemy(enemy, 99999.0, Vector3.FORWARD, 0.0, 1)
	await _measure("in the camp, none")


## The night sky and light: the view from behind towards the moon, north and
## south from a forest clearing and the village, and the default view from above.
## Screenshots of the enemies of the fields coming at the hero, from above and from behind.
func _field_foes(folder: String) -> void:
	Net.start_solo()
	await _wait(0.5)
	world.combat.dev["god"] = true
	var player := world.local_player()
	player.global_position = ForestMap.center(world.map.field_entry) + Vector3(0, 0.1, 0)
	await _wait(1.0)
	for i in 2:
		world.combat.spawn_enemy("soldier", player.global_position + Vector3(-3 + i * 2.0, 0.1, -7))
	world.combat.spawn_enemy("bull", player.global_position + Vector3(4, 0.1, -6))
	await _wait(1.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("foes_top.png"))
	world.camera.toggle_view(false)
	Settings.behind_yaw = 0.0
	await _wait(0.6)
	get_viewport().get_texture().get_image().save_png(folder.path_join("foes_behind.png"))
	world.camera.toggle_view(false)


## The elder's welcome by the campfire as a new hero sees it, in every view.
func _welcome_look(folder: String) -> void:
	Net.start_solo()
	await _until(func() -> bool: return hud.windows.partner.get("kind", "") == "elder", 8.0, "the elder welcomes")
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("welcome_top.png"))
	_check(not hud.windows._dialog_rect().has_point(world.camera.unproject_position(world._elder.pos + Vector3.UP * 1.6)),
			"the dialog leaves the elder's head free")
	_check(UiCursor.shown() == "normal", "the game shows its own pointer")
	var to_hero := (world.local_player().global_position - world._elder_model.position) * Vector3(1, 0, 1)
	var facing := -world._elder_model.global_basis.z * Vector3(1, 0, 1)
	_check(facing.normalized().dot(to_hero.normalized()) > 0.9, "the elder faces the hero")
	var area := hud.windows._dialog_rect()
	var head := world.camera.unproject_position(world._elder.pos + Vector3.UP * 1.9)
	_check(area.end.y <= head.y and absf(area.get_center().x - head.x) < 40.0, "the dialog stands over the elder: %s head %s" % [area, head])
	Input.warp_mouse(world.camera.unproject_position(world._elder.pos + Vector3.UP * 1.0))
	await _wait(0.3)
	_check(UiCursor.shown() == "talk", "the pointer turns gold over a person: " + UiCursor.shown())
	Input.warp_mouse(Vector2(40, 300))
	await _wait(0.3)
	_check(UiCursor.shown() == "normal", "and back to bronze over the ground")
	hud.windows.partner = {}
	hud.show_region("fields")
	await _wait(1.0)
	get_viewport().get_texture().get_image().save_png(folder.path_join("region_banner.png"))
	for view: int in 2:
		world.camera.toggle_view(view == 1)
		await _wait(0.8)
		get_viewport().get_texture().get_image().save_png(folder.path_join("welcome_behind_%d.png" % view))


func _sky(folder: String) -> void:
	Net.start_solo()
	await _wait(0.5)
	var player := world.local_player()
	world.combat.dev["god"] = true
	get_viewport().get_texture().get_image().save_png(folder.path_join("sky_top_village.png"))
	player.global_position = ForestMap.center(world.map.path[2]) + Vector3(0, 0.1, 0)
	await _wait(1.5)
	get_viewport().get_texture().get_image().save_png(folder.path_join("sky_top_forest.png"))
	world.camera.toggle_view(true)
	world.camera.behind_pitch = -0.05
	for look: Array in [["north", 0.0], ["moon", deg_to_rad(160.0)], ["east", -PI / 2.0], ["south", PI]]:
		Settings.behind_yaw = look[1]
		await _wait(0.8)
		get_viewport().get_texture().get_image().save_png(folder.path_join("sky_behind_%s.png" % look[0]))
	player.global_position = Village.campfire() + Vector3(0, 0.1, 4)
	Settings.behind_yaw = 0.0
	await _wait(1.2)
	get_viewport().get_texture().get_image().save_png(folder.path_join("sky_behind_village.png"))
	world.camera.toggle_view(true)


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


## Frame time with parts of the picture switched off, to find what costs the most.
func _perf(forest_spot: Vector3) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Combat.packs_enabled = true
	Net.start_solo()
	await _wait(1.0)
	var player := world.local_player()
	if forest_spot == Vector3.INF:
		forest_spot = ForestMap.center(world.map.path[4]) + Vector3(0, 0.1, 6)
	world.combat.dev["god"] = true
	var moon: DirectionalLight3D = world.find_children("*", "DirectionalLight3D", true, false)[0]
	var env: Environment = world._environment
	var multis := world.scenery.find_children("*", "MultiMeshInstance3D", true, false)
	var plants := 0
	for node: MultiMeshInstance3D in multis:
		plants += node.multimesh.instance_count
	print("scenery nodes: ", world.scenery.get_child_count(), ", multimesh nodes: ", multis.size(), ", instances: ", plants, ", trees: ", world.scenery.trees.size())
	for place: String in ["camp", "forest"]:
		player.global_position = Vector3(0, 0.1, 3) if place == "camp" else forest_spot
		await _measure(place + " all")
		moon.shadow_enabled = false
		await _measure(place + " no shadows")
		moon.shadow_enabled = true
		env.volumetric_fog_enabled = false
		await _measure(place + " no fog")
		env.volumetric_fog_enabled = true
		env.ssao_enabled = false
		await _measure(place + " no ssao")
		env.ssao_enabled = true
		for node: MultiMeshInstance3D in multis:
			node.visible = false
		await _measure(place + " no plants")
		for node: MultiMeshInstance3D in multis:
			node.visible = true
		for tree: Dictionary in world.scenery.trees:
			for mesh: MeshInstance3D in tree.meshes:
				mesh.visible = false
		await _measure(place + " no trees")
		for tree: Dictionary in world.scenery.trees:
			for mesh: MeshInstance3D in tree.meshes:
				mesh.visible = true
		print("  enemies: ", world.combat.enemies.size())
		if place == "forest":
			Combat.packs_enabled = false
			for enemy: Enemy in world.combat.enemies.values():
				world.combat._damage_enemy(enemy, 99999.0, Vector3.FORWARD, 0.0, 1)
			await _measure(place + " no enemies")


## Frame time against the number of awake enemies in the forest, with the
## physics step (enemy movement) and rendering (CPU and GPU time of the
## viewport) apart; the rest of the frame is mostly enemy AI and combat.
## Enemies come in steps and chase the hero, who cannot die. Headless runs
## measure only the logic. Prints a table; fails if the step with most
## enemies falls below MIN_FPS. Then the hero goes to the camp and the frame
## is measured with all of them asleep. Other heavy programs on the computer (Blender)
## distort the numbers.
func _swarm() -> void:
	const STEPS := [0, 10, 20, 40, 60, 80]
	const KINDS := ["thug", "knifer", "crossbowman", "wolf"]
	const MIN_FPS := 30.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Combat.packs_enabled = false
	Net.start_solo()
	await _wait(1.0)
	var player := world.local_player()
	world.combat.dev["god"] = true
	var spot: Vector3 = world.map.trail[world.map.trail.size() / 2]
	player.global_position = spot + Vector3(0, 0.1, 0)
	await _wait(1.0)
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spawned := 0
	print("enemies   frame ms    fps  physics ms  render cpu ms  gpu ms")
	var frame_last := 0.0
	for count: int in STEPS:
		while spawned < count:
			var at := spot + Vector3(rng.randf_range(14.0, 24.0), 0.1, 0).rotated(Vector3.UP, rng.randf() * TAU)
			world.combat.spawn_enemy(KINDS[spawned % KINDS.size()], at)
			spawned += 1
		await _wait(1.5)
		var frames := 0
		var sums := [0.0, 0.0, 0.0]
		var start := Time.get_ticks_usec()
		while Time.get_ticks_usec() - start < 2500000:
			await get_tree().process_frame
			frames += 1
			sums[0] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			sums[1] += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			sums[2] += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		var ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
		print("%7d  %9.2f  %5.0f  %10.2f  %13.2f  %6.2f" % [world.combat.enemies.size(), ms, 1000.0 / ms,
				sums[0] / frames, sums[1] / frames, sums[2] / frames])
		frame_last = ms
	_check(frame_last < 1000.0 / MIN_FPS, "%d enemies keep a frame under %.1f ms: %.2f ms" % [STEPS[-1], 1000.0 / MIN_FPS, frame_last])
	# Left behind far away, they sleep and cost almost nothing.
	player.global_position = Vector3(0, 0.1, 3)
	await _wait(1.0)
	await _measure("camp, %d asleep" % world.combat.enemies.values().filter(func(enemy: Enemy) -> bool: return enemy.asleep).size())


func _measure(label: String) -> void:
	await _wait(1.2)
	var frames := 0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 2000000:
		await get_tree().process_frame
		frames += 1
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
	print("%-20s %6.2f ms %5.0f fps  draws %5d  primitives %8d  objects %5d" % [label, ms, 1000.0 / ms,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])


func _mouse_button(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pos
	return event


func _mouse_motion(pos: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = pos
	return event


## Own models of the legendary items: every one up close in warm light like
## the game's, and every icon; checks that their own colours survive (a model
## gone white or grey means its materials were overwritten).
func _legend_look(folder: String) -> void:
	menu.hide()
	var stage := Node3D.new()
	add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.1
	stage.add_child(sun)
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.7, 0.45)
	fire.light_energy = 1.5
	fire.omni_range = 8.0
	fire.position = Vector3(2, 2, -3)
	stage.add_child(fire)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_COLOR
	holder.environment.background_color = Color("2a2722")
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color("b8c0d0")
	holder.environment.ambient_light_energy = 0.4
	holder.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(holder)
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.make_current()
	var uniques: Array = Items.UNIQUES.keys()
	# Each model on its own, filling the picture.
	for unique: String in uniques:
		var model := ItemModel.create(Items.UNIQUES[unique].base, unique)
		stage.add_child(model)
		# Own models: every surface that does not glow is drawn worn (WornLook) in a
		# colour of its own, never plain white; surfaces painted with their own
		# texture maps keep them.
		var own := WeaponMesh.UNIQUE_MODELS.has(unique) or Items.UNIQUE_PARTS.has(unique) or unique == "broken_vow"
		var wrong := 0
		var surfaces := 0
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				surfaces += 1
				if material is BaseMaterial3D:
					if material.emission_enabled:
						continue
					if material.albedo_texture == null and (material.albedo_color.is_equal_approx(Color.WHITE) or own):
						wrong += 1
				elif material is ShaderMaterial and material.shader == WornLook.SHADER:
					if Color(material.get_shader_parameter("tint")).is_equal_approx(Color.WHITE):
						wrong += 1
		_check(surfaces > 0 and wrong == 0, "%s has its own worn materials (%d of %d surfaces wrong)" % [unique, wrong, surfaces])
		var bounds := Scenery._bounds(model)
		var reach := maxf(bounds.size.length(), 0.2)
		camera.look_at_from_position(bounds.get_center() + Vector3(0.35, 0.25, 1.0).normalized() * reach * 2.1, bounds.get_center())
		await _wait(0.2)
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		picture.save_png(folder.path_join("legend_%s.png" % unique))
		_check(_colourful(picture), "%s shows colour, not a grey or white shape" % unique)
		model.queue_free()
		await get_tree().process_frame
	# Worn on a hero: the clothes of the legendary items keep their worn surfaces.
	for hero: String in ["rogue", "warrior"]:
		var equipment := {}
		for unique: String in Items.UNIQUE_PARTS:
			var item := Items.create_unique(unique, 1)
			equipment[Items.BASES[item.base].slot] = item
		var hero_model := CharacterModel.new()
		stage.add_child(hero_model)
		hero_model.build(Items.look(hero, equipment))
		# Every own surface is worn, and none glows: at night the faint glow of an
		# item on the ground tinted the whole piece orange.
		var worn := 0
		var glowing := 0
		for mesh: MeshInstance3D in hero_model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				if material is ShaderMaterial and material.shader == WornLook.SHADER:
					worn += 1
					var glow: Variant = material.get_shader_parameter("glow")
					if glow is Color and glow.a > 0.0:
						glowing += 1
		_check(worn >= 3, "%s wears the legendary clothes with worn surfaces (%d)" % [hero, worn])
		_check(glowing == 0, "worn clothes of the %s do not glow (%d)" % [hero, glowing])
		camera.look_at_from_position(Vector3(0.6, 1.3, -3.6), Vector3(0, 0.95, 0))
		await _wait(0.3)
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.save_png(folder.path_join("legend_on_%s.png" % hero))
		_check(_colourful(shot), "%s in legendary clothes shows colour, not white" % hero)
		hero_model.queue_free()
		await get_tree().process_frame
	# Icons, all on one sheet.
	var icons := ItemIcons.new()
	add_child(icons)
	var waited := 0.0
	while uniques.any(func(unique: String) -> bool: return ItemIcons.get_icon(unique) == null) and waited < 30.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var cell := 192
	var sheet := Image.create_empty(cell * 4, cell * ceili(uniques.size() / 4.0), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("2a2722"))
	for i in uniques.size():
		var icon := ItemIcons.get_icon(uniques[i])
		_check(icon != null, "%s has an icon" % uniques[i])
		if icon == null:
			continue
		var image := icon.get_image()
		image.convert(Image.FORMAT_RGBA8)
		var fit := minf(float(cell - 8) / image.get_width(), float(cell - 8) / image.get_height())
		image.resize(maxi(1, int(image.get_width() * fit)), maxi(1, int(image.get_height() * fit)))
		_check(_colourful(image, uniques[i] in GREY_LEGENDS), "icon of %s shows colour" % uniques[i])
		sheet.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(i % 4 * cell + 4, i / 4 * cell + 4))
	sheet.save_png(folder.path_join("legend_icons.png"))
	icons.queue_free()
	stage.queue_free()


## Visible pixels, a few with real colour (a silver ring is mostly grey) and
## not washed out to white.
## Legendary items meant to be grey (the light grey linen hood): their
## pictures only must not be white.
const GREY_LEGENDS := ["penitent_hood"]


func _colourful(image: Image, grey := false) -> bool:
	var coloured := 0
	var bright := 0
	var seen := 0
	for y in range(0, image.get_height(), 3):
		for x in range(0, image.get_width(), 3):
			var pixel := image.get_pixel(x, y)
			if pixel.a < 0.5 or pixel.v < 0.2 or pixel.is_equal_approx(Color("2a2722")):
				continue
			seen += 1
			if pixel.s > 0.15:
				coloured += 1
			if pixel.v > 0.92 and pixel.s < 0.08:
				bright += 1
	return seen > 0 and (grey or coloured > seen * 0.02) and bright < seen * 0.35
