@tool
class_name VillageHouse
extends Node3D
## A house of the village in scenes/village.tscn. Move and turn it in the
## editor; the game builds it where it stands. The door is in the front wall,
## the side facing +Z (south when not turned). Keep fronts to the south or the
## east: the camera looks from the south-east and a house must not hide anyone.

## Width along the front x depth in metres. The walls are 2 m modules and
## roofs exist only for these sizes.
@export_enum("4x6", "6x6", "6x8") var size := "6x6":
	set(value):
		size = value
		_refresh()
@export_enum("Plaster", "UnevenBrick") var walls := "Plaster":
	set(value):
		walls = value
		_refresh()
@export var chimney := true:
	set(value):
		chimney = value
		_refresh()
## Warm light over the door (its energy); 0 for none.
@export_range(0.0, 3.0, 0.1) var lamp := 0.0:
	set(value):
		lamp = value
		_refresh()

var _preview: Node3D


func dimensions() -> Vector2i:
	var parts := size.split("x")
	return Vector2i(int(parts[0]), int(parts[1]))


## What the game needs to build the house.
func data() -> Dictionary:
	return {"pos": position, "turn": rotation.y, "size": dimensions(), "walls": walls, "chimney": chimney, "lamp": lamp}


func _ready() -> void:
	_refresh()


## In the editor the house shows itself; in the game Village builds it.
func _refresh() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _preview:
		_preview.free()
	_preview = Node3D.new()
	add_child(_preview, false, INTERNAL_MODE_BACK)
	var house := data()
	Village.house_parts(_preview, house)
	if lamp > 0.0:
		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.6, house.size.y / 2.0 + 0.8)
		light.light_color = Village.DOOR_LIGHT
		light.light_energy = lamp
		light.omni_range = 6.0
		_preview.add_child(light)
