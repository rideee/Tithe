class_name Shop
extends RefCounted
## Trade with the people of the village. The merchant sells potions, scrolls,
## jewellery and items nobody has looked at yet (a gamble); the smith sells
## weapons and armour. Both buy anything. Goods are rolled for the hero's level
## and change after a while. Trade is local, like the bag itself.

## Kinds of people who trade.
const TRADERS := ["merchant", "smith"]
## Seconds before the goods change.
const RESTOCK := 300.0
const GOODS := {"merchant": 6, "smith": 12}
const GAMBLES := 6
## As many as the window shows; the oldest go when more are sold.
const MAX_GOODS := 40
## Supplies sold by the merchant: kind -> price.
const SUPPLIES := {"potions": 30, "tonics": 30, "scrolls": 15}
## Worth of items: base, per level, times the rarity.
const BASE_VALUE := 12
const LEVEL_VALUE := 6
const RARITY_VALUE := [1.0, 2.5, 5.0, 12.0]
## The trader pays this part of the price; for unknown items less.
const SELL_SHARE := 0.25
const UNKNOWN_SELL_SHARE := 0.12
## An unknown item costs this many times a plain one of the same level.
const GAMBLE_PRICE := 3.0

## Trader -> { goods: Array of items, time: msec when rolled, level }
static var _stock: Dictionary = {}


## Goods of a trader, rolled again after a while or when the hero grew.
static func goods(trader: String) -> Array:
	var level: int = Save.character.build.level
	var stock: Dictionary = _stock.get(trader, {})
	if stock.is_empty() or Time.get_ticks_msec() - stock.time > RESTOCK * 1000.0 or stock.level != level:
		stock = {"goods": _roll_goods(trader, level), "time": Time.get_ticks_msec(), "level": level}
		_stock[trader] = stock
	return stock.goods


static func forget() -> void:
	_stock.clear()


static func value(item: Dictionary) -> int:
	var worth: float = (BASE_VALUE + LEVEL_VALUE * int(item.level)) * RARITY_VALUE[int(item.rarity)]
	return roundi(worth * (1.0 + 0.1 * item.affixes.size()))


static func price(item: Dictionary) -> int:
	if not item.known:
		return roundi((BASE_VALUE + LEVEL_VALUE * int(item.level)) * GAMBLE_PRICE)
	return value(item)


static func sell_price(item: Dictionary) -> int:
	return maxi(roundi(value(item) * (SELL_SHARE if item.known else UNKNOWN_SELL_SHARE)), 1)


## Buys one of the goods into the bag. Returns "" or the reason it failed.
static func buy(trader: String, item: Dictionary) -> String:
	var cost := price(item)
	if Save.character.gold < cost:
		return "shop.no_gold"
	if not Save.inventory.add(item):
		return "loot.full"
	Save.add_gold(-cost)
	goods(trader).erase(item)
	return ""


static func buy_supply(kind: String, limit: int) -> String:
	if Save.character.gold < SUPPLIES[kind]:
		return "shop.no_gold"
	if not Save.add_supply(kind, limit):
		return "shop.full_" + kind
	Save.add_gold(-SUPPLIES[kind])
	return ""


## The trader takes an item already taken out of the bag; it can be bought back.
static func sell(trader: String, item: Dictionary) -> void:
	Save.add_gold(sell_price(item))
	var stock := goods(trader)
	stock.append(item)
	if stock.size() > MAX_GOODS:
		stock.pop_front()


static func _roll_goods(trader: String, level: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var result := []
	var jewellery := trader == "merchant"
	while result.size() < GOODS[trader]:
		var item := Items.roll(level, rng)
		var slot: String = Items.BASES[item.base].slot
		if (slot in ["amulet", "ring"]) != jewellery or item.rarity == Items.Rarity.UNIQUE:
			continue
		item.known = true
		result.append(item)
	if trader == "merchant":
		for i in GAMBLES:
			var item := Items.roll(level, rng)
			item.known = false
			result.append(item)
	return result
