class_name Quests
## Quests of the character, saved in Save.character.quests (id -> stage) with
## the tracked one in Save.character.tracked. Stage 0: not given, 1: in progress,
## DONE: finished. Texts: quest.<id>.title, .text, .goal_<step>, .done.

const DONE := 9
## giver, reward, and the item that matters (if any).
const LIST := {
	"ring": {"giver": "monk", "gold": 300, "xp": 700, "item": "monks_ring"},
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
	if stage(id) != 1:
		return
	var quest: Dictionary = LIST[id]
	if quest.has("item"):
		take_item(quest.item)
	Save.character.quests[id] = DONE
	if Save.character.get("tracked", "") == id:
		Save.character.tracked = next_active()
	Save.add_gold(quest.gold)
	Save.add_xp(quest.xp)
	Save.mark_dirty()


static func active() -> Array[String]:
	var result: Array[String] = []
	for id: String in LIST:
		if stage(id) == 1:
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
