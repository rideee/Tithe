extends Node
## Renders the pictures of the intro boards from the game's own models:
##   godot --path . res://tools/make_intro.tscn -- <output folder>
## Five scenes (the valley with the monastery, the tithe taken, carts at night,
## the wanderer on the forest road, the monk at the gate) are built here, lit
## and rendered to <folder>/intro_N.png. tools/paint_intro.py then turns them
## into painted pictures in assets/intro (see ASSETS.md).

const SIZE := Vector2i(1920, 1080)
const NATURE := Scenery.NATURE
const PROPS := Scenery.PROPS

var _view: SubViewport
var _stage: Node3D
var _scenery: Scenery
var _walkers: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "user://intro"
	DirAccess.make_dir_recursive_absolute(folder)
	_view = SubViewport.new()
	_view.size = SIZE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	for scene: Callable in [_valley, _tithe, _night, _wanderer, _gate]:
		_stage = Node3D.new()
		_view.add_child(_stage)
		_scenery = Scenery.new()
		_stage.add_child(_scenery)
		_walkers = []
		scene.call()
		# Let animations, particles and fire settle.
		for frame in 90:
			for walker: Array in _walkers:
				walker[0].stroll(walker[1] * get_process_delta_time(), get_process_delta_time())
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var name := scene.get_method().trim_prefix("_")
		var index := [_valley, _tithe, _night, _wanderer, _gate].find(scene) + 1
		_view.get_texture().get_image().save_png(folder.path_join("intro_%d.png" % index))
		print("INTRO ", index, " ", name)
		_stage.free()
	get_tree().quit()


# --- Building blocks ---------------------------------------------------------

func _environment(sky_top: Color, horizon: Color, ground: Color, ambient: float, fog: Color, fog_density: float) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top
	sky_material.sky_horizon_color = horizon
	sky_material.ground_horizon_color = horizon.darkened(0.3)
	sky_material.ground_bottom_color = ground
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = ambient
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = fog
	environment.fog_density = fog_density
	environment.fog_sky_affect = 0.35
	environment.glow_enabled = true
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.08
	environment.ssao_enabled = true
	var holder := WorldEnvironment.new()
	holder.environment = environment
	_stage.add_child(holder)


func _sun(pitch: float, yaw: float, color: Color, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(pitch, yaw, 0)
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	_stage.add_child(sun)


func _camera(from: Vector3, to: Vector3, fov := 45.0) -> void:
	var camera := Camera3D.new()
	camera.fov = fov
	camera.far = 900.0
	_stage.add_child(camera)
	camera.look_at_from_position(from, to)
	camera.make_current()


func _ground(size: float, tint: Color) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 1.0
	Scenery._use_photo(material, "Ground037", 0.25, tint)
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = material
	_stage.add_child(mesh)


## A low hill: a flattened sphere of earth.
func _hill(center: Vector3, radius: Vector3, tint: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 1.0
	Scenery._use_photo(material, "Ground106", 0.05, tint)
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.material_override = material
	mesh.position = center
	mesh.scale = radius
	_stage.add_child(mesh)


func _model(folder: String, model_name: String, pos: Vector3, turn := 0.0, size := 1.0) -> Node3D:
	var model := Scenery._model(folder, model_name)
	model.position = pos
	model.rotation.y = turn
	model.scale = Vector3.ONE * size
	_stage.add_child(model)
	return model


func _house(pos: Vector3, turn: float, size: Vector2i, walls := "Plaster", chimney := true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = turn
	_stage.add_child(root)
	Village.house_parts(root, {"size": size, "walls": walls, "chimney": chimney})
	return root


## The monastery: a long church of brick, a tower over it and a wall round it.
func _monastery(pos: Vector3, turn: float, size := 1.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = turn
	root.scale = Vector3.ONE * size
	_stage.add_child(root)
	Village.house_parts(root, {"size": Vector2i(6, 8), "walls": "UnevenBrick", "chimney": false})
	var hall := Node3D.new()
	hall.position = Vector3(9, 0, 1)
	root.add_child(hall)
	Village.house_parts(hall, {"size": Vector2i(6, 8), "walls": "UnevenBrick", "chimney": true})
	# A square tower four storeys high.
	for floor_index in 4:
		for side in 4:
			var place := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(-6, floor_index * Village.WALL_TOP, -3))
			place = place * Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.0))
			var model := "Wall_UnevenBrick_Window_Wide_Round" if floor_index == 3 else "Wall_UnevenBrick_Straight"
			Village._part(root, model, place)
	Village._part(root, "Roof_RoundTiles_4x6", Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3(0.5, 1.6, 0.35)), Vector3(-6, 4 * Village.WALL_TOP, -3)))
	for i in 14:
		var place := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-12 + i * 2.0, 0, 8))
		Village._part(root, "Wall_UnevenBrick_Straight", place.scaled_local(Vector3(1, 0.6, 1)))


