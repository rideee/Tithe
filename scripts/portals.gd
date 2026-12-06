class_name Portals
extends Node3D
## Every player can keep one portal open between the wilderness and the camp.
## Everybody may use it. It closes when its owner returns from the camp through it,
## leaves the session or opens another one. The host keeps track of them.

## Places in the camp, one for each player slot.
const CAMP_SPOTS: Array[Vector3] = [
	Vector3(6.3, 0, 0.6), Vector3(0.9, 0, 6.4), Vector3(-3.7, 0, 6.3), Vector3(-1.9, 0, -6.0),
]
const USE_RANGE := 4.0

var world: World

## Owner id -> { field, stand, camp }: both portals and where heroes step out.
var _open: Dictionary = {}
## Owner id -> its two visible nodes
var _nodes: Dictionary = {}


func _ready() -> void:
	Net.event_received.connect(_on_event)
	Net.request_received.connect(_on_request)


func has_portal(owner_id: int) -> bool:
	return _open.has(owner_id)


func use(owner_id: int, in_camp: bool) -> void:
	Net.send_request("portal_use", [owner_id, in_camp])


func add_player(id: int) -> void:
	if Net.is_host() and id != Net.my_id():
		for owner_id: int in _open:
			var portal: Dictionary = _open[owner_id]
			Net.send_event_private(id, "portal_open", [owner_id, portal.field, portal.stand, portal.camp])


func remove_player(id: int) -> void:
	if Net.is_host() and _open.has(id):
		Net.send_event("portal_close", [id])


func _on_request(id: int, request: String, args: Array) -> void:
	var player: Player = world.players.get(id)
	if player == null or player.downed:
		return
	match request:
		"portal_open":
			if World.in_camp(player.sim_position) or world.combat.was_hit_recently(id):
				return
			var stand := Vector3(player.sim_position.x, 0.1, player.sim_position.z)
			Net.send_event("portal_open", [id, _free_spot(stand), stand, Village.portal_point(Net.players[id].slot)])
		"portal_use":
			if args.size() != 2 or not args[0] is int or not args[1] is bool or not _open.has(args[0]):
				return
			var portal: Dictionary = _open[args[0]]
			var from: Vector3 = portal.camp if args[1] else portal.field
			if player.sim_position.distance_to(from) > USE_RANGE + 1.0:
				return
			# In the camp heroes step out towards the fire.
			Net.send_event("teleport", [id, portal.stand if args[1] else portal.camp * 0.72 + Vector3.UP * 0.1])
			if args[1] and args[0] == id:
				Net.send_event("portal_close", [id])


## Next to the hero, but not inside a tree or rock.
func _free_spot(stand: Vector3) -> Vector3:
	for i in 8:
		var spot := stand + Vector3(1.5, 0, 0).rotated(Vector3.UP, GameCamera.YAW + i * TAU / 8.0)
		if world.combat.has_line_of_sight(stand, spot) and world.map.bounds().grow(-1.0).has_point(Vector2(spot.x, spot.z)):
			return Vector3(spot.x, 0, spot.z)
	return Vector3(stand.x, 0, stand.z)


func _on_event(event: String, args: Array) -> void:
	match event:
		"portal_open":
			_close(args[0])
			_open[args[0]] = {"field": args[1], "stand": args[2], "camp": args[3]}
			var info: Dictionary = Net.players.get(args[0], {"name": "", "slot": 0})
			_nodes[args[0]] = []
			for in_camp: bool in [false, true]:
				var pos: Vector3 = args[3] if in_camp else args[1]
				var node := PortalModel.new()
				node.position = pos
				add_child(node)
				node.build(info.name, Player.COLORS[int(info.slot) % Player.COLORS.size()])
				_nodes[args[0]].append(node)
				Sound.play_at("portal_open", pos, -4.0)
				world.interactables.append({"kind": "portal", "owner": args[0], "in_camp": in_camp, "pos": pos, "reach": 2.6, "height": 2.5})
		"portal_close":
			_close(args[0])


func _close(owner_id: int) -> void:
	if not _open.has(owner_id):
		return
	_open.erase(owner_id)
	for node: PortalModel in _nodes[owner_id]:
		node.vanish()
	_nodes.erase(owner_id)
	for i in range(world.interactables.size() - 1, -1, -1):
		if world.interactables[i].kind == "portal" and world.interactables[i].owner == owner_id:
			world.interactables.remove_at(i)
