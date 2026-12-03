class_name Data
## Balance numbers and scaling formulas, kept in one place.

const HEROES := {
	"warrior": {
		"life": 140.0, "main_stat": "strength", "speed": 6.0, "resource": "fury", "max_resource": 100.0,
		"look": {"female": false, "weapon": "worn", "idle": "Sword_Idle", "scale": 1.06,
			"hair_parts": ["Hair_SimpleParted", "Hair_Beard"], "covered_hair": ["Hair_Beard"]},
		"primary": {
			"type": "melee", "weapon": "weapon", "power": 1.0, "range": 2.4, "arc": 120.0,
			"windup": 0.12, "cooldown": 0.5, "cost": 0.0, "gain": 8.0, "knockback": 2.5,
		},
		"secondary": {
			"type": "melee", "weapon": "weapon", "power": 2.8, "range": 2.8, "arc": 70.0,
			"windup": 0.28, "cooldown": 0.8, "cost": 30.0, "gain": 0.0, "knockback": 8.0,
		},
	},
	"rogue": {
		"life": 90.0, "main_stat": "dexterity", "speed": 6.4, "resource": "focus", "max_resource": 100.0,
		"look": {"female": true, "weapon": "worn", "hair": Color("5a2f1e"),
			"hair_parts": ["Hair_Long"], "covered_hair": ["Hair_Long"]},
		"primary": {
			"type": "melee", "weapon": "weapon", "power": 1.0, "range": 1.9, "arc": 100.0,
			"windup": 0.06, "cooldown": 0.28, "cost": 0.0, "gain": 0.0, "knockback": 1.0,
		},
		"secondary": {
			"type": "arrow", "weapon": "offhand", "power": 1.0, "speed": 22.0, "range": 20.0,
			"windup": 0.15, "cooldown": 0.55, "cost": 14.0, "gain": 0.0, "knockback": 2.0,
		},
	},
}

const ENEMIES := {
	"thug": {
		"life": 45.0, "xp": 12.0, "damage": 9.0, "speed": 3.4, "type": "melee",
		"range": 1.9, "windup": 0.55, "cooldown": 1.6,
		"look": {"female": false, "weapon": "axe", "idle": "Sword_Idle", "scale": 1.08, "hair": Color("2a1d17"), "tint": Color(0.62, 0.4, 0.34),
			"parts": ["Male_Peasant_Body", "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Peasant_Feet", "Hair_Beard"]},
	},
	"knifer": {
		"life": 26.0, "xp": 9.0, "damage": 6.0, "speed": 5.2, "type": "melee",
		"range": 1.5, "windup": 0.42, "cooldown": 1.0,
		"look": {"female": false, "weapon": "daggers", "scale": 0.96, "tint": Color(0.42, 0.36, 0.5),
			"parts": ["Male_Ranger_Body", "Male_Ranger_Legs", "Male_Ranger_Arms", "Male_Ranger_Feet_Boots", "Male_Ranger_Head_Hood"]},
	},
	"crossbowman": {
		"life": 30.0, "xp": 11.0, "damage": 10.0, "speed": 3.0, "type": "bolt",
		"range": 13.0, "keep_away": 6.0, "windup": 0.8, "cooldown": 2.4, "projectile_speed": 13.0,
		"look": {"female": false, "weapon": "crossbow", "hair": Color("6b4a2c"), "tint": Color(0.75, 0.62, 0.36),
			"parts": ["Male_Ranger_Body", "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Peasant_Feet", "Male_Ranger_Acc_Pauldron", "Hair_SimpleParted"]},
	},
}

const MONK_LOOK := {"female": false, "weapon": "none", "hair": Color("6a645c"), "tint": Color(0.3, 0.24, 0.2),
	"parts": ["Male_Peasant_Body", "Male_Peasant_Legs", "Male_Ranger_Arms", "Male_Peasant_Feet", "Male_Ranger_Head_Hood", "Hair_Beard"]}

## Growth of enemies with every level of the area.
const ENEMY_LIFE_GROWTH := 0.13
const ENEMY_DAMAGE_GROWTH := 0.07
const BASE_CRIT := 5.0
const BASE_CRIT_DAMAGE := 50.0
const FOCUS_REGEN := 16.0
const FURY_DECAY := 4.0
const FURY_HOLD := 4.0
const POTION_COOLDOWN := 4.0
const POTION_LIMIT := 5
const SCROLL_LIMIT := 20
const PORTAL_CAST_TIME := 1.5
## Part of maximum life that comes back every second on its own.
const LIFE_REGEN := 0.006
## Part of the maximum fury or focus restored by a potion.
const TONIC_POWER := 0.5
const POTION_HEAL := 0.4
const POTION_TIME := 2.0


static func enemy_life(kind: String, player_count: int, ng: int, level := 1) -> float:
	return ENEMIES[kind].life * (1.0 + 0.5 * (player_count - 1)) * (1.0 + 0.5 * ng) * (1.0 + ENEMY_LIFE_GROWTH * (level - 1))


static func enemy_damage(kind: String, ng: int, level := 1) -> float:
	return ENEMIES[kind].damage * (1.0 + 0.25 * ng) * (1.0 + ENEMY_DAMAGE_GROWTH * (level - 1))


## Everyone in the session receives this; larger groups fight stronger enemies.
static func enemy_xp(kind: String, player_count: int, area_level: int) -> float:
	return ENEMIES[kind].xp * (1.0 + 0.3 * (player_count - 1)) * (1.0 + 0.15 * (area_level - 1))
