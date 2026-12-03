class_name WeaponMesh
## Creates weapon models. The grip is at the origin and the weapon points
## along +Y. Bows and crossbows are modelled here, because the pack has none.

const STEEL := Color("a9afb8")
const WOOD := Color("4b3524")
const STRING := Color("cfc6b0")
## Pack model, scale and offset that puts the grip at the origin.
const MODELS := {
	"sword": ["Sword_Bronze", 1.0, Vector3.ZERO],
	"dagger": ["Sword_Bronze", 0.48, Vector3.ZERO],
	"axe": ["Axe_Bronze", 1.05, Vector3(0, 0.22, 0)],
	"shield": ["Shield_Wooden", 1.0, Vector3.ZERO],
}

## [original material, tint] -> material
static var _tinted: Dictionary = {}


static func create(kind: String, size := 1.0, tint := Color.WHITE) -> Node3D:
	var root := Node3D.new()
	if MODELS.has(kind):
		var entry: Array = MODELS[kind]
		var model: Node3D = (load("res://assets/props/%s.gltf" % entry[0]) as PackedScene).instantiate()
		model.scale = Vector3.ONE * float(entry[1]) * size
		model.position = entry[2]
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, _material(mesh.mesh.surface_get_material(surface), tint))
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
	return root


## Fully metallic surfaces turn black, because the night sky has nothing to reflect.
static func _material(original: BaseMaterial3D, tint: Color) -> BaseMaterial3D:
	var key := [original, tint]
	if not _tinted.has(key):
		var copy: BaseMaterial3D = original.duplicate()
		copy.metallic = minf(copy.metallic, 0.35)
		copy.albedo_color = tint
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
	_rod(root, tips[0], tips[1], 0.004, STRING)


static func _rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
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
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = (from + to) / 2.0
	instance.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	parent.add_child(instance)
