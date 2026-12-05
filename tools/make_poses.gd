extends SceneTree
## Bakes the poses that no animation pack has into the animation library, so
## they can be opened and adjusted in Godot's animation editor like any clip.
## Run after tools/prepare_assets.gd (which keeps the poses made here):
## godot --headless --path . -s tools/make_poses.gd
##
## TwoHand_*: a two-handed weapon in both hands. TwoHand_Ready holds it in
## front of the belly, blade forward and up; the attacks are the one-handed
## sword swings with the fists brought together on the haft. The weapon is
## placed in the space of the skeleton (facing +Z, right hand on -X), both
## arms reach it with Godot's TwoBoneIK3D, the hands turn by
## CopyTransformModifier3D, and the arm bones are read back as keys over the
## body of the source clip. The settings are at the top of tools/pose_maker.gd.


func _initialize() -> void:
	# The game's autoloads exist only once the tree runs, so the work is done
	# by a node whose script is compiled after them.
	var maker := Node.new()
	maker.set_script(load("res://tools/pose_maker.gd"))
	root.add_child.call_deferred(maker)
