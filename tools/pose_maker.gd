extends Node
## The work of tools/make_poses.gd (see there).

const LIBRARY := "res://assets/characters/animations.res"
const PREFIX := "TwoHand_"
## Ready pose: where the right fist holds the haft, and which way the blade points.
const GRIP := Vector3(-0.02, 1.0, 0.32)
const BLADE := Vector3(0.12, 0.6, 0.8)
## One-handed attacks made two-handed. The swing keeps its timing and blade
## angles; the right fist comes a little towards the middle of the chest. At
## the far ends of a swing the left hand lets go (PoseModifier.LET_GO).
const ATTACKS: Array[String] = ["Sword_Regular_A", "Sword_Regular_B", "Sword_Attack"]
const TOWARDS_MIDDLE := 0.6
const FPS := 30.0
## Part of the left arm's length used to hold the haft in the ready pose.
const LEFT_REACH := 0.93
## Where the right elbow points: down, out and a little back from the arm.
const ELBOW_POLE := Vector3(-0.35, -0.45, -0.1)
const ARMS: Array[String] = ["upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l"]

var _model: CharacterModel
var _skeleton: Skeleton3D
var _target: Marker3D
var _pole: Marker3D
var _library: AnimationLibrary
var _idle := ""
## Jobs: [name, source clip, frames]; results: name -> frame -> bone -> rotation.
var _jobs: Array = []
var _job := 0
var _frame := -1
var _results: Dictionary = {}
var _weapon_in_hand: Transform3D


func _ready() -> void:
	var gear := Items.starting_equipment("warrior")
	gear.weapon = Items.create("great_sword")
	var look := Items.look("warrior", gear)
	_idle = look.get("idle", "Idle_Loop")
	var model: Array = look.weapon_model
	_weapon_in_hand = WeaponGrip.weapon_in_hand(model[0], model[1])
	_model = CharacterModel.new()
	add_child(_model)
	_model.build(look)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	var tree: AnimationTree = _model.find_children("*", "AnimationTree", true, false)[0]
	tree.active = false
	_library = load(LIBRARY)
	_jobs.append([PREFIX + "Ready", _idle, 1])
	for clip in ATTACKS:
		_jobs.append([PREFIX + clip, clip, int(ceil(_library.get_animation(clip).length * FPS)) + 1])
	_add_right_arm()
	_skeleton.skeleton_updated.connect(_read)


## Right arm on the weapon, solved before PoseModifier so that the left hand
## (placed by the model's own grip IK) follows the solved right hand.
func _add_right_arm() -> void:
	_target = Marker3D.new()
	_target.name = "MakerTarget"
	_target.top_level = true
	_skeleton.add_child(_target)
	_pole = Marker3D.new()
	_pole.name = "MakerPole"
	_pole.top_level = true
	_skeleton.add_child(_pole)
	var reach := TwoBoneIK3D.new()
	reach.setting_count = 1
	reach.set_root_bone_name(0, "upperarm_r")
	reach.set_middle_bone_name(0, "lowerarm_r")
	reach.set_end_bone_name(0, "hand_r")
	reach.set_target_node(0, NodePath("../MakerTarget"))
	reach.set_pole_node(0, NodePath("../MakerPole"))
	_skeleton.add_child(reach)
	_skeleton.move_child(reach, 0)
	var turn := CopyTransformModifier3D.new()
	turn.setting_count = 1
	turn.set_apply_bone_name(0, "hand_r")
	turn.set_reference_type(0, BoneConstraint3D.REFERENCE_TYPE_NODE)
	turn.set_reference_node(0, NodePath("../MakerTarget"))
	turn.set_copy_position(0, false)
	turn.set_copy_rotation(0, true)
	turn.set_copy_scale(0, false)
	_skeleton.add_child(turn)
	_skeleton.move_child(turn, 1)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame >= _jobs[_job][2]:
		_job += 1
		_frame = 0
		if _job >= _jobs.size():
			_save()
			return
	var job: Array = _jobs[_job]
	_pose_source(_library.get_animation(job[1]), _frame / FPS)
	var right: Transform3D
	if job[1] == _idle:
		right = _within_left_reach(_weapon_frame(GRIP, BLADE) * WeaponGrip.hand_on_weapon(false, 0.0))
	else:
		right = _two_handed(_skeleton.get_bone_global_pose(_skeleton.find_bone("hand_r")))
	var to_world := _skeleton.global_transform
	_target.global_transform = to_world * right
	var shoulder := _bone("upperarm_r")
	_pole.global_position = to_world * ((shoulder + right.origin) * 0.5 + ELBOW_POLE)


