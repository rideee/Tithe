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


## look: { animal, scale, tint, vertex_colors (colours stored in the mesh) }
func build(look: Dictionary) -> void:
	_rig = (load(FOLDER + look.animal + ".glb") as PackedScene).instantiate()
	# The files face +Z, the game uses -Z as forward.
	_rig.rotation.y = PI + float(look.get("turn", 0.0))
	_rig.scale = Vector3.ONE * float(look.get("scale", 1.0))
	add_child(_rig)
	_meshes.assign(_rig.find_children("*", "MeshInstance3D", true, false))
	var tint: Color = look.get("tint", Color(0.62, 0.62, 0.62))
	for mesh in _meshes:
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if original:
				var copy: BaseMaterial3D = original.duplicate()
				copy.albedo_color = original.albedo_color * tint
				copy.vertex_color_use_as_albedo = look.get("vertex_colors", false)
				copy.roughness = 1.0
				copy.metallic = 0.0
				mesh.set_surface_override_material(surface, copy)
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
	_play("Attack", 0.1, 1.6 if _single else 1.0)
	_busy = maxf(windup + 0.35, 0.5)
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


## Animals keep their limbs.
func sever() -> RigidBody3D:
	return null


func _play(clip: String, blend: float, speed := 1.0) -> void:
	if not _clips.has(clip):
		return
	if _player.current_animation != _clips[clip]:
		_player.play(_clips[clip], blend)
	_player.speed_scale = speed
