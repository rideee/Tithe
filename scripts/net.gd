extends Node
## Session handling. Solo play is a local host without a network peer, so the
## rest of the game has a single code path. All traffic goes through the host.

signal session_started
signal session_ended(reason_key: String)
signal player_joined(id: int)
signal player_left(id: int)
## Something the host decided, delivered on every machine including the host.
signal event_received(event: String, args: Array)
## Something a player wants to do, delivered on the host only.
signal request_received(id: int, request: String, args: Array)
signal player_state(id: int, pos: Vector3, yaw: float, dodging: bool)

const MAX_PLAYERS := 4
const CONNECT_TIMEOUT := 8.0
const HELLO_TIMEOUT := 5.0
## A computer building the world answers nothing for several seconds; ENet's own
## limits would count that as a lost connection. Milliseconds: least, most.
const PEER_TIMEOUT := [20000, 60000]
const MAX_COORD := 10000.0

## id -> { "name": String, "slot": int, "hero": String }
var players: Dictionary = {}
var world_seed := 0
var active := false
var online := false

var _attempt := 0


func _ready() -> void:
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(leave.bind("error.connect"))
	multiplayer.server_disconnected.connect(leave.bind("error.disconnected"))


func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


func start_solo() -> void:
	_begin_hosting(false)


func host(port: int, bind_ip := "*") -> Error:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	# A few spare connections let us tell extra players that the server is full.
	var error := peer.create_server(port, MAX_PLAYERS + 3)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_begin_hosting(true)
	return OK


