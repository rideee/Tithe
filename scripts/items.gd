class_name Items
## Item data, random generation and everything calculated from items.
## An item is a plain dictionary, so it can be saved and sent over the network:
## { uid, base, rarity, level, affixes: [[key, value]...], unique, known }

enum Rarity { NORMAL, MAGIC, RARE, UNIQUE }

const SLOTS: Array[String] = ["weapon", "offhand", "head", "body", "hands", "legs", "feet", "amulet", "ring", "ring2"]
const RARITY_COLORS: Array[Color] = [Color("c9c5ba"), Color("6f8fe0"), Color("e0cf5a"), Color("c88a3c")]
const LEGENDARY_TEXT := Color("ffb057")
const RARITY_WEIGHTS: Array[float] = [58.0, 32.0, 9.2, 0.8]
## Share (%) of found items better than normal: magic, rare and legendary.
const BETTER_SHARE := 42.0
## Legendary weapons and armour are better already as plain pieces.
const UNIQUE_DAMAGE := 1.35
const UNIQUE_ARMOR := 1.6
const FISTS := [3, 5]
## Part of the second weapon's damage added to the first; its other bonuses count fully.
const OFFHAND_SHARE := 0.5
const MAX_LEVEL := 100000
## Item power grows by this part for every level, without end (NG+).
const GROWTH := 0.12
const RARE_NAMES := 12

## Weapons list damage, armour lists armour. "model" is [kind, scale, tint].
const BASES := {
	"rusty_sword": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 1, "damage": [14, 20], "model": ["sword", 0.95, Color(0.75, 0.6, 0.5)]},
	"broad_sword": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 3, "damage": [16, 24], "model": ["sword", 1.05, Color(0.85, 0.87, 0.9)]},
	"great_sword": {"slot": "weapon", "hero": "warrior", "size": [2, 4], "level": 6, "damage": [25, 42], "two_handed": true, "model": ["sword", 1.3, Color(0.7, 0.75, 0.85)]},
	"hatchet": {"slot": "weapon", "hero": "warrior", "size": [1, 3], "level": 1, "damage": [12, 23], "model": ["axe", 1.0, Color(0.8, 0.75, 0.7)]},
	"war_axe": {"slot": "weapon", "hero": "warrior", "size": [2, 3], "level": 4, "damage": [21, 40], "two_handed": true, "model": ["axe", 1.25, Color(0.85, 0.87, 0.9)]},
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
	"magic_find": [5, 15, false, ["head", "hands", "amulet", "ring"]],
	"potion": [5, 15, false, ["body", "legs", "amulet"]],
	"potion_slots": [1, 2, false, ["body", "legs", "amulet", "ring"]],
	"resource": [4, 10, false, ["head", "body", "amulet", "ring"]],
}
const CAPS := {"crit": 60.0, "crit_damage": 400.0, "speed": 35.0, "gold": 300.0, "magic_find": 300.0, "potion": 150.0, "potion_slots": 15.0, "life_leech": 15.0, "resource_on_hit": 20.0, "resource_regen": 20.0, "resource": 100.0}