func _person(look: Dictionary, pos: Vector3, turn: float, walking := Vector3.ZERO) -> CharacterModel:
	var person := CharacterModel.new()
	person.position = pos
	person.rotation.y = turn
	_stage.add_child(person)
	person.build(look)
	if walking != Vector3.ZERO:
		_walkers.append([person, walking])
	return person


func _animal(kind: String, pos: Vector3, turn: float) -> void:
	var animal := AnimalModel.new()
	animal.position = pos
	animal.rotation.y = turn
	_stage.add_child(animal)
	animal.build(Village.ANIMALS[kind])


func _fire(pos: Vector3, size := 1.0, energy := 3.0) -> void:
	var fire := Node3D.new()
	fire.position = pos
	fire.scale = Vector3.ONE * size
	_scenery.add_child(fire)
	_scenery._campfire(fire)
	var light := OmniLight3D.new()
	light.position = pos + Vector3.UP * 1.2 * size
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = energy
	light.omni_range = 10.0 * size
	light.shadow_enabled = true
	_stage.add_child(light)


func _torch(pos: Vector3, energy := 1.6) -> void:
	_model(PROPS, "Torch_Metal", pos)
	var light := OmniLight3D.new()
	light.position = pos + Vector3.UP * 1.0
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = energy
	light.omni_range = 7.0
	_stage.add_child(light)


func _glow(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	_stage.add_child(light)


## A column of dark smoke rising from `pos`.
func _smoke(pos: Vector3, size: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.14, 0.13, 0.12, 0.55))
	gradient.set_color(1, Color(0.14, 0.13, 0.12, 0.0))
	var puff := GradientTexture2D.new()
	puff.gradient = gradient
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = puff
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 3.0 * size
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 12.0
	process.initial_velocity_min = 2.0 * size
	process.initial_velocity_max = 3.0 * size
	process.gravity = Vector3(0.6, 0.4, 0)
	process.scale_min = 0.8
	process.scale_max = 2.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.5))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var smoke := GPUParticles3D.new()
	smoke.amount = 90
	smoke.lifetime = 9.0
	smoke.preprocess = 9.0
	smoke.draw_pass_1 = quad
	smoke.process_material = process
	smoke.position = pos
	smoke.visibility_aabb = AABB(Vector3(-40, 0, -40), Vector3(80, 80, 80))
	_stage.add_child(smoke)


