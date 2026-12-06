extends Node
## One language = one text file in the "lang" folder ("key = text" lines).
## Files next to the game executable override and extend the built-in ones.

signal changed

const FALLBACK := "en"

## code -> { key: text }
var languages: Dictionary = {}
var current := FALLBACK


func _ready() -> void:
	_load_folder("res://lang")
	if not OS.has_feature("editor"):
		_load_folder(OS.get_executable_path().get_base_dir().path_join("lang"))
	var wanted: String = Settings.language
	if wanted.is_empty():
		wanted = OS.get_locale_language()
	current = wanted if languages.has(wanted) else FALLBACK


func codes() -> Array:
	var result := languages.keys()
	result.sort()
	return result


func display_name(code: String) -> String:
	return languages[code].get("language", code)


func select(code: String) -> void:
	if not languages.has(code):
		return
	current = code
	Settings.language = code
	Settings.save()
	changed.emit()


## Text for a key; missing texts fall back to English, then to the key itself.
## Texts that speak to the hero may have a "key.f" variant for heroines.
func t(key: String, args: Dictionary = {}) -> String:
	if hero_is_female() and has(key + ".f"):
		key += ".f"
	var text: String = languages.get(current, {}).get(key, "")
	if text.is_empty():
		text = languages.get(FALLBACK, {}).get(key, key)
	return text.format(args)


## Whether the hero of this player is a woman (Polish verbs follow it).
func hero_is_female() -> bool:
	var hero: String = Net.players.get(Net.my_id(), {}).get("hero", Settings.hero)
	return Data.HEROES.get(hero, {}).get("look", {}).get("female", false)


func has(key: String) -> bool:
	return languages.get(FALLBACK, {}).has(key) or languages.get(current, {}).has(key)


static func parse(content: String) -> Dictionary:
	var texts := {}
	for raw in content.trim_prefix("﻿").split("\n"):
		var line := raw.strip_edges()
		var split := line.find("=")
		if line.begins_with("#") or split < 1:
			continue
		texts[line.substr(0, split).strip_edges()] = \
				line.substr(split + 1).strip_edges().replace("\\n", "\n")
	return texts


func _load_folder(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() != "txt":
			continue
		var code := file.get_basename().to_lower()
		var texts := parse(FileAccess.get_file_as_string(folder.path_join(file)))
		if texts.is_empty():
			continue
		var merged: Dictionary = languages.get(code, {})
		merged.merge(texts, true)
		languages[code] = merged
