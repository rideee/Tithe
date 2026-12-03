class_name PortalModel
extends Node3D
## Glowing oval gate in the colour of its owner, with the owner's name above.


var _gate: MeshInstance3D


func _process(_delta: float) -> void:
	# Always face the camera. Leaning back a little keeps it tall in a steep view.
	_gate.rotation = Vector3(-0.35, Settings.view_yaw(), 0)


func build(owner_name: String, color: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 3.1)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/portal.gdshader")
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("clouds", UiStyle.clouds())
	var gate := MeshInstance3D.new()
	gate.mesh = quad
	gate.material_override = material
	gate.position.y = 1.45
	_gate = gate
	gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gate)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.2, 0.5)
	light.light_color = color.lightened(0.2)
	light.light_energy = 2.5
	light.omni_range = 5.0
	light.light_specular = 0.0
	add_child(light)
	var label := Label3D.new()
	label.text = owner_name
	label.font = UiStyle.TEXT_FONT
	label.position.y = 3.6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 12
	label.modulate = color.lightened(0.5)
	label.no_depth_test = true
	add_child(label)
	scale = Vector3(0.05, 1, 0.05)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT)


func vanish() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(0.02, 1, 0.02), 0.3)
	tween.tween_callback(queue_free)