func _trees(center: Vector3, spread: Vector2, count: int, seed_value: int, keep_clear := Rect2()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var spot := center + Vector3(rng.randf_range(-spread.x, spread.x), 0, rng.randf_range(-spread.y, spread.y))
		if keep_clear.has_point(Vector2(spot.x, spot.z)):
			continue
		_scenery._tree(spot, rng.randf(), rng.randi(), rng.randf(), rng.randf() * TAU)


func _grass(center: Vector3, spread: Vector2, count: int, seed_value: int, keep_clear := Rect2()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var spot := center + Vector3(rng.randf_range(-spread.x, spread.x), 0, rng.randf_range(-spread.y, spread.y))
		if keep_clear.has_point(Vector2(spot.x, spot.z)):
			continue
		var plant: String = ["Grass_Common_Tall", "Grass_Wispy_Tall", "Grass_Common_Short", "Bush_Common", "Fern_1"][rng.randi() % 5]
		_model(NATURE, plant, spot, rng.randf() * TAU, rng.randf_range(0.7, 1.3))


static func _soldier() -> Dictionary:
	# Men of the order: crossbowmen's armour in the order's dark red.
	var look: Dictionary = Data.ENEMIES.crossbowman.look.duplicate(true)
	look.tint = Color(0.45, 0.16, 0.14)
	look.weapon = "sword"
	look.idle = "Sword_Idle"
	return look


static func _peasant(female: bool, tint: Color) -> Dictionary:
	if female:
		return {"female": true, "weapon": "none", "hair": Color("3b2a1e"), "tint": tint,
			"parts": ["Female_Peasant_Body", "Female_Peasant_Legs", "Female_Peasant_Arms", "Female_Peasant_Feet", "Hair_Long"]}
	return {"female": false, "weapon": "none", "hair": Color("3a2a1e"), "tint": tint,
		"parts": [["Male_Peasant_Body", tint], "Male_Peasant_Legs", "Male_Peasant_Arms", "Male_Peasant_Feet", "Hair_SimpleParted", "Hair_Beard"]}


# --- The five scenes ---------------------------------------------------------

## 1. The valley at dusk: the village below, the monastery on its hill.
func _valley() -> void:
	_environment(Color(0.16, 0.18, 0.26), Color(0.78, 0.46, 0.28), Color(0.08, 0.07, 0.06), 0.45, Color(0.5, 0.38, 0.32), 0.006)
	_sun(-6, 200, Color(1.0, 0.62, 0.38), 1.6)
	_ground(1600, Color(0.34, 0.33, 0.24))
	_hill(Vector3(22, -26, -140), Vector3(90, 50, 55), Color(0.3, 0.3, 0.22))
	_monastery(Vector3(22, 23.5, -140), 0.3, 2.2)
	_glow(Vector3(22, 30, -128), Color(1.0, 0.6, 0.3), 6.0, 24.0)
	_house(Vector3(-14, 0, -22), 0.2, Vector2i(4, 6))
	_house(Vector3(4, 0, -34), -0.15, Vector2i(6, 6), "UnevenBrick")
	_house(Vector3(-30, 0, -40), 0.5, Vector2i(4, 6))
	for i in 12:
		_model(Village.VILLAGE, "Prop_WoodenFence_Single", Vector3(-24 + i * 2.0, 0, -12), 0.0)
	_trees(Vector3(-60, 0, -40), Vector2(30, 40), 40, 3)
	_trees(Vector3(70, 0, -60), Vector2(30, 40), 34, 4)
	_trees(Vector3(-10, 0, -110), Vector2(80, 20), 60, 5)
	_grass(Vector3(0, 0, -6), Vector2(30, 6), 140, 6)
	_fire(Vector3(-6, 0, -18), 0.8, 2.5)
	_camera(Vector3(-4, 4.5, 6), Vector3(12, 16, -120), 46.0)


## 2. The tithe taken: grain and cattle onto the order's cart.
func _tithe() -> void:
	_environment(Color(0.4, 0.42, 0.46), Color(0.62, 0.6, 0.56), Color(0.12, 0.12, 0.1), 0.85, Color(0.55, 0.54, 0.5), 0.01)
	_sun(-30, 120, Color(0.95, 0.9, 0.82), 1.3)
	_ground(1600, Color(0.36, 0.33, 0.25))
	_house(Vector3(-9, 0, -9), 0.4, Vector2i(4, 6))
	_model(Village.VILLAGE, "Prop_Wagon", Vector3(1.2, 0, -3.5), 1.4)
	for i in 3:
		_model(PROPS, "Bag", Vector3(0.9 + i * 0.4, 0.85, -3.5 + (i % 2) * 0.25), i * 0.7)
	for i in 3:
		_model(PROPS, "Bag", Vector3(2.2 + i * 0.45, 0, -2.4 - (i % 2) * 0.4), i * 1.3)
	_model(PROPS, "Bag", Vector3(-0.6, 0, -2.0), 0.4)
	_model(PROPS, "Barrel", Vector3(3.6, 0, -2.2))
	_model(PROPS, "FarmCrate_Carrot", Vector3(-1.2, 0, -2.6), 0.3)
	_animal("cow", Vector3(-2.8, 0, -4.2), 1.3)
	# Soldiers of the order: one leads the cow, one carries a sack.
	_person(_soldier(), Vector3(-1.6, 0, -3.4), -1.7)
	_person(_soldier(), Vector3(0.0, 0, -1.6), -2.4)
	_person(_soldier(), Vector3(3.0, 0, -1.2), 2.6)
	# The family watches from the side.
	_person(_peasant(false, Color(0.4, 0.36, 0.3)), Vector3(-3.4, 0, 0.6), -1.0)
	_person(_peasant(true, Color(0.46, 0.38, 0.32)), Vector3(-4.0, 0, -0.3), -1.2)
	_trees(Vector3(0, 0, -30), Vector2(40, 8), 30, 7)
	_grass(Vector3(0, 0, -2), Vector2(14, 8), 70, 8, Rect2(-7, -7, 14, 12))
	_camera(Vector3(-1.0, 1.9, 4.6), Vector3(-0.6, 0.9, -2.6), 54.0)


## 3. Night: carts full of people go up the road to the monastery.
func _night() -> void:
	_environment(Color(0.06, 0.08, 0.16), Color(0.2, 0.24, 0.36), Color(0.03, 0.03, 0.05), 0.9, Color(0.14, 0.17, 0.26), 0.012)
	_sun(-35, 150, Color(0.6, 0.7, 1.0), 1.1)
	_ground(1600, Color(0.3, 0.3, 0.28))
	_hill(Vector3(14, -30, -90), Vector3(80, 50, 50), Color(0.25, 0.25, 0.22))
	_monastery(Vector3(14, 18, -90), -0.2, 1.6)
	for i in 6:
		_glow(Vector3(8 + i * 3.0, 24 + (i % 2) * 3.0, -82), Color(1.0, 0.55, 0.25), 3.0, 10.0)
	for cart in 2:
		var base := Vector3(0.2 + cart * 2.6, 0, -3.5 - cart * 7.0)
		_model(Village.VILLAGE, "Prop_Wagon", base, 0.25)
		for i in 3:
			var prisoner := _person(_peasant(i == 1, Color(0.34, 0.32, 0.3)), base + Vector3(-0.4 + i * 0.45, 0.75, 0.4 - i * 0.45), PI * 0.85)
			prisoner.rotate_object_local(Vector3.RIGHT, 0.3)
		_person(_soldier(), base + Vector3(-1.5, 0, 0.6), 0.2, Vector3(-0.25, 0, -1.2))
		_torch(base + Vector3(-1.8, 0, 1.0), 4.0)
		_torch(base + Vector3(1.6, 0, -1.4), 2.5)
	_trees(Vector3(-18, 0, -20), Vector2(10, 30), 26, 9)
	_trees(Vector3(22, 0, -24), Vector2(10, 30), 26, 10)
	_camera(Vector3(-3.0, 1.7, 3.6), Vector3(1.6, 2.6, -14), 52.0)


## 4. The wanderer on the forest road, smoke over a burned farm ahead.
func _wanderer() -> void:
	_environment(Color(0.28, 0.3, 0.32), Color(0.62, 0.5, 0.4), Color(0.08, 0.08, 0.07), 0.55, Color(0.46, 0.42, 0.38), 0.018)
	_sun(-14, 210, Color(1.0, 0.72, 0.5), 1.1)
	_ground(1600, Color(0.3, 0.3, 0.22))
	var gear := Items.starting_equipment("warrior")
	gear.head = Items.create("hood", 1)
	var look := Items.look("warrior", gear)
	# A person model looks along -Z: walking away from the camera.
	_person(look, Vector3(0, 0, 0), 0.0, Vector3(0, 0, -1.2))
	_trees(Vector3(-14, 0, -20), Vector2(9, 30), 40, 11)
	_trees(Vector3(14, 0, -20), Vector2(9, 30), 40, 12)
	_grass(Vector3(0, 0, -15), Vector2(14, 25), 200, 13, Rect2(-2.2, -60, 4.4, 70))
	var farm := _house(Vector3(9, 0, -48), 0.6, Vector2i(4, 6), "Plaster", false)
	farm.rotate_object_local(Vector3.FORWARD, 0.06)
	_fire(Vector3(8, 0.5, -47), 2.2, 6.0)
	_smoke(Vector3(9, 2, -48), 2.0)
	_camera(Vector3(-0.6, 1.9, 4.4), Vector3(2, 2.6, -40), 48.0)


## 5. The village gate: the monk tends the wounded.
func _gate() -> void:
	_environment(Color(0.14, 0.15, 0.2), Color(0.5, 0.36, 0.28), Color(0.05, 0.05, 0.05), 0.5, Color(0.4, 0.32, 0.28), 0.012)
	_sun(-8, 300, Color(1.0, 0.6, 0.38), 1.0)
	_ground(1600, Color(0.32, 0.3, 0.22))
	for i in 5:
		_model(Village.VILLAGE, "Prop_WoodenFence_Single", Vector3(-13 + i * 2.0, 0, 0), 0.0)
		_model(Village.VILLAGE, "Prop_WoodenFence_Single", Vector3(5 + i * 2.0, 0, 0), 0.0)
	for side: float in [-4.0, 4.0]:
		_model(Village.VILLAGE, "Corner_Exterior_Wood", Vector3(side, 0, 0))
		_model(PROPS, "Banner_1", Vector3(side + 0.12 * signf(side), 2.9, -0.2), 0.0 if side > 0.0 else PI)
	_torch(Vector3(-3.4, 0, 0.6), 2.2)
	_torch(Vector3(3.4, 0, 0.6), 2.2)
	# The monk kneels at a wounded man; another waits on a crate.
	var wounded := _person(_peasant(false, Color(0.4, 0.34, 0.3)).merged({"idle": "Sitting_Idle_Loop"}), Vector3(0.6, 0.45, 2.2), 0.98)
	_model(PROPS, "Crate_Wooden", Vector3(0.6, 0, 2.2), 0.4)
	wounded.rotate_object_local(Vector3.RIGHT, 0.15)
	var monk := _person(Data.MONK_LOOK, Vector3(-0.5, 0, 1.5), -2.15)
	monk.rotate_object_local(Vector3.RIGHT, -0.12)
	_person(_peasant(true, Color(0.42, 0.36, 0.34)).merged({"idle": "Sitting_Idle_Loop"}), Vector3(2.8, 0.45, 0.9), 1.9)
	_model(PROPS, "Crate_Wooden", Vector3(2.8, 0, 0.9), 1.1)
	_model(PROPS, "Bucket_Wooden_1", Vector3(0.1, 0, 1.1))
	_trees(Vector3(0, 0, -25), Vector2(30, 12), 50, 14)
	_grass(Vector3(0, 0, -6), Vector2(16, 5), 80, 15)
	_glow(Vector3(0.6, 1.8, 3.2), Color(1.0, 0.62, 0.35), 2.5, 6.0)
	_camera(Vector3(-3.2, 1.5, 4.4), Vector3(0.4, 0.95, 1.4), 46.0)
