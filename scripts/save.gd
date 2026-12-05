extends Node
## Characters and the shared stash, stored on the player's own computer.
## - Every file has a checksum and the previous version as a .bak copy.
## - Moving items between bag and stash writes a journal first, so a crash can
##   neither lose nor duplicate them.
## - Lock files keep two running games away from the same character or stash.

## Level, points or skills of the character changed.
signal build_changed
signal leveled_up(level: int)

const SAVE_DELAY := 1.0
const ATTACKS := ["primary", "secondary"]
const DEFAULT_BAR := {"attack_primary": "primary", "attack_secondary": "secondary"}
const LOCK_REFRESH := 2.0
const LOCK_EXPIRES := 7.0
const DAILY_COPIES := 5
## Items on one page of the stash. The number of pages is unlimited.
const PAGE_SIZE := 72
const PAGE_NAME_LENGTH := 24

## Tests use their own folder, never the player's saves.
var folder := "user://save"

## { id, name, hero, gold, ... } of the character in use, {} for none.
var character: Dictionary = {}
var inventory: Inventory
## Pages of the shared stash: [{ name, items }], always at least one.
var pages: Array = [{"name": "", "items": []}]
## All items of all pages, for reading only.
var stash: Array:
	get:
		var all: Array = []
		for page: Dictionary in pages:
			all.append_array(page.items)
		return all
## False when another running game uses the stash.
var stash_open := false

var _persistent := false
var _dirty_in := 0.0
var _locks: Array[String] = []
var _lock_timer := 0.0
var _token := ""


func _ready() -> void:
	_token = "%08x%08x" % [randi(), randi()]
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.session_ended.connect(func(_reason: String) -> void: close())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if not character.is_empty():
			close()


func _process(delta: float) -> void:
	if _dirty_in > 0.0:
		_dirty_in -= delta
		if _dirty_in <= 0.0:
			flush()
	_lock_timer -= delta
	if _lock_timer <= 0.0:
		_lock_timer = LOCK_REFRESH
		for lock in _locks:
			_write_lock(lock)


# --- Characters ------------------------------------------------------------------

## Saved characters: [{ id, name, hero, in_use }]
func list_characters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	_make_folders()
	for file in DirAccess.get_files_at(folder.path_join("characters")):
		if file.get_extension() != "json":
			continue
		var id := file.get_basename()
		var data := _read(_character_path(id))
		if data.get("name") is String and Data.HEROES.has(data.get("hero", "")):
			result.append({"id": id, "name": data.name, "hero": data.hero, "in_use": _is_locked(id)})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return result


func create_character(character_name: String, hero: String) -> String:
	_make_folders()
	var id := "%08x%08x" % [randi(), randi()]
	_write(_character_path(id), {
		"name": character_name, "hero": hero, "gold": 0, "equipment": Items.starting_equipment(hero), "bag": [],
	})
	return id


## Deletes a character that no game uses. Its file is moved to the folder
## "deleted" instead of being erased, so a mistake can still be undone by hand.
func delete_character(id: String) -> bool:
	if _is_locked(id) or not FileAccess.file_exists(_character_path(id)) or (not character.is_empty() and character.id == id):
		return false
	var bin := folder.path_join("deleted")
	DirAccess.make_dir_recursive_absolute(bin)
	DirAccess.rename_absolute(_character_path(id), bin.path_join("%s_%d.json" % [id, int(Time.get_unix_time_from_system())]))
	_remove(_character_path(id))
	return true


## Loads a character and the stash. Returns false when another game uses it.
func open(id: String) -> bool:
	close()
	_make_folders()
	if _is_locked(id):
		return false
	_lock(id)
	stash_open = not _is_locked("stash")
	if stash_open:
		_lock("stash")
		_replay_journal()
		_daily_copy()
	var data := _read(_character_path(id))
	if not data.get("name") is String or not Data.HEROES.has(data.get("hero", "")):
		close()
		return false
	_use({"id": id, "name": data.name, "hero": data.hero, "gold": maxi(int(data.get("gold", 0)), 0)}, data)
	_persistent = true
	pages = _empty_pages()
	if stash_open:
		_load_stash()
	return true


