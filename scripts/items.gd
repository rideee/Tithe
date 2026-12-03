class_name Items
## Item data, random generation and everything calculated from items.
## An item is a plain dictionary, so it can be saved and sent over the network:
## { uid, base, rarity, level, affixes: [[key, value]...], unique, known }

enum Rarity { NORMAL, MAGIC, RARE, UNIQUE }

const SLOTS: Array[String] = ["weapon", "offhand", "head", "body", "hands", "legs", "feet", "amulet", "ring", "ring2"]
const RARITY_COLORS: Array[Color] = [Color("c9c5ba"), Color("6f8fe0"), Color("e0cf5a"), Color("c88a3c")]
const RARITY_WEIGHTS: Array[float] = [58.0, 31.0, 9.0, 2.0]
const FISTS := [3, 5]
const MAX_LEVEL := 100000
## Item power grows by this part for every level, without end (NG+).
const GROWTH := 0.12
const RARE_NAMES := 12

## Weapons list damage, armour lists armour. "model" is [kind, scale, tint].
const BASES := {
	"rusty_sword": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 1, "damage": [14, 20], "model": ["sword", 0.95, Color(0.75, 0.6, 0.5)]},
	"broad_sword": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 3, "damage": [16, 24], "model": ["sword", 1.05, Color(0.85, 0.87, 0.9)]},
	"great_sword": {"slot": "weapon", "hero": "warrior", "size": [2, 4], "level": 6, "damage": [17, 31], "model": ["sword", 1.3, Color(0.7, 0.75, 0.85)]},
	"hatchet": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 1, "damage": [12, 23], "model": ["axe", 1.0, Color(0.8, 0.75, 0.7)]},
	"war_axe": {"slot": "weapon", "hero": "warrior", "size": [2, 3], "level": 4, "damage": [14, 30], "model": ["axe", 1.25, Color(0.85, 0.87, 0.9)]},
	"wooden_shield": {"slot": "offhand", "hero": "warrior", "size": [2, 3], "level": 1, "armor": 10, "model": ["shield", 1.0, Color(0.7, 0.7, 0.7)]},
	"order_shield": {"slot": "offhand", "hero": "warrior", "size": [2, 3], "level": 5, "armor": 16, "model": ["shield", 1.15, Color(0.6, 0.45, 0.42)]},
	"kitchen_knives": {"slot": "weapon", "hero": "rogue", "size": [1, 2], "level": 1, "damage": [8, 12], "model": ["dagger", 0.9, Color(0.75, 0.65, 0.6)]},
	"daggers": {"slot": "weapon", "hero": "rogue", "size": [1, 2], "level": 2, "damage": [9, 14], "model": ["dagger", 1.0, Color(0.85, 0.87, 0.9)]},
	"stilettos": {"slot": "weapon", "hero": "rogue", "size": [1, 2], "level": 5, "damage": [10, 16], "model": ["dagger", 1.15, Color(0.65, 0.7, 0.8)]},
	"hunting_bow": {"slot": "offhand", "hero": "rogue", "size": [2, 3], "level": 1, "damage": [16, 22], "model": ["bow", 1.0, Color.WHITE]},
	"long_bow": {"slot": "offhand", "hero": "rogue", "size": [2, 4], "level": 4, "damage": [17, 29], "model": ["bow", 1.2, Color.WHITE]},
	"hood": {"slot": "head", "size": [2, 2], "level": 1, "armor": 4, "style": "Ranger", "tint": Color(0.8, 0.75, 0.7)},
	"iron_cap": {"slot": "head", "size": [2, 2], "level": 2, "armor": 7, "style": "cap", "tint": Color(0.27, 0.28, 0.3)},
	"linen_shirt": {"slot": "body", "size": [2, 3], "level": 1, "armor": 4, "style": "Peasant", "tint": Color(0.9, 0.88, 0.82)},
	"wool_tunic": {"slot": "body", "size": [2, 3], "level": 1, "armor": 6, "style": "Peasant", "tint": Color(0.5, 0.38, 0.32)},
	"leather_jerkin": {"slot": "body", "size": [2, 3], "level": 2, "armor": 11, "style": "Ranger", "tint": Color(0.85, 0.8, 0.75)},
	"plated_jerkin": {"slot": "body", "size": [2, 3], "level": 5, "armor": 17, "style": "Ranger", "shoulders": true, "tint": Color(0.62, 0.6, 0.62)},
	"cloth_wraps": {"slot": "hands", "size": [2, 2], "level": 1, "armor": 2, "style": "Peasant", "tint": Color(0.8, 0.78, 0.72)},
	"leather_gloves": {"slot": "hands", "size": [2, 2], "level": 2, "armor": 5, "style": "Ranger", "tint": Color(0.8, 0.75, 0.7)},
	"linen_trousers": {"slot": "legs", "size": [2, 3], "level": 1, "armor": 3, "style": "Peasant", "tint": Color(0.75, 0.7, 0.65)},
	"padded_trousers": {"slot": "legs", "size": [2, 3], "level": 3, "armor": 8, "style": "Ranger", "tint": Color(0.7, 0.68, 0.64)},
	"worn_shoes": {"slot": "feet", "size": [2, 2], "level": 1, "armor": 2, "style": "Peasant", "tint": Color(0.75, 0.68, 0.6)},
	"strapped_boots": {"slot": "feet", "size": [2, 2], "level": 2, "armor": 5, "style": "Ranger", "tint": Color(0.8, 0.75, 0.7)},
	"bone_amulet": {"slot": "amulet", "size": [1, 1], "level": 1, "tint": Color("b8ab8c")},
	"silver_amulet": {"slot": "amulet", "size": [1, 1], "level": 4, "tint": Color("aeb4bd")},
	"copper_ring": {"slot": "ring", "size": [1, 1], "level": 1, "tint": Color("9c6a45")},
	"silver_ring": {"slot": "ring", "size": [1, 1], "level": 4, "tint": Color("aeb4bd")},
}

