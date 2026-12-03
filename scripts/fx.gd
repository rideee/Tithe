class_name Fx
## Short-lived visual effects. Every effect frees itself.


const MAX_STAINS := 70
const TRAIL := Color(0.8, 0.86, 1.0)

## Shared by all stains and drops.
static var _stain_mesh: PlaneMesh
static var _drop_mesh: SphereMesh
static var _smoke_mesh: QuadMesh
static var _wave_mesh: PlaneMesh
static var _flame_mesh: QuadMesh
static var _missile_meshes: Dictionary = {}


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


## Narrow trail of a dagger thrust.
static func thrust(parent: Node3D, pos: Vector3, yaw: float, length: float, width := 0.07, color := TRAIL, strength := 0.3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_uv(corner)
		tool.add_vertex(Vector3((corner.y - 0.5) * width * 2.0, 0, -0.4 - corner.x * (length - 0.4)))
	_trail(parent, tool.commit(), pos + Vector3.UP * 1.4, yaw, 0.2, color, strength, true)


static func _trail(parent: Node3D, mesh: Mesh, pos: Vector3, yaw: float, time: float, color: Color, strength: float, straight: bool) -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/streak.gdshader")
	material.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("straight", straight)
	material.set_shader_parameter("progress", 0.15)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation.y = yaw
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	var tween := instance.create_tween()
	tween.tween_property(material, "shader_parameter/progress", 1.0, time)
	tween.tween_callback(instance.queue_free)


## Ring of light running outwards over the ground.
## Soft wave over the ground; several waves with different shapes feel less regular.
static func burst(parent: Node3D, pos: Vector3, color: Color, size: float, waves := 1, strength := 0.5) -> void:
	if _wave_mesh == null:
		_wave_mesh = PlaneMesh.new()
		_wave_mesh.size = Vector2(2, 2)
	for i in waves:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/wave.gdshader")
		material.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
		material.set_shader_parameter("strength", strength)
		material.set_shader_parameter("seed", randf() * 100.0)
		var instance := MeshInstance3D.new()
		instance.mesh = _wave_mesh
		instance.material_override = material
		instance.position = Vector3(pos.x, pos.y + 0.1 + i * 0.01, pos.z)
		instance.rotation.y = randf() * TAU
		var reach := size * (1.0 + i * 0.25)
		instance.scale = Vector3(reach, 1.0, reach)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		var tween := instance.create_tween()
		tween.tween_interval(i * 0.14)
		tween.tween_method(func(value: float) -> void: material.set_shader_parameter("progress", value),
				0.0, 1.0, 0.55 + 0.1 * i).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(instance.queue_free)


## Flames bursting out of a place, with a short flash of light.
static func fire(parent: Node3D, pos: Vector3, size: float) -> void:
	if _flame_mesh == null:
		var round_fade := GradientTexture2D.new()
		round_fade.fill = GradientTexture2D.FILL_RADIAL
		round_fade.fill_from = Vector2(0.5, 0.5)
		round_fade.fill_to = Vector2(0.5, 0.0)
		round_fade.gradient = Gradient.new()
		round_fade.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var material := _flat(Color.WHITE)
		material.albedo_texture = round_fade
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.vertex_color_use_as_albedo = true
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		_flame_mesh = QuadMesh.new()
		_flame_mesh.size = Vector2(0.6, 0.6)
		_flame_mesh.material = material
	var particles := CPUParticles3D.new()
	particles.position = pos + Vector3.UP * 0.5
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.amount = 70
	particles.lifetime = 0.75
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = size * 0.3
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = size * 1.6
	particles.gravity = Vector3(0, 3.0, 0)
	particles.damping_min = 2.0
	particles.damping_max = 4.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.1 + size * 0.1
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.2))
	particles.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	heat.colors = PackedColorArray([Color(1, 0.75, 0.4, 0.45), Color(1, 0.45, 0.12, 0.38), Color(0.6, 0.15, 0.04, 0.2), Color(0.2, 0.05, 0.02, 0)])
	particles.color_ramp = heat
	particles.mesh = _flame_mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	particles.emitting = true
	_free_later(particles, 1.2)
	var light := OmniLight3D.new()
	light.position = pos + Vector3.UP
	light.light_color = Color(1, 0.55, 0.2)
	light.light_energy = 2.5
	light.omni_range = size * 2.5
	light.shadow_enabled = false
	parent.add_child(light)
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.45)
	tween.tween_callback(light.queue_free)
	burst(parent, pos, Color(1, 0.45, 0.15), size * 1.1, 1, 0.35)