## Each legendary item also has a power of its own, see power_text.* and:
## attack() below, Progress.shape() and Combat.
const UNIQUES := {
	"tithe_taker": {"base": "broad_sword", "affixes": {"damage_percent": 35, "gold": 60, "life_on_hit": 4}},
	"widowmaker": {"base": "war_axe", "affixes": {"damage_percent": 32, "crit_damage": 80, "life": 24}},
	"dead_bell": {"base": "great_sword", "affixes": {"damage_percent": 38, "life": 30, "armor": 12}},
	"last_confession": {"base": "stilettos", "affixes": {"crit": 14, "crit_damage": 60, "damage": 5}},
	"plague_sisters": {"base": "daggers", "affixes": {"damage_percent": 35, "resource": 15, "life_on_hit": 3}},
	"poachers_pride": {"base": "long_bow", "affixes": {"damage_percent": 35, "crit": 10, "speed": 8}},
	"penitent_hood": {"base": "hood", "affixes": {"life": 40, "life_regen": 4, "resource": 20}},
	"thiefs_hands": {"base": "leather_gloves", "affixes": {"crit": 10, "damage": 5, "gold": 50}},
	"gravediggers_boots": {"base": "strapped_boots", "affixes": {"speed": 14, "armor": 14, "life": 22}},
	"broken_vow": {"base": "silver_ring", "affixes": {"damage_percent": 30, "crit": 9, "life": -10}},
	"martyrs_shield": {"base": "wooden_shield", "affixes": {"armor": 24, "life": 45, "life_regen": 3}},
	# The elder's family sword, his reward for the tax collector; never dropped at random.
	"elders_sword": {"base": "broad_sword", "quest": true, "affixes": {"damage_percent": 25, "life": 20, "armor": 8}},
	# Found only in the bear's cave (quest of the monk); never dropped at random.
	"monks_ring": {"base": "copper_ring", "quest": true, "affixes": {"life": 15, "life_regen": 2, "resource_regen": 2}},
}

## Own wearable part variants (tools/make_wearables.py): unique -> part base name,
## the gender suffix is added. They keep their own colours (tint WHITE).
const UNIQUE_PARTS := {
	"penitent_hood": "PenitentHood",
	"thiefs_hands": "ThiefsHands",
	"gravediggers_boots": "GravediggersBoots",
}