## [min, max, grows without end, slots (empty = all)]. Percentages are capped.
const AFFIXES := {
	"life": [6, 16, true, []],
	"armor": [3, 8, true, ["offhand", "head", "body", "hands", "legs", "feet"]],
	"damage": [1, 4, true, ["weapon", "offhand", "hands", "amulet", "ring"]],
	"damage_percent": [5, 15, true, ["weapon", "offhand", "amulet", "ring"]],
	"crit": [2, 5, false, ["weapon", "offhand", "head", "hands", "amulet", "ring"]],
	"crit_damage": [10, 30, false, ["weapon", "offhand", "amulet", "ring"]],
	"life_on_hit": [1, 2, true, ["weapon", "offhand", "ring", "amulet"]],
	"life_regen": [1, 2, true, ["head", "body", "legs", "amulet", "ring"]],
	"life_leech": [1, 3, false, ["weapon", "offhand", "ring", "amulet"]],
	"resource_on_hit": [1, 3, false, ["weapon", "offhand", "ring", "amulet"]],
	"resource_regen": [1, 3, false, ["head", "body", "legs", "amulet", "ring"]],
	"speed": [3, 7, false, ["feet", "legs"]],
	"gold": [8, 25, false, ["head", "hands", "amulet", "ring"]],
	"potion": [5, 15, false, ["body", "legs", "amulet"]],
	"potion_slots": [1, 2, false, ["body", "legs", "amulet", "ring"]],
	"resource": [4, 10, false, ["head", "body", "amulet", "ring"]],
}
const CAPS := {"crit": 60.0, "crit_damage": 400.0, "speed": 35.0, "gold": 300.0, "potion": 150.0, "potion_slots": 15.0, "life_leech": 15.0, "resource_on_hit": 20.0, "resource_regen": 20.0, "resource": 100.0}

const UNIQUES := {
	"tithe_taker": {"base": "broad_sword", "affixes": {"damage_percent": 28, "gold": 40, "life_on_hit": 3}},
	"widowmaker": {"base": "war_axe", "affixes": {"damage_percent": 22, "crit_damage": 60, "life": 18}},
	"last_confession": {"base": "stilettos", "affixes": {"crit": 12, "crit_damage": 45, "damage": 4}},
	"poachers_pride": {"base": "long_bow", "affixes": {"damage_percent": 25, "crit": 9, "speed": 6}},
	"penitent_hood": {"base": "hood", "affixes": {"life": 30, "life_regen": 3, "resource": 15}},
	"gravediggers_boots": {"base": "strapped_boots", "affixes": {"speed": 12, "armor": 10, "life": 15}},
	"broken_vow": {"base": "silver_ring", "affixes": {"damage_percent": 20, "crit": 7, "life": -10}},
	"martyrs_shield": {"base": "wooden_shield", "affixes": {"armor": 18, "life": 35, "life_regen": 2}},
}

