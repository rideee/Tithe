extends Node
## Sound effects and loops (autoload). Sounds are found by name in
## assets/sounds: "hit" means hit.ogg / hit.wav or hit_1, hit_2... of which one
## is picked at random. Effects in the world are heard from the local hero
## (see `listen`), interface sounds are flat.

const FOLDER := "res://assets/sounds"
const BUSES := ["Effects", "Ambience", "Interface"]
## World sounds: full volume up to this distance, then fading; silent beyond MAX.
const UNIT_SIZE := 9.0
const MAX_DISTANCE := 45.0
## At most this many sounds of one name at once (a crowd of enemies).
const MAX_SAME := 4

var _streams: Dictionary = {}
var _playing: Dictionary = {}
var _listener: AudioListener3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name: String in BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var bus := AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus, bus_name)
			AudioServer.set_bus_send(bus, "Master")
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() in ["ogg", "wav", "mp3"]:
			var base := file.get_basename()
			var name := base.left(base.rfind("_")) if base.get_slice("_", base.get_slice_count("_") - 1).is_valid_int() else base
			if not _streams.has(name):
				_streams[name] = []
			_streams[name].append(load(FOLDER.path_join(file)))
	apply_volumes()


func has(sound: String) -> bool:
	return _streams.has(sound)


func apply_volumes() -> void:
	var volumes := {"Master": Settings.volume_master, "Effects": Settings.volume_effects,
			"Ambience": Settings.volume_ambience, "Interface": Settings.volume_interface}
	for bus_name: String in volumes:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volumes[bus_name], 0.0001)))
			AudioServer.set_bus_mute(bus, volumes[bus_name] <= 0.001)


func _pick(sound: String) -> AudioStream:
	var options: Array = _streams.get(sound, [])
	return null if options.is_empty() else options.pick_random()


## Effect at a place in the world.
func play_at(sound: String, pos: Vector3, volume_db := 0.0, pitch_spread := 0.08) -> void:
	var stream := _pick(sound)
	if stream == null or _playing.get(sound, 0) >= MAX_SAME:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = "Effects"
	player.volume_db = volume_db
	player.unit_size = UNIT_SIZE
	player.max_distance = MAX_DISTANCE
	player.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	add_child(player)
	player.global_position = pos
	_started(sound, player)


## Flat sound: interface, or something the local hero hears in their head.
func play(sound: String, volume_db := 0.0, bus := "Interface") -> void:
	var stream := _pick(sound)
	if stream == null or _playing.get(sound, 0) >= MAX_SAME:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	add_child(player)
	_started(sound, player)


func _started(sound: String, player: Node) -> void:
	_playing[sound] = _playing.get(sound, 0) + 1
	player.finished.connect(func() -> void:
		_playing[sound] -= 1
		player.queue_free())
	player.play()


## Endless sound attached to a node of the world (a campfire).
func loop_at(sound: String, parent: Node3D, volume_db := 0.0, unit_size := UNIT_SIZE) -> AudioStreamPlayer3D:
	var stream := _looped(sound)
	if stream == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = "Ambience"
	player.volume_db = volume_db
	player.unit_size = unit_size
	player.max_distance = MAX_DISTANCE
	player.autoplay = true
	parent.add_child(player)
	return player


## Endless flat sound (the forest around).
func loop(sound: String, parent: Node, volume_db := 0.0) -> AudioStreamPlayer:
	var stream := _looped(sound)
	if stream == null:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Ambience"
	player.volume_db = volume_db
	player.autoplay = true
	parent.add_child(player)
	return player


func _looped(sound: String) -> AudioStream:
	var stream := _pick(sound)
	if stream == null:
		return null
	stream = stream.duplicate()
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	elif "loop" in stream:
		stream.loop = true
	return stream


## World sounds are heard from the hero's place, turned like the camera, so
## that left and right on the screen are left and right in the ears.
func listen(at: Vector3, camera: Camera3D) -> void:
	if not is_instance_valid(_listener):
		_listener = AudioListener3D.new()
		add_child(_listener)
		_listener.make_current()
	var forward := -camera.global_basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3.FORWARD
	_listener.global_transform = Transform3D(Basis.looking_at(forward.normalized()), at + Vector3.UP * 1.6)


func stop_listening() -> void:
	if is_instance_valid(_listener):
		_listener.queue_free()
