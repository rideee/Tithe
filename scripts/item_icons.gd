class_name ItemIcons
extends Node
## Renders every item model once into a small picture for the inventory.

const PIXELS_PER_CELL := 64

## base -> Texture2D, kept for the whole run of the game.
static var _icons: Dictionary = {}


## Picture of an item base, or null while it is not ready yet.
static func get_icon(base: String) -> Texture2D:
	return _icons.get(base)


## Icon of a specific item: legendaries have their own models and icons.
static func icon_for(item: Dictionary) -> Texture2D:
	var unique: String = item.get("unique", "")
	if not unique.is_empty() and _icons.has(unique):
		return _icons[unique]
	return get_icon(item.get("base", ""))


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for base: String in Items.BASES.keys() + ["@scroll"]:
		if not _icons.has(base):
			await _render(base)
			if not is_inside_tree():
				return
	# Every legendary gets its own icon, rendered from its own model.
	for unique: String in Items.UNIQUES:
		if not _icons.has(unique):
			await _render(unique)
			if not is_inside_tree():
				return


func _render(base: String) -> void:
	var is_supply := base.begins_with("@")
	# A key matching UNIQUES renders that legendary's own model under its name.
	var unique := base if Items.UNIQUES.has(base) else ""
	var base_name: String = Items.UNIQUES[unique].base if not unique.is_empty() else base
	var data: Dictionary = {"size": [1, 1], "slot": ""} if is_supply else Items.BASES[base_name]
	var size: Array = data.size
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size[0], size[1]) * PIXELS_PER_CELL
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var model := ItemModel.supply_model(base.substr(1) + "s") if is_supply else ItemModel.create(base_name, unique)
	viewport.add_child(model)
	var bounds := Scenery._bounds(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Clothes are viewed from the front, weapons from their flat side.
	var direction := Vector3(0.25, 0.15, 1.0).normalized()
	if data.get("model", [""])[0] == "bow":
		direction = Vector3(1.0, 0.1, 0.1).normalized()
	var half := Vector2(maxf(bounds.size.x, bounds.size.z * 0.6), bounds.size.y) * 1.12
	if data.get("model", [""])[0] == "bow":
		half.x = bounds.size.z * 1.2
	camera.size = maxf(half.y, half.x * size[1] / size[0])
	viewport.add_child(camera)
	camera.look_at_from_position(bounds.get_center() + direction * 5.0, bounds.get_center())
	if data.slot == "hands":
		# Sleeves are modelled with spread arms: show one hand, pointing up.
		var hand := Vector3(0.62, bounds.get_center().y, bounds.get_center().z)
		camera.size = 0.5
		camera.look_at_from_position(hand + Vector3(0, 2, 3), hand, Vector3.RIGHT)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 1.3
	viewport.add_child(sun)
	var holder := WorldEnvironment.new()
	holder.environment = Environment.new()
	holder.environment.background_mode = Environment.BG_CLEAR_COLOR
	holder.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	holder.environment.ambient_light_color = Color("b8c0d0")
	holder.environment.ambient_light_energy = 0.55
	viewport.add_child(holder)
	await RenderingServer.frame_post_draw
	if is_instance_valid(viewport):
		_icons[base] = ImageTexture.create_from_image(viewport.get_texture().get_image())
		viewport.queue_free()
