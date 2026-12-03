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

## Chest rotation around the vertical axis, relative to the hips.
var twist := 0.0
## Extra rotation of the head relative to the chest.
var head_twist := 0.0
## 0 = animation only, 1 = fully aiming.
var aim := 0.0
var aim_pose: Dictionary = BOW_POSE
## 0 = no block, 1 = shield fully raised.
var guard := 0.0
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
