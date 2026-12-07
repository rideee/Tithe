extends Node
## Sound effects and loops (autoload). Sounds are found by name in
## assets/sounds: "hit" means hit.ogg / hit.wav or hit_1, hit_2... of which one
## is picked at random. Effects in the world are heard from the local hero
## (see `listen`), interface sounds are flat. Music from assets/music plays
## quietly, one track after another with a pause between them.

const FOLDER := "res://assets/sounds"
const BUSES := ["Effects", "Ambience", "Interface", "Music"]
const MUSIC_FOLDER := "res://assets/music"
const VOICES_FOLDER := "res://assets/voices"
## The tracks play one after another in this order (the author's choice).
const PLAYLIST := ["exploration.mp3", "dark_forest.mp3"]
const MUSIC_VOLUME := -10.0
## Seconds of silence between two tracks, and of fading in and out.
const MUSIC_PAUSE := Vector2(20.0, 60.0)
const MUSIC_FADE := 5.0
## World sounds: full volume up to this distance, then fading; silent beyond MAX.
const UNIT_SIZE := 9.0
const MAX_DISTANCE := 45.0
## At most this many sounds of one name at once (a crowd of enemies).
const MAX_SAME := 4

var _streams: Dictionary = {}
var _playing: Dictionary = {}
var _listener: AudioListener3D
var _tracks: Array[AudioStream] = []
var _music: AudioStreamPlayer
## The line being said now (`say`).
var _voice: AudioStreamPlayer
## Blows, shouts and cries were too loud next to everything else (author,
## 2026-12-07): this many decibels lower wherever they are played.
const QUIETER := {
	"hurt": -7.0, "hurt_female": -7.0, "death": -6.0, "death_female": -6.0, "war_cry": -5.0,
	"punch": -6.0, "hit_heavy": -6.0, "block": -5.0, "swing": -5.0, "roll": -3.0,
	"fire_blast": -3.0, "bolt_hit": -3.0, "bolt_shot": -2.0, "arrow_shot": -2.0,
}
var _music_on := false
var _ambience_hushed := false
var _track_index := -1
var _music_tween: Tween
## Raised whenever music is started or stopped, so that timers and fades of an
## earlier session never stop or skip the music of the next one.
var _music_session := 0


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
	for file: String in PLAYLIST:
		_tracks.append(load(MUSIC_FOLDER.path_join(file)))
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(_pause_music)
	add_child(_music)
	apply_volumes()


func has(sound: String) -> bool:
	return _streams.has(sound)


## Silences the world around (the campfire, the forest) while the intro plays.
func hush_ambience(on: bool) -> void:
	_ambience_hushed = on
	apply_volumes()


func apply_volumes() -> void:
	var volumes := {"Master": Settings.volume_master, "Effects": Settings.volume_effects,
			"Ambience": Settings.volume_ambience, "Interface": Settings.volume_interface, "Music": Settings.volume_music}
	for bus_name: String in volumes:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volumes[bus_name], 0.0001)))
			AudioServer.set_bus_mute(bus, volumes[bus_name] <= 0.001 or (bus_name == "Ambience" and _ambience_hushed))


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
	player.volume_db = volume_db + QUIETER.get(sound, 0.0)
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


func start_music() -> void:
	if _music_on or _tracks.is_empty():
		return
	_music_on = true
	_music_session += 1
	if _music.playing:
		# Still fading out after the last session: bring the same track back.
		_fade_music(MUSIC_VOLUME)
	else:
		_music_later(3.0)


func stop_music() -> void:
	_music_on = false
	_music_session += 1
	if _music.playing:
		var session := _music_session
		_fade_music(-60.0).tween_callback(func() -> void:
			if session == _music_session:
				_music.stop())


func _music_later(seconds: float) -> void:
	var session := _music_session
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if session == _music_session:
			_next_track())


func is_music_playing() -> bool:
	return _music.playing


func _next_track() -> void:
	if not _music_on or _music.playing:
		return
	_track_index = (_track_index + 1) % _tracks.size()
	_music.stream = _tracks[_track_index]
	_music.volume_db = -60.0
	_music.play()
	_fade_music(MUSIC_VOLUME)


func _pause_music() -> void:
	if _music_on:
		_music_later(randf_range(MUSIC_PAUSE.x, MUSIC_PAUSE.y))


func _fade_music(volume_db: float) -> Tween:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", volume_db, MUSIC_FADE)
	return _music_tween


func stop_listening() -> void:
	if is_instance_valid(_listener):
		_listener.queue_free()


## Says a text aloud when it was recorded for the current language
## (assets/voices/<language>/<key>.wav, made by tools/make_voices.py), cutting
## off whatever was said before. Returns how long it speaks, 0 when silent.
func say(key: String) -> float:
	stop_voice()
	if Lang.hero_is_female() and Lang.has(key + ".f"):
		key += ".f"
	var path := "%s/%s/%s.wav" % [VOICES_FOLDER, Lang.current, key]
	if not ResourceLoader.exists(path):
		return 0.0
	_voice = AudioStreamPlayer.new()
	_voice.stream = load(path)
	_voice.bus = "Effects"
	add_child(_voice)
	_voice.finished.connect(_voice.queue_free)
	_voice.play()
	return _voice.stream.get_length()


func stop_voice() -> void:
	if is_instance_valid(_voice):
		_voice.queue_free()
	_voice = null


func is_speaking() -> bool:
	return is_instance_valid(_voice) and _voice.playing
