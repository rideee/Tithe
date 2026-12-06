class_name WornLook
## Surfaces for the own models of the legendary items, which come with plain
## colours and no textures: shaders/worn.gdshader draws scratched metal, grained
## wood, leather or cloth and old bone, chosen by the name of each material.
## Glowing parts (slot lines, gems, halos) keep their own material.

const SHADER := preload("res://shaders/worn.gdshader")
## Words in material names -> kind of surface in the shader.
const KINDS := [
	[0, ["steel", "silver", "gold", "gilding", "bronze", "brass", "iron", "patina", "metal"]],
	[1, ["wood"]],
	[3, ["bone", "antler", "tooth", "teeth"]],
	[4, ["gem", "ruby", "glass"]],
]
## Metal would turn black where nothing is reflected, so it stays half metallic.
const MAX_METALLIC := 0.55

## [original material, legendary] -> material
static var _made: Dictionary = {}


## Gives the node (if it is a mesh) and every mesh under it its worn surface.
static func apply(root: Node, legendary := true) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mesh: MeshInstance3D in meshes:
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if original and not original.emission_enabled:
				mesh.set_surface_override_material(surface, material(original, legendary))


static func kind_of(material_name: String) -> int:
	var lower := material_name.to_lower()
	for entry: Array in KINDS:
		for word: String in entry[1]:
			if lower.contains(word):
				return entry[0]
	return 2


static func material(original: BaseMaterial3D, legendary := true) -> ShaderMaterial:
	var key := [original, legendary]
	if not _made.has(key):
		var kind := kind_of(original.resource_name)
		var made := ShaderMaterial.new()
		made.shader = SHADER
		var color := original.albedo_color
		# Pale bone and polished silver would wash out to white under the lamps.
		if kind == 3 or color.get_luminance() > 0.8:
			color = color.darkened(0.18)
		made.set_shader_parameter("tint", color)
		made.set_shader_parameter("kind", kind)
		made.set_shader_parameter("metallic", minf(original.metallic, MAX_METALLIC))
		made.set_shader_parameter("roughness", clampf(original.roughness + 0.08, 0.2, 1.0))
		if legendary:
			made.set_shader_parameter("glow", Color(WeaponMesh.GLOW, 0.04))
			made.set_shader_parameter("rim", 0.25)
		_made[key] = made
	return _made[key]
