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
## While running, one-handed blades point ahead and down, away from the body,
## when the forearm points the middle way of its swing (RUN_FOREARMS).
const RUN_BLADES := {"hand_r": Vector3(-0.45, -0.3, 0.84), "hand_l": Vector3(0.45, -0.3, 0.84)}
const RUN_FOREARMS := {"hand_r": Vector3(-0.35, -0.6, 0.7), "hand_l": Vector3(0.35, -0.6, 0.7)}
## How much the blade follows the swinging forearm: the hand barely turns in the wrist.
const RUN_FOLLOW := 0.6
## The carried blade always leans this much down and out, clear of the head and legs.
const RUN_DOWN := 0.2
const RUN_OUT := 0.35
## Two-handed weapon held ready: the grip in front of the belly (from the chest
## bone), the blade up and ahead, both arms reaching for it.
const TWO_HAND_GRIP := Vector3(-0.04, -0.32, 0.4)
const TWO_HAND_BLADE := Vector3(0.12, 0.8, 0.58)
## Way the elbows bend in that grip: down and out.
const ELBOW_POLE := Vector3(0.6, -1.0, -0.2)
## Palm centre (where the haft goes) from the wrist, along the hand.
const PALM := 0.08
## Fingers of the left hand copy the right hand's grip.
const FINGERS := ["index_01", "index_02", "index_03", "middle_01", "middle_02", "middle_03", "pinky_01", "pinky_02", "pinky_03", "ring_01", "ring_02", "ring_03", "thumb_01", "thumb_02", "thumb_03"]
## Two-handed grip: distance of the left wrist from the right one along the weapon.
const LEFT_HAND_GAP := 0.12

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
## 1 while not attacking, spinning or rolling: the weapons are carried, not swung.
var carry := 0.0
## 0 standing .. 1 running.
var run := 0.0
## Hands holding a one-handed sword or axe.
var blade_hands: Array[String] = []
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
	elif carry * run > 0.01 and not blade_hands.is_empty():
		var blades := {}
		for hand in blade_hands:
			var bone := skeleton.find_bone(hand)
			var forearm := skeleton.get_bone_global_pose(bone).origin - skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).origin
			var swing := Quaternion(RUN_FOREARMS[hand].normalized(), forearm.normalized().rotated(Vector3.UP, -twist))
			var way: Vector3 = Quaternion.IDENTITY.slerp(swing, RUN_FOLLOW) * RUN_BLADES[hand].normalized()
			var out := -1.0 if hand == "hand_r" else 1.0
			way.y = minf(way.y, -RUN_DOWN)
			way.x = out * maxf(way.x * out, RUN_OUT)
			blades[hand] = way
		_point_blades(skeleton, blades, carry * run)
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


## Both hands on a two-handed weapon. While carried, the right hand brings the
## grip in front of the belly; the left hand always holds the haft above it.
func _hold_with_both(skeleton: Skeleton3D) -> void:
	var hand_r := skeleton.find_bone("hand_r")
	if carry > 0.01:
		var chest := skeleton.get_bone_global_pose(skeleton.find_bone("spine_03")).origin
		var grip := chest + TWO_HAND_GRIP.rotated(Vector3.UP, twist)
		var way := TWO_HAND_BLADE.normalized().rotated(Vector3.UP, twist)
		var wrist := grip - (grip - skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_r")).origin).normalized() * PALM
		_reach(skeleton, "_r", wrist, carry)
		var held := skeleton.get_bone_global_pose(hand_r)
		held.basis = _blend(held.basis, _aimed_hand(skeleton, hand_r, way), carry)
		skeleton.set_bone_global_pose(hand_r, held)
	var right := skeleton.get_bone_global_pose(hand_r)
	var along := (right.basis * Vector3(0, cos(weapon_turn), sin(weapon_turn))).normalized()
	# The left palm closes on the haft below the right one, nearer the pommel.
	var palm := right.origin + right.basis.y.normalized() * PALM - along * LEFT_HAND_GAP
	var shoulder_l := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_l")).origin
	var hand := skeleton.find_bone("hand_l")
	var wrist := palm - (palm - shoulder_l).normalized() * PALM
	# Twice: the turned hand moves its palm, so the wrist is corrected once.
	for i in 2:
		_reach(skeleton, "_l", wrist)
		var left := skeleton.get_bone_global_pose(hand)
		left.basis = _aimed_hand(skeleton, hand, along)
		skeleton.set_bone_global_pose(hand, left)
		wrist = palm - left.basis.y.normalized() * PALM
	# Mirrored copy of the closed right fingers.
	for finger in FINGERS:
		var q := skeleton.get_bone_pose_rotation(skeleton.find_bone(finger + "_r"))
		skeleton.set_bone_pose_rotation(skeleton.find_bone(finger + "_l"), Quaternion(q.x, -q.y, -q.z, q.w))


## Simple two-bone reach: the arm ("_r" or "_l") bends so that its wrist lands on the target.
func _reach(skeleton: Skeleton3D, side: String, target: Vector3, weight := 1.0) -> void:
	var upper := skeleton.find_bone("upperarm" + side)
	var lower := skeleton.find_bone("lowerarm" + side)
	var hand := skeleton.find_bone("hand" + side)
	var shoulder := skeleton.get_bone_global_pose(upper)
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var wrist := skeleton.get_bone_global_pose(hand).origin
	var upper_length := shoulder.origin.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	var reach := target - shoulder.origin
	var distance := clampf(reach.length(), 0.01, upper_length + lower_length - 0.001)
	var toward := reach.normalized()
	# The elbow bends down and out.
	var bend := ELBOW_POLE * Vector3(-1.0 if side == "_r" else 1.0, 1.0, 1.0)
	var pole := bend.rotated(Vector3.UP, twist)
	pole -= toward * pole.dot(toward)
	pole = pole.normalized() if pole.length() > 0.001 else Vector3.DOWN
	var cosine := clampf((upper_length * upper_length + distance * distance - lower_length * lower_length) / (2.0 * upper_length * distance), -1.0, 1.0)
	var angle := acos(cosine)
	var upper_way := toward * cos(angle) + pole * sin(angle)
	shoulder.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(shoulder.basis.y.normalized(), upper_way), weight)) * shoulder.basis
	skeleton.set_bone_global_pose(upper, shoulder)
	var forearm := skeleton.get_bone_global_pose(lower)
	var lower_way := (target - forearm.origin).normalized()
	forearm.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(forearm.basis.y.normalized(), lower_way), weight)) * forearm.basis
	skeleton.set_bone_global_pose(lower, forearm)