func _load_stash() -> void:
	var data := _read(_stash_path())
	var stored: Variant = data.get("pages")
	if not stored is Array:
		# Before pages existed the stash was one long list. Keep a copy of it.
		stored = [{"name": "", "items": data.get("items", [])}]
		var old_copy := folder.path_join("stash_old_format.json")
		if data.has("items") and not FileAccess.file_exists(old_copy):
			DirAccess.copy_absolute(_stash_path(), old_copy)
	var loaded: Array = []
	for raw_page: Variant in stored:
		if not raw_page is Dictionary or not raw_page.get("items") is Array:
			continue
		var page_name: String = raw_page.name if raw_page.get("name") is String else ""
		var page := {"name": page_name.left(PAGE_NAME_LENGTH), "items": []}
		loaded.append(page)
		for raw: Variant in raw_page.items:
			var item := Items.sanitize(raw)
			if item.is_empty():
				continue
			if page.items.size() >= PAGE_SIZE:
				page = {"name": "", "items": []}
				loaded.append(page)
			page.items.append(item)
	if not loaded.is_empty():
		pages = loaded


static func _empty_pages() -> Array:
	return [{"name": "", "items": []}]


## A character that is never written to disk, for tests.
func open_temporary(character_name: String, hero: String) -> void:
	close()
	_use({"id": "", "name": character_name, "hero": hero, "gold": 0},
			{"equipment": Items.starting_equipment(hero)})
	pages = _empty_pages()
	stash_open = true


func close() -> void:
	flush()
	character = {}
	inventory = null
	pages = _empty_pages()
	stash_open = false
	_persistent = false
	for lock in _locks:
		DirAccess.remove_absolute(_lock_path(lock))
	_locks.clear()


func mark_dirty() -> void:
	if _dirty_in <= 0.0:
		_dirty_in = SAVE_DELAY


## Writes the character now if anything changed.
func flush() -> void:
	if _dirty_in == 0.0 and not _persistent:
		return
	_dirty_in = 0.0
	if _persistent and inventory:
		_write(_character_path(character.id), _character_data())


## Potions and scrolls are counted instead of taking place in the bag.
## Returns false when no more can be carried.
func add_supply(kind: String, limit: int) -> bool:
	if character[kind] >= limit:
		return false
	character[kind] += 1
	mark_dirty()
	return true


func use_supply(kind: String) -> bool:
	if character[kind] <= 0:
		return false
	character[kind] -= 1
	mark_dirty()
	return true


func add_xp(amount: float) -> void:
	character.xp += amount
	var build: Dictionary = character.build
	var before: int = build.level
	while build.level < Progress.MAX_LEVEL and character.xp >= Progress.xp_needed(build.level):
		character.xp -= Progress.xp_needed(build.level)
		build.level += 1
	if build.level > before:
		_build_updated()
		leveled_up.emit(build.level)
	mark_dirty()


func spend_stat(stat: String, amount := 1) -> void:
	var spent := mini(amount, Progress.free_stat_points(character.build))
	if spent > 0:
		character.build.stats[stat] = character.build.stats.get(stat, 0) + spent
		_build_updated()


func spend_skill(id: String) -> bool:
	var skills: Dictionary = character.build.skills
	if Progress.SKILLS[id].hero != character.hero or Progress.free_skill_points(character.build) < 1 \
			or skills.get(id, 0) >= Progress.MAX_RANK:
		return false
	skills[id] = skills.get(id, 0) + 1
	if not id in character.skill_bar.values():
		# A new skill goes to the first free slot.
		for i in 6:
			if character.skill_bar.get("skill_%d" % (i + 1), "") == "":
				character.skill_bar["skill_%d" % (i + 1)] = id
				break
	_build_updated()
	return true


## Free and allowed at any time, so players can experiment.
func reset_stats() -> void:
	character.build.stats = {}
	_build_updated()


func reset_skills() -> void:
	character.build.skills = {}
	var bar: Dictionary = character.skill_bar
	for action: String in bar:
		if bar[action] not in ATTACKS:
			bar[action] = ""
	for action: String in DEFAULT_BAR:
		# Nobody should be left without any attack.
		if bar.get(action, "") == "" and not DEFAULT_BAR[action] in bar.values():
			bar[action] = DEFAULT_BAR[action]
	_build_updated()


## Puts a skill or attack on a slot. If it was on another slot, they swap places.
func assign_skill(id: String, action: String) -> void:
	var bar: Dictionary = character.skill_bar
	var replaced: String = bar.get(action, "")
	if not id.is_empty():
		for other: String in bar:
			if bar[other] == id:
				bar[other] = replaced
	bar[action] = id
	mark_dirty()


