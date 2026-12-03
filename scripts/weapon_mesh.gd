class_name WeaponMesh
## Placeholder weapons made of simple shapes. The grip is at the origin and the
## weapon points along +Y.

const STEEL := Color("a9afb8")
const WOOD := Color("4b3524")


static func create(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"sword":
			_cone(root, 0.005, 0.04, 0.95, Vector3(0, 0.58, 0), STEEL, 0.3)
			_cone(root, 0.13, 0.13, 0.035, Vector3(0, 0.1, 0), WOOD, 0.3)
			_cone(root, 0.02, 0.02, 0.24, Vector3(0, -0.02, 0), WOOD)
		"club":
			_cone(root, 0.075, 0.025, 0.8, Vector3(0, 0.3, 0), WOOD)
		"dagger":
			_cone(root, 0.003, 0.028, 0.34, Vector3(0, 0.22, 0), STEEL, 0.35)
			_cone(root, 0.05, 0.05, 0.02, Vector3(0, 0.06, 0), WOOD, 0.4)
			_cone(root, 0.016, 0.016, 0.14, Vector3.ZERO, WOOD)
		"bow":
			for side: float in [-1.0, 1.0]:
				var limb := _cone(root, 0.01, 0.022, 0.6, Vector3(0, side * 0.28, -0.05), WOOD)
				limb.rotation.x = -0.35 if side > 0.0 else PI + 0.35
		"crossbow":
			_cone(root, 0.028, 0.035, 0.6, Vector3(0, 0.12, 0), WOOD)
			_cone(root, 0.018, 0.018, 0.65, Vector3(0, 0.38, 0), STEEL).rotation.z = PI / 2
	return root


static func _cone(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3,
		color: Color, flatten := 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.45 if color == STEEL else 0.85
	material.metallic = 0.5 if color == STEEL else 0.0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale.z = flatten
	parent.add_child(instance)
	return instance
