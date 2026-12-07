class_name Quests
## Quests of the character, saved in Save.character.quests (id -> stage) with
## the tracked one in Save.character.tracked. Stage 0: not given, 1: in progress,
## KILLED: its foe is dead and the giver waits (quests with "foe"), DONE: finished.
## Texts: quest.<id>.title, .text, .goal_<step>, .done.

const DONE := 9
const KILLED := 2
## giver, reward, the item that matters (if any), the enemy to kill (foe) and a
## fixed item given as a reward (reward_item, a unique of Items).
const LIST := {
	"ring": {"giver": "monk", "gold": 300, "xp": 700, "item": "monks_ring"},
	"collector": {"giver": "elder", "gold": 600, "xp": 1500, "foe": "collector", "reward_item": "elders_sword"},
	# The elder's daughter, taken north on a cart: the thread of the kidnapped,
	# which ends in the mine. It stays open until that part of the act exists.
	"missing": {"giver": "elder", "gold": 0, "xp": 0, "story": true},
}


static func stage(id: String) -> int:
	return int(Save.character.get("quests", {}).get(id, 0))


static func start(id: String) -> void:
	if stage(id) != 0:
		return
	Save.character.quests[id] = 1
	Save.character.tracked = id
	Save.mark_dirty()


## Gives the reward and closes the quest; the item it was about goes back.
static func finish(id: String) -> void:
	var quest: Dictionary = LIST[id]
	if stage(id) != (KILLED if quest.has("foe") else 1):
		return
	if quest.has("item"):
		take_item(quest.item)
	if quest.has("reward_item"):
		var reward := Items.create_unique(quest.reward_item, maxi(int(Save.character.build.level), 3))
		if not Save.inventory.add(reward):
			Save.inventory.held = reward
			Save.inventory.changed.emit()
	Save.character.quests[id] = DONE
	if Save.character.get("tracked", "") == id:
		Save.character.tracked = next_active()
	Save.add_gold(quest.gold)
	Save.add_xp(quest.xp)
	Save.mark_dirty()


## A foe of a quest died near the hero: the quest moves on to its report (also
## when the hero never asked for it). Returns true when it moved.
static func foe_down(kind: String) -> bool:
	for id: String in LIST:
		if LIST[id].get("foe", "") == kind and stage(id) < KILLED:
			Save.character.quests[id] = KILLED
			Save.character.tracked = id
			Save.mark_dirty()
			return true
	return false


static func active() -> Array[String]:
	var result: Array[String] = []
	for id: String in LIST:
		if stage(id) in [1, KILLED]:
			result.append(id)
	return result


static func next_active() -> String:
	var left := active()
	return left[0] if not left.is_empty() else ""


## Short goal of the step the quest is at, for the tracker.
static func goal(id: String) -> String:
	match id:
		"ring":
			if stage(id) == DONE:
				return "quest.ring.done"
			return "quest.ring.goal_return" if has_item("monks_ring") else "quest.ring.goal_find"
		"collector":
			match stage(id):
				DONE: return "quest.collector.done"
				KILLED: return "quest.collector.goal_return"
			return "quest.collector.goal_kill" if Save.character.get("seen", {}).has("tithe_ledger") else "quest.collector.goal_find"
		"missing":
			return "quest.missing.goal"
	return ""


## The legendary item (by its unique name) is worn, in the bag or in the hand.
static func has_item(unique: String) -> bool:
	if Save.inventory == null:
		return false
	for item: Dictionary in Save.inventory.equipment.values():
		if item.unique == unique:
			return true
	for entry: Dictionary in Save.inventory.bag:
		if entry.item.unique == unique:
			return true
	return Save.inventory.held.get("unique", "") == unique


static func take_item(unique: String) -> void:
	var inventory := Save.inventory
	for slot: String in inventory.equipment.keys():
		if inventory.equipment[slot].unique == unique:
			inventory.equipment.erase(slot)
			inventory._equipment_updated()
			return
	for entry: Dictionary in inventory.bag:
		if entry.item.unique == unique:
			inventory.remove(entry)
			return
	if inventory.held.get("unique", "") == unique:
		inventory.held = {}
		inventory.changed.emit()


static func sanitize(raw: Variant) -> Dictionary:
	var result := {}
	if raw is Dictionary:
		for id: Variant in raw:
			if id is String and LIST.has(id) and (raw[id] is float or raw[id] is int):
				result[id] = clampi(int(raw[id]), 0, DONE)
	return result
