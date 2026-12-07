class_name Loot
extends Node3D
## Items on the ground. The host rolls and owns them. Drops from enemies are
## private to one player; items thrown away by players are visible to everyone.

const ITEM_CHANCE := 0.15
const GOLD_CHANCE := 0.15
const POTION_CHANCE := 0.15
const TONIC_CHANCE := 0.06
const SCROLL_CHANCE := 0.05
const PICKUP_RANGE := 1.6
const MAX_PICKUPS := 60
const TAKE_RANGE := 4.0
const MAX_PER_OWNER := 120
const GOLD_LOST_ON_DEATH := 0.1

var world: World
## What this machine can see: id -> { item, node }
var visible_items: Dictionary = {}

## Potions and scrolls lying around for this player: [{ kind, node }]
var pickups: Array[Dictionary] = []

## Host only: id -> { item, pos, owner }, owner 0 = everyone.
var _ground: Dictionary = {}
var _next_id := 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	Net.event_received.connect(_on_event)
	Net.request_received.connect(_on_request)


## Host: rolls separate loot for every player.
func drop_from_enemy(pos: Vector3, level: int) -> void:
	for id: int in Net.players:
		if _rng.randf() < DevTools.part("drop_gold"):
			var found: float = world.combat.totals_of(id).gold
			var amount := roundi(_rng.randi_range(3, 12) * Items.growth(level) * (1.0 + found / 100.0))
			Net.send_event_private(id, "gold", [amount, pos])
		for supply: Array in [["potions", DevTools.part("drop_potions")],
				["tonics", TONIC_CHANCE * DevTools.part("drop_potions") / POTION_CHANCE], ["scrolls", DevTools.part("drop_scrolls")]]:
			if _rng.randf() < supply[1]:
				var drop := Vector3(pos.x + _rng.randf_range(-1, 1), 0.05, pos.z + _rng.randf_range(-1, 1))
				if world.map.area_at(pos) == "cellar":
					drop = world.map.cellar.clear_of_passages(drop)
				Net.send_event_private(id, "supply", [supply[0], drop])
		if _rng.randf() < DevTools.part("drop_items"):
			place(roll_for(id, level, _rng), pos + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)), id)


## An item found by a player: magic find on their gear makes better ones likelier.
func roll_for(id: int, level: int, rng: RandomNumberGenerator) -> Dictionary:
	return Items.roll(level, rng, world.combat.totals_of(id).get("magic_find", 0.0), DevTools.tuning.item_rarity)


## Supplies are collected by walking over them, up to the limit.
func _process(_delta: float) -> void:
	var player := world.local_player()
	if player == null or player.downed or Save.inventory == null:
		return
	for i in range(pickups.size() - 1, -1, -1):
		var pickup := pickups[i]
		if pickup.node.global_position.distance_to(player.global_position) > PICKUP_RANGE:
			continue
		var limit := Data.SCROLL_LIMIT if pickup.kind == "scrolls" else Items.max_potions(player.totals)
		if Save.add_supply(pickup.kind, limit):
			Fx.text(self, pickup.node.global_position + Vector3.UP, Lang.t("loot." + pickup.kind), ItemModel.supply_color(pickup.kind).lightened(0.4))
			Sound.play("pickup", -4.0, "Effects")
			pickup.node.queue_free()
			pickups.remove_at(i)


## Host: puts an item on the ground for one player, or for everyone (owner 0).
## `found`: it fell from an enemy, a chest or the testing tools (a legendary
## one strikes the gong), not from a hero's bag.
func place(item: Dictionary, pos: Vector3, owner_id: int, found := true) -> int:
	var same := _ground.keys().filter(func(key: int) -> bool: return _ground[key].owner == owner_id)
	if same.size() >= MAX_PER_OWNER:
		_remove(same[0], 0)
	var id := _next_id
	_next_id += 1
	if world.map.area_at(pos) == "cellar":
		pos = world.map.cellar.clear_of_passages(pos)
	_ground[id] = {"item": item, "pos": Vector3(pos.x, 0.05, pos.z), "owner": owner_id}
	_announce(id, owner_id, found)
	return id


func add_player(id: int) -> void:
	if Net.is_host() and id != Net.my_id():
		for ground_id: int in _ground:
			if _ground[ground_id].owner == 0:
				Net.send_event_private(id, "ground_add", [ground_id, _ground[ground_id].item, _ground[ground_id].pos, ""])