func join(address: String, port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	online = true
	_attempt += 1
	var attempt := _attempt
	get_tree().create_timer(CONNECT_TIMEOUT).timeout.connect(func() -> void:
		if attempt == _attempt and online and not active:
			leave("error.connect"))
	return OK


## Ends the session. An empty reason means the player chose to leave.
func leave(reason_key := "") -> void:
	if not active and not online:
		return
	_attempt += 1
	active = false
	online = false
	players = {}
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	session_ended.emit(reason_key)


func my_id() -> int:
	return multiplayer.get_unique_id()


func is_host() -> bool:
	return multiplayer.is_server()


## Round trip time to the host in milliseconds, or -1 for the host itself.
func ping() -> int:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or is_host():
		return -1
	var server := peer.get_peer(1)
	return int(server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if server else -1


## Movement is simulated by its owner for instant response, then shared.
func send_state(pos: Vector3, yaw: float, dodging: bool) -> void:
	if not active or not online:
		return
	if is_host():
		_relay_state(1, pos, yaw, dodging)
	else:
		_submit_state.rpc_id(1, pos, yaw, dodging)


## Host only: tells everyone, including the host itself.
func send_event(event: String, args: Array, reliable := true) -> void:
	for id: int in players:
		if id != 1:
			send_event_to(id, event, args, reliable)
	event_received.emit(event, args)


## Host only: tells a single remote player.
func send_event_to(id: int, event: String, args: Array, reliable := true) -> void:
	if reliable:
		_event.rpc_id(id, event, args)
	else:
		_fast_event.rpc_id(id, event, args)


## Host only: tells exactly one player, who may be the host.
func send_event_private(id: int, event: String, args: Array) -> void:
	if id == 1:
		event_received.emit(event, args)
	elif players.has(id):
		send_event_to(id, event, args)


func send_request(request: String, args: Array) -> void:
	if not active:
		return
	if is_host():
		request_received.emit(1, request, args)
	else:
		_request.rpc_id(1, request, args)


static func clean_name(value: String) -> String:
	var result := ""
	for c in value.strip_edges():
		if c.unicode_at(0) >= 32:
			result += c
	return result.left(16)


func _begin_hosting(with_network: bool) -> void:
	_attempt += 1
	online = with_network
	world_seed = randi()
	players = {1: {"name": clean_name(Settings.player_name), "slot": 0, "hero": Settings.hero}}
	active = true
	session_started.emit()


func _free_slot() -> int:
	var used: Array = players.values().map(func(p: Dictionary) -> int: return p.slot)
	for slot in MAX_PLAYERS:
		if slot not in used:
			return slot
	return -1


func _reject(id: int, reason_key: String) -> void:
	_rejected.rpc_id(id, reason_key)
	# Give the message time to arrive before dropping the connection.
	get_tree().create_timer(1.0).timeout.connect(_drop_unregistered.bind(id))


func _drop_unregistered(id: int) -> void:
	if online and is_host() and not players.has(id) and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _relay_state(id: int, pos: Vector3, yaw: float, dodging: bool) -> void:
	for other: int in players:
		if other != 1 and other != id:
			_remote_state.rpc_id(other, id, pos, yaw, dodging)


func _on_peer_connected(id: int) -> void:
	_patient(id)
	if is_host():
		get_tree().create_timer(HELLO_TIMEOUT).timeout.connect(_drop_unregistered.bind(id))


func _on_peer_disconnected(id: int) -> void:
	if not active or not is_host() or not players.has(id):
		return
	players.erase(id)
	for other: int in players:
		if other != 1:
			_remove_player.rpc_id(other, id)
	player_left.emit(id)


## Waits longer before taking a silent peer for lost (see PEER_TIMEOUT).
func _patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var peer := enet.get_peer(id) if enet else null
	if peer:
		peer.set_timeout(0, PEER_TIMEOUT[0], PEER_TIMEOUT[1])


func _on_connected() -> void:
	_hello.rpc_id(1, version(), Settings.player_name, Settings.hero)


@rpc("any_peer", "call_remote", "reliable")
func _hello(client_version: String, player_name: String, hero: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not active or not is_host() or players.has(id):
		return
	if client_version != version() or not Data.HEROES.has(hero):
		_reject(id, "error.version")
		return
	var slot := _free_slot()
	if slot < 0:
		_reject(id, "error.full")
		return
	var info := {"name": clean_name(player_name), "slot": slot, "hero": hero}
	for other: int in players:
		if other != 1:
			_add_player.rpc_id(other, id, info)
	players[id] = info
	_welcome.rpc_id(id, world_seed, players)
	player_joined.emit(id)


@rpc("authority", "call_remote", "reliable")
func _rejected(reason_key: String) -> void:
	# Deferred: the peer must not be closed while it is delivering a packet.
	leave.call_deferred(reason_key)


@rpc("authority", "call_remote", "reliable")
func _welcome(host_seed: int, current_players: Dictionary) -> void:
	world_seed = host_seed
	players = current_players
	active = true
	session_started.emit()


@rpc("authority", "call_remote", "reliable")
func _add_player(id: int, info: Dictionary) -> void:
	players[id] = info
	player_joined.emit(id)


@rpc("authority", "call_remote", "reliable")
func _remove_player(id: int) -> void:
	players.erase(id)
	player_left.emit(id)


@rpc("authority", "call_remote", "reliable")
func _event(event: String, args: Array) -> void:
	if active:
		event_received.emit(event, args)


@rpc("authority", "call_remote", "unreliable_ordered")
func _fast_event(event: String, args: Array) -> void:
	if active:
		event_received.emit(event, args)


@rpc("any_peer", "call_remote", "reliable")
func _request(request: String, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host() and players.has(id):
		request_received.emit(id, request, args)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_state(pos: Vector3, yaw: float, dodging: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host() or not players.has(id):
		return
	if not pos.is_finite() or not is_finite(yaw) or pos.length() > MAX_COORD:
		return
	player_state.emit(id, pos, yaw, dodging)
	_relay_state(id, pos, yaw, dodging)


@rpc("authority", "call_remote", "unreliable_ordered")
func _remote_state(id: int, pos: Vector3, yaw: float, dodging: bool) -> void:
	if players.has(id):
		player_state.emit(id, pos, yaw, dodging)
