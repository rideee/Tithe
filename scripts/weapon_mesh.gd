class_name WeaponMesh
## Creates weapon models. The grip is at the origin and the weapon points
## along +Y. Bows and crossbows are modelled here, because the pack has none.

const STEEL := Color("a9afb8")
const WOOD := Color("4b3524")
const STRING := Color("cfc6b0")
const GLOW := Color(1.0, 0.45, 0.12)
## Pack model, scale and offset (before scaling) that puts the grip at the origin.
const MODELS := {
	"sword": ["Sword_Bronze", 1.0, Vector3.ZERO],
	"dagger": ["Sword_Bronze", 0.48, Vector3.ZERO],
	"axe": ["Axe_Bronze", 1.05, Vector3(-0.015, 0.27, 0)],
	"shield": ["Shield_Wooden", 1.0, Vector3.ZERO],
}
## Own legendary models (tools/make_tithe_taker.py, tools/make_legendaries.py):
## unique -> [file in assets/props, the base size they were modelled for].
## They keep their own colours and glow; only the faint legendary rim is added.
const UNIQUE_MODELS := {
	"tithe_taker": ["TitheTaker", 1.05],
	"widowmaker": ["Widowmaker", 1.25],
	"dead_bell": ["DeadBell", 1.3],
	"last_confession": ["LastConfession", 1.15],
	"plague_sisters": ["PlagueSisters", 1.0],
	"poachers_pride": ["PoachersPride", 1.2],
	"martyrs_shield": ["MartyrsShield", 1.0],
}

## [original material, tint] -> material
static var _tinted: Dictionary = {}


## Legendary weapons keep their colour, glow faintly and shed sparks.
## Uniques with an entry in UNIQUE_MODELS use their own model instead of the pack one.
static func create(kind: String, size := 1.0, tint := Color.WHITE, legendary := false, unique := "") -> Node3D:
	var root := Node3D.new()
	if UNIQUE_MODELS.has(unique):
		var entry: Array = UNIQUE_MODELS[unique]
		var model: Node3D = (load("res://assets/props/%s.glb" % entry[0]) as PackedScene).instantiate()
		model.scale = Vector3.ONE * size / float(entry[1])
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var original: BaseMaterial3D = mesh.mesh.surface_get_material(surface)
				if original.emission_enabled:
					continue  # The model's own glow (slot line, gems, halo) stays.
				# Keep the model's own albedo; WHITE would erase steel, wood, leather and brass.
				mesh.set_surface_override_material(surface, _material(original, original.albedo_color, true))
		root.add_child(model)
		_add_embers(root, kind, size)
		return root
	if MODELS.has(kind):
		var entry: Array = MODELS[kind]
		var model: Node3D = (load("res://assets/props/%s.gltf" % entry[0]) as PackedScene).instantiate()
		model.scale = Vector3.ONE * float(entry[1]) * size
		model.position = entry[2] * float(entry[1]) * size
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, _material(mesh.mesh.surface_get_material(surface), tint, legendary))
		root.add_child(model)
	elif kind == "bow":
		_bow(root, 0.62 * size, 0.16 * size)
		_rod(root, Vector3(0, -0.08, 0), Vector3(0, 0.08, 0), 0.024, Color("2a1c12"))
	elif kind == "crossbow":
		_rod(root, Vector3(0, -0.2, 0), Vector3(0, 0.42, 0), 0.028, WOOD)
		_rod(root, Vector3(0, -0.2, 0), Vector3(0, -0.32, -0.05), 0.04, WOOD)
		var limbs := Node3D.new()
		limbs.position.y = 0.38
		# Turn the bow sideways: its limbs spread along X and bend back.
		limbs.basis = Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
		limbs.rotation = Vector3(0, 0, -PI / 2)
		root.add_child(limbs)
		_bow(limbs, 0.36, 0.12, true)
		_rod(root, Vector3(0, 0.02, -0.04), Vector3(0, 0.4, -0.04), 0.008, STEEL)
	if legendary:
		_add_embers(root, kind, size)
		if kind in ["bow", "crossbow"]:
			for rod: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				var glowing := (rod.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				glowing.emission_enabled = true
				glowing.emission = GLOW
				glowing.emission_energy_multiplier = 0.15
				rod.material_override = glowing
	return root


## Slow sparks rising from the blade.
static func _add_embers(root: Node3D, kind: String, size: float) -> void:
	var particles := CPUParticles3D.new()
	var length: float = {"sword": 0.8, "axe": 0.7, "dagger": 0.35, "shield": 0.5, "bow": 1.0, "crossbow": 0.5}.get(kind, 0.6) * size
	particles.position = Vector3(0, length * 0.55, 0)
	particles.amount = 10
	particles.lifetime = 0.9
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.03, length * 0.45, 0.03)
	particles.direction = Vector3.UP
	particles.spread = 25.0
	particles.gravity = Vector3(0, 0.6, 0)
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.25
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 0.8, 0.45, 1), Color(1, 0.45, 0.1, 0)])
	particles.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.008
	mesh.height = 0.016
	mesh.radial_segments = 4
	mesh.rings = 2
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	particles.mesh = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(particles)


## Fully metallic surfaces turn black, because the night sky has nothing to reflect.
static func _material(original: BaseMaterial3D, tint: Color, legendary := false) -> BaseMaterial3D:
	var key := [original, tint, legendary]
	if not _tinted.has(key):
		var copy: BaseMaterial3D = original.duplicate()
		copy.metallic = minf(copy.metallic, 0.35)
		copy.albedo_color = tint
		if legendary:
			copy.emission_enabled = true
			copy.emission = GLOW
			copy.emission_energy_multiplier = 0.04
			copy.rim_enabled = true
			copy.rim = 0.6
		_tinted[key] = copy
	return _tinted[key]


## A curved bow along Y, bending towards the archer.
static func _bow(root: Node3D, half_length: float, bend: float, sideways := false) -> void:
	# On a crossbow the limbs bend within the flat plane of the stock.
	var back := Vector3(-1, 0, 0) if sideways else Vector3(0, -1, 0).cross(Vector3.RIGHT)
	var tips: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in range(1, 6):
			var part := i / 5.0
			var point := Vector3(0, side * half_length * part, 0) + back * bend * part * part
			_rod(root, last, point, lerpf(0.022, 0.01, part), WOOD)
			last = point
		tips.append(last)
	_rod(root, tips[0], tips[1], 0.0016, STRING, 0.45)


static func _rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color, alpha := 1.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to) + radius
	mesh.radial_segments = 7
	mesh.rings = 0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.45 if color == STEEL else 0.85
	material.metallic = 0.5 if color == STEEL else 0.0
	if alpha < 1.0:
		# The string crosses the hand; thin and see-through it does not disturb.
		material.albedo_color.a = alpha
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = (from + to) / 2.0
	instance.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	if alpha < 1.0:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
