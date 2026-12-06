class_name CharacterModel
extends Node3D
## A person assembled from interchangeable parts (head, hair, body, arms, legs,
## boots...) that share one skeleton. Heroes and enemies use the same class.

const FOLDER := "res://assets/characters/"
const ANIMATIONS := preload("res://assets/characters/animations.res")
const RUN_SPEED := 5.5
## People of the village walk (Walk_Loop) instead of jogging, see stroll().
const WALK_SPEED := 1.5
const ROLL_TIME := 0.5
## Attack clips and the moment when the blow lands, measured from the files.
const FAST_ATTACKS := [["Sword_Regular_A", 0.25], ["Sword_Regular_B", 0.27]]
## Stabs with the left and the right hand.
const THRUSTS := [["Punch_Jab", 0.2], ["Punch_Cross", 0.3]]
const SLOW_ATTACK := ["Sword_Attack", 0.38]
const SLOW_WINDUP := 0.25
const MAX_CLIP_SPEED := 2.5
## While running, the chest turns at most this far from the direction of the legs
## and the head a little further. Attacks ignore the limit and face the target.
const CHEST_LIMIT := deg_to_rad(40.0)
const HEAD_LIMIT := deg_to_rad(35.0)
const ATTACK_LIMIT := PI
## Running backwards starts and ends at different angles, to avoid flickering.
const BACKWARDS_FROM := deg_to_rad(110.0)
const BACKWARDS_UNTIL := deg_to_rad(80.0)
## Skin kept around the neck, so that its edge hides under the collar.
const NECK_RADIUS := 0.15
const NECK_DEPTH := 0.13
## Hair below this height (in the model file) is stretched into long hair.
const HAIR_STRETCH_FROM := 1.62
const HAIR_STRETCH := 2.6
const SHIELD_OFFSET := Vector3(0, 0.14, -0.09)
const BLADE_LEAN := 0.45
## One-handed swords and axes: angle of the blade to the fist while carried
## (standing, running); attacks use the angle of the animations (PI / 2). The
## weapon stays in the fist, the wrist bends (`PoseModifier.blade_tilt`).
const CARRY_TURN := 0.8
## A running bow follows the fingers instead of lying across the swinging fist;
## otherwise its upper limb passes through the head.
const BOW_RUN_TURN := 0.0
## Swords and axes turn round their own axis so the edge, not the flat,
## leads a cut: the axe head faces the way the knuckles do.
const ONE_HANDED := ["sword", "axe"]
const DAGGER_EDGE_TURN := PI / 2
## Own dagger models that need a further turn: the inner curve of the Plague
## Sisters (the glowing string) faces up, the back of the blade down.
const UNIQUE_DAGGER_TURN := {"plague_sisters": PI}
const SHIELD_ROTATION := Vector3(0, PI, 0)
## Helmet position on the head bone: male, female (whose eyes sit higher).
const CAP_OFFSETS: Array[Vector3] = [Vector3(0, 0.126, 0.012), Vector3(0, 0.15, 0.008)]
const SEVERABLE: Array[String] = ["Head", "upperarm_l", "upperarm_r"]

## Meshes cut out of larger ones, shared by all characters.
static var _cut_cache: Dictionary = {}
static var _tint_cache: Dictionary = {}

## Voice sounds are men's voices only (see Sound); women stay silent for now.
var female := false
## Right-hand dagger origin, fitted by Michał with the running scene's Remote
## inspector. The left hand mirrors X. The unlocked free camera helps adjust it.
@export var dagger_grip := Vector3(-0.011, 0.065, 0.03):
	set(value):
		dagger_grip = value
		_fit_daggers()
## Loudness of the roll; enemies are quieter than heroes.
var step_volume := -10.0
var _rig: Node3D
var _skeleton: Skeleton3D
var _pose: PoseModifier
var _tree: AnimationTree
var _action: AnimationNodeAnimation
var _action_shot: AnimationNodeOneShot
var _meshes: Array[MeshInstance3D] = []
var _melee_weapons: Array[Node3D] = []
var _ranged_weapon: Node3D
var _carried_bow: Node3D
var _flash_material: StandardMaterial3D
var _aim_tween: Tween
var _blade_tween: Tween
## One-handed swords and axes, which change their angle in the fist.
var _carried_blades: Array[Node3D] = []
## Angle of the one-handed blades to the fists (see CARRY_TURN).
var _blade_turn := PI / 2
var _stride := 0.0
## Right and left dagger of the rogue.
var _daggers: Array = []
var _run := 0.0
var _legs_yaw := 0.0
var _rolling := 0.0
var _combo := 0
var _backwards := false
## Seconds during which the body must face the target exactly.
var _facing_left := 0.0
var _fallen := false
var _wears_cap := false
## Whirlwind: seconds left and the current extra rotation.
var _spin_left := 0.0
var _spin := 0.0
var _cap_offset := Vector3.ZERO
var _guard_tween: Tween


