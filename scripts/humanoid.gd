class_name Humanoid
extends Node3D
## Placeholder person made of rounded low-poly shapes, with simple procedural
## animation. Heroes and enemies only use this interface, so it can be replaced
## by real models without touching combat code.

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _bow: Node3D
var _melee_weapons: Array[Node3D] = []
var _phase := 0.0
## Extra forward (negative) or backward lean during attacks.
var _lean := 0.0
var _tween: Tween
var _flash_material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _fallen := false


func build(look: Dictionary, cloak := Color.TRANSPARENT) -> void:
	var cloth: Color = look.cloth
	var metal: Color = look.metal
	var skin := Color("b98d70")
	var width: float = look.build
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_hips = _pivot(self, Vector3(0, 0.92, 0))
	_torso = _pivot(_hips, Vector3.ZERO)
	# Tunic skirt, waist, chest and belt.
	_cone(_hips, 0.17 * width, 0.25 * width, 0.36, Vector3(0, -0.12, 0), cloth.darkened(0.15))
	_cone(_torso, 0.25 * width, 0.17 * width, 0.5, Vector3(0, 0.3, 0), cloth).scale.z = 0.72
	_cone(_torso, 0.185 * width, 0.185 * width, 0.07, Vector3(0, 0.05, 0), metal.darkened(0.4))
	_cone(_torso, 0.06, 0.075, 0.12, Vector3(0, 0.58, 0), skin)
	_head = _pivot(_torso, Vector3(0, 0.74, 0))
	_ball(_head, 0.125, Vector3.ZERO, skin).scale = Vector3(0.92, 1.15, 1.0)
	if look.get("hood", false):
		_ball(_head, 0.165, Vector3(0, 0.03, 0.035), cloth.darkened(0.25))
		_cone(_head, 0.1, 0.24, 0.16, Vector3(0, -0.13, 0.03), cloth.darkened(0.25))
	else:
		_ball(_head, 0.15, Vector3(0, 0.05, 0.015), metal)
		_cone(_head, 0.0, 0.07, 0.1, Vector3(0, 0.22, 0.015), metal)

	for side: float in [-1.0, 1.0]:
		var arm := _pivot(_torso, Vector3(side * 0.28 * width, 0.48, 0))
		_arms.append(arm)
		_ball(arm, 0.105 * width, Vector3(side * 0.01, 0.01, 0), metal)
		_cone(arm, 0.07 * width, 0.055, 0.3, Vector3(0, -0.16, 0), cloth)
		_cone(arm, 0.055, 0.045, 0.28, Vector3(0, -0.43, 0), metal.darkened(0.3))
		_ball(arm, 0.058, Vector3(0, -0.6, 0), skin)
		var leg := _pivot(_hips, Vector3(side * 0.11 * width, -0.06, 0))
		_legs.append(leg)
		_cone(leg, 0.1 * width, 0.07, 0.42, Vector3(0, -0.21, 0), cloth.darkened(0.35))
		_cone(leg, 0.075, 0.06, 0.4, Vector3(0, -0.6, 0), metal.darkened(0.45))
		_ball(leg, 0.075, Vector3(0, -0.8, -0.05), metal.darkened(0.45)).scale = Vector3(0.8, 0.6, 1.6)
	if cloak.a > 0.0:
		var cape := _cone(_torso, 0.2 * width, 0.36 * width, 1.0, Vector3(0, 0.02, 0.2), cloak)
		cape.scale.z = 0.22
		cape.rotation.x = -0.14
	_add_weapon(look.weapon)
	_rest_pose()


## Walk cycle from the distance moved this frame.
func walk(distance: float, delta: float, crouched: bool) -> void:
	if _fallen:
		return
	_phase += distance * 2.6
	var strength := clampf(distance / maxf(delta, 0.001) / 5.0, 0.0, 1.0)
	var swing := sin(_phase) * 0.75 * strength
	var blend := minf(delta * 20.0, 1.0)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, swing, blend)
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, -swing, blend)
	var lean := _lean + (-0.9 if crouched else -0.14 * strength)
	_torso.rotation.x = lerpf(_torso.rotation.x, lean, blend)
	_hips.position.y = lerpf(_hips.position.y, 0.62 if crouched else 0.92 + absf(swing) * 0.04, blend)