func remove_player(id: int) -> void:
	for ground_id: int in _ground.keys():
		if _ground[ground_id].owner == id:
			_ground.erase(ground_id)


## Closest visible item within reach of a position, or 0.
func nearest(pos: Vector3, reach: float) -> int:
	var best := 0
	var best_distance := reach
	for id: int in visible_items:
		var distance: float = visible_items[id].node.global_position.distance_to(pos)
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


## Asks the host for an item. Returns false when the bag has no room.
func take(id: int) -> bool:
	if not visible_items.has(id):
		return true
	if not Save.inventory.has_space(visible_items[id].item):
		return false
	Net.send_request("take", [id])
	return true


func drop(item: Dictionary) -> void:
	Net.send_request("drop", [item])


## Args of ground_add: id, item, position and how it sounds ("" silent, for
## items already lying when a hero joins).
func _announce(id: int, owner_id: int, found: bool) -> void:
	var entry: Dictionary = _ground[id]
	var args := [id, entry.item, entry.pos, "found" if found else "dropped"]
	if owner_id == 0:
		Net.send_event("ground_add", args)
	else:
		Net.send_event_private(owner_id, "ground_add", args)


func _remove(id: int, taker: int) -> void:
	var entry: Dictionary = _ground[id]
	_ground.erase(id)
	if entry.owner == 0:
		Net.send_event("ground_remove", [id, taker])
	else:
		Net.send_event_private(entry.owner, "ground_remove", [id, taker])


func _on_request(id: int, request: String, args: Array) -> void:
	if not world.players.has(id) or args.size() != 1:
		return
	var player: Player = world.players[id]
	match request:
		"take":
			if args[0] is int and _ground.has(args[0]):
				var entry: Dictionary = _ground[args[0]]
				if entry.owner in [0, id] and player.sim_position.distance_to(entry.pos) < TAKE_RANGE + 1.5 and not player.downed:
					_remove(args[0], id)
		"drop":
			var item := Items.sanitize(args[0])
			if not item.is_empty():
				place(item, player.sim_position + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), 0, false)


## Quiet sound of an ordinary item falling, by what it is made of (legendary
## items ring their own bell, see the ground_add event).
static func drop_sound(item: Dictionary) -> String:
	var base: Dictionary = Items.BASES.get(item.get("base", ""), {})
	match base.get("slot", ""):
		"weapon":
			return "drop_metal"
		"ring", "amulet":
			return "drop_jewel"
		"offhand":
			return "drop_metal" if base.has("damage") else "item_drop"
	return "item_drop"


func _on_event(event: String, args: Array) -> void:
	match event:
		"ground_add":
			var node := ItemModel.on_ground(args[1])
			node.position = args[2]
			add_child(node)
			visible_items[args[0]] = {"item": args[1], "node": node}
			var how: String = args[3] if args.size() > 3 and args[3] is String else ""
			if how == "found" and args[1].rarity == Items.Rarity.UNIQUE:
				Sound.play_at("drop_legendary", args[2], 0.0, 0.0)
				Fx.text(self, args[2] + Vector3.UP * 2.0, Lang.t("item.legendary"), Items.LEGENDARY_TEXT)
				Fx.burst(self, args[2], Combat.LEGENDARY_COLOR, 3.0)
			elif how != "":
				Sound.play_at(drop_sound(args[1]), args[2], -7.0)
		"ground_remove":
			if not visible_items.has(args[0]):
				return
			var item: Dictionary = visible_items[args[0]].item
			visible_items[args[0]].node.queue_free()
			visible_items.erase(args[0])
			# The bag may have filled up while the request was travelling.
			if args[1] == Net.my_id():
				Sound.play("pickup", -4.0, "Effects")
				if not Save.inventory.add(item):
					drop(item)
		"supply":
			if pickups.size() >= MAX_PICKUPS:
				pickups.pop_front().node.queue_free()
			var supply := ItemModel.supply(args[0])
			supply.position = args[1]
			add_child(supply)
			pickups.append({"kind": args[0], "node": supply})
			Sound.play_at("item_drop" if args[0] == "scrolls" else "drop_glass", args[1], -10.0)
		"gold":
			Save.add_gold(args[0])
			Sound.play("gold", -4.0, "Effects")
			Fx.text(self, args[1] + Vector3.UP, Lang.t("loot.gold", {"value": args[0]}), Color("e3c04f"))
