@tool
class_name VillagePerson
extends Node3D
## A person of the village in scenes/village.tscn. In the editor a figure with
## a nose shows where they stand and which way they look (their -Z side, the
## blue arrow of the editor pointing backwards); the game puts the real
## character there.

@export_enum("monk", "merchant", "smith", "elder", "hunter") var kind := "elder":
	set(value):
		kind = value
		_refresh()
## Animation while waiting.
@export_enum("Standing", "Sitting_Idle_Loop", "Sitting_Talking_Loop") var idle := "Standing":
	set(value):
		idle = value
		_refresh()
## How far they lean back, in radians (the monk rests against a gate post).
@export_range(0.0, 0.5, 0.01) var lean := 0.0
## Not a person of its own: where the elder waits by the campfire for a new
## hero who has not heard his welcome yet (only for the elder).
@export var welcome := false

var _preview: Node3D


func data() -> Dictionary:
	var person := {"kind": kind, "pos": position, "turn": rotation.y, "lean": lean, "welcome": welcome}
	if idle != "Standing":
		person.idle = idle
	return person


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _preview:
		_preview.free()
	_preview = Node3D.new()
	add_child(_preview, false, INTERNAL_MODE_BACK)
	var sitting := idle.begins_with("Sitting")
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 1.2 if sitting else 1.75
	body.mesh = capsule
	body.position.y = capsule.height / 2.0 + (0.3 if sitting else 0.0)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.75, 0.55, 0.3)
	body.material_override = cloth
	_preview.add_child(body)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.12, 0.3)
	nose.mesh = box
	nose.position = Vector3(0, body.position.y + capsule.height * 0.3, -0.3)
	nose.material_override = cloth
	_preview.add_child(nose)
	var label := Label3D.new()
	label.text = kind + (" (welcome)" if welcome else "")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = capsule.height + 0.7
	label.font_size = 32
	_preview.add_child(label)