const START := {
	"warrior": {"weapon": "rusty_sword", "body": "linen_shirt", "legs": "linen_trousers", "feet": "worn_shoes"},
	"rogue": {"weapon": "kitchen_knives", "offhand": "hunting_bow", "body": "wool_tunic", "legs": "linen_trousers", "feet": "worn_shoes"},
}

## Model files of each clothing slot: style -> [male, female].
const PARTS := {
	"body": {"Peasant": ["Male_Peasant_Body", "Female_Peasant_Body"], "Ranger": ["Male_Ranger_Body", "Female_Ranger_Body"]},
	"hands": {"Peasant": ["Male_Peasant_Arms", "Female_Peasant_Arms"], "Ranger": ["Male_Ranger_Arms", "Female_Ranger_Arms"]},
	"legs": {"Peasant": ["Male_Peasant_Legs", "Female_Peasant_Legs"], "Ranger": ["Male_Ranger_Legs", "Female_Ranger_Legs"]},
	"feet": {"Peasant": ["Male_Peasant_Feet", "Female_Peasant_Feet"], "Ranger": ["Male_Ranger_Feet_Boots", "Female_Ranger_Feet"]},
	"head": {"Ranger": ["Male_Ranger_Head_Hood", "Female_Ranger_Head_Hood"]},
	"shoulders": {"Ranger": ["Male_Ranger_Acc_Pauldron", "Female_Ranger_Acc_Pauldrons"]},
}
const BARE_TINT := Color(0.5, 0.46, 0.42)


# --- Creating items ------------------------------------------------------------

static func create(base: String, level := 1) -> Dictionary:
	return {
		"uid": "%08x%08x" % [randi(), randi()], "base": base, "rarity": Rarity.NORMAL, "level": level,
		"affixes": [], "unique": "", "known": true,
	}


static func starting_equipment(hero: String) -> Dictionary:
	var result := {}
	for slot: String in START[hero]:
		result[slot] = create(START[hero][slot])
	return result


## Completely random: the class of the finder never matters.
static func roll(level: int, rng: RandomNumberGenerator) -> Dictionary:
	var rarity := rng.rand_weighted(PackedFloat32Array(RARITY_WEIGHTS))
	if rarity == Rarity.UNIQUE:
		var names := UNIQUES.keys().filter(func(key: String) -> bool:
			return BASES[UNIQUES[key].base].level <= level + 2)
		var unique: String = names[rng.randi() % names.size()]
		var special := create(UNIQUES[unique].base, level)
		special.rarity = Rarity.UNIQUE
		special.unique = unique
		special.known = false
		for key: String in UNIQUES[unique].affixes:
			var value: float = UNIQUES[unique].affixes[key]
			special.affixes.append([key, roundi(value * (growth(level) if AFFIXES[key][2] else 1.0))])
		return special
	var bases := BASES.keys().filter(func(key: String) -> bool: return BASES[key].level <= level)
	var item := create(bases[rng.randi() % bases.size()], level)
	var slot: String = BASES[item.base].slot
	# Jewellery is worthless without magic.
	if slot in ["amulet", "ring"] and rarity == Rarity.NORMAL:
		rarity = Rarity.MAGIC
	item.rarity = rarity
	if rarity == Rarity.NORMAL:
		return item
	item.known = false
	var pool := AFFIXES.keys().filter(func(key: String) -> bool:
		return AFFIXES[key][3].is_empty() or slot in AFFIXES[key][3])
	var count := rng.randi_range(1, 2) if rarity == Rarity.MAGIC else rng.randi_range(3, 4)
	for i in mini(count, pool.size()):
		var key: String = pool.pop_at(rng.randi() % pool.size())
		var value := float(rng.randi_range(AFFIXES[key][0], AFFIXES[key][1]))
		item.affixes.append([key, roundi(value * (growth(level) if AFFIXES[key][2] else 1.0))])
	return item