func build(look: Dictionary) -> void:
	_rig = Node3D.new()
	# The files face +Z, the game uses -Z as forward.
	_rig.rotation.y = PI
	_rig.scale = Vector3.ONE * float(look.get("scale", 1.0))
	add_child(_rig)
	_wears_cap = look.get("cap", false)
	female = look.female
	_cap_offset = CAP_OFFSETS[1 if look.female else 0]
	for entry: Variant in look.parts:
		# Worn clothes come as [part, colour, optional keep_own_materials].
		var part: String = entry[0] if entry is Array else entry
		var color: Color = look.get("tint", Color.WHITE)
		var keep_own_materials := false
		if entry is Array:
			color = entry[1]
			keep_own_materials = entry.size() > 2 and entry[2]
		elif part.begins_with("Hair"):
			color = look.get("hair", Color("4a3524"))
		_add_part(part, color, false, keep_own_materials)
	_add_part("Superhero_Female_FullBody" if look.female else "Superhero_Male_FullBody",
			look.get("hair", Color("4a3524")), true)
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pose = PoseModifier.new()
	_skeleton.add_child(_pose)
	if look.weapon == "worn":
		_add_worn_weapons(look)
	else:
		_add_weapons(look.weapon)
	if look.get("cap", false):
		var attachment := BoneAttachment3D.new()
		attachment.bone_name = "Head"
		_skeleton.add_child(attachment)
		var cap := ItemModel.cap(look.cap_tint)
		cap.position = _cap_offset
		attachment.add_child(cap)
	_build_animation_tree(look.get("idle", "Idle_Loop"))


## Prepares the limbs that may be cut off later, to avoid a hitch mid-fight.
func warm_up() -> void:
	for bone_name in SEVERABLE:
		for instance in _meshes:
			_cut(instance, _bone_family(bone_name), bone_name)


