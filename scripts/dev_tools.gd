class_name DevTools
## Testing tools, unlocked by typing "/" + CODE into the chat. They are not
## part of the finished game. Anything that changes the world works for the host only.

const CODE := "marvin"
## Flags kept by Combat; the rest are single actions.
const FLAGS := ["god", "resource", "cooldown"]
## Buttons in groups, in the order they are shown.
const GROUPS := {
	"hero": ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points", "waypoints", "restore"],
	"enemies": ["spawn", "kill", "stronger"],
	"loot": ["items", "legendary", "supplies", "gold"],
	"travel": ["teleport"],
}
const TRAVEL := ["camp", "gate", "end", "fields", "barn", "cellar", "ledger"]
const ACTIONS := ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points", "waypoints", "restore",
		"spawn", "kill", "stronger", "items", "legendary", "supplies", "gold", "teleport"]
const HOST_ONLY := ["god", "resource", "cooldown", "spawn", "kill", "stronger", "items", "legendary", "teleport"]

## Values tried out with sliders or typed in, all real percentages:
## [lowest, highest, the game's own value, "linear" or "log" slider]. Drops are
## chances per enemy; rarity is the share of found items better than normal;
## enemy life and damage are percentages of the game's values. The host's values
## count; they are forgotten when the game is closed.
const TUNING := {
	"drop_items": [0.0, 100.0, Loot.ITEM_CHANCE * 100.0, "linear"],
	"item_rarity": [0.0, 100.0, Items.BETTER_SHARE, "linear"],
	"drop_gold": [0.0, 100.0, Loot.GOLD_CHANCE * 100.0, "linear"],
	"drop_potions": [0.0, 100.0, Loot.POTION_CHANCE * 100.0, "linear"],
	"drop_scrolls": [0.0, 100.0, Loot.SCROLL_CHANCE * 100.0, "linear"],
	"enemy_life": [1.0, 10000.0, 100.0, "log"],
	"enemy_damage": [0.0, 10000.0, 100.0, "log"],
}
## The left end of a "log" slider (0 sits at the very left).
const SLIDER_LOW := 1.0

## Kinds of items shown next to their names in the list of legendary items,
## in the order of the filter buttons.
const ITEM_TYPES := ["weapon", "armor", "jewelry", "tool", "consumable", "other"]

## Until the game is closed.
static var unlocked := false
static var tuning := defaults()


static func defaults() -> Dictionary:
	var result := {}
	for key: String in TUNING:
		result[key] = float(TUNING[key][2])
	return result


static func tune(key: String, value: float) -> void:
	var limits: Array = TUNING[key]
	tuning[key] = clampf(snappedf(value, 0.1 if value < 100.0 else 1.0), limits[0], limits[1])


## A tuned chance or share as a part of 1 (15% -> 0.15).
static func part(key: String) -> float:
	return tuning[key] / 100.0


## Place of a value on its slider, 0..1.
static func slider_part(key: String, value: float) -> float:
	var limits: Array = TUNING[key]
	if limits[3] == "linear":
		return clampf((value - limits[0]) / (limits[1] - limits[0]), 0.0, 1.0)
	if value < SLIDER_LOW:
		return 0.0
	return clampf(log(value / SLIDER_LOW) / log(limits[1] / SLIDER_LOW), 0.0, 1.0)


static func slider_value(key: String, place: float) -> float:
	var limits: Array = TUNING[key]
	if limits[3] == "linear":
		return lerpf(limits[0], limits[1], place)
	if place <= 0.005:
		return limits[0]
	return SLIDER_LOW * pow(limits[1] / SLIDER_LOW, place)


## One turn of the mouse wheel.
static func step(key: String, up: bool) -> void:
	var value: float = tuning[key]
	if TUNING[key][3] == "linear":
		tune(key, value + (1.0 if up else -1.0))
	else:
		tune(key, maxf(value, SLIDER_LOW) * (1.1 if up else 1.0 / 1.1))


## Readable kind of an item base: weapons (bows too), armour (clothes and
## shields), jewelry; supplies are consumables. "tool" is for future bases.
static func item_type(base_name: String) -> String:
	if base_name.begins_with("@"):
		return "consumable"
	if not Items.BASES.has(base_name):
		return "other"
	var base: Dictionary = Items.BASES[base_name]
	match base.get("slot", ""):
		"weapon": return "weapon"
		"offhand": return "weapon" if base.get("model", [""])[0] in ["bow", "crossbow"] else "armor"
		"head", "body", "hands", "legs", "feet": return "armor"
		"ring", "amulet": return "jewelry"
		"tool": return "tool"
	return "other"


## Legendary items for the list: names containing the filter text (any case)
## and of the chosen kind ("" for all), sorted by name.
static func legendary_list(filter: String, kind: String) -> Array[String]:
	var result: Array[String] = []
	var wanted := filter.strip_edges().to_lower()
	for unique: String in Items.UNIQUES:
		if not kind.is_empty() and item_type(Items.UNIQUES[unique].base) != kind:
			continue
		if not wanted.is_empty() and not Lang.t("unique." + unique).to_lower().contains(wanted):
			continue
		result.append(unique)
	result.sort_custom(func(a: String, b: String) -> bool: return Lang.t("unique." + a).naturalnocasecmp_to(Lang.t("unique." + b)) < 0)
	return result


## "Name [Kind]" as shown in the list.
static func legendary_label(unique: String) -> String:
	return "%s [%s]" % [Lang.t("unique." + unique), Lang.t("dev.type." + item_type(Items.UNIQUES[unique].base))]


static func run(action: String, world: World) -> void:
	var build: Dictionary = Save.character.build
	if action.begins_with("tp_"):
		var player := world.local_player()
		player.begin_transition()
		world.notice.emit(Lang.t("area.loading"))
		Net.send_request("dev_teleport", [action.trim_prefix("tp_")])
		return
	if action in ["level", "level10", "skill_points", "stat_points", "gold"]:
		Save.remember_before_tools()
	match action:
		"god", "resource", "cooldown", "spawn", "kill", "stronger", "items":
			Net.send_request("dev", [action])
		"level", "level10":
			for i in (1 if action == "level" else 10):
				Save.add_xp(Progress.xp_needed(build.level) - Save.character.xp)
		"skill_points":
			build.extra_skills += 10
			Save.build_changed.emit()
		"stat_points":
			build.extra_stats += 50
			Save.build_changed.emit()
		"supplies":
			var limit := Items.max_potions(world.local_player().totals)
			Save.character.potions = limit
			Save.character.tonics = limit
			Save.character.scrolls = Data.SCROLL_LIMIT
		"gold": Save.add_gold(1000)
		"waypoints":
			for point: Dictionary in world.waypoints:
				if not point.id in Save.character.waypoints:
					Save.character.waypoints.append(point.id)
		"restore": Save.restore_before_tools()
	Save.mark_dirty()
