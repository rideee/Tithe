class_name Data
## Balance numbers and scaling formulas, kept in one place.

const HEROES := {
	"warrior": {
		"life": 140.0, "main_stat": "strength", "speed": 6.0, "resource": "fury", "max_resource": 100.0,
		"look": {"female": false, "weapon": "worn", "idle": "Sword_Idle", "scale": 1.06,
			"hair_parts": ["Hair_SimpleParted", "Hair_Beard"], "covered_hair": ["Hair_Beard"]},
		# A broad, heavy swing that builds fury.
		"primary": {
			"type": "melee", "weapon": "weapon", "power": 1.2, "range": 2.6, "arc": 115.0,
			"windup": 0.2, "cooldown": 0.6, "cost": 0.0, "gain": 9.0, "knockback": 4.0, "slow": true,
		},
		# Held: the shield takes most of every blow from the front.
		"secondary": {
			"type": "block", "weapon": "offhand", "power": 0.0, "range": 0.0, "arc": 0.0,
			"windup": 0.0, "cooldown": 0.0, "cost": 0.0, "gain": 0.0, "knockback": 0.0,
		},
	},
	"rogue": {
		"life": 90.0, "main_stat": "dexterity", "speed": 6.4, "resource": "focus", "max_resource": 100.0,
		"look": {"female": true, "weapon": "worn", "hair": Color("5a2f1e"),
			"hair_parts": ["Hair_Long"], "covered_hair": []},
		"primary": {
			"type": "thrust", "weapon": "weapon", "power": 1.0, "range": 2.6, "width": 0.3, "max_hits": 3,
			"windup": 0.1, "cooldown": 0.3, "cost": 0.0, "gain": 5.0, "knockback": 1.0,
		},
		"secondary": {
			"type": "arrow", "weapon": "offhand", "power": 1.0, "speed": 22.0, "range": 20.0,
			"windup": 0.08, "cooldown": 0.55, "cost": 14.0, "gain": 0.0, "knockback": 2.0,
		},
	},
}