## Progress from before the testing tools were used, so it can be brought back.
func remember_before_tools() -> void:
	if character.before_tools.is_empty():
		character.before_tools = {"build": character.build.duplicate(true), "xp": character.xp, "gold": character.gold,
				"skill_bar": character.skill_bar.duplicate()}


func restore_before_tools() -> void:
	var old: Dictionary = character.before_tools
	if old.is_empty():
		return
	character.build = Progress.sanitize(old.get("build"), character.hero)
	character.xp = maxf(float(old.get("xp", 0.0)), 0.0)
	character.gold = maxi(int(old.get("gold", 0)), 0)
	character.skill_bar = _clean_bar(old.get("skill_bar"))
	character.before_tools = {}
	_build_updated()


func _clean_bar(raw: Variant) -> Dictionary:
	var bar := DEFAULT_BAR.duplicate()
	if raw is Dictionary:
		for action: Variant in raw:
			var id: Variant = raw[action]
			if action is String and id is String and (id == "" or id in ATTACKS or character.build.skills.has(id)):
				bar[action] = id
	return bar


func _build_updated() -> void:
	inventory.build = character.build
	mark_dirty()
	build_changed.emit()


func add_gold(amount: int) -> void:
	character.gold = maxi(character.gold + amount, 0)
	mark_dirty()


# --- Stash -------------------------------------------------------------------------

## These return the page that received the item, or -1 when the stash is closed.
func bag_to_stash(entry: Dictionary, page := 0) -> int:
	if not stash_open:
		return -1
	var target := _store(entry.item, page)
	inventory.remove(entry)
	_commit_transfer()
	return target


func held_to_stash(page := 0) -> int:
	if not stash_open or inventory.held.is_empty():
		return -1
	var target := _store(inventory.held, page)
	inventory.held = {}
	inventory.changed.emit()
	_commit_transfer()
	return target


## Puts the item on the wanted page, or on the next one with room. A new page is
## added when all are full, so the stash never runs out of space.
func _store(item: Dictionary, wanted: int) -> int:
	for step in pages.size():
		var index := (wanted + step) % pages.size()
		if pages[index].items.size() < PAGE_SIZE:
			pages[index].items.append(item)
			return index
	pages.append({"name": "", "items": [item]})
	return pages.size() - 1


func stash_to_bag(item: Dictionary) -> bool:
	if not stash_open or not inventory.has_space(item):
		return false
	for page: Dictionary in pages:
		if item in page.items:
			page.items.erase(item)
			inventory.add(item)
			_commit_transfer()
			return true
	return false


func add_page() -> int:
	pages.append({"name": "", "items": []})
	_write_stash()
	return pages.size() - 1


## Only empty pages can be removed, and one always stays.
func remove_page(index: int) -> bool:
	if pages.size() < 2 or not pages[index].items.is_empty():
		return false
	pages.remove_at(index)
	_write_stash()
	return true


func rename_page(index: int, page_name: String) -> void:
	pages[index].name = page_name.strip_edges().left(PAGE_NAME_LENGTH)
	_write_stash()


func sort_page(index: int, order: String) -> void:
	Items.sort(pages[index].items, order)
	_write_stash()


func _write_stash() -> void:
	if _persistent and stash_open:
		_write(_stash_path(), {"pages": pages})


func _commit_transfer() -> void:
	if not _persistent:
		return
	var journal := {"id": character.id, "character": _character_data(), "stash": {"pages": pages}}
	_write(_journal_path(), journal)
	_write(_stash_path(), journal.stash)
	_write(_character_path(character.id), journal.character)
	_remove(_journal_path())
	_dirty_in = 0.0


## Finishes a transfer that was interrupted by a crash.
func _replay_journal() -> void:
	var journal := _read(_journal_path())
	if journal.get("id") is String and journal.get("character") is Dictionary and journal.get("stash") is Dictionary:
		if not _is_locked(journal.id):
			_write(_stash_path(), journal.stash)
			_write(_character_path(journal.id), journal.character)
	_remove(_journal_path())


# --- Files -------------------------------------------------------------------------