## Plays an attack whose blow lands after `windup` seconds.
func attack(type: String, windup: float) -> void:
	if _fallen:
		return
	if _tween:
		_tween.kill()
	var ranged := type != "melee"
	if _bow:
		_bow.visible = ranged
		for weapon in _melee_weapons:
			weapon.visible = not ranged
	_tween = create_tween()
	_tween.set_parallel(true)
	# A slow attack is readable: big pose early, a short hold, then a fast blow.
	var slow := windup >= 0.25
	var raise := windup * (0.5 if slow else 0.8)
	var hold := maxf(windup - raise - 0.06, 0.0)
	if ranged:
		for arm in _arms:
			_tween.tween_property(arm, "rotation", Vector3(1.5, 0, 0), raise)
		_tween.tween_property(self, "_lean", -0.2 if slow else 0.0, raise)
		_tween.chain().tween_interval(hold)
		# Recoil.
		_tween.chain().tween_property(self, "_lean", 0.25 if slow else 0.0, 0.08)
		for arm in _arms:
			_tween.tween_property(arm, "rotation", Vector3(1.8, 0, 0), 0.08)
	else:
		_tween.tween_property(_arms[1], "rotation", Vector3(3.0 if slow else 2.5, 0, 0.5), raise)
		_tween.tween_property(_torso, "rotation:y", -0.8 if slow else -0.6, raise)
		if slow:
			_tween.tween_property(_arms[0], "rotation", Vector3(1.6, 0, -0.5), raise)
			_tween.tween_property(self, "_lean", 0.4, raise)
		_tween.chain().tween_interval(hold)
		_tween.chain().tween_property(_arms[1], "rotation", Vector3(0.7, 0, -0.5), 0.1)
		_tween.tween_property(_torso, "rotation:y", 0.7, 0.1)
		_tween.tween_property(_arms[0], "rotation", Vector3(1.2 if not slow else -0.4, 0, 0), 0.1)
		_tween.tween_property(self, "_lean", -0.45 if slow else 0.0, 0.1)
	_tween.chain().tween_interval(0.1)
	_tween.chain().tween_callback(_rest_pose.bind(0.15))


func flash(color := Color(1, 0.9, 0.8, 0.8), time := 0.12) -> void:
	_flash_material.albedo_color = color
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = _flash_material
	var tween := create_tween()
	tween.tween_property(_flash_material, "albedo_color:a", 0.0, time)


func set_fallen(fallen: bool) -> void:
	if fallen == _fallen:
		return
	_fallen = fallen
	if _tween:
		_tween.kill()
	_rest_pose()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_hips, "rotation:x", PI / 2 if fallen else 0.0, 0.3).set_ease(Tween.EASE_IN)
	tween.tween_property(_hips, "position:y", 0.2 if fallen else 0.92, 0.3).set_ease(Tween.EASE_IN)


## Detaches the head or an arm as a physics object and returns it.
func sever() -> RigidBody3D:
	var limb: Node3D = [_head, _arms[0], _arms[1]].pick_random()
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.angular_velocity = Vector3(randf(), randf(), randf()) * 10.0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.13
	shape.shape = sphere
	body.add_child(shape)
	body.transform = limb.global_transform
	limb.get_parent().remove_child(limb)
	limb.transform = Transform3D.IDENTITY
	body.add_child(limb)
	return body


func _rest_pose(time := 0.0) -> void:
	var tween := create_tween().set_parallel(true) if time > 0.0 and is_inside_tree() else null
	for arm: Node3D in _arms:
		var pose := Vector3(0.35, 0, 0.12 if arm == _arms[1] else -0.12)
		if tween:
			tween.tween_property(arm, "rotation", pose, time)
		else:
			arm.rotation = pose
	if tween:
		tween.tween_property(_torso, "rotation:y", 0.0, time)
		tween.tween_property(self, "_lean", 0.0, time)
		_tween = tween
	else:
		_torso.rotation.y = 0.0
		_lean = 0.0


func _add_weapon(weapon: String) -> void:
	var steel := Color("a9afb8")
	var wood := Color("4b3524")
	var hand := Vector3(0, -0.62, 0)
	match weapon:
		"sword":
			var sword := _pivot(_arms[1], hand)
			sword.rotation.x = -PI / 2 + 0.2
			_cone(sword, 0.005, 0.045, 1.05, Vector3(0, 0.62, 0), steel).scale.z = 0.3
			_cone(sword, 0.14, 0.14, 0.04, Vector3(0, 0.1, 0), wood).scale.z = 0.3
			_cone(sword, 0.022, 0.022, 0.24, Vector3(0, -0.02, 0), wood)
		"club":
			var club := _pivot(_arms[1], hand)
			club.rotation.x = -PI / 2 + 0.2
			_cone(club, 0.09, 0.03, 0.85, Vector3(0, 0.32, 0), wood)
		"daggers":
			for arm in _arms:
				var dagger := _pivot(arm, hand)
				dagger.rotation.x = -PI / 2 + 0.2
				_cone(dagger, 0.003, 0.032, 0.4, Vector3(0, 0.25, 0), steel).scale.z = 0.35
				_cone(dagger, 0.018, 0.018, 0.14, Vector3.ZERO, wood)
				_melee_weapons.append(dagger)
			_bow = _pivot(_arms[0], hand)
			for side: float in [-1.0, 1.0]:
				var half := _cone(_bow, 0.012, 0.024, 0.6, Vector3(side * 0.27, 0, 0.06), wood)
				half.rotation = Vector3(0, -side * 0.35, -side * PI / 2)
			_bow.hide()
		"crossbow":
			var crossbow := _pivot(_arms[1], hand)
			_cone(crossbow, 0.03, 0.04, 0.6, Vector3(0, -0.15, 0), wood)
			var limbs := _cone(crossbow, 0.02, 0.02, 0.7, Vector3(0, -0.4, 0), steel)
			limbs.rotation.z = PI / 2


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	parent.add_child(node)
	return node


func _cone(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 0
	return _add_mesh(parent, mesh, pos, color)


func _ball(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	return _add_mesh(parent, mesh, pos, color)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	_meshes.append(instance)
	return instance
