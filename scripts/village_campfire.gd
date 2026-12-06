@tool
class_name VillageCampfire
extends Node3D
## The campfire in scenes/village.tscn. Move it in the editor; the game lights
## the fire here. Waypoints, hero spawns and camp portals are independent
## VillageMarker nodes in the Navigation group. The things around it stand in Camp.

var _preview: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	_preview = Node3D.new()
	add_child(_preview, false, INTERNAL_MODE_BACK)
	var fire := MeshInstance3D.new()
	var flame := SphereMesh.new()
	flame.radius = 0.4
	flame.height = 0.7
	fire.mesh = flame
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.5, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.45, 0.1)
	fire.material_override = glow
	fire.position.y = 0.3
	_preview.add_child(fire)
	var label := Label3D.new()
	label.text = "campfire"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.4
	label.font_size = 32
	_preview.add_child(label)