func _use(new_character: Dictionary, data: Dictionary) -> void:
	character = new_character
	character.potions = clampi(_whole(data.get("potions"), Data.POTION_LIMIT), 0, 100)
	character.tonics = clampi(_whole(data.get("tonics"), Data.POTION_LIMIT), 0, 100)
	character.scrolls = clampi(_whole(data.get("scrolls"), 2), 0, Data.SCROLL_LIMIT)
	# Conversation options already read: "person/page" -> true
	character.seen = {}
	if data.get("seen") is Dictionary:
		for key: Variant in data.seen:
			if key is String:
				character.seen[key] = true
	# Quests (id -> stage), the tracked one and the unlocked waypoints.
	character.quests = Quests.sanitize(data.get("quests"))
	character.tracked = data.tracked if data.get("tracked") is String and character.quests.get(data.tracked, 0) == 1 else ""
	character.waypoints = []
	if data.get("waypoints") is Array:
		for point: Variant in data.waypoints:
			if point is String and not point in character.waypoints:
				character.waypoints.append(point)
	character.build = Progress.sanitize(data.get("build"), character.hero)
	var xp: Variant = data.get("xp")
	character.xp = maxf(float(xp), 0.0) if (xp is float or xp is int) and is_finite(xp) else 0.0
	# Action ("skill_1"...) -> skill
	character.skill_bar = _clean_bar(data.get("skill_bar"))
	character.before_tools = data.before_tools if data.get("before_tools") is Dictionary else {}
	var source := data.duplicate()
	source.hero = character.hero
	inventory = Inventory.new(source)
	inventory.build = character.build
	inventory.changed.connect(mark_dirty)


static func _whole(value: Variant, default: int) -> int:
	return int(value) if (value is float or value is int) and is_finite(value) else default


func _character_data() -> Dictionary:
	var data := inventory.to_data()
	data.name = character.name
	data.hero = character.hero
	for key: String in ["gold", "potions", "tonics", "scrolls", "seen", "build", "xp", "skill_bar", "before_tools", "quests", "tracked", "waypoints"]:
		data[key] = character[key]
	return data


func _write(path: String, data: Dictionary) -> void:
	var text := JSON.stringify(data)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s" % path)
		return
	file.store_string(text.sha256_text() + "\n" + text)
	file.close()
	if FileAccess.file_exists(path) and not _parse(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".tmp", path)


## Newest undamaged version of a file, or {}.
func _read(path: String) -> Dictionary:
	for candidate: String in [path, path + ".bak"]:
		var data := _parse(candidate)
		if not data.is_empty():
			return data
	return {}


func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var content := FileAccess.get_file_as_string(path)
	var split := content.find("\n")
	if split < 0 or content.substr(split + 1).sha256_text() != content.substr(0, split):
		return {}
	var data: Variant = JSON.parse_string(content.substr(split + 1))
	return data if data is Dictionary else {}


func _remove(path: String) -> void:
	for candidate: String in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)


## Keeps the stash of the last few days on which the game was played.
func _daily_copy() -> void:
	var copies := folder.path_join("copies")
	var target := copies.path_join("stash_%s.json" % Time.get_date_string_from_system())
	if FileAccess.file_exists(_stash_path()) and not FileAccess.file_exists(target):
		DirAccess.copy_absolute(_stash_path(), target)
	var files := Array(DirAccess.get_files_at(copies))
	files.sort()
	while files.size() > DAILY_COPIES:
		DirAccess.remove_absolute(copies.path_join(files.pop_front()))


func _make_folders() -> void:
	for sub: String in ["characters", "locks", "copies"]:
		DirAccess.make_dir_recursive_absolute(folder.path_join(sub))


func _character_path(id: String) -> String:
	return folder.path_join("characters").path_join(id + ".json")


func _stash_path() -> String:
	return folder.path_join("stash.json")


func _journal_path() -> String:
	return folder.path_join("journal.json")


# --- Locks: refreshed while in use, expire by themselves after a crash ----------------

func _lock_path(lock: String) -> String:
	return folder.path_join("locks").path_join(lock)


func _lock(lock: String) -> void:
	_locks.append(lock)
	_write_lock(lock)


func _write_lock(lock: String) -> void:
	var file := FileAccess.open(_lock_path(lock), FileAccess.WRITE)
	if file:
		file.store_string("%s %f" % [_token, Time.get_unix_time_from_system()])


func _is_locked(lock: String) -> bool:
	if not FileAccess.file_exists(_lock_path(lock)):
		return false
	var parts := FileAccess.get_file_as_string(_lock_path(lock)).split(" ")
	return parts.size() == 2 and parts[0] != _token \
			and absf(Time.get_unix_time_from_system() - parts[1].to_float()) < LOCK_EXPIRES
