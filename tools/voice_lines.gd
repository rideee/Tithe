extends Node
## Lists the intro lines said aloud, for tools/make_voices.py: one
## "speaker<TAB>key" per line on standard output. NPC dialogue is text-only;
## the collector's recorded performances are installed by a separate tool.
## Usage: godot --headless --path . res://tools/voice_lines.tscn


func _ready() -> void:
	var lines := {}
	for board in IntroScreen.BOARDS:
		lines["intro.%d" % (board + 1)] = "narrator"
	for key: String in lines:
		print("LINE\t%s\t%s" % [lines[key], key])
	get_tree().quit()