## Orders a list of items by "kind", "rarity" or "level".
static func sort(items: Array, order: String) -> void:
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var kind_a := "%02d%s" % [SLOTS.find(BASES[a.base].slot), a.base]
		var kind_b := "%02d%s" % [SLOTS.find(BASES[b.base].slot), b.base]
		var key_a: Array = [kind_a, -a.rarity, -a.level]
		var key_b: Array = [kind_b, -b.rarity, -b.level]
		if order == "rarity":
			key_a = [-a.rarity, kind_a, -a.level]
			key_b = [-b.rarity, kind_b, -b.level]
		elif order == "level":
			key_a = [-a.level, kind_a, -a.rarity]
			key_b = [-b.level, kind_b, -b.rarity]
		for i in 3:
			if key_a[i] != key_b[i]:
				return key_a[i] < key_b[i]
		return a.uid < b.uid)


static func growth(level: int) -> float:
	return 1.0 + GROWTH * (level - 1)


## Checks an item that came from a file or another player. Returns {} when it
## cannot be valid, otherwise a clean copy with all numbers inside their limits.
static func sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("base") is String or not BASES.has(raw.base):
		return {}
	var numbers: Array = [raw.get("rarity"), raw.get("level")]
	if numbers.any(func(n: Variant) -> bool: return not (n is int or n is float) or not is_finite(n)):
		return {}
	var item := create(raw.base, clampi(int(raw.level), 1, MAX_LEVEL))
	item.rarity = clampi(int(raw.rarity), 0, Rarity.UNIQUE)
	if raw.get("uid") is String and raw.uid.length() <= 32 and raw.uid.is_valid_hex_number():
		item.uid = raw.uid
	item.known = raw.get("known") is bool and raw.known
	if raw.get("unique") is String and UNIQUES.has(raw.unique):
		item.unique = raw.unique
	if item.rarity == Rarity.UNIQUE and item.unique.is_empty():
		return {}
	if raw.get("affixes") is Array:
		for entry: Variant in raw.affixes.slice(0, 6):
			if not entry is Array or entry.size() != 2 or not entry[0] is String or not AFFIXES.has(entry[0]):
				continue
			if not (entry[1] is int or entry[1] is float) or not is_finite(entry[1]):
				continue
			var limit: float = AFFIXES[entry[0]][1] * 12.0 * (growth(item.level) if AFFIXES[entry[0]][2] else 1.0)
			item.affixes.append([entry[0], roundi(clampf(entry[1], -limit, limit))])
	return item


## Equipment slots that accept this item. Rings fit on either hand.
static func slots_for(item: Dictionary) -> Array[String]:
	var slot: String = BASES[item.base].slot
	var result: Array[String] = [slot]
	if slot == "ring":
		result.append("ring2")
	return result


static func sanitize_equipment(raw: Variant, hero: String) -> Dictionary:
	var result := {}
	if raw is Dictionary:
		for slot in SLOTS:
			var item := sanitize(raw.get(slot))
			if not item.is_empty() and can_wear(item, hero) and slot in slots_for(item):
				result[slot] = item
	return result


# --- Calculations -----------------------------------------------------------------

static func can_wear(item: Dictionary, hero: String) -> bool:
	return item.known and BASES[item.base].get("hero", hero) == hero


static func armor(item: Dictionary) -> int:
	return roundi(BASES[item.base].get("armor", 0) * growth(item.level))


## [min, max], or [] for items that are not weapons.
static func damage(item: Dictionary) -> Array:
	var base: Array = BASES[item.base].get("damage", [])
	return base.map(func(value: int) -> int: return roundi(value * growth(item.level)))


## Sum of everything worn. Also holds the damage of both weapon slots.
static func totals(hero: String, equipment: Dictionary, build := {}) -> Dictionary:
	var sum := {"weapon_damage": FISTS, "offhand_damage": []}
	for key: String in AFFIXES:
		sum[key] = 0.0
	for slot: String in equipment:
		var item: Dictionary = equipment[slot]
		sum.armor += armor(item)
		var weapon_damage := damage(item)
		if not weapon_damage.is_empty():
			sum[slot + "_damage"] = weapon_damage
		for affix: Array in item.affixes:
			sum[affix[0]] += affix[1]
	for key: String in CAPS:
		sum[key] = clampf(sum[key], 0.0, CAPS[key])
	sum.max_life = maxf(float(Data.HEROES[hero].life) + sum.life, 20.0)
	sum.max_resource = float(Data.HEROES[hero].max_resource) + sum.resource
	Progress.apply(sum, hero, build if not build.is_empty() else Progress.new_build())
	return sum


## Character level needed to put an item on. Things already worn may stay on.
static func required_level(item: Dictionary) -> int:
	return maxi(roundi(item.level * 0.8), 1)


