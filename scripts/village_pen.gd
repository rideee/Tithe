@tool
class_name VillagePen
extends Node3D
## A fenced pen with animals in scenes/village.tscn. The node stands in its
## middle; pens are not turned.

@export var size := Vector2(14, 10):
	set(value):
		size = value
		_refresh()
## Who lives here: cow, bull, horse (Village.ANIMALS).
@export var animals: PackedStringArray = ["cow"]

var _preview: Node3D


func rect() -> Rect2:
	return Rect2(position.x - size.x / 2.0, position.z - size.y / 2.0, size.x, size.y)


func data() -> Dictionary:
	return {"rect": rect(), "animals": Array(animals)}


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _preview:
		_preview.free()
	_preview = Node3D.new()
	add_child(_preview, false, INTERNAL_MODE_BACK)
	for place: Transform3D in Village.fence_around(Rect2(-size / 2.0, size)):
		var post := Scenery._model(Village.VILLAGE, "Prop_WoodenFence_Single")
		post.transform = place
		_preview.add_child(post)
