class_name AnimalModel
extends Node3D
## Look of an animal from assets/animals: wolves and bears that fight, cattle and
## horses that graze in the village. Offers the same calls as CharacterModel, so
## an Enemy can use either. Quaternius animals carry Idle, Walk, Gallop, Attack
## and Death clips; the bear has a single run clip, slowed down when it stands.

const FOLDER := "res://assets/animals/"
## Speed (m/s) at which the walk and the gallop look right.
const WALK_SPEED := 1.6
const GALLOP_SPEED := 5.5
## Rearing bear: how far it leans back and lifts, and how far it bends into the blow.
const REAR_ANGLE := -0.75
const REAR_LIFT := 0.35
const STRIKE_ANGLE := 0.18
const FUR := preload("res://shaders/fur.gdshader")
## Parts of the models by the names of their materials: no fur, some shine.
const BARE := ["Eye", "Nose", "Horns", "Hooves"]

## File name -> its meshes with smooth normals, made once.
static var _smooth_cache: Dictionary = {}

var step_volume := -10.0
## Model name -> its clips, chosen by what each file offers.
var _player: AnimationPlayer
var _clips: Dictionary = {}
var _meshes: Array[MeshInstance3D] = []
var _flash_material := StandardMaterial3D.new()
var _fallen := false
var _busy := 0.0
var _single := false
var _rig: Node3D


## look: { animal, scale, tint, vertex_colors (colours stored in the mesh),
## density (hairs per metre), patches (share of the body), patch_color }
func build(look: Dictionary) -> void:
	_rig = (load(FOLDER + look.animal + ".glb") as PackedScene).instantiate()
	# The files face +Z, the game uses -Z as forward.
	_rig.rotation.y = PI + float(look.get("turn", 0.0))
	_rig.scale = Vector3.ONE * float(look.get("scale", 1.0))
	add_child(_rig)
	_meshes.assign(_rig.find_children("*", "MeshInstance3D", true, false))
	var tint: Color = look.get("tint", Color(0.62, 0.62, 0.62))
	for mesh in _meshes:
		mesh.mesh = _smooth(look.animal + "/" + mesh.name, mesh.mesh)
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if original == null:
				continue
			var bare := BARE.any(func(part: String) -> bool: return original.resource_name.begins_with(part))
			var fur := ShaderMaterial.new()
			fur.shader = FUR
			fur.set_shader_parameter("tint", original.albedo_color * tint)
			fur.set_shader_parameter("use_vertex_color", look.get("vertex_colors", false))
			fur.set_shader_parameter("fur", 0.15 if bare else 1.0)
			fur.set_shader_parameter("density", look.get("density", 90.0))
			fur.set_shader_parameter("patches", 0.0 if bare else look.get("patches", 0.0))
			fur.set_shader_parameter("patch_color", look.get("patch_color", Color(0.9, 0.88, 0.82)))
			fur.set_shader_parameter("roughness", 0.35 if original.resource_name.begins_with("Eye") else (0.6 if bare else 1.0))
			fur.set_shader_parameter("specular", 0.5 if bare else 0.15)
			mesh.set_surface_override_material(surface, fur)
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var found := _rig.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return
	_player = found[0]
	var names := _player.get_animation_list()
	_single = names.size() == 1
	for wanted: String in ["Idle", "Walk", "Gallop", "Attack", "Death", "Eating"]:
		for clip: String in names:
			var short := clip.get_slice("|", clip.get_slice_count("|") - 1)
			if short == wanted or (wanted == "Attack" and short.begins_with("Attack")) or (wanted == "Idle" and short == "Idle_2"):
				if not _clips.has(wanted):
					_clips[wanted] = clip
	if _single:
		for wanted: String in ["Idle", "Walk", "Gallop", "Attack"]:
			_clips[wanted] = names[0]
	for wanted: String in ["Idle", "Walk", "Gallop", "Eating"]:
		if _clips.has(wanted):
			_player.get_animation(_clips[wanted]).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0)


## Call every frame with the distance moved in world space.
func animate(moved: Vector3, delta: float, _dodging: bool) -> void:
	if _fallen or _player == null:
		return
	_busy -= delta
	if _busy > 0.0:
		return
	moved.y = 0.0
	var speed := moved.length() / maxf(delta, 0.001)
	if speed > (WALK_SPEED + GALLOP_SPEED) / 2.0:
		_play("Gallop", 0.2, clampf(speed / GALLOP_SPEED, 0.7, 1.4))
	elif speed > 0.3:
		_play("Walk", 0.2, clampf(speed / WALK_SPEED, 0.6, 1.6) if not _single else 0.5)
	else:
		_play("Idle", 0.3, 0.18 if _single else 1.0)


## Grazing animals put their heads down now and then.
func graze() -> void:
	if _clips.has("Eating") and not _fallen:
		_play("Eating", 0.4)
		_busy = 3.0


