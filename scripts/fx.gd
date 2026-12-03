class_name Fx
## Short-lived visual effects. Every effect frees itself.


const MAX_STAINS := 70

## Shared by all stains and drops.
static var _stain_mesh: PlaneMesh
static var _drop_mesh: SphereMesh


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
	if _drop_mesh == null:
		# Small stretched drops of different sizes that follow their flight.
		var wet := StandardMaterial3D.new()
		wet.albedo_color = Color("4a0605")
		wet.roughness = 0.25
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.016
		_drop_mesh.height = 0.085
		_drop_mesh.radial_segments = 8
		_drop_mesh.rings = 4
		_drop_mesh.material = wet
	particles.particle_flag_align_y = true
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.7
	particles.mesh = _drop_mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = true
	parent.add_child(particles)
	_free_later(particles, 1.5)
	# Where the drops land.
	var landing := pos + Vector3(direction.x, 0, direction.z) * randf_range(0.5, 1.3) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	_stain(parent, landing, randf_range(0.5, 0.9), 9.0, 0.0)


static func blood_pool(parent: Node3D, pos: Vector3) -> void:
	_stain(parent, pos, randf_range(1.9, 2.6), 14.0, 1.6)


## Flat irregular stain. Only the newest ones are kept.
static func _stain(parent: Node3D, pos: Vector3, size: float, lifetime: float, grow_time: float) -> void:
	if not Settings.gore:
		return
	var old := parent.get_tree().get_nodes_in_group("stains")
	if old.size() >= MAX_STAINS:
		old[0].remove_from_group("stains")
		old[0].queue_free()
	if _stain_mesh == null:
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/blood.gdshader")
		material.set_shader_parameter("clouds", UiStyle.clouds())
		_stain_mesh = PlaneMesh.new()
		_stain_mesh.size = Vector2.ONE
		_stain_mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = _stain_mesh
	instance.scale = Vector3(size, 1, size)
	instance.set_instance_shader_parameter("offset", Vector2(randf(), randf()))
	instance.set_instance_shader_parameter("fade", 1.0)
	instance.set_instance_shader_parameter("spread", 1.0 if grow_time == 0.0 else 0.15)
	instance.position = Vector3(pos.x, 0.012 + randf() * 0.012, pos.z)
	instance.rotation.y = randf() * TAU
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.add_to_group("stains")
	parent.add_child(instance)
	var tween := instance.create_tween()
	if grow_time > 0.0:
		tween.tween_property(instance, "instance_shader_parameters/spread", 1.0, grow_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(lifetime)
	tween.tween_property(instance, "instance_shader_parameters/fade", 0.0, 2.0)
	tween.tween_callback(instance.queue_free)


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
