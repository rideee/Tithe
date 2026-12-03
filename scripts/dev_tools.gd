class_name DevTools
## Testing tools, hidden behind a code typed into the options window. They are not
## part of the finished game. Anything that changes the world works for the host only.

const CODE := "marvin"
## Flags kept by Combat; the rest are single actions.
const FLAGS := ["god", "resource", "cooldown"]
const ACTIONS := ["god", "resource", "cooldown", "level", "level10", "skill_points", "stat_points",
		"spawn", "kill", "wave", "items", "legendary", "supplies", "gold", "restore"]
const HOST_ONLY := ["god", "resource", "cooldown", "spawn", "kill", "wave", "items", "legendary"]

## Until the game is closed.
static var unlocked := false


static func run(action: String, world: World) -> void:
	var build: Dictionary = Save.character.build
	if action in ["level", "level10", "skill_points", "stat_points", "gold"]:
		Save.remember_before_tools()
	match action:
		"god", "resource", "cooldown", "spawn", "kill", "wave", "items", "legendary":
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