const ENEMIES := {
	"thug": {
		"life": 45.0, "xp": 12.0, "damage": 24.0, "speed": 3.4, "type": "melee",
		"range": 1.9, "windup": 0.55, "cooldown": 1.6,
		"look": {"female": false, "weapon": "axe", "idle": "Sword_Idle", "scale": 1.08, "hair": Color("2a1d17"), "tint": Color(0.62, 0.4, 0.34),
			"parts": ["Male_Peasant_Body", "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Peasant_Feet", "Hair_Beard"]},
	},
	"knifer": {
		"life": 26.0, "xp": 9.0, "damage": 16.0, "speed": 5.2, "type": "melee",
		"range": 1.5, "windup": 0.42, "cooldown": 1.0,
		"look": {"female": false, "weapon": "daggers", "scale": 0.96, "tint": Color(0.42, 0.36, 0.5),
			"parts": ["Male_Ranger_Body", "Male_Ranger_Legs", "Male_Ranger_Arms", "Male_Ranger_Feet_Boots", "Male_Ranger_Head_Hood"]},
	},
	"crossbowman": {
		"life": 30.0, "xp": 11.0, "damage": 26.0, "speed": 3.0, "type": "bolt",
		"range": 13.0, "keep_away": 6.0, "windup": 0.8, "cooldown": 2.4, "projectile_speed": 13.0,
		"look": {"female": false, "weapon": "crossbow", "hair": Color("6b4a2c"), "tint": Color(0.75, 0.62, 0.36),
			"parts": ["Male_Ranger_Body", "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Peasant_Feet", "Male_Ranger_Acc_Pauldron", "Hair_SimpleParted"]},
	},
	"wolf": {
		"life": 30.0, "xp": 9.0, "damage": 14.0, "speed": 5.8, "type": "melee", "radius": 0.45,
		"range": 1.7, "windup": 0.35, "cooldown": 1.1,
		"look": {"animal": "Wolf", "scale": 0.4, "tint": Color(0.55, 0.52, 0.5)},
	},
	# Farm dogs gone wild on the burned farms of the fields.
	"dog": {
		"life": 26.0, "xp": 8.0, "damage": 13.0, "speed": 6.0, "type": "melee", "radius": 0.42,
		"range": 1.6, "windup": 0.32, "cooldown": 1.0,
		"look": {"animal": "Wolf", "scale": 0.35, "tint": Color(0.66, 0.48, 0.32)},
	},
	# The collector's men-at-arms on the fields: sword and shield, grey order cloth.
	"soldier": {
		"life": 62.0, "xp": 17.0, "damage": 27.0, "speed": 3.2, "type": "melee",
		"range": 2.0, "windup": 0.6, "cooldown": 1.5,
		"look": {"female": false, "weapon": "sword_shield", "idle": "Sword_Idle", "scale": 1.12, "hair": Color("2c2620"), "tint": Color(0.86, 0.87, 0.92),
			"parts": [["Male_Ranger_Body", Color(0.74, 0.75, 0.8)], "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Ranger_Feet_Boots",
				["Male_Ranger_Acc_Pauldron", Color(0.7, 0.2, 0.15)], "Male_Ranger_Head_Hood"]},
	},
	# Bulls of the burned farms, wild with hunger and smoke: slow to turn, fast to run.
	"bull": {
		"life": 120.0, "xp": 30.0, "damage": 34.0, "speed": 6.4, "type": "melee", "radius": 0.8,
		"range": 2.3, "windup": 0.55, "cooldown": 1.8,
		"look": {"animal": "Bull", "scale": 0.4, "tint": Color(0.66, 0.46, 0.36)},
	},
	# The tax collector of the order, mini-boss of the fields, before the tithe barn.
	# He stands out by what he wears: legendary items in "wears" are seen on him
	# and drop from him more often (Combat.WORN_UNIQUE_CHANCE). He fights alone:
	# "shout" is said when he sees a hero, "taunt" now and then in the fight.
	# "aura" burns heroes within `radius` for `share` of his blow every second
	# (Combat._burn_by_auras). "spin" is his whirlwind (Enemy._whirl): every
	# `every` s, when a hero is within `from` m, he spins for `time` s, walking
	# after him and hitting all within `reach` for `share` of his blow each `tick`.
	"collector": {
		"life": 300.0, "xp": 160.0, "damage": 34.0, "speed": 3.3, "type": "melee", "boss": true, "radius": 0.5,
		"range": 2.3, "windup": 0.6, "cooldown": 1.4, "wears": ["tithe_taker"],
		"shout": "shout.collector", "taunt": "shout.collector_taunt",
		"aura": {"radius": 3.2, "share": 0.12},
		"spin": {"every": 9.0, "time": 2.4, "from": 6.0, "reach": 2.6, "share": 0.4, "tick": 0.4, "shout": "shout.collector_spin"},
		"look": {"female": false, "weapon": "worn", "weapon_model": ["sword", 1.05, Color(0.85, 0.87, 0.9), true, "tithe_taker"], "idle": "Sword_Idle", "scale": 1.4, "hair": Color("3a2a20"), "tint": Color(0.5, 0.2, 0.18),
			"parts": ["Male_Ranger_Body", "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Ranger_Feet_Boots", "Male_Ranger_Acc_Pauldron", "Hair_SimpleParted", "Hair_Beard"]},
	},
	"bear": {
		"life": 420.0, "xp": 120.0, "damage": 48.0, "speed": 3.6, "type": "melee", "radius": 0.9,
		"range": 2.6, "windup": 0.8, "cooldown": 2.0,
		"look": {"animal": "Bear", "scale": 0.0115, "tint": Color(0.92, 0.78, 0.68), "vertex_colors": true},
	},
	"bear_cub": {
		"life": 70.0, "xp": 20.0, "damage": 18.0, "speed": 4.4, "type": "melee", "radius": 0.5,
		"range": 1.7, "windup": 0.5, "cooldown": 1.4,
		"look": {"animal": "Bear", "scale": 0.0055, "tint": Color(1.08, 0.92, 0.8), "vertex_colors": true},
	},
}

