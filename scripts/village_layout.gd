@tool
extends Node3D
## Root of scenes/village.tscn. In the editor it also shows the fence with its
## gate, built in code around ForestMap.VILLAGE; it cannot be moved here.

var _preview: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	_preview = Node3D.new()
	add_child(_preview, false, INTERNAL_MODE_BACK)
	for place: Transform3D in Village.village_fence():
		var post := Scenery._model(Village.VILLAGE, "Prop_WoodenFence_Single")
		post.transform = place
		_preview.add_child(post)
