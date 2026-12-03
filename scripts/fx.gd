class_name Fx
## Short-lived visual effects. Every effect frees itself.


static func number(parent: Node3D, pos: Vector3, amount: float, color: Color) -> void:
	text(parent, pos, str(maxi(roundi(amount), 1)), color)


static func text(parent: Node3D, pos: Vector3, content: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = content
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.pixel_size = 0.007
	label.outline_size = 14
	label.modulate = color
	label.position = pos + Vector3(randf_range(-0.3, 0.3), 0, 0)
	parent.add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", pos.y + 1.1, 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


static func blood(parent: Node3D, pos: Vector3, direction: Vector3, amount: int) -> void:
	if not Settings.gore:
		return
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = amount
	particles.lifetime = 0.6
	particles.direction = direction + Vector3.UP * 0.6
	particles.spread = 35.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 5.5
	particles.gravity = Vector3(0, -14, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 5
	mesh.rings = 3
	mesh.material = _flat(Color("6d0c0c"))
	particles.mesh = mesh
	particles.emitting = true
	parent.add_child(particles)
	_free_later(particles, 1.5)


static func blood_pool(parent: Node3D, pos: Vector3) -> void:
	if not Settings.gore:
		return
	var disc := CylinderMesh.new()
	disc.top_radius = randf_range(0.5, 0.8)
	disc.bottom_radius = disc.top_radius
	disc.height = 0.01
	disc.radial_segments = 9
	var material := _flat(Color("2c0606"))
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 0.25
	var instance := MeshInstance3D.new()
	instance.mesh = disc
	instance.material_override = material
	instance.position = Vector3(pos.x, 0.015 + randf() * 0.01, pos.z)
	instance.scale = Vector3(0.1, 1, 0.1)
	parent.add_child(instance)
	instance.create_tween().tween_property(instance, "scale", Vector3.ONE, 1.2)
	_free_later(instance, 12.0)


## Translucent fan showing the reach of a melee blow.
static func slash(parent: Node3D, pos: Vector3, yaw: float, reach: float, arc: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 12
	var half := deg_to_rad(arc) / 2.0
	for i in steps:
		var a := Vector3.FORWARD.rotated(Vector3.UP, lerpf(-half, half, float(i) / steps))
		var b := Vector3.FORWARD.rotated(Vector3.UP, lerpf(-half, half, float(i + 1) / steps))
		for point: Vector3 in [a * reach * 0.6, a * reach, b * reach, a * reach * 0.6, b * reach, b * reach * 0.6]:
			tool.add_vertex(point)
	var material := _flat(Color(0.8, 0.85, 1.0, 0.07))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.position = pos + Vector3.UP * 1.05
	instance.rotation.y = yaw
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	var tween := instance.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.16)
	tween.tween_callback(instance.queue_free)


static func missile(parent: Node3D, pos: Vector3, direction: Vector3, hostile: bool) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.01
	mesh.bottom_radius = 0.04
	mesh.height = 0.8
	mesh.radial_segments = 5
	var color := Color("ff7a45") if hostile else Color("dfe6c8")
	var material := _flat(color)
	material.emission_enabled = true
	material.emission = color
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation = Vector3(-PI / 2, atan2(-direction.x, -direction.z), 0)
	parent.add_child(instance)
	return instance


static func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


static func _free_later(node: Node, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)
