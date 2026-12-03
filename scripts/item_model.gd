class_name ItemModel
## 3D models of items, used on the ground and for the icons.


static func create(base_name: String) -> Node3D:
	var base: Dictionary = Items.BASES[base_name]
	if base.has("model"):
		return WeaponMesh.create(base.model[0], base.model[1], base.model[2])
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
		model = create(item.base)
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
	return root


## Potion or scroll on the ground.
static func supply(kind: String) -> Node3D:
	var root := Node3D.new()
	var model := supply_model(kind)
	model.scale = Vector3.ONE * 1.7
	model.rotation.y = randf() * TAU
	root.add_child(model)
	var light := OmniLight3D.new()
	light.position.y = 0.4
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
	var model: Node3D = (load(Scenery.PROPS + ("Scroll_1" if kind == "scrolls" else "Potion_1") + ".gltf") as PackedScene).instantiate()
	if kind != "scrolls":
		# The pack's bottle is white.
		var glass := StandardMaterial3D.new()
		glass.albedo_color = supply_color(kind).darkened(0.2)
		glass.roughness = 0.2
		glass.emission_enabled = true
		glass.emission = supply_color(kind).darkened(0.6)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = glass
	return model


## A simple iron helmet with the centre of the head at the origin.
static func cap(tint: Color) -> Node3D:
	var root := Node3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = tint
	metal.metallic = 0.4
	metal.roughness = 0.5
	var dome := SphereMesh.new()
	dome.radius = 0.112
	dome.height = 0.12
	dome.is_hemisphere = true
	dome.radial_segments = 20
	dome.rings = 8
	var shell := MeshInstance3D.new()
	shell.mesh = dome
	shell.material_override = metal
	shell.scale = Vector3(0.95, 1.0, 1.14)
	root.add_child(shell)
	var band := _ring(root, metal, Vector3.ZERO, 0.112, 0.008)
	band.scale = Vector3(0.95, 1.4, 1.14)
	band.rotation = Vector3.ZERO
	var nose := BoxMesh.new()
	nose.size = Vector3(0.022, 0.085, 0.012)
	var guard := MeshInstance3D.new()
	guard.mesh = nose
	guard.material_override = metal
	guard.position = Vector3(0, -0.035, 0.132)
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
