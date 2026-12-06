class_name WornLook
## Surfaces for the own models of the legendary items, which come with plain
## colours and no textures: shaders/worn.gdshader lays photographed materials
## (ambientCG, CC0) over them, chosen by the name of each material, and keeps
## the colour of the part. Glowing parts (slot lines, halos) keep their own.

const SHADER := preload("res://shaders/worn.gdshader")
## Words in material names -> kind of surface in the shader.
## Anything else is leather.
const KINDS := [
	[0, ["steel", "silver", "gold", "gilding", "bronze", "brass", "iron", "patina", "metal", "edge"]],
	[1, ["wood"]],
	[3, ["bone", "antler", "tooth", "teeth"]],
	[4, ["gem", "ruby", "glass"]],
	[5, ["cloth", "linen", "wool", "hemp", "rope", "ash", "mourning", "robe", "silk"]],
]
const TEXTURES := "res://assets/textures/"
## Kind -> [photo, repeats per metre, detail, relief]; a photo without its own
## roughness map gets none.
const MAPS := {
	0: ["Metal038", 3.0, 1.2, 0.8],
	1: ["Wood035", 2.5, 1.0, 0.9],
	# Leather shows little of its photo: its pale cracks read as marble.
	2: ["Leather033A", 3.5, 0.45, 0.9],
	3: ["Rock030", 5.0, 0.6, 0.6],
	5: ["Fabric045", 2.5, 1.2, 1.0],
}
## Metal would turn black where nothing is reflected; the shader adds a made-up
## sky for it to reflect, but it still keeps a little plain colour.
const MAX_METALLIC := 0.8
## Least brightness of metal (sRGB luminance).
const METAL_LIGHT := 0.55

## Repeats of the photo across the texture coordinates of skinned clothes.
const UV_TILES := 6.0

## [original material, legendary, skinned] -> material
static var _made: Dictionary = {}
## Painted original -> the same with less metal.
static var _painted: Dictionary = {}


## Gives the node (if it is a mesh) and every mesh under it its worn surface.
static func apply(root: Node, legendary := true) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mesh: MeshInstance3D in meshes:
		var skinned := mesh.skin != null
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			# Models painted with their own texture maps already look real; the
			# shader would keep only their plain (white) base colour. Their metal
			# only loses a little shine, or it reflects the night and turns black.
			if original and not original.emission_enabled and not original.albedo_texture:
				mesh.set_surface_override_material(surface, material(original, legendary, skinned))
			elif original and original.albedo_texture and original.metallic > MAX_METALLIC:
				mesh.set_surface_override_material(surface, painted(original))


static func painted(original: BaseMaterial3D) -> BaseMaterial3D:
	if not _painted.has(original):
		var made := original.duplicate() as BaseMaterial3D
		made.metallic = MAX_METALLIC
		_painted[original] = made
	return _painted[original]


static func kind_of(material_name: String) -> int:
	var lower := material_name.to_lower()
	for entry: Array in KINDS:
		for word: String in entry[1]:
			if lower.contains(word):
				return entry[0]
	return 2


static func material(original: BaseMaterial3D, legendary := true, skinned := false) -> ShaderMaterial:
	var key := [original, legendary, skinned]
	if not _made.has(key):
		var kind := kind_of(original.resource_name)
		var made := ShaderMaterial.new()
		made.shader = SHADER
		var color := original.albedo_color
		# Pale bone and polished silver would wash out to white under the lamps.
		if kind == 3 or color.get_luminance() > 0.8:
			color = color.darkened(0.18)
		# Real metal reflects at least about a third of the light; darker, it
		# reads as painted plastic.
		if kind == 0 and color.get_luminance() < METAL_LIGHT:
			var lift := METAL_LIGHT / maxf(color.get_luminance(), 0.05)
			color = Color(minf(color.r * lift, 1.0), minf(color.g * lift, 1.0), minf(color.b * lift, 1.0))
		made.set_shader_parameter("tint", color)
		made.set_shader_parameter("kind", kind)
		if MAPS.has(kind):
			var entry: Array = MAPS[kind]
			made.set_shader_parameter("has_maps", true)
			made.set_shader_parameter("color_map", load(TEXTURES + entry[0] + "_Color.jpg"))
			made.set_shader_parameter("normal_map", load(TEXTURES + entry[0] + "_NormalGL.jpg"))
			if ResourceLoader.exists(TEXTURES + entry[0] + "_Roughness.jpg"):
				made.set_shader_parameter("rough_map", load(TEXTURES + entry[0] + "_Roughness.jpg"))
			made.set_shader_parameter("tiles", entry[1])
			made.set_shader_parameter("detail", entry[2])
			made.set_shader_parameter("relief", entry[3])
			made.set_shader_parameter("use_uv", skinned)
			made.set_shader_parameter("uv_tiles", UV_TILES)
		made.set_shader_parameter("metallic", minf(original.metallic, MAX_METALLIC))
		made.set_shader_parameter("roughness", clampf(original.roughness + 0.08, 0.2, 1.0))
		if legendary:
			# Faint: stronger, it paints the whole item orange like plastic.
			made.set_shader_parameter("glow", Color(WeaponMesh.GLOW, 0.012))
			made.set_shader_parameter("rim", 0.12)
		_made[key] = made
	return _made[key]
