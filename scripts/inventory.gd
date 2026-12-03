class_name Inventory
extends RefCounted
## Backpack grid and worn equipment of one character. Works directly on the
## character dictionary that gets saved.

signal changed
signal equipment_changed

const COLUMNS := 10
const ROWS := 8

var hero: String
## Attributes of the character, for the requirements of items.
var build: Dictionary = Progress.new_build()
## slot -> item
var equipment: Dictionary
## [{ item, x, y }]
var bag: Array
## Item currently held by the mouse, {} for none. It is saved too, so closing the
## game at the wrong moment cannot lose it.
var held: Dictionary = {}


func _init(character: Dictionary) -> void:
	hero = character.hero
	equipment = Items.sanitize_equipment(character.get("equipment"), hero)
	bag = []
	var loose: Array = []
	if character.get("bag") is Array:
		for entry: Variant in character.bag:
			if not entry is Dictionary:
				continue
			var item := Items.sanitize(entry.get("item"))
			if item.is_empty():
				continue
			if entry.get("x") is float and entry.get("y") is float and fits(item, int(entry.x), int(entry.y)):
				bag.append({"item": item, "x": int(entry.x), "y": int(entry.y)})
			else:
				loose.append(item)
	loose.append(Items.sanitize(character.get("held")))
	for item: Dictionary in loose:
		if not item.is_empty():
			add(item)


func to_data() -> Dictionary:
	return {"equipment": equipment, "bag": bag, "held": held}


static func size_of(item: Dictionary) -> Vector2i:
	var size: Array = Items.BASES[item.base].size
	return Vector2i(size[0], size[1])


func fits(item: Dictionary, x: int, y: int) -> bool:
	return is_inside(item, x, y) and overlapping(item, x, y).is_empty()


func is_inside(item: Dictionary, x: int, y: int) -> bool:
	var size := size_of(item)
	return x >= 0 and y >= 0 and x + size.x <= COLUMNS and y + size.y <= ROWS


## Bag entries covered by an item placed here.
func overlapping(item: Dictionary, x: int, y: int) -> Array:
	var area := Rect2i(Vector2i(x, y), size_of(item))
	return bag.filter(func(entry: Dictionary) -> bool:
		return area.intersects(Rect2i(Vector2i(entry.x, entry.y), size_of(entry.item))))


func entry_at(x: int, y: int) -> Dictionary:
	for entry: Dictionary in bag:
		if Rect2i(Vector2i(entry.x, entry.y), size_of(entry.item)).has_point(Vector2i(x, y)):
			return entry
	return {}


func find_space(item: Dictionary) -> Vector2i:
	for x in COLUMNS:
		for y in ROWS:
			if fits(item, x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func has_space(item: Dictionary) -> bool:
	return find_space(item).x >= 0


## Puts the item in the first free place. Returns false when the bag is full.
func add(item: Dictionary) -> bool:
	var place := find_space(item)
	if place.x < 0:
		return false
	bag.append({"item": item, "x": place.x, "y": place.y})
	changed.emit()
	return true


## Packs the bag tightly: large things first, similar ones next to each other.
func sort_bag() -> void:
	var before := bag.duplicate()
	var items: Array = bag.map(func(entry: Dictionary) -> Dictionary: return entry.item)
	Items.sort(items, "kind")
	var by_size := {}
	for item: Dictionary in items:
		var size := size_of(item)
		# Tall pieces come first, because columns are filled from the top.
		by_size.get_or_add(size.y * 100 + size.x, []).append(item)
	var sizes := by_size.keys()
	sizes.sort()
	sizes.reverse()
	bag.clear()
	for key: int in sizes:
		for item: Dictionary in by_size[key]:
			var place := find_space(item)
			if place.x < 0:
				# Nothing may ever be lost: keep the old order instead.
				bag.assign(before)
				return
			bag.append({"item": item, "x": place.x, "y": place.y})
	changed.emit()


func remove(entry: Dictionary) -> void:
	bag.erase(entry)
	changed.emit()


## Places the held item, swapping with at most one item underneath.
func place_held(x: int, y: int) -> void:
	if held.is_empty() or not is_inside(held, x, y):
		return
	var covered := overlapping(held, x, y)
	if covered.size() > 1:
		return
	var item := held
	held = {}
	if covered.size() == 1:
		held = covered[0].item
		bag.erase(covered[0])
	bag.append({"item": item, "x": x, "y": y})
	changed.emit()


func take(entry: Dictionary) -> void:
	if held.is_empty():
		bag.erase(entry)
		held = entry.item
		changed.emit()


## Wears the held item; what was worn there goes to the mouse.
func wear_held(slot: String) -> bool:
	if held.is_empty() or slot not in Items.slots_for(held) or not can_put_on(held) or not _free_hands(held, slot):
		return false
	var old: Dictionary = equipment.get(slot, {})
	equipment[slot] = held
	held = old
	_equipment_updated()
	return true


## A two-handed weapon and a second-hand item cannot be worn together: the other
## one goes to the bag, or nothing happens when the bag is full.
func _free_hands(item: Dictionary, slot: String) -> bool:
	var other := ""
	if slot == "weapon" and Items.two_handed(item):
		other = "offhand"
	elif slot == "offhand" and equipment.has("weapon") and Items.two_handed(equipment.weapon):
		other = "weapon"
	if other.is_empty() or not equipment.has(other):
		return true
	if not add(equipment[other]):
		return false
	equipment.erase(other)
	return true


func can_put_on(item: Dictionary) -> bool:
	return Items.can_wear(item, hero) and Items.meets(item, build)


func take_worn(slot: String) -> void:
	if held.is_empty() and equipment.has(slot):
		held = equipment[slot]
		equipment.erase(slot)
		_equipment_updated()


## Right click: puts a bag item on and the old one in its place.
func quick_wear(entry: Dictionary) -> bool:
	var item: Dictionary = entry.item
	if not can_put_on(item):
		return false
	var slots := Items.slots_for(item)
	var slot := slots[0]
	for candidate in slots:
		if not equipment.has(candidate):
			slot = candidate
			break
	var old: Dictionary = equipment.get(slot, {})
	bag.erase(entry)
	if (not old.is_empty() and not fits(old, entry.x, entry.y) and not has_space(old)) or not _free_hands(item, slot):
		bag.append(entry)
		return false
	if not old.is_empty():
		if fits(old, entry.x, entry.y):
			bag.append({"item": old, "x": entry.x, "y": entry.y})
		else:
			add(old)
	equipment[slot] = item
	_equipment_updated()
	return true


func quick_remove(slot: String) -> bool:
	if not equipment.has(slot) or not add(equipment[slot]):
		return false
	equipment.erase(slot)
	_equipment_updated()
	return true


## Identifies everything carried. Returns how many items were unknown.
func identify_all() -> int:
	var count := 0
	for entry: Dictionary in bag:
		if not entry.item.known:
			entry.item.known = true
			count += 1
	if not held.is_empty() and not held.known:
		held.known = true
		count += 1
	if count > 0:
		changed.emit()
	return count


func _equipment_updated() -> void:
	equipment_changed.emit()
	changed.emit()