func attack(_type: String, windup: float, _slow := false) -> void:
	if _player == null or _fallen:
		return
	_busy = maxf(windup + 0.35, 0.5)
	if _single:
		_rear_and_strike(windup)
	else:
		_play("Attack", 0.1)
	Sound.play_at("swing", global_position + Vector3.UP, -8.0)


func flash(color := Color(1, 0.9, 0.8, 0.12), time := 0.12) -> void:
	_flash_material.albedo_color = color
	for mesh in _meshes:
		mesh.material_overlay = _flash_material
	var tween := create_tween()
	tween.tween_property(_flash_material, "albedo_color:a", 0.0, time)
	tween.tween_callback(func() -> void:
		for mesh in _meshes:
			mesh.material_overlay = null)


func set_fallen(fallen: bool) -> void:
	if fallen == _fallen:
		return
	_fallen = fallen
	if _clips.has("Death") and not _single:
		_play("Death", 0.1)
		_player.get_animation(_clips.Death).loop_mode = Animation.LOOP_NONE
	else:
		# No clip for dying: it rolls over on its side and stops moving.
		if _player:
			_player.pause()
		create_tween().tween_property(_rig, "rotation:z", PI / 2.0, 0.45).set_trans(Tween.TRANS_QUAD)


## The bear has only a running clip: it rears up on its hind legs while the
## blow winds up, then crashes down on its front paws.
func _rear_and_strike(windup: float) -> void:
	_player.pause()
	var rise := maxf(windup - 0.12, 0.2)
	var tween := create_tween().set_parallel()
	tween.tween_property(_rig, "rotation:x", REAR_ANGLE, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_rig, "position:y", REAR_LIFT, rise).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(_rig, "rotation:x", STRIKE_ANGLE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_rig, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_property(_rig, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(func() -> void:
		if not _fallen:
			_player.play())


## Animals keep their limbs.
func sever() -> RigidBody3D:
	return null


func _play(clip: String, blend: float, speed := 1.0) -> void:
	if not _clips.has(clip):
		return
	if _player.current_animation != _clips[clip]:
		_player.play(_clips[clip], blend)
	_player.speed_scale = speed


## The same mesh with normals averaged over faces that share a corner, so the
## low-poly bodies look rounded instead of cut from facets. Skin weights and
## blend shapes (the bear moves by them) stay.
static func _smooth(key: String, source: Mesh) -> Mesh:
	if _smooth_cache.has(key):
		return _smooth_cache[key]
	var result := ArrayMesh.new()
	var array_source := source as ArrayMesh
	var shapes := array_source.get_blend_shape_count() if array_source else 0
	if array_source:
		for shape in shapes:
			result.add_blend_shape(array_source.get_blend_shape_name(shape))
		result.blend_shape_mode = array_source.blend_shape_mode
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		arrays[Mesh.ARRAY_NORMAL] = _normals(arrays[Mesh.ARRAY_VERTEX], indices, arrays[Mesh.ARRAY_NORMAL])
		arrays[Mesh.ARRAY_TANGENT] = null
		var blend: Array = source.surface_get_blend_shape_arrays(surface)
		for shape: Array in blend:
			shape[Mesh.ARRAY_NORMAL] = _normals(shape[Mesh.ARRAY_VERTEX], indices, shape[Mesh.ARRAY_NORMAL])
			shape[Mesh.ARRAY_TANGENT] = null
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blend, {}, flags)
		result.surface_set_material(surface, source.surface_get_material(surface))
	_smooth_cache[key] = result
	return result


static func _normals(vertices: PackedVector3Array, indices: PackedInt32Array, old: Variant) -> PackedVector3Array:
	var sums: Dictionary = {}
	var count := indices.size() if not indices.is_empty() else vertices.size()
	var keys: Array[Vector3i] = []
	keys.resize(vertices.size())
	for i in vertices.size():
		keys[i] = Vector3i((vertices[i] * 20000.0).round())
	for i in range(0, count, 3):
		var a := indices[i] if not indices.is_empty() else i
		var b := indices[i + 1] if not indices.is_empty() else i + 1
		var c := indices[i + 2] if not indices.is_empty() else i + 2
		# Weighted by area, so tiny faces do not bend the normal.
		var face := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
		for corner: int in [a, b, c]:
			sums[keys[corner]] = sums.get(keys[corner], Vector3.ZERO) + face
	var old_normals: PackedVector3Array = old if old is PackedVector3Array else PackedVector3Array()
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in vertices.size():
		var sum: Vector3 = sums.get(keys[i], Vector3.ZERO)
		var normal := sum.normalized() if sum.length_squared() > 0.0 else Vector3.UP
		# Godot keeps faces clockwise, so the cross product points inwards; keep
		# the side the file had where it has normals.
		if old_normals.size() != vertices.size() or normal.dot(old_normals[i]) < 0.0:
			normal = -normal
		normals[i] = normal
	return normals
