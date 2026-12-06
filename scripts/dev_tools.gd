class_name DevTools
## Testing tools, unlocked by typing "/" + CODE into the chat. They are not
## part of the finished game. Anything that changes the world works for the host only.

const CODE := "marvin"
## Flags kept by Combat; the rest are single actions.
const FLAGS := ["god", "resource", "cooldown"]
## Buttons in groups, in the order they are shown.
const GROUPS := {
	"hero": ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points", "restore"],
	"enemies": ["spawn", "kill", "stronger"],
	"loot": ["items", "legendary", "supplies", "gold"],
}
const ACTIONS := ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points", "restore",
		"spawn", "kill", "stronger", "items", "legendary", "supplies", "gold"]
const HOST_ONLY := ["god", "resource", "cooldown", "spawn", "kill", "stronger", "items", "legendary"]

## Multipliers tried out with sliders or typed in: [lowest, highest]. The sliders
## go from ×0.01 to the highest in equal steps of proportion, with 0 at the very
## left. The host's values count; they are forgotten when the game is closed.
const TUNING := {
	"drop_items": [0.0, 100.0], "drop_gold": [0.0, 100.0], "drop_potions": [0.0, 100.0],
	"drop_scrolls": [0.0, 100.0], "enemy_life": [0.01, 100.0], "enemy_damage": [0.0, 100.0],
}
const SLIDER_LOW := 0.01

## Kinds of items shown next to their names in the list of legendary items,
## in the order of the filter buttons.
const ITEM_TYPES := ["weapon", "armor", "jewelry", "tool", "consumable", "other"]

## Until the game is closed.
static var unlocked := false
static var tuning := {"drop_items": 1.0, "drop_gold": 1.0, "drop_potions": 1.0, "drop_scrolls": 1.0,
		"enemy_life": 1.0, "enemy_damage": 1.0}


static func tune(key: String, value: float) -> void:
	var limits: Array = TUNING[key]
	tuning[key] = clampf(snappedf(value, 0.01 if value < 10.0 else 0.1), limits[0], limits[1])


## Place of a value on its slider, 0..1.
static func slider_part(key: String, value: float) -> float:
	if value < SLIDER_LOW:
		return 0.0
	return clampf(log(value / SLIDER_LOW) / log(TUNING[key][1] / SLIDER_LOW), 0.0, 1.0)


static func slider_value(key: String, part: float) -> float:
	if part <= 0.005:
		return TUNING[key][0]
	return SLIDER_LOW * pow(TUNING[key][1] / SLIDER_LOW, part)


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
		"restore": Save.restore_before_tools()
	Save.mark_dirty()
