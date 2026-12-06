class_name PoseModifier
extends SkeletonModifier3D
## Adjusts the animated pose: keeps the chest facing the target while the legs
## run elsewhere, raises bows and crossbows, and hides severed limbs.
## In skeleton space the character faces +Z and its right hand is on -X.

const BOW_POSE := {
	"upperarm_l": Vector3(0.15, 0.0, 1.0), "lowerarm_l": Vector3(0.0, 0.0, 1.0), "hand_l": Vector3(0.0, 0.0, 1.0),
	"upperarm_r": Vector3(-0.9, 0.05, 0.1), "lowerarm_r": Vector3(0.75, 0.05, 0.65),
}
const CROSSBOW_POSE := {
	"upperarm_r": Vector3(-0.1, -0.65, 0.6), "lowerarm_r": Vector3(0.25, 0.4, 0.85), "hand_r": Vector3(0.0, 0.0, 1.0),
	"upperarm_l": Vector3(-0.2, -0.35, 0.9), "lowerarm_l": Vector3(-0.35, 0.3, 0.9),
}

## Shield arm raised across the chest; the shield is strapped to the forearm.
const BLOCK_POSE := {
	"upperarm_l": Vector3(0.45, -0.35, 0.85), "lowerarm_l": Vector3(-0.85, 0.5, 0.35),
}

## Cyclone: the weapon arm stretched out, or both arms to the sides with two weapons.
const SPIN_ONE := {"upperarm_r": Vector3(-0.6, 0.05, 0.8), "lowerarm_r": Vector3(-0.5, 0.05, 0.86)}
const SPIN_TWO := {
	"upperarm_r": Vector3(-1.0, 0.05, 0.2), "lowerarm_r": Vector3(-1.0, 0.05, 0.1),
	"upperarm_l": Vector3(1.0, 0.05, 0.2), "lowerarm_l": Vector3(1.0, 0.05, 0.1),
}
## Where the blades point in the cyclone: outwards, a little ahead.
const SPIN_BLADES_ONE := {"hand_r": Vector3(-0.9, 0.1, 0.45)}
const SPIN_BLADES_TWO := {"hand_r": Vector3(-1.0, 0.1, 0.35), "hand_l": Vector3(1.0, 0.1, 0.35)}
## Where the left elbow points while both hands hold a weapon: down and out,
## from the middle between the shoulder and the hand (turned with the chest).
const ELBOW_POLE := Vector3(0.35, -0.45, -0.1)
## The left hand holds the haft up to this part of the arm's length from the
## shoulder and lets go fully at the second.
const LET_GO := [0.98, 1.15]
## Fingers of the left hand copy the right hand's grip.
const FINGERS := ["index_01", "index_02", "index_03", "middle_01", "middle_02", "middle_03", "pinky_01", "pinky_02", "pinky_03", "ring_01", "ring_02", "ring_03", "thumb_01", "thumb_02", "thumb_03"]

