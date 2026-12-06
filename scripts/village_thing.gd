@tool
class_name VillageThing
extends Node3D
## A prop of the village in scenes/village.tscn: barrels, crates, benches,
## carts... Move, turn and scale it in the editor; pick the model from the list.

const FOLDERS := {"props": Scenery.PROPS, "village": Village.VILLAGE}

@export_enum("props", "village") var folder := "props":
	set(value):
		folder = value
		notify_property_list_changed()
		_refresh()
## Model file in the chosen folder (without .gltf).
@export var model := "Barrel":
	set(value):
		model = value
		_refresh()
## Heroes and enemies cannot walk through it.
@export var solid := true
## The shared stash: the chest by the campfire opens the stash window.
@export var stash := false

var _preview: Node3D


func data() -> Dictionary:
	return {"model": model, "folder": FOLDERS[folder], "place": transform, "solid": solid, "stash": stash}


func _validate_property(property: Dictionary) -> void:
	# A list of the models in the folder instead of typing their names.
	if property.name == "model":
		var names: Array[String] = []
		for file in DirAccess.get_files_at(FOLDERS[folder]):
			if file.get_extension() == "gltf":
				names.append(file.get_basename())
		names.sort()
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(names)


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _preview:
		_preview.free()
		_preview = null
	if not ResourceLoader.exists(FOLDERS[folder] + model + ".gltf"):
		return
	_preview = Scenery._model(FOLDERS[folder], model)
	add_child(_preview, false, INTERNAL_MODE_BACK)
