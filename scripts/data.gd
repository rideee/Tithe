class_name Data
## Balance numbers and scaling formulas, kept in one place.

const HEROES := {
	"warrior": {
		"life": 140.0, "speed": 6.0, "resource": "fury", "max_resource": 100.0,
		"look": {"cloth": Color("4a3426"), "metal": Color("6b7078"), "weapon": "sword", "build": 1.1},
		"primary": {
			"type": "melee", "damage": [14, 20], "range": 2.4, "arc": 120.0,
			"windup": 0.12, "cooldown": 0.5, "cost": 0.0, "gain": 8.0, "knockback": 2.5,
		},
		"secondary": {
			"type": "melee", "damage": [40, 55], "range": 2.8, "arc": 70.0,
			"windup": 0.28, "cooldown": 0.8, "cost": 30.0, "gain": 0.0, "knockback": 8.0,
		},
	},
	"rogue": {
		"life": 90.0, "speed": 6.4, "resource": "focus", "max_resource": 100.0,
		"look": {"cloth": Color("2f3b30"), "metal": Color("4b4038"), "weapon": "daggers", "build": 0.88, "hood": true},
		"primary": {
			"type": "melee", "damage": [8, 12], "range": 1.9, "arc": 100.0,
			"windup": 0.06, "cooldown": 0.28, "cost": 0.0, "gain": 0.0, "knockback": 1.0,
		},
		"secondary": {
			"type": "arrow", "damage": [16, 22], "speed": 22.0, "range": 20.0,
			"windup": 0.15, "cooldown": 0.55, "cost": 14.0, "gain": 0.0, "knockback": 2.0,
		},
	},
}

const ENEMIES := {
	"thug": {
		"life": 45.0, "damage": 9.0, "speed": 3.4, "type": "melee",
		"range": 1.9, "windup": 0.55, "cooldown": 1.6,
		"look": {"cloth": Color("5a3a2c"), "metal": Color("4a4643"), "weapon": "club", "build": 1.15},
	},
	"knifer": {
		"life": 26.0, "damage": 6.0, "speed": 5.2, "type": "melee",
		"range": 1.5, "windup": 0.32, "cooldown": 1.0,
		"look": {"cloth": Color("3a3346"), "metal": Color("3a3346"), "weapon": "daggers", "build": 0.85, "hood": true},
	},
	"crossbowman": {
		"life": 30.0, "damage": 10.0, "speed": 3.0, "type": "bolt",
		"range": 13.0, "keep_away": 6.0, "windup": 0.8, "cooldown": 2.4, "projectile_speed": 13.0,
		"look": {"cloth": Color("6a5a35"), "metal": Color("55575c"), "weapon": "crossbow", "build": 0.95},
	},
}

const FOCUS_REGEN := 16.0
const FURY_DECAY := 4.0
const FURY_HOLD := 4.0
const POTION_COOLDOWN := 12.0
const POTION_HEAL := 0.4
const POTION_TIME := 2.0
const REVIVE_TIME := 2.5
const REVIVE_RANGE := 2.5
const REVIVE_LIFE := 0.4


static func enemy_life(kind: String, player_count: int, ng: int) -> float:
	return ENEMIES[kind].life * (1.0 + 0.5 * (player_count - 1)) * (1.0 + 0.5 * ng)


static func enemy_damage(kind: String, ng: int) -> float:
	return ENEMIES[kind].damage * (1.0 + 0.25 * ng)