const MONK_LOOK := {"female": false, "weapon": "none", "hair": Color("6a645c"), "tint": Color(0.3, 0.24, 0.2),
	"parts": ["Male_Peasant_Body", "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Peasant_Feet", "Male_Ranger_Head_Hood", "Hair_Beard"]}
## Looks of the people in the village.
const PEOPLE_LOOKS := {
	"monk": MONK_LOOK,
	"merchant": {"female": false, "weapon": "none", "hair": Color("4a3020"), "tint": Color(0.5, 0.42, 0.3),
		"parts": [["Male_Peasant_Body", Color(0.42, 0.5, 0.36)], "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Peasant_Feet",
			"Hair_SimpleParted", "Hair_Beard"]},
	"smith": {"female": false, "weapon": "none", "scale": 1.08, "hair": Color("1e1814"), "tint": Color(0.36, 0.3, 0.26),
		"parts": [["Male_Peasant_Body", Color(0.3, 0.26, 0.24)], "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Ranger_Feet_Boots", "Hair_Beard"]},
	"elder": {"female": false, "weapon": "none", "hair": Color("b4b0a8"), "tint": Color(0.42, 0.4, 0.46),
		"parts": [["Male_Peasant_Body", Color(0.36, 0.38, 0.5)], "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Peasant_Feet",
			"Hair_SimpleParted", "Hair_Beard"]},
	"hunter": {"female": true, "weapon": "none", "hair": Color("6b3a22"), "tint": Color(0.4, 0.46, 0.34),
		"parts": ["Female_Ranger_Body", "Female_Ranger_Legs", "Female_Ranger_Arms", "Female_Ranger_Feet", "Hair_Long"]},
}

## Chosen by the author with the testing sliders (2026-12-06): enemies have
## four times the life and three times the damage of the values below.
## Tests set both to 1: they check the rules, not the balance.
static var enemy_life_scale := 4.0
static var enemy_damage_scale := 3.0
## Growth of enemies with every level of the area.
const ENEMY_LIFE_GROWTH := 0.13
const ENEMY_DAMAGE_GROWTH := 0.09
## Shield block: part of the damage stopped with and without a shield, fury per
## blocked blow, speed while blocking and the protected angle in front.
const BLOCK_SHIELD := 1.0
const BLOCK_FURY := 6.0
const BLOCK_SLOWDOWN := 0.45
const BLOCK_ARC := 150.0
const BASE_CRIT := 5.0
const BASE_CRIT_DAMAGE := 50.0
const FOCUS_REGEN := 4.0
const FURY_DECAY := 4.0
const FURY_HOLD := 4.0
const POTION_COOLDOWN := 6.0
const POTION_LIMIT := 5
const SCROLL_LIMIT := 20
const PORTAL_CAST_TIME := 0.75
## Part of the maximum fury or focus restored by a potion.
const TONIC_POWER := 0.5
const POTION_HEAL := 0.35
const POTION_TIME := 2.0


static func enemy_life(kind: String, player_count: int, ng: int, level := 1) -> float:
	return ENEMIES[kind].life * enemy_life_scale * (1.0 + 0.5 * (player_count - 1)) * (1.0 + 0.5 * ng) * (1.0 + ENEMY_LIFE_GROWTH * (level - 1))


static func enemy_damage(kind: String, ng: int, level := 1) -> float:
	return ENEMIES[kind].damage * enemy_damage_scale * (1.0 + 0.25 * ng) * (1.0 + ENEMY_DAMAGE_GROWTH * (level - 1))


## Everyone in the session receives this; larger groups fight stronger enemies.
static func enemy_xp(kind: String, player_count: int, area_level: int) -> float:
	return ENEMIES[kind].xp * (1.0 + 0.3 * (player_count - 1)) * (1.0 + 0.15 * (area_level - 1))