## Small sparks, for example where a shield stops a blow.
static func sparks(parent: Node3D, pos: Vector3, color: Color) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 14
	particles.lifetime = 0.35
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.5
	particles.gravity = Vector3(0, -6, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.015
	mesh.height = 0.03
	mesh.radial_segments = 4
	mesh.rings = 2
	mesh.material = _flat(color)
	particles.mesh = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	particles.emitting = true
	_free_later(particles, 0.6)


static func poison(parent: Node3D, pos: Vector3, radius: float, time: float) -> void:
	var particles := CPUParticles3D.new()
	particles.position = Vector3(pos.x, 0.7, pos.z)
	particles.amount = 45
	particles.lifetime = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_height = 0.6
	particles.emission_ring_radius = radius * 0.85
	particles.emission_ring_inner_radius = 0.0
	particles.gravity = Vector3(0, 0.25, 0)
	particles.initial_velocity_max = 0.4
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	particles.color_ramp = fade
	if _smoke_mesh == null:
		var round_fade := GradientTexture2D.new()
		round_fade.fill = GradientTexture2D.FILL_RADIAL
		round_fade.fill_from = Vector2(0.5, 0.5)
		round_fade.fill_to = Vector2(0.5, 0.0)
		round_fade.gradient = Gradient.new()
		round_fade.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var material := _flat(Color(0.5, 0.72, 0.26, 0.17))
		material.albedo_texture = round_fade
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.vertex_color_use_as_albedo = true
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Otherwise particles waiting at scale zero show up as a black spot.
		material.billboard_keep_scale = true
		# Soft instead of straight edges where the smoke meets the ground.
		material.proximity_fade_enabled = true
		material.proximity_fade_distance = 0.6
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.size = Vector2(1.5, 1.5)
		_smoke_mesh.material = material
	particles.mesh = _smoke_mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	var tween := particles.create_tween()
	tween.tween_interval(maxf(time - 0.6, 0.1))
	tween.tween_callback(particles.set_emitting.bind(false))
	_free_later(particles, time + 1.6)


## Soft trail of a swung blade.
static func slash(parent: Node3D, pos: Vector3, yaw: float, reach: float, arc: float, strength := 0.16) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(ceili(arc / 5.0), 8)
	var half := deg_to_rad(arc) / 2.0
	for i in steps:
		for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			var along := (i + corner.x) / steps
			tool.set_uv(Vector2(along, corner.y))
			tool.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, lerpf(-half, half, along)) * reach * lerpf(0.5, 1.0, corner.y))
	_trail(parent, tool.commit(), pos + Vector3.UP * 1.05, yaw, 0.22, TRAIL, strength, false)


## Arrow or crossbow bolt. The bolts of enemies must be easy to notice.
static func missile(parent: Node3D, pos: Vector3, direction: Vector3, hostile: bool) -> Node3D:
	var root := Node3D.new()
	if not _missile_meshes.has(hostile):
		_missile_meshes[hostile] = _missile_parts(hostile)
	for part: Array in _missile_meshes[hostile]:
		var instance := MeshInstance3D.new()
		instance.mesh = part[0]
		instance.position = part[1]
		instance.rotation = part[2]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	root.position = pos
	root.rotation.y = atan2(-direction.x, -direction.z)
	parent.add_child(root)
	return root


## [mesh, position, rotation] of the shaft, the head, the feathers and a faint trail.
static func _missile_parts(hostile: bool) -> Array:
	var thin := 0.012 if hostile else 0.006
	var shaft := CylinderMesh.new()
	shaft.top_radius = thin
	shaft.bottom_radius = thin
	shaft.height = 0.6
	shaft.radial_segments = 6
	shaft.material = _flat(Color("d8663a") if hostile else Color("8d7a5c"))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = thin * 2.2
	head.height = 0.07
	head.radial_segments = 6
	head.material = _flat(Color("ffa070") if hostile else Color("c4c8cc"))
	var feathers := PlaneMesh.new()
	feathers.size = Vector2(0.045, 0.1)
	var feather_material := _flat(Color("a8503a") if hostile else Color("a39a86"))
	feather_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	feathers.material = feather_material
	var trail := Vector2(0.07, 1.3)
	var soft := ShaderMaterial.new()
	soft.shader = load("res://shaders/streak.gdshader")
	soft.set_shader_parameter("tint", Vector3(1.0, 0.45, 0.25) if hostile else Vector3(0.85, 0.88, 0.8))
	soft.set_shader_parameter("strength", 0.3 if hostile else 0.13)
	soft.set_shader_parameter("straight", true)
	soft.set_shader_parameter("progress", 0.56)
	soft.set_shader_parameter("tail", 1.0)
	# The trail shader expects its length along UV.x.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_uv(corner)
		tool.add_vertex(Vector3((corner.y - 0.5) * trail.x, 0, (0.5 - corner.x) * trail.y))
	tool.set_material(soft)
	return [[shaft, Vector3.ZERO, Vector3(-PI / 2, 0, 0)], [head, Vector3(0, 0, -0.33), Vector3(-PI / 2, 0, 0)],
			[feathers, Vector3(0, 0, 0.26), Vector3.ZERO], [feathers, Vector3(0, 0, 0.26), Vector3(0, 0, PI / 2)],
			[tool.commit(), Vector3(0, 0, 0.75), Vector3.ZERO]]


static func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


static func _free_later(node: Node, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)
