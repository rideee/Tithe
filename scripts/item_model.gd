class_name ItemModel
## 3D models of items, used on the ground and for the icons.


const SUPPLY_LAYER := 2
## Half sizes of the iron helmet; hair is fitted inside them.
const CAP_RADII := Vector3(0.116, 0.132, 0.14)


static func create(base_name: String, unique := "") -> Node3D:
	var base: Dictionary = Items.BASES[base_name]
	if base.has("model"):
		return WeaponMesh.create(base.model[0], base.model[1], base.model[2], not unique.is_empty(), unique)
	if Items.UNIQUE_PARTS.has(unique):
		# Own wearable variant with its own materials; the male part is the icon model.
		return (load(CharacterModel.FOLDER + Items.UNIQUE_PARTS[unique] + "_Male.gltf") as PackedScene).instantiate()
	if unique == "broken_vow":
		return (load("res://assets/props/BrokenVow.glb") as PackedScene).instantiate()
	if base.get("style", "") == "cap":
		return cap(base.tint)
	if base.has("style"):
		return _clothing(base)
	var root := Node3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = base.tint
	metal.metallic = 0.4
	metal.roughness = 0.35
	var is_ring: bool = base.slot == "ring"
	_ring(root, metal, Vector3.ZERO, 0.1 if is_ring else 0.14, 0.022 if is_ring else 0.008)
	var stone := SphereMesh.new()
	stone.radius = 0.035 if is_ring else 0.05
	stone.height = stone.radius * 2.0
	stone.radial_segments = 6
	stone.rings = 3
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color("7a1f24") if is_ring else base.tint
	gem.roughness = 0.2
	var pendant := MeshInstance3D.new()
	pendant.mesh = stone
	pendant.material_override = gem
	pendant.position.y = 0.11 if is_ring else -0.17
	root.add_child(pendant)
	return root


## Small prop lying on the ground. Weapons are shown as they are, the rest as a sack.
static func on_ground(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var base: Dictionary = Items.BASES[item.base]
	var model: Node3D
	if base.has("model"):
		model = create(item.base, item.get("unique", ""))
		model.rotation = Vector3(PI / 2, randf() * TAU, 0)
		model.position.y = 0.04
	else:
		model = Scenery._model(Scenery.PROPS, "Bag")
		model.scale = Vector3.ONE * 0.45
		model.rotation.y = randf() * TAU
	root.add_child(model)
	if item.rarity > Items.Rarity.NORMAL:
		var light := OmniLight3D.new()
		light.position.y = 0.5
		light.light_color = Items.color(item)
		light.light_energy = 0.8 + item.rarity * 0.5
		light.omni_range = 1.8
		root.add_child(light)
	if item.rarity == Items.Rarity.UNIQUE:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.9, 4.5)
		var glow := ShaderMaterial.new()
		glow.shader = load("res://shaders/beam.gdshader")
		var beam := MeshInstance3D.new()
		beam.mesh = quad
		beam.material_override = glow
		beam.position.y = 2.2
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beam)
	return root


## Potion or scroll on the ground.
static func supply(kind: String) -> Node3D:
	var root := Node3D.new()
	var model := supply_model(kind)
	model.scale = Vector3.ONE * (1.7 if kind == "scrolls" else 1.5)
	model.rotation.y = randf() * TAU
	root.add_child(model)
	var light := OmniLight3D.new()
	light.position.y = 0.4
	light.light_specular = 0.0
	# The glow lies on the ground; so close it would bleach the model itself.
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = SUPPLY_LAYER
	light.light_cull_mask &= ~SUPPLY_LAYER
	light.light_color = supply_color(kind).lightened(0.2)
	light.light_energy = 1.2
	light.omni_range = 1.3
	root.add_child(light)
	return root


## Potions have the colour of the globe they fill.
static func supply_color(kind: String) -> Color:
	match kind:
		"potions": return Color("c8201a")
		"tonics": return ActionBar.resource_color_of(Settings.hero)
	return Color("d8c890")