## Damage range of an attack, or [] when the needed weapon is missing.
static func attack_damage(attack: Dictionary, sum: Dictionary) -> Array:
	var weapon: Array = sum[attack.weapon + "_damage"]
	if weapon.is_empty():
		return []
	var factor: float = attack.power * (1.0 + sum.damage_percent / 100.0)
	return [(weapon[0] + sum.damage) * factor, (weapon[1] + sum.damage) * factor]


static func max_potions(sum: Dictionary) -> int:
	return Data.POTION_LIMIT + int(sum.potion_slots)


## Part of the damage that gets through the armour.
static func damage_taken(armor_sum: float, area_level: int) -> float:
	var resist := maxf(armor_sum, 0.0)
	return maxf(1.0 - resist / (resist + 50.0 + 10.0 * area_level), 0.25)


# --- Appearance --------------------------------------------------------------------

## Look of a hero wearing this equipment, for CharacterModel.build.
static func look(hero: String, equipment: Dictionary, hide_helmet := false) -> Dictionary:
	var result: Dictionary = Data.HEROES[hero].look.duplicate()
	var gender := 1 if result.female else 0
	var parts: Array = []
	for slot: String in ["body", "legs", "hands", "feet"]:
		var base: Dictionary = BASES[equipment[slot].base] if equipment.has(slot) else {}
		parts.append([PARTS[slot][base.get("style", "Peasant")][gender], base.get("tint", BARE_TINT)])
		if base.get("shoulders", false):
			parts.append([PARTS.shoulders.Ranger[gender], base.tint])
	var head: Dictionary = BASES[equipment.head.base] if equipment.has("head") and not hide_helmet else {}
	if head.get("style", "") == "Ranger":
		parts.append([PARTS.head.Ranger[gender], head.tint])
	if not head.is_empty():
		result.cap = head.style == "cap"
		result.cap_tint = head.tint
	# A hood hides most of the hair, under a helmet it is pressed flat.
	parts.append_array(result.covered_hair if head.get("style", "") == "Ranger" else result.hair_parts)
	result.parts = parts
	for slot: String in ["weapon", "offhand"]:
		if equipment.has(slot):
			result[slot + "_model"] = BASES[equipment[slot].base].model
	return result


# --- Texts ---------------------------------------------------------------------------

static func color(item: Dictionary) -> Color:
	return RARITY_COLORS[item.rarity]


static func display_name(item: Dictionary) -> String:
	var base := Lang.t("item." + item.base)
	if not item.known:
		return base
	match item.rarity:
		Rarity.MAGIC:
			if not item.affixes.is_empty():
				return Lang.t("item.magic_name", {"base": base, "suffix": Lang.t("suffix." + item.affixes[0][0])})
		Rarity.RARE:
			var number: int = item.uid.hash() % RARE_NAMES + 1
			return Lang.t("rare.%d" % number)
		Rarity.UNIQUE:
			return Lang.t("unique." + item.unique)
	return base


## Lines of the tooltip: [text, color].
static func describe(item: Dictionary, hero: String, level := 1) -> Array[Array]:
	var grey := Color("a39d90")
	var lines: Array[Array] = [[display_name(item), color(item)]]
	if item.known and item.rarity >= Rarity.RARE:
		lines.append([Lang.t("item." + item.base), color(item)])
	lines.append([Lang.t("slot." + BASES[item.base].slot), grey])
	var range_text := damage(item)
	if not range_text.is_empty():
		lines.append([Lang.t("item.damage", {"min": range_text[0], "max": range_text[1]}), Color.WHITE])
	if armor(item) > 0:
		lines.append([Lang.t("item.armor", {"value": armor(item)}), Color.WHITE])
	if item.known:
		for affix: Array in item.affixes:
			lines.append([Lang.t("affix." + affix[0], {"value": "%+d" % affix[1]}), Color("8fb0f0")])
	else:
		lines.append([Lang.t("item.unidentified"), Color("d05548")])
	var only_for: String = BASES[item.base].get("hero", "")
	if not only_for.is_empty():
		lines.append([Lang.t("item.only_for", {"hero": Lang.t("hero." + only_for)}),
				grey if only_for == hero else Color("d05548")])
	if required_level(item) > 1:
		lines.append([Lang.t("item.required", {"value": required_level(item)}),
				grey if level >= required_level(item) else Color("d05548")])
	lines.append([Lang.t("item.level", {"value": item.level}), grey])
	return lines
