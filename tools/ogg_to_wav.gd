extends SceneTree
## Decodes an ogg file into a 16-bit mono wav for tools/prepare_sounds.py,
## which cannot read ogg itself:
##   godot --headless -s tools/ogg_to_wav.gd -- <in.ogg> <out.wav>

const RATE := 44100


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var stream := AudioStreamOggVorbis.load_from_file(args[0])
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var data := playback.mix_audio(1.0, int(stream.get_length() * RATE))
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf((data[i].x + data[i].y) * 0.5, -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	wav.save_to_wav(args[1])
	quit()
