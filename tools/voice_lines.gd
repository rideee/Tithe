extends Node
## Lists the lines people say aloud, for tools/make_voices.py: one
## "speaker<TAB>key" per line on standard output. Page texts of every person
## and the intro boards; texts with values filled in at play time are left out.
## Usage: godot --headless --path . res://tools/voice_lines.tscn


func _ready() -> void:
	var lines := {}
	var people: Dictionary = Dialogs.PEOPLE
	for person: String in people:
		for page: String in people[person]:
			lines[people[person][page].text] = person
	for board in IntroScreen.BOARDS:
		lines["intro.%d" % (board + 1)] = "narrator"
	for key: String in lines:
		print("LINE\t%s\t%s" % [lines[key], key])
	get_tree().quit()