## Call every frame with the distance moved in world space.
func animate(moved: Vector3, delta: float, dodging: bool) -> void:
	if _fallen:
		return
	moved.y = 0.0
	var speed := moved.length() / maxf(delta, 0.001)
	_run = lerpf(_run, clampf(speed / RUN_SPEED, 0.0, 1.0), minf(delta * 12.0, 1.0))
	if dodging and _rolling <= 0.0:
		_rolling = ROLL_TIME
		_tree["parameters/roll_shot/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
		Sound.play_at("roll", global_position, step_volume + 4.0)
	_rolling = maxf(_rolling - delta, 0.0)

	# Angle between where the hero looks and where the hero goes.
	var angle := 0.0
	if speed > 0.5:
		var local := moved.rotated(Vector3.UP, -global_rotation.y)
		angle = atan2(-local.x, -local.z)
		_backwards = _rolling <= 0.0 and absf(angle) > (BACKWARDS_UNTIL if _backwards else BACKWARDS_FROM)
		if _backwards:
			angle = wrapf(angle + PI, -PI, PI)
	else:
		_backwards = false
	_legs_yaw = lerp_angle(_legs_yaw, angle, minf(delta * 14.0, 1.0))
	_spin_left = maxf(_spin_left - delta, 0.0)
	_pose.spin_arms = move_toward(_pose.spin_arms, 1.0 if _spin_left > 0.0 else 0.0, delta * 8.0)
	var swinging := _facing_left > 0.0 or _spin_left > 0.0 or _rolling > 0.0
	_pose.carry = move_toward(_pose.carry, 0.0 if swinging else 1.0, delta * (12.0 if swinging else 5.0))
	if not _carried_blades.is_empty():
		if not (_blade_tween and _blade_tween.is_running()):
			_blade_turn = lerpf(PI / 2, CARRY_TURN, _pose.carry)
		_pose.blade_tilt = _blade_turn - PI / 2
	if not _daggers.is_empty() and not (_blade_tween and _blade_tween.is_running()):
		# Like the bow, running blades follow the fingers instead of pointing
		# across the swinging fists towards the head.
		var grip := lerpf(PI / 2, 0.0, _pose.carry * _run)
		for dagger in _daggers:
			dagger.quaternion = Quaternion(Vector3.RIGHT, grip)
	if _carried_bow:
		# Attacks and aiming restore the normal cross-palm grip automatically.
		var upright := _pose.carry * _run * (1.0 - _pose.aim)
		_carried_bow.rotation.x = lerpf(PI / 2, BOW_RUN_TURN, upright)
	_spin = _spin + delta * 22.0 if _spin_left > 0.0 else 0.0
	_rig.rotation.y = PI + _legs_yaw + _spin
	_pose.grounded = _rolling <= 0.0
	_facing_left = maxf(_facing_left - delta, 0.0)
	var wanted := 0.0 if _rolling > 0.0 else -wrapf(_legs_yaw, -PI, PI)
	var limit := ATTACK_LIMIT if _facing_left > 0.0 else CHEST_LIMIT
	var chest := clampf(wanted, -limit, limit)
	# Turning into an attack is quick, relaxing afterwards is slower.
	_pose.twist = lerpf(_pose.twist, chest, minf(delta * (40.0 if _facing_left > 0.0 else 12.0), 1.0))
	_pose.head_twist = lerpf(_pose.head_twist, clampf(wanted - chest, -HEAD_LIMIT, HEAD_LIMIT), minf(delta * 12.0, 1.0))
	_tree["parameters/locomotion/blend_amount"] = _run
	# Two-handed weapons: the arms keep the ready pose while standing and running.
	_tree["parameters/hold/blend_amount"] = _pose.carry if _pose.two_hands else 0.0
	var pace := maxf(speed / RUN_SPEED, 0.4) * 1.15
	_tree["parameters/jog_speed/scale"] = -pace if _backwards else pace


## A person of the village walking `moved` metres this frame (the caller
## turns the model); still, they stand in their idle clip again.
func stroll(moved: Vector3, delta: float) -> void:
	var speed := Vector3(moved.x, 0, moved.z).length() / maxf(delta, 0.001)
	_stride = lerpf(_stride, clampf(speed / WALK_SPEED, 0.0, 1.0), minf(delta * 8.0, 1.0))
	_tree["parameters/stride/blend_amount"] = _stride
	_tree["parameters/walk_speed/scale"] = maxf(speed / WALK_SPEED, 0.5)


func spin(time: float) -> void:
	_spin_left = time


## Raises or lowers the shield arm.
func guard(on: bool) -> void:
	if _guard_tween:
		_guard_tween.kill()
	_guard_tween = create_tween()
	_guard_tween.tween_property(_pose, "guard", 1.0 if on else 0.0, 0.1 if on else 0.18)


## Plays an attack whose blow lands after `windup` seconds; `slow` uses the heavy swing.
func attack(type: String, windup: float, slow := false) -> void:
	if _fallen:
		return
	_facing_left = windup + 0.35
	var ranged := type not in ["melee", "thrust"]
	if _ranged_weapon and not _melee_weapons.is_empty():
		_ranged_weapon.visible = ranged
		for weapon in _melee_weapons:
			weapon.visible = not ranged
	if _aim_tween:
		_aim_tween.kill()
	_aim_tween = create_tween()
	if ranged:
		_aim_tween.tween_property(_pose, "aim", 1.0, windup * 0.5)
		_aim_tween.tween_interval(windup * 0.5 + 0.2)
		_aim_tween.tween_property(_pose, "aim", 0.0, 0.25)
		return
	_aim_tween.tween_property(_pose, "aim", 0.0, 0.05)
	_combo += 1
	var clip: Array = SLOW_ATTACK if slow or windup >= SLOW_WINDUP else FAST_ATTACKS[_combo % FAST_ATTACKS.size()]
	if type == "thrust":
		clip = THRUSTS[_combo % THRUSTS.size()]
		_point_blades(windup)
	var impact: float = clip[1]
	_sound_later("swing", windup * 0.8)
	var pace := minf(impact / windup, MAX_CLIP_SPEED)
	_action.animation = clip[0]
	# Two-handed weapons swing the same way with both fists on the haft
	# (clips made by tools/make_poses.gd).
	if _pose.two_hands and ANIMATIONS.has_animation("TwoHand_" + clip[0]):
		_action.animation = "TwoHand_" + clip[0]
	# Legs keep running during an attack; standing attackers use the whole body.
	_action_shot.filter_enabled = _run > 0.3
	_tree["parameters/action_seek/seek_request"] = maxf(impact - windup * pace, 0.0)
	_tree["parameters/action_speed/scale"] = pace
	_tree["parameters/action_shot/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


func _sound_later(sound: String, delay: float, volume_db := -4.0) -> void:
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if is_inside_tree() and not _fallen:
			Sound.play_at(sound, global_position + Vector3.UP, volume_db))


## For a stab the blades point along the fists instead of across them.
func _point_blades(windup: float) -> void:
	if _blade_tween:
		_blade_tween.kill()
	_blade_tween = create_tween().set_parallel(true)
	var turned := _melee_weapons.filter(func(weapon: Node3D) -> bool: return weapon not in _carried_blades)
	for weapon: Node3D in turned:
		_blade_tween.tween_property(weapon, "rotation:x", 0.15, windup * 0.6)
	if not _carried_blades.is_empty():
		_blade_tween.tween_property(self, "_blade_turn", 0.15, windup * 0.6)
	_blade_tween.chain().tween_interval(0.22)
	_blade_tween.chain()
	for weapon: Node3D in turned:
		_blade_tween.tween_property(weapon, "rotation:x", PI / 2, 0.15)
	if not _carried_blades.is_empty():
		_blade_tween.tween_property(self, "_blade_turn", PI / 2, 0.15)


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
	_pose.grounded = not fallen
	_rig.rotation.y = PI
	_legs_yaw = 0.0
	_pose.twist = 0.0
	_pose.head_twist = 0.0
	_pose.aim = 0.0
	_tree["parameters/action_shot/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT
	_tree["parameters/roll_shot/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT
	_tree["parameters/death_seek/seek_request"] = 0.0
	create_tween().tween_property(_tree, "parameters/death/blend_amount", 1.0 if fallen else 0.0, 0.12)


## Detaches the head or an arm as a physics object and returns it.
func sever() -> RigidBody3D:
	var bone_name: String = SEVERABLE.pick_random()
	var bone := _skeleton.find_bone(bone_name)
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.angular_velocity = Vector3(randf(), randf(), randf()) * 8.0
	# A box does not roll away like a ball; damping and friction stop it soon.
	body.linear_damp = 0.6
	body.angular_damp = 2.5
	var surface := PhysicsMaterial.new()
	surface.bounce = 0.15
	surface.friction = 1.0
	surface.rough = true
	body.physics_material_override = surface
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.14, 0.3, 0.14)
	shape.shape = box
	body.add_child(shape)
	for instance in _meshes:
		var piece := _cut(instance, _bone_family(bone_name), bone_name)
		if piece == null:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = piece
		copy.scale = _rig.scale
		body.add_child(copy)
	body.transform = (_skeleton.global_transform * _skeleton.get_bone_global_pose(bone)).orthonormalized()
	_pose.hidden_bones.append(bone)
	return body


func _add_part(part: String, tint: Color, head_only: bool, keep_own_materials := false) -> void:
	var scene: Node = (load(FOLDER + part + ".gltf") as PackedScene).instantiate()
	var source: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var instances := source.find_children("*", "MeshInstance3D", true, false)
	for instance: MeshInstance3D in instances:
		instance.owner = null
		instance.get_parent().remove_child(instance)
	if _skeleton == null:
		_skeleton = source
		source.owner = null
		source.get_parent().remove_child(source)
		source.transform = Transform3D.IDENTITY
		source.name = "Skeleton3D"
		_rig.add_child(source)
	for instance: MeshInstance3D in instances:
		if head_only:
			var head := _cut(instance, ["Head", "neck_01"], "")
			if head == null:
				instance.free()
				continue
			instance.mesh = head
		if part.begins_with("Hair"):
			instance.mesh = _smooth_hair(instance.mesh, part == "Hair_Long",
					_skeleton.get_bone_global_rest(_skeleton.find_bone("Head")).origin + _cap_offset if _wears_cap else Vector3.INF)
		_skeleton.add_child(instance)
		instance.skeleton = NodePath("..")
		_meshes.append(instance)
		if keep_own_materials:
			# Worn, without the glow of a legendary item lying on the ground: at
			# night it would tint the whole piece orange.
			WornLook.apply(instance, false)
		else:
			dress(instance, tint)
	scene.free()


## The longest hair in the pack only reaches the shoulders, so its back is drawn
## down between the shoulder blades.
static func _longer_hair(arrays: Array) -> Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var v := vertices[i]
		var below := HAIR_STRETCH_FROM - v.y
		if below <= 0.0:
			continue
		var behind := smoothstep(0.03, -0.05, v.z)
		v.y -= below * (HAIR_STRETCH - 1.0) * behind
		# Follow the curve of the back and narrow towards the tips.
		v.z -= below * 0.42 * behind
		v.x *= 1.0 - clampf(below * 1.6, 0.0, 0.35) * behind
		vertices[i] = v
	arrays[Mesh.ARRAY_VERTEX] = vertices
	return arrays


## Hair mesh with rounder shapes: every triangle becomes four curved ones.
## With a helmet centre given, the hair is pressed flat so that it fits inside.
static func _smooth_hair(original: Mesh, stretch: bool, cap_center := Vector3.INF) -> Mesh:
	var cache_key := [original, cap_center]
	if _cut_cache.has(cache_key):
		return _cut_cache[cache_key]
	var arrays := original.surface_get_arrays(0)
	if stretch:
		arrays = _longer_hair(arrays)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if cap_center.is_finite():
		for i in points.size():
			points[i] = _under_cap(points[i], cap_center)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per_vertex := bones.size() / points.size()
	# Shared normals keep the surface closed where the texture has seams.
	var normals := {}
	for i in range(0, indices.size(), 3):
		var face := (points[indices[i + 2]] - points[indices[i]]).cross(points[indices[i + 1]] - points[indices[i]])
		for j in 3:
			var key := points[indices[i + j]].snappedf(0.0001)
			normals[key] = normals.get(key, Vector3.ZERO) + face
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if per_vertex == 8:
		tool.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS)
	for i in range(0, indices.size(), 3):
		var corner: Array[Vector3] = []
		var normal: Array[Vector3] = []
		var uv: Array[Vector2] = []
		for j in 3:
			var index := indices[i + j]
			corner.append(points[index])
			normal.append((normals[points[index].snappedf(0.0001)] as Vector3).normalized())
			uv.append(uvs[index])
		for j in 3:
			var k := (j + 1) % 3
			var middle := (corner[j] + corner[k]) / 2.0
			var on_first := middle - normal[j] * (middle - corner[j]).dot(normal[j])
			var on_second := middle - normal[k] * (middle - corner[k]).dot(normal[k])
			corner.append(middle.lerp((on_first + on_second) / 2.0, 0.75))
			normal.append((normal[j] + normal[k]).normalized())
			uv.append((uv[j] + uv[k]) / 2.0)
		var first := indices[i] * per_vertex
		for v: int in [0, 3, 5, 3, 1, 4, 5, 4, 2, 3, 4, 5]:
			tool.set_normal(normal[v])
			tool.set_uv(uv[v])
			# The whole hair follows the head, so one set of weights is enough.
			tool.set_bones(bones.slice(first, first + per_vertex))
			tool.set_weights(weights.slice(first, first + per_vertex))
			tool.add_vertex(corner[v])
	tool.index()
	tool.generate_tangents()
	var result := tool.commit()
	result.surface_set_material(0, original.surface_get_material(0))
	_cut_cache[cache_key] = result
	return result


static func _under_cap(point: Vector3, center: Vector3) -> Vector3:
	var offset := point - center
	var inner := ItemModel.CAP_RADII * 0.9
	if offset.y > 0.0:
		var depth := (offset / inner).length()
		return center + offset / depth if depth > 1.0 else point
	# Below the rim the hair gradually returns to its own shape.
	var distance := Vector2(offset.x / inner.x, offset.z / inner.z).length()
	if distance <= 1.0:
		return point
	var loose := smoothstep(0.0, 0.09, -offset.y)
	var factor := lerpf(1.0 / distance, 1.0, loose)
	return center + Vector3(offset.x * factor, offset.y, offset.z * factor)


## Clothes and hair get their own shaders.
static func dress(instance: MeshInstance3D, tint: Color) -> void:
	for surface in instance.mesh.get_surface_count():
		var material := instance.mesh.surface_get_material(surface) as BaseMaterial3D
		# Skin and eyes keep their colour.
		if material == null or ["Regular", "Superhero", "Eyes"].any(
				func(word: String) -> bool: return word in material.resource_name):
			continue
		var key := [material, tint]
		if not _tint_cache.has(key):
			if "Peasant" in material.resource_name or "Ranger" in material.resource_name:
				var cloth := ShaderMaterial.new()
				cloth.shader = load("res://shaders/cloth.gdshader")
				cloth.set_shader_parameter("base_color", material.albedo_texture)
				cloth.set_shader_parameter("base_normal", material.normal_texture)
				cloth.set_shader_parameter("base_orm", material.roughness_texture)
				cloth.set_shader_parameter("weave_color", load("res://assets/textures/Fabric045_Color.jpg"))
				cloth.set_shader_parameter("weave_normal", load("res://assets/textures/Fabric045_NormalGL.jpg"))
				cloth.set_shader_parameter("tint", tint)
				_tint_cache[key] = cloth
			else:
				var hair := ShaderMaterial.new()
				hair.shader = load("res://shaders/hair.gdshader")
				hair.set_shader_parameter("base_color", material.albedo_texture)
				hair.set_shader_parameter("tint", tint)
				_tint_cache[key] = hair
		instance.set_surface_override_material(surface, _tint_cache[key])


func _add_weapons(weapon: String) -> void:
	_carried_blades = []
	_pose.blade_tilt = 0.0
	_daggers = []
	match weapon:
		"daggers":
			_melee_weapons = [_hold("hand_r", "dagger"), _hold("hand_l", "dagger")]
			_carry_daggers("")
		"daggers_bow":
			_melee_weapons = [_hold("hand_r", "dagger"), _hold("hand_l", "dagger")]
			_carry_daggers("")
			_ranged_weapon = _hold("hand_l", "bow")
			_carried_bow = _ranged_weapon
			_ranged_weapon.hide()
		"none":
			pass
		"crossbow":
			_ranged_weapon = _hold("hand_r", "crossbow")
			# A crossbow points along the fingers instead of across the palm.
			_ranged_weapon.rotation = Vector3.ZERO
			_pose.aim_pose = PoseModifier.CROSSBOW_POSE
			_pose.grip_hand = "hand_r"
		_:
			_melee_weapons = [_hold("hand_r", weapon)]


func _add_worn_weapons(look: Dictionary) -> void:
	_pose.dual = false
	_carried_blades = []
	_daggers = []
	_pose.weapon_turn = PI / 2
	_pose.blade_tilt = 0.0
	_pose.tilted_hands = []
	if look.has("weapon_model"):
		var model: Array = look.weapon_model
		var unique: String = model[4] if model.size() > 4 else ""
		_melee_weapons = [_hold("hand_r", model[0], model[1], model[2], model.size() > 3, unique)]
		_pose.two_hands = look.get("two_handed", false) and model[0] in WeaponGrip.HEIGHTS
		if _pose.two_hands:
			# Held by the shape of both fists; the left hand follows by IK.
			var in_hand := WeaponGrip.weapon_in_hand(model[0], model[1])
			_melee_weapons[0].transform = in_hand
			_pose.weapon_turn = atan2(in_hand.basis.y.z, in_hand.basis.y.y)
			_add_grip(WeaponGrip.off_hand(model[0], model[1]))
		elif model[0] in ONE_HANDED:
			_grip_one_handed(_melee_weapons[0], false)
		if model[0] == "dagger":
			_melee_weapons.append(_hold("hand_l", model[0], model[1], model[2], model.size() > 3, unique))
			_carry_daggers(unique)
	if look.has("offhand_model"):
		var model: Array = look.offhand_model
		var in_hand: bool = model[0] != "shield"
		var offhand := _hold("hand_l" if in_hand else "lowerarm_l", model[0], model[1], model[2], model.size() > 3, model[4] if model.size() > 4 else "")
		if model[0] in ["sword", "axe"]:
			# A second weapon for the warrior.
			_grip_one_handed(offhand, true)
			_melee_weapons.append(offhand)
			_pose.dual = true
		elif model[0] == "bow":
			_ranged_weapon = offhand
			_carried_bow = offhand
			_ranged_weapon.visible = _melee_weapons.is_empty()
		else:
			# Strapped to the outside of the forearm.
			offhand.position = SHIELD_OFFSET
			offhand.rotation = SHIELD_ROTATION


## Daggers, plain and legendary, are turned round the blade so that seen from
## above they show their edge, not the flat; while carried they tilt outwards.
func _carry_daggers(unique: String) -> void:
	_daggers = _melee_weapons.duplicate()
	_fit_daggers()
	for dagger in _daggers:
		for part in dagger.get_children():
			if part is Node3D:
				part.rotate_y(DAGGER_EDGE_TURN + UNIQUE_DAGGER_TURN.get(unique, 0.0))


func _fit_daggers() -> void:
	for dagger in _daggers:
		var left: bool = dagger.get_parent().bone_name == "hand_l"
		dagger.position = dagger_grip * Vector3(-1.0 if left else 1.0, 1.0, 1.0)


## Turns the model round the blade (its Y axis); the weapon's own angle stays free.
## A one-handed sword or axe held by the measured shape of the fist like the
## two-handed ones: the grip (the weapon's origin) through the middle of the
## fist along the knuckles, the edge where the knuckles face.
func _grip_one_handed(weapon: Node3D, left: bool) -> void:
	weapon.transform = WeaponGrip.hand_on_weapon(left, 0.0).affine_inverse()
	# The cyclone points the blades by this angle (mirrored hands share it).
	_pose.weapon_turn = atan2(weapon.basis.y.z, weapon.basis.y.y)
	_carried_blades.append(weapon)
	_pose.tilted_hands.append("hand_l" if left else "hand_r")


## Left hand on the haft of a two-handed weapon, solved by Godot's IK
## modifiers: TwoBoneIK3D brings the wrist to the target, CopyTransformModifier3D
## turns the hand like the target. PoseModifier moves both markers every frame.
func _add_grip(off_hand: Transform3D) -> void:
	var target := Marker3D.new()
	target.name = "GripTarget"
	target.top_level = true
	var pole := Marker3D.new()
	pole.name = "GripPole"
	pole.top_level = true
	_skeleton.add_child(target)
	_skeleton.add_child(pole)
	var reach := TwoBoneIK3D.new()
	reach.setting_count = 1
	reach.set_root_bone_name(0, "upperarm_l")
	reach.set_middle_bone_name(0, "lowerarm_l")
	reach.set_end_bone_name(0, "hand_l")
	reach.set_target_node(0, NodePath("../GripTarget"))
	reach.set_pole_node(0, NodePath("../GripPole"))
	_skeleton.add_child(reach)
	var turn := CopyTransformModifier3D.new()
	turn.setting_count = 1
	turn.set_apply_bone_name(0, "hand_l")
	turn.set_reference_type(0, BoneConstraint3D.REFERENCE_TYPE_NODE)
	turn.set_reference_node(0, NodePath("../GripTarget"))
	turn.set_copy_position(0, false)
	turn.set_copy_rotation(0, true)
	turn.set_copy_scale(0, false)
	turn.set_relative(0, false)
	turn.set_additive(0, false)
	_skeleton.add_child(turn)
	_pose.grip(off_hand, target, pole, [reach, turn])


func _hold(bone: String, kind: String, size := 1.0, tint := Color.WHITE, legendary := false, unique := "") -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	_skeleton.add_child(attachment)
	var weapon := WeaponMesh.create(kind, size, tint, legendary, unique)
	weapon.position = Vector3(0, 0.08, 0.0)
	weapon.rotation.x = PI / 2
	attachment.add_child(weapon)
	return weapon


func _build_animation_tree(idle: String) -> void:
	var graph := AnimationNodeBlendTree.new()
	graph.add_node("idle", _clip(idle))
	graph.add_node("jog", _clip("Jog_Fwd_Loop"))
	graph.add_node("jog_speed", AnimationNodeTimeScale.new())
	graph.connect_node("jog_speed", 0, "jog")
	# Standing or walking (only people of the village walk, see stroll()).
	graph.add_node("walk", _clip("Walk_Loop"))
	graph.add_node("walk_speed", AnimationNodeTimeScale.new())
	graph.connect_node("walk_speed", 0, "walk")
	graph.add_node("stride", AnimationNodeBlend2.new())
	graph.connect_node("stride", 0, "idle")
	graph.connect_node("stride", 1, "walk_speed")
	graph.add_node("locomotion", AnimationNodeBlend2.new())
	graph.connect_node("locomotion", 0, "stride")
	graph.connect_node("locomotion", 1, "jog_speed")

	# Ready pose of two-handed weapons (made by tools/make_poses.gd), laid
	# over the arms only: the body still stands, runs and turns as animated.
	graph.add_node("hold_pose", _clip("TwoHand_Ready"))
	var hold := AnimationNodeBlend2.new()
	hold.filter_enabled = true
	for side in ["_l", "_r"]:
		for bone_name in ["upperarm", "lowerarm", "hand"]:
			hold.set_filter_path(NodePath("Skeleton3D:" + bone_name + side), true)
	graph.add_node("hold", hold)
	graph.connect_node("hold", 0, "locomotion")
	graph.connect_node("hold", 1, "hold_pose")

	_action = _clip("Sword_Regular_A")
	graph.add_node("action", _action)
	graph.add_node("action_seek", AnimationNodeTimeSeek.new())
	graph.connect_node("action_seek", 0, "action")
	graph.add_node("action_speed", AnimationNodeTimeScale.new())
	graph.connect_node("action_speed", 0, "action_seek")
	_action_shot = AnimationNodeOneShot.new()
	_action_shot.fadein_time = 0.05
	_action_shot.fadeout_time = 0.2
	for bone_name in _bone_family("spine_01"):
		_action_shot.set_filter_path(NodePath("Skeleton3D:" + bone_name), true)
	graph.add_node("action_shot", _action_shot)
	graph.connect_node("action_shot", 0, "hold")
	graph.connect_node("action_shot", 1, "action_speed")

	graph.add_node("roll", _clip("Roll"))
	graph.add_node("roll_speed", AnimationNodeTimeScale.new())
	graph.connect_node("roll_speed", 0, "roll")
	var roll_shot := AnimationNodeOneShot.new()
	roll_shot.fadein_time = 0.05
	roll_shot.fadeout_time = 0.12
	graph.add_node("roll_shot", roll_shot)
	graph.connect_node("roll_shot", 0, "action_shot")
	graph.connect_node("roll_shot", 1, "roll_speed")

	graph.add_node("fall", _clip("Death01"))
	graph.add_node("death_seek", AnimationNodeTimeSeek.new())
	graph.connect_node("death_seek", 0, "fall")
	graph.add_node("death_speed", AnimationNodeTimeScale.new())
	graph.connect_node("death_speed", 0, "death_seek")
	graph.add_node("death", AnimationNodeBlend2.new())
	graph.connect_node("death", 0, "roll_shot")
	graph.connect_node("death", 1, "death_speed")
	graph.connect_node("output", 0, "death")

	_tree = AnimationTree.new()
	_tree.add_animation_library("", ANIMATIONS)
	_tree.tree_root = graph
	_rig.add_child(_tree)
	_tree.root_node = NodePath("..")
	_tree["parameters/roll_speed/scale"] = ANIMATIONS.get_animation("Roll").length / ROLL_TIME
	_tree["parameters/death_speed/scale"] = 1.6
	_tree.active = true


func _clip(clip: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


## The bone and everything attached below it.
func _bone_family(bone_name: String) -> Array:
	var family := [bone_name]
	var queue := [_skeleton.find_bone(bone_name)]
	while not queue.is_empty():
		for child in _skeleton.get_bone_children(queue.pop_back()):
			family.append(_skeleton.get_bone_name(child))
			queue.append(child)
	return family


## Returns the part of a skinned mesh that belongs to the given bones, or null.
## With `local_to` set, the result is a rigid mesh in that bone's own space.
static func _cut(instance: MeshInstance3D, bones: Array, local_to: String) -> ArrayMesh:
	# Tinted outfits need their own copies.
	var key := [instance.mesh, local_to, instance.get_surface_override_material(0) if not local_to.is_empty() else null]
	if _cut_cache.has(key):
		return _cut_cache[key]
	var skin := instance.skin
	var keep := PackedByteArray()
	var to_bone := Transform3D.IDENTITY
	var neck := Vector3.INF
	for bind in skin.get_bind_count():
		keep.append(1 if String(skin.get_bind_name(bind)) in bones else 0)
		if local_to.is_empty() and skin.get_bind_name(bind) == "neck_01":
			neck = skin.get_bind_pose(bind).affine_inverse().origin
		if skin.get_bind_name(bind) == local_to:
			to_bone = skin.get_bind_pose(bind)
	var result := ArrayMesh.new()
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex := joints.size() / vertices.size()
		var kept := PackedByteArray()
		kept.resize(vertices.size())
		for v in vertices.size():
			var best := v * per_vertex
			for i in range(best + 1, (v + 1) * per_vertex):
				if weights[i] > weights[best]:
					best = i
			kept[v] = keep[joints[best]]
			if neck.is_finite() and not kept[v]:
				var offset := vertices[v] - neck
				kept[v] = int(offset.y > -NECK_DEPTH and Vector2(offset.x, offset.z).length() < NECK_RADIUS)
				# Sink it below the clothes, deeper towards the edge.
				vertices[v] -= normals[v] * 0.045 * clampf((0.03 - offset.y) / 0.07, 0.0, 1.0)
		var indices := PackedInt32Array()
		var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, old.size(), 3):
			if kept[old[i]] and kept[old[i + 1]] and kept[old[i + 2]]:
				indices.append_array([old[i], old[i + 1], old[i + 2]])
		if indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = indices
		# Extra channels from the source files are not used by the game.
		for channel in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
			arrays[channel] = null
		var flags := 0
		if local_to.is_empty():
			arrays[Mesh.ARRAY_VERTEX] = vertices
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per_vertex == 8 else 0
		else:
			arrays[Mesh.ARRAY_VERTEX] = to_bone * vertices
			arrays[Mesh.ARRAY_NORMAL] = Transform3D(to_bone.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			arrays[Mesh.ARRAY_TANGENT] = null
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var material := instance.get_surface_override_material(surface)
		if material == null:
			material = instance.mesh.surface_get_material(surface)
		result.surface_set_material(result.get_surface_count() - 1, material)
	if result.get_surface_count() == 0:
		result = null
	_cut_cache[key] = result
	return result
