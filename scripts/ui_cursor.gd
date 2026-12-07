class_name UiCursor
extends RefCounted
## The game's own mouse pointer, drawn by tools/make_cursors.py: bronze, red over
## an enemy, pale gold over a person, an item or a thing to use. Its size follows
## the height of the window, so it stays easy to see on large screens.

const PICTURES := {
	"normal": preload("res://assets/ui/cursor.png"),
	"attack": preload("res://assets/ui/cursor_attack.png"),
	"talk": preload("res://assets/ui/cursor_talk.png"),
}
## The tip of the arrow (the hot spot) in the 64 px drawing.
const CURSOR_TIP := Vector2(4, 3)
const SOURCE := 64.0
## Side of the pointer at 1080 lines of the window, and its limits.
const SIDE_1080 := 44.0
const SMALLEST := 32
const LARGEST := 96

static var _shown := ""
static var _made := {}


static func show(kind: String) -> void:
	var side := clampi(roundi(SIDE_1080 * DisplayServer.window_get_size().y / 1080.0), SMALLEST, LARGEST)
	var key := "%s/%d" % [kind, side]
	if key == _shown:
		return
	_shown = key
	if not _made.has(key):
		var image: Image = (PICTURES[kind] as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.resize(side, side, Image.INTERPOLATE_LANCZOS)
		_made[key] = ImageTexture.create_from_image(image)
	var tip := (CURSOR_TIP * side / SOURCE).floor()
	Input.set_custom_mouse_cursor(_made[key], Input.CURSOR_ARROW, tip)
	Input.set_custom_mouse_cursor(_made[key], Input.CURSOR_POINTING_HAND, tip)


## Which pointer is shown now, for tests.
static func shown() -> String:
	return _shown.get_slice("/", 0)