const START := {
	"warrior": {"weapon": "rusty_sword", "offhand": "wooden_shield", "body": "linen_shirt", "legs": "linen_trousers", "feet": "worn_shoes"},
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


static func create_unique(unique: String, level: int) -> Dictionary:
	var item := create(UNIQUES[unique].base, level)
	item.rarity = Rarity.UNIQUE
	item.unique = unique
	for key: String in UNIQUES[unique].affixes:
		var value: float = UNIQUES[unique].affixes[key]
		item.affixes.append([key, roundi(value * (growth(level) if AFFIXES[key][2] else 1.0))])
	return item


## Weights of normal, magic, rare and legendary items. `better` is the share (%)
## of items better than normal before magic find; magic find raises magic items
## fully and rare and legendary ones with less and less effect, as in Diablo 2.
static func rarity_weights(magic_find := 0.0, better := BETTER_SHARE) -> PackedFloat32Array:
	var share := clampf(better, 0.0, 100.0) / BETTER_SHARE
	var found := maxf(magic_find, 0.0)
	return PackedFloat32Array([
		100.0 - clampf(better, 0.0, 100.0),
		RARITY_WEIGHTS[1] * share * (1.0 + found / 100.0),
		RARITY_WEIGHTS[2] * share * (1.0 + found * 6.0 / (found + 600.0)),
		RARITY_WEIGHTS[3] * share * (1.0 + found * 2.5 / (found + 250.0)),
	])


## Completely random: the class of the finder never matters.
static func roll(level: int, rng: RandomNumberGenerator, magic_find := 0.0, better := BETTER_SHARE) -> Dictionary:
	var rarity := rng.rand_weighted(rarity_weights(magic_find, better))
	if rarity == Rarity.UNIQUE:
		var names := UNIQUES.keys().filter(func(key: String) -> bool:
			return BASES[UNIQUES[key].base].level <= level + 2 and not UNIQUES[key].get("quest", false))
		var unique: String = names[rng.randi() % names.size()]
		var special := create_unique(unique, level)
		special.known = false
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
	# The warrior can carry a one-handed weapon in each hand.
	if slot == "weapon" and BASES[item.base].get("hero", "") == "warrior" and not two_handed(item):
		result.append("offhand")
	return result


## The warrior's block needs a shield in the second hand.
static func has_shield(equipment: Dictionary) -> bool:
	if not equipment.has("offhand"):
		return false
	var base: Dictionary = BASES.get(equipment.offhand.get("base", ""), {})
	return base.get("slot", "") == "offhand" and not base.has("damage")


static func two_handed(item: Dictionary) -> bool:
	return BASES[item.base].get("two_handed", false)


## Worn and doing its job: attributes met and, in the second hand, not pushed out
## by a two-handed weapon. Old saves may hold both, so nothing is taken off.
static func works(item: Dictionary, slot: String, equipment: Dictionary, build: Dictionary) -> bool:
	if slot == "offhand" and equipment.has("weapon") and two_handed(equipment.weapon):
		return false
	return meets(item, build)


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
	return roundi(BASES[item.base].get("armor", 0) * growth(item.level) * (UNIQUE_ARMOR if item.rarity == Rarity.UNIQUE else 1.0))


## [min, max], or [] for items that are not weapons.
static func damage(item: Dictionary) -> Array:
	var base: Array = BASES[item.base].get("damage", [])
	var factor := growth(item.level) * (UNIQUE_DAMAGE if item.rarity == Rarity.UNIQUE else 1.0)
	return base.map(func(value: int) -> int: return roundi(value * factor))


## Sum of everything worn. Also holds the damage of both weapon slots.
static func totals(hero: String, equipment: Dictionary, build := {}) -> Dictionary:
	if build.is_empty():
		build = Progress.new_build()
	var sum := {"weapon_damage": FISTS, "offhand_damage": [], "powers": {}}
	for key: String in AFFIXES:
		sum[key] = 0.0
	for slot: String in equipment:
		var item: Dictionary = equipment[slot]
		# Worn without the needed attributes, it stays on but does nothing.
		if not works(item, slot, equipment, build):
			continue
		if item.rarity == Rarity.UNIQUE:
			sum.powers[item.unique] = true
		sum.armor += armor(item)
		var weapon_damage := damage(item)
		if not weapon_damage.is_empty():
			sum[slot + "_damage"] = weapon_damage
		for affix: Array in item.affixes:
			sum[affix[0]] += affix[1]
	var second: Dictionary = equipment.get("offhand", {})
	if not second.is_empty() and BASES[second.base].slot == "weapon" and not sum.offhand_damage.is_empty():
		sum.weapon_damage = [sum.weapon_damage[0] + sum.offhand_damage[0] * OFFHAND_SHARE,
				sum.weapon_damage[1] + sum.offhand_damage[1] * OFFHAND_SHARE]
		sum.offhand_damage = []
	for key: String in CAPS:
		sum[key] = clampf(sum[key], 0.0, CAPS[key])
	sum.max_life = maxf(float(Data.HEROES[hero].life) + sum.life, 20.0)
	sum.max_resource = float(Data.HEROES[hero].max_resource) + sum.resource
	Progress.apply(sum, hero, build)
	return sum


## [attribute, points] needed to use an item, with 0 points for none.
static func requirement(item: Dictionary) -> Array:
	var base: Dictionary = BASES[item.base]
	var stat := "strength"
	var factor := 0.5
	match base.slot:
		"weapon", "offhand":
			stat = Data.HEROES[base.hero].main_stat
			factor = 1.6
		"body": factor = 0.9 if base.armor > 10 else 0.5
		"hands", "feet":
			stat = "dexterity"
			factor = 0.4
		"amulet", "ring":
			stat = "energy"
			factor = 0.35
	return [stat, roundi((item.level - 1) * factor)]


static func meets(item: Dictionary, build: Dictionary) -> bool:
	var needed := requirement(item)
	return build.stats.get(needed[0], 0) >= needed[1]


static func requirement_text(item: Dictionary) -> String:
	var needed := requirement(item)
	return Lang.t("item.required", {"stat": Lang.t("stat." + needed[0]), "value": needed[1]})


## Basic attack ("primary" or "secondary") as changed by legendary items.
static func attack(hero: String, slot: String, sum: Dictionary) -> Dictionary:
	var result: Dictionary = Data.HEROES[hero][slot]
	if sum.powers.is_empty():
		return result
	result = result.duplicate()
	if sum.powers.has("penitent_hood"):
		result.cost *= Progress.CHEAPER
	if slot == "primary" and sum.powers.has("tithe_taker"):
		result.wave = 8.0
	if slot == "primary" and sum.powers.has("last_confession"):
		result.blades = 3
	if result.type == "arrow" and sum.powers.has("poachers_pride"):
		result.pierce = true
	return result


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
		var unique: String = equipment[slot].get("unique", "") if equipment.has(slot) else ""
		if UNIQUE_PARTS.has(unique):
			parts.append([UNIQUE_PARTS[unique] + ("_Female" if gender else "_Male"), Color.WHITE, true])
			continue
		parts.append([PARTS[slot][base.get("style", "Peasant")][gender], base.get("tint", BARE_TINT)])
		if base.get("shoulders", false):
			parts.append([PARTS.shoulders.Ranger[gender], base.tint])
	var head: Dictionary = BASES[equipment.head.base] if equipment.has("head") and not hide_helmet else {}
	var head_unique: String = equipment.head.get("unique", "") if equipment.has("head") and not hide_helmet else ""
	if UNIQUE_PARTS.has(head_unique):
		parts.append([UNIQUE_PARTS[head_unique] + ("_Female" if gender else "_Male"), Color.WHITE, true])
	elif head.get("style", "") == "Ranger":
		parts.append([PARTS.head.Ranger[gender], head.tint])
	if not head.is_empty():
		result.cap = head.style == "cap"
		result.cap_tint = head.tint
	# A hood hides most of the hair, under a helmet it is pressed flat.
	parts.append_array(result.covered_hair if head.get("style", "") == "Ranger" else result.hair_parts)
	result.parts = parts
	for slot: String in ["weapon", "offhand"]:
		if equipment.has(slot) and (slot == "weapon" or not equipment.has("weapon") or not two_handed(equipment.weapon)):
			var model: Array = BASES[equipment[slot].base].model.duplicate()
			# A fourth entry marks a legendary weapon, which glows; a fifth names
			# the unique, so it can carry its own model (WeaponMesh.UNIQUE_MODELS).
			if equipment[slot].rarity == Rarity.UNIQUE:
				model.append(true)
				model.append(equipment[slot].unique)
			result[slot + "_model"] = model
	if equipment.has("weapon") and two_handed(equipment.weapon):
		result.two_handed = true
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
static func describe(item: Dictionary, hero: String, build: Dictionary) -> Array[Array]:
	var grey := Color("a39d90")
	var lines: Array[Array] = [[display_name(item), color(item)]]
	if item.rarity == Rarity.UNIQUE:
		lines.append([Lang.t("item.legendary"), LEGENDARY_TEXT])
	if item.known and item.rarity >= Rarity.RARE:
		lines.append([Lang.t("item." + item.base), color(item)])
	lines.append([Lang.t("slot." + BASES[item.base].slot), grey])
	var range_text := damage(item)
	if not range_text.is_empty():
		lines.append([Lang.t("item.damage", {"min": range_text[0], "max": range_text[1]}), Color.WHITE])
	if two_handed(item):
		lines.append([Lang.t("item.two_handed"), grey])
	elif "offhand" in slots_for(item) and BASES[item.base].slot == "weapon":
		lines.append([Lang.t("item.dual", {"value": roundi(OFFHAND_SHARE * 100)}), grey])
	if armor(item) > 0:
		lines.append([Lang.t("item.armor", {"value": armor(item)}), Color.WHITE])
	if item.known:
		for affix: Array in item.affixes:
			lines.append([Lang.t("affix." + affix[0], {"value": "%+d" % affix[1]}), Color("8fb0f0")])
		if item.rarity == Rarity.UNIQUE:
			for line in Lang.t("power_text." + item.unique).split("\n"):
				lines.append([line, LEGENDARY_TEXT])
	else:
		lines.append([Lang.t("item.unidentified"), Color("d05548")])
	var only_for: String = BASES[item.base].get("hero", "")
	if not only_for.is_empty():
		lines.append([Lang.t("item.only_for", {"hero": Lang.t("hero." + only_for)}),
				grey if only_for == hero else Color("d05548")])
	if requirement(item)[1] > 0:
		lines.append([requirement_text(item), grey if meets(item, build) else Color("d05548")])
	lines.append([Lang.t("item.level", {"value": item.level}), grey])
	return lines
