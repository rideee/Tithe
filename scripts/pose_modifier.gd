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
## Two-handed grip: the left wrist sits this far below the right one along the weapon.
const LEFT_HAND_BELOW := 0.15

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
## Turn of the weapon in the right hand around the hand's X axis.
var weapon_turn := PI / 2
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
	elif two_hands and aim < 0.5 and guard < 0.01:
		_hold_with_both(skeleton)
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
	for bone in hidden_bones:
		skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)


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
		var along := (pose.basis * Vector3(0, cos(weapon_turn), sin(weapon_turn))).normalized()
		var direction: Vector3 = pose_table[bone_name].normalized().rotated(Vector3.UP, twist)
		pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(along, direction), weight)) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


## Simple two-bone reach: the left arm bends so that its hand lands on the grip.
func _hold_with_both(skeleton: Skeleton3D) -> void:
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("hand_r"))
	var along := (right.basis * Vector3(0, cos(weapon_turn), sin(weapon_turn))).normalized()
	# The wrist sits below the right one, so the left palm closes on the grip.
	var target := right.origin - along * LEFT_HAND_BELOW
	var upper := skeleton.find_bone("upperarm_l")
	var lower := skeleton.find_bone("lowerarm_l")
	var hand := skeleton.find_bone("hand_l")
	var shoulder := skeleton.get_bone_global_pose(upper)
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var wrist := skeleton.get_bone_global_pose(hand).origin
	var upper_length := shoulder.origin.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	var reach := target - shoulder.origin
	var distance := clampf(reach.length(), 0.01, upper_length + lower_length - 0.001)
	var toward := reach.normalized()
	# The elbow keeps bending the way it already points, or down.
	var pole := (elbow - shoulder.origin) - toward * (elbow - shoulder.origin).dot(toward)
	pole = pole.normalized() if pole.length() > 0.001 else Vector3.DOWN
	var cosine := clampf((upper_length * upper_length + distance * distance - lower_length * lower_length) / (2.0 * upper_length * distance), -1.0, 1.0)
	var angle := acos(cosine)
	var upper_way := toward * cos(angle) + pole * sin(angle)
	shoulder.basis = Basis(Quaternion(shoulder.basis.y.normalized(), upper_way)) * shoulder.basis
	skeleton.set_bone_global_pose(upper, shoulder)
	var forearm := skeleton.get_bone_global_pose(lower)
	var lower_way := (target - forearm.origin).normalized()
	forearm.basis = Basis(Quaternion(forearm.basis.y.normalized(), lower_way)) * forearm.basis
	skeleton.set_bone_global_pose(lower, forearm)
	var palm := skeleton.get_bone_global_pose(hand)
	palm.basis = right.basis
	skeleton.set_bone_global_pose(hand, palm)