## Chest rotation around the vertical axis, relative to the hips.
var twist := 0.0
## Extra rotation of the head relative to the chest.
var head_twist := 0.0
## 0 = animation only, 1 = fully aiming.
var aim := 0.0
var aim_pose: Dictionary = BOW_POSE
## 0 = no block, 1 = shield fully raised.
var guard := 0.0
## 0..1 while spinning in the cyclone; `dual` when a weapon is in each hand.
var spin_arms := 0.0
var dual := false
## Two-handed weapon: the left hand holds the grip below the right one.
var two_hands := false
## Left hand pose in the space of the right hand, the IK targets and the IK
## modifiers that follow them (see CharacterModel._add_grip).
var _off_hand := Transform3D.IDENTITY
var _grip_target: Node3D
var _grip_pole: Node3D
var _grip_modifiers: Array = []
## 1 while not attacking, spinning or rolling: the weapons are carried, not swung.
var carry := 0.0
## Turn of the weapon in the right hand around the hand's X axis.
var weapon_turn := PI / 2
## One-handed swords and axes: the wrists of `tilted_hands` bend round the
## hand's X axis, so the blade leans while the weapon stays in the fist.
var blade_tilt := 0.0
var tilted_hands: Array[String] = []
## Hand that keeps the aimed weapon level.
var grip_hand := "hand_l"
var hidden_bones: Array[int] = []
## Lifts the body when the feet would sink: the animations were made for a
## person with slightly different legs.
var grounded := true


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if grounded:
		var lift := 0.0
		for bone_name: String in ["ball_l", "ball_r", "foot_l", "foot_r"]:
			var bone := skeleton.find_bone(bone_name)
			lift = maxf(lift, skeleton.get_bone_global_rest(bone).origin.y - skeleton.get_bone_global_pose(bone).origin.y)
		var pelvis := skeleton.find_bone("pelvis")
		var pose := skeleton.get_bone_global_pose(pelvis)
		pose.origin.y += lift
		skeleton.set_bone_global_pose(pelvis, pose)
	if absf(twist) > 0.01:
		var spine := skeleton.find_bone("spine_01")
		var pose := skeleton.get_bone_global_pose(spine)
		pose.basis = Basis(Vector3.UP, twist) * pose.basis
		skeleton.set_bone_global_pose(spine, pose)
	if absf(head_twist) > 0.01:
		var neck := skeleton.find_bone("neck_01")
		var pose := skeleton.get_bone_global_pose(neck)
		pose.basis = Basis(Vector3.UP, head_twist) * pose.basis
		skeleton.set_bone_global_pose(neck, pose)
	if absf(blade_tilt) > 0.001:
		for bone_name in tilted_hands:
			var bone := skeleton.find_bone(bone_name)
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, blade_tilt))
	if dual and not two_hands:
		_close_left_fist(skeleton)
	if aim > 0.01:
		for bone_name: String in aim_pose:
			var bone := skeleton.find_bone(bone_name)
			var pose := skeleton.get_bone_global_pose(bone)
			var direction: Vector3 = aim_pose[bone_name].normalized().rotated(Vector3.UP, twist)
			var turn := Quaternion(pose.basis.y.normalized(), direction)
			pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, aim)) * pose.basis
			skeleton.set_bone_global_pose(bone, pose)
	if spin_arms > 0.01:
		_bend(skeleton, SPIN_TWO if dual else SPIN_ONE, spin_arms)
		_point_blades(skeleton, SPIN_BLADES_TWO if dual else SPIN_BLADES_ONE, spin_arms)
	if guard > 0.01:
		for bone_name: String in BLOCK_POSE:
			var bone := skeleton.find_bone(bone_name)
			var pose := skeleton.get_bone_global_pose(bone)
			var direction: Vector3 = BLOCK_POSE[bone_name].normalized().rotated(Vector3.UP, twist)
			var turn := Quaternion(pose.basis.y.normalized(), direction)
			pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, guard)) * pose.basis
			skeleton.set_bone_global_pose(bone, pose)
	if aim > 0.5:
		var hand := skeleton.find_bone(grip_hand)
		var pose := skeleton.get_bone_global_pose(hand)
		var forward := Vector3.BACK.rotated(Vector3.UP, twist)
		pose.basis = Basis(forward.cross(Vector3.UP), forward, Vector3.UP)
		skeleton.set_bone_global_pose(hand, pose)
	_hold_with_both(skeleton)
	for bone in hidden_bones:
		skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)


func grip(off_hand: Transform3D, target: Node3D, pole: Node3D, modifiers: Array) -> void:
	_off_hand = off_hand
	_grip_target = target
	_grip_pole = pole
	_grip_modifiers = modifiers


func _bend(skeleton: Skeleton3D, pose_table: Dictionary, weight: float) -> void:
	for bone_name: String in pose_table:
		var bone := skeleton.find_bone(bone_name)
		var pose := skeleton.get_bone_global_pose(bone)
		var direction: Vector3 = pose_table[bone_name].normalized().rotated(Vector3.UP, twist)
		var turn := Quaternion(pose.basis.y.normalized(), direction)
		pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