## Bones of the source clip at a time, without the animation tree.
func _pose_source(animation: Animation, time: float) -> void:
	for track in animation.get_track_count():
		var bone := _skeleton.find_bone(animation.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match animation.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				_skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(track, time))
			Animation.TYPE_POSITION_3D:
				_skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(track, time))


func _bone(bone_name: String) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name)).origin


## Right hand moved back towards the left shoulder until the left hand can
## hold the haft too (checked for the war axe, whose hands are farthest apart).
func _within_left_reach(right: Transform3D) -> Transform3D:
	var shoulder := _bone("upperarm_l")
	var arm := _bone("lowerarm_l").distance_to(shoulder) + _bone("hand_l").distance_to(_bone("lowerarm_l"))
	var off_hand := WeaponGrip.off_hand("axe", 1.25)
	for i in 8:
		var left := (right * off_hand).origin
		var too_far := left.distance_to(shoulder) - arm * LEFT_REACH
		if too_far <= 0.0:
			break
		right.origin += (shoulder - left).normalized() * too_far
	return right


## Weapon with its blade along `blade`, edge forward and down, held at `grip`.
static func _weapon_frame(grip: Vector3, blade: Vector3) -> Transform3D:
	blade = blade.normalized()
	var edge := Vector3.RIGHT.cross(blade).normalized()
	var weapon := Basis(-edge, blade, (-edge).cross(blade))
	return Transform3D(weapon, grip)


## Right hand of a one-handed swing moved a little towards the middle: the
## weapon keeps its angle.
func _two_handed(hand: Transform3D) -> Transform3D:
	var right_shoulder := _bone("upperarm_r")
	var left_shoulder := _bone("upperarm_l")
	var middle := (right_shoulder + left_shoulder) * 0.5
	var side := (left_shoulder - right_shoulder).normalized()
	hand.origin -= side * (hand.origin - middle).dot(side) * TOWARDS_MIDDLE
	return hand


func _read() -> void:
	if _frame < 0 or _job >= _jobs.size():
		return
	var name: String = _jobs[_job][0]
	if not _results.has(name):
		_results[name] = {}
	var pose := {}
	for bone_name in ARMS:
		pose[bone_name] = _skeleton.get_bone_pose_rotation(_skeleton.find_bone(bone_name))
	_results[name][_frame] = pose


func _save() -> void:
	for job: Array in _jobs:
		var animation: Animation
		if job[1] == _idle:
			animation = Animation.new()
			animation.length = 1.0
			animation.loop_mode = Animation.LOOP_LINEAR
		else:
			# The body of the source clip stays, the arms are replaced.
			animation = _library.get_animation(job[1]).duplicate(true)
			for track in range(animation.get_track_count() - 1, -1, -1):
				if animation.track_get_path(track).get_concatenated_subnames() in ARMS \
						and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
					animation.remove_track(track)
		var frames: Dictionary = _results[job[0]]
		for bone_name in ARMS:
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("Skeleton3D:" + bone_name))
			for frame: int in frames:
				animation.rotation_track_insert_key(track, minf(frame / FPS, animation.length), frames[frame][bone_name])
		if _library.has_animation(job[0]):
			_library.remove_animation(job[0])
		_library.add_animation(job[0], animation)
		print("made ", job[0], " (", frames.size(), " frames)")
	ResourceSaver.save(_library, LIBRARY, ResourceSaver.FLAG_COMPRESS)
	get_tree().quit()
