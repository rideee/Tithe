class_name DevTools
## Testing tools, unlocked by typing "/" + CODE into the chat. They are not
## part of the finished game. Anything that changes the world works for the host only.

const CODE := "marvin"
## Flags kept by Combat; the rest are single actions.
const FLAGS := ["god", "resource", "cooldown"]
const ACTIONS := ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points",
		"spawn", "kill", "stronger", "items", "legendary", "supplies", "gold", "restore"]
const HOST_ONLY := ["god", "resource", "cooldown", "spawn", "kill", "stronger", "items", "legendary"]

## Multipliers tried out with sliders: [lowest, highest, step]. The host's values
## count; they are forgotten when the game is closed.
const TUNING := {
	"drop_items": [0.0, 10.0, 0.1], "drop_gold": [0.0, 10.0, 0.1], "drop_potions": [0.0, 10.0, 0.1],
	"drop_scrolls": [0.0, 10.0, 0.1], "enemy_life": [0.1, 10.0, 0.1], "enemy_damage": [0.0, 5.0, 0.1],
}

## Until the game is closed.
static var unlocked := false
static var tuning := {"drop_items": 1.0, "drop_gold": 1.0, "drop_potions": 1.0, "drop_scrolls": 1.0,
		"enemy_life": 1.0, "enemy_damage": 1.0}


static func tune(key: String, value: float) -> void:
	var limits: Array = TUNING[key]
	tuning[key] = clampf(snappedf(value, limits[2]), limits[0], limits[1])


static func run(action: String, world: World) -> void:
	var build: Dictionary = Save.character.build
	if action in ["level", "level10", "skill_points", "stat_points", "gold"]:
		Save.remember_before_tools()
	match action:
		"god", "resource", "cooldown", "spawn", "kill", "stronger", "items", "legendary":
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
