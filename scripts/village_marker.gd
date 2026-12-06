@tool
class_name VillageMarker
extends Node3D
## Movable gameplay position in scenes/village.tscn. The preview is editor-only;
## Village reads the node position and the game builds the real object there.

@export_enum("Waypoint", "Spawn 1", "Spawn 2", "Spawn 3", "Spawn 4",
		"Portal 1", "Portal 2", "Portal 3", "Portal 4") var kind := 0


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	var preview := Node3D.new()
	add_child(preview, false, INTERNAL_MODE_BACK)
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.48 if kind == 0 else 0.32
	mesh.outer_radius = 0.60 if kind == 0 else 0.42
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.65, 1.0) if kind == 0 else Color(0.35, 1.0, 0.5) if kind <= 4 else Color(0.65, 0.4, 1.0)
	material.emission_enabled = true
	material.emission = material.albedo_color
	ring.material_override = material
	preview.add_child(ring)
	var label := Label3D.new()
	label.text = "waypoint" if kind == 0 else "spawn %d" % kind if kind <= 4 else "portal %d" % (kind - 4)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 0.8
	label.font_size = 28
	label.outline_size = 8
	preview.add_child(label)