static func supply_model(kind: String) -> Node3D:
	if kind == "scrolls":
		return (load(Scenery.PROPS + "Scroll_1.gltf") as PackedScene).instantiate()
	return _flask(supply_color(kind))


## Round flask with a cork, matching the icon on the action bar.
static func _flask(color: Color) -> Node3D:
	var root := Node3D.new()
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = color.darkened(0.3)
	liquid.roughness = 0.9
	liquid.metallic_specular = 0.1
	liquid.emission_enabled = true
	liquid.emission = color
	liquid.emission_energy_multiplier = 0.16
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/glass.gdshader")
	var cork := StandardMaterial3D.new()
	cork.albedo_color = Color("7a5232")
	cork.roughness = 0.95
	# Liquid: the lower part of the belly. Glass: belly, neck and lip.
	_lathe(root, liquid, [[0.0, 0.006], [0.045, 0.012], [0.075, 0.035], [0.088, 0.07], [0.083, 0.1], [0.072, 0.12], [0.0, 0.12]])
	_lathe(root, glass, [[0.0, 0.0], [0.05, 0.004], [0.083, 0.03], [0.097, 0.07], [0.09, 0.108], [0.066, 0.14],
			[0.036, 0.162], [0.028, 0.18], [0.028, 0.225], [0.04, 0.23], [0.04, 0.242], [0.026, 0.246]])
	_lathe(root, cork, [[0.0, 0.2], [0.023, 0.2], [0.027, 0.27], [0.022, 0.277], [0.0, 0.278]])
	return root


## Turns an outline of [radius, height] points around the vertical axis.
static func _lathe(root: Node3D, material: Material, outline: Array) -> void:
	const SIDES := 24
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i in outline.size() - 1:
		for side in SIDES:
			var corners: Array[Vector3] = []
			for step: Array in [[i, side], [i + 1, side], [i + 1, side + 1], [i, side + 1]]:
				corners.append(Vector3(outline[step[0]][0], outline[step[0]][1], 0).rotated(Vector3.UP, (step[1] % SIDES) * TAU / SIDES))
			for corner: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(corners[corner])
	tool.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = material
	root.add_child(instance)


## A simple iron helmet with the centre of the head at the origin.
static func cap(tint: Color) -> Node3D:
	var root := Node3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = tint
	metal.metallic = 0.4
	metal.roughness = 0.5
	var dome := SphereMesh.new()
	dome.radius = CAP_RADII.x
	dome.height = CAP_RADII.y
	dome.is_hemisphere = true
	dome.radial_segments = 32
	dome.rings = 12
	var shell := MeshInstance3D.new()
	shell.mesh = dome
	shell.material_override = metal
	shell.scale.z = CAP_RADII.z / CAP_RADII.x
	root.add_child(shell)
	var band := _ring(root, metal, Vector3.ZERO, CAP_RADII.x, 0.008)
	band.scale = Vector3(1.0, 1.4, CAP_RADII.z / CAP_RADII.x)
	band.rotation = Vector3.ZERO
	var nose := BoxMesh.new()
	nose.size = Vector3(0.022, 0.085, 0.012)
	var guard := MeshInstance3D.new()
	guard.mesh = nose
	guard.material_override = metal
	guard.position = Vector3(0, -0.035, CAP_RADII.z + 0.004)
	root.add_child(guard)
	return root


static func _clothing(base: Dictionary) -> Node3D:
	var part: String = Items.PARTS[base.slot][base.style][0]
	var scene: Node3D = (load(CharacterModel.FOLDER + part + ".gltf") as PackedScene).instantiate()
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		CharacterModel.dress(mesh, base.tint)
	return scene


static func _ring(root: Node3D, material: Material, pos: Vector3, radius: float, thickness: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thickness
	torus.outer_radius = radius + thickness
	torus.rings = 24
	torus.ring_segments = 8
	var instance := MeshInstance3D.new()
	instance.mesh = torus
	instance.material_override = material
	instance.position = pos
	instance.rotation.x = PI / 2
	root.add_child(instance)
	return instance