## Turns the hands so that the weapons in them point the given way.
func _point_blades(skeleton: Skeleton3D, pose_table: Dictionary, weight: float) -> void:
	for bone_name: String in pose_table:
		var bone := skeleton.find_bone(bone_name)
		var pose := skeleton.get_bone_global_pose(bone)
		var direction: Vector3 = pose_table[bone_name].normalized().rotated(Vector3.UP, twist)
		pose.basis = _blend(pose.basis, _aimed_hand(skeleton, bone, direction), weight)
		skeleton.set_bone_global_pose(bone, pose)


## Hand turned so that its weapon points along `direction` while the hand stays
## as much in line with the forearm as the grip allows: no bent wrist.
func _aimed_hand(skeleton: Skeleton3D, bone: int, direction: Vector3) -> Basis:
	var pose := skeleton.get_bone_global_pose(bone)
	var prefer := (pose.origin - skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).origin).normalized()
	var blade_y := cos(weapon_turn)
	var blade_z := sin(weapon_turn)
	var way := direction.normalized()
	var side := prefer - way * prefer.dot(way)
	if side.length() < 0.001:
		side = pose.basis.x - way * pose.basis.x.dot(way)
	side = side.normalized()
	# The weapon lies in the hand's YZ plane: blade = Y * blade_y + Z * blade_z.
	var y := way * blade_y + side * sqrt(maxf(1.0 - blade_y * blade_y, 0.0))
	var z := (way - y * blade_y) / blade_z
	return Basis(y.cross(z), y, z).orthonormalized().scaled(pose.basis.get_scale())


static func _blend(from: Basis, to: Basis, weight: float) -> Basis:
	var scale := from.get_scale()
	var turn := from.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), weight)
	return Basis(turn).scaled(scale)


## Both hands on a two-handed weapon: the right hand holds it as animated, the
## IK modifiers after this one bring the left hand to its place on the haft.
func _hold_with_both(skeleton: Skeleton3D) -> void:
	if not _grip_target:
		return
	var weight := 0.0
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("hand_r"))
	var left := right * _off_hand
	var upper := skeleton.find_bone("upperarm_l")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	if two_hands and upper not in hidden_bones:
		weight = clampf((1.0 - spin_arms) * (1.0 - aim * 2.0) * (1.0 - guard * 4.0), 0.0, 1.0)
		# Where the haft swings out of comfortable reach (the far ends of a
		# swing), the left hand lets go and its arm moves as animated.
		var lower := skeleton.find_bone("lowerarm_l")
		var arm := skeleton.get_bone_rest(lower).origin.length() + skeleton.get_bone_rest(skeleton.find_bone("hand_l")).origin.length()
		weight *= 1.0 - smoothstep(arm * LET_GO[0], arm * LET_GO[1], shoulder.distance_to(left.origin))
	for modifier: SkeletonModifier3D in _grip_modifiers:
		modifier.influence = weight
	if weight <= 0.0:
		return
	var to_world := skeleton.global_transform
	_grip_target.global_transform = to_world * Transform3D(left.basis.orthonormalized(), left.origin)
	_grip_pole.global_position = to_world * ((shoulder + left.origin) * 0.5 + ELBOW_POLE.rotated(Vector3.UP, twist))
	if weight < 0.5:
		return
	_close_left_fist(skeleton)


## Mirrored copy of the closed right fingers (the clips hold the weapon in the
## right hand only, the left one is open).
func _close_left_fist(skeleton: Skeleton3D) -> void:
	for finger in FINGERS:
		var q := skeleton.get_bone_pose_rotation(skeleton.find_bone(finger + "_r"))
		skeleton.set_bone_pose_rotation(skeleton.find_bone(finger + "_l"), Quaternion(q.x, -q.y, -q.z, q.w))
