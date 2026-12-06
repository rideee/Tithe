@tool
extends Node3D
## Root of scenes/village.tscn. In the editor it also shows what the code
## builds around the layout: the fence with its gate and the campfire, and
## the spots where heroes appear. They cannot be moved here.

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
	var fire := MeshInstance3D.new()
	var flame := SphereMesh.new()
	flame.radius = 0.5
	flame.height = 0.8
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
	label.position.y = 1.6
	label.font_size = 32
	_preview.add_child(label)
	for slot in Net.MAX_PLAYERS:
		var spot := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.3
		ring.outer_radius = 0.4
		spot.mesh = ring
		spot.position = World.spawn_point(slot)
		_preview.add_child(spot)
