extends SceneTree
## Copies the needed Quaternius files into assets: shrinks textures,
## fixes broken texture names and builds one animation library.
## Usage: godot --headless --path . -s tools/prepare_assets.gd -- <folder with unpacked packs> [groups]
## Groups (comma separated: characters, nature, props, village) limit the work to
## those folders and skip photos and animations; the group "animations" builds
## only the animation library.

const TEXTURES := "res://assets/textures"
const CHARACTERS := "res://assets/characters"
const NATURE := "res://assets/nature"
const PROPS := "res://assets/props"
const VILLAGE := "res://assets/village"
const TEXTURE_SIZE := 1024
const PARTS: Array[String] = [
	"Superhero_Male_FullBody", "Superhero_Female_FullBody",
	"Hair_Beard", "Hair_Long", "Hair_SimpleParted",
	"Male_Peasant_Arms", "Male_Peasant_Body", "Male_Peasant_Feet", "Male_Peasant_Legs",
	"Male_Ranger_Acc_Pauldron", "Male_Ranger_Arms", "Male_Ranger_Body",
	"Male_Ranger_Feet_Boots", "Male_Ranger_Head_Hood", "Male_Ranger_Legs",
	"Female_Ranger_Acc_Pauldrons", "Female_Ranger_Arms", "Female_Ranger_Body",
	"Female_Peasant_Arms", "Female_Peasant_Body", "Female_Peasant_Feet", "Female_Peasant_Legs",
	"Female_Ranger_Feet", "Female_Ranger_Head_Hood", "Female_Ranger_Legs",
]
const NATURE_PARTS: Array[String] = [
	"Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5",
	"DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5",
	"TwistedTree_1", "TwistedTree_2", "TwistedTree_3",
	"Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3",
	"Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3",
	"Bush_Common", "Fern_1", "Plant_7", "Mushroom_Common",
	"Grass_Common_Short", "Grass_Common_Tall", "Grass_Wispy_Tall",
]
const PROP_PARTS: Array[String] = [
	"Sword_Bronze", "Axe_Bronze", "Shield_Wooden", "Scroll_1", "Barrel", "Crate_Wooden", "Chest_Wood", "Bench", "Stool",
	"Anvil_Log", "WeaponStand", "Stall_Cart_Empty", "Cauldron", "Torch_Metal", "Bag", "Workbench",
	"Anvil", "Whetstone", "Stall_Empty", "Barrel_Apples", "FarmCrate_Apple", "FarmCrate_Carrot", "Table_Large",
	"Banner_1", "Banner_2", "Lantern_Wall", "Shelf_Simple", "Dummy", "Bucket_Wooden_1", "Potion_1", "Potion_2",
]
## Pieces of houses from the Medieval Village MegaKit (2 m grid, walls 3 m high).
const VILLAGE_PARTS: Array[String] = [
	"Wall_Plaster_Straight", "Wall_Plaster_Window_Wide_Round", "Wall_Plaster_Door_Round",
	"Wall_UnevenBrick_Straight", "Wall_UnevenBrick_Window_Wide_Round", "Wall_UnevenBrick_Door_Round",
	"Corner_Exterior_Wood", "Corner_Exterior_Brick", "Door_1_Round", "Window_Wide_Round1",
	"WindowShutters_Wide_Round_Open", "Roof_RoundTiles_4x6", "Roof_RoundTiles_6x6", "Roof_RoundTiles_6x8",
	"Roof_Front_Brick4", "Roof_Front_Brick6", "Prop_Chimney", "Prop_WoodenFence_Single",
	"Prop_WoodenFence_Extension1", "Prop_Wagon", "Prop_Crate", "Floor_WoodDark",
]
## Photographed materials from ambientCG.
const PHOTO_TEXTURES: Array[String] = ["Ground037", "Ground106", "Rock030", "Bark012", "Fabric045"]
## Less saturated colours for a grim world.
const SATURATION := {NATURE: 0.4, PROPS: 0.5, CHARACTERS: 0.65, VILLAGE: 0.55}
const CLIPS := {
	"UAL1_Standard.glb": ["Idle_Loop", "Sword_Idle", "Jog_Fwd_Loop", "Roll", "Death01", "Sword_Attack", "Punch_Jab", "Punch_Cross",
			"Sitting_Idle_Loop", "Sitting_Talking_Loop", "Walk_Loop"],
	"UAL2_Standard.glb": ["Sword_Regular_A", "Sword_Regular_B"],
}

## The brown outfit suits the game better than the default green one.
const REPLACED_TEXTURES := {"T_Ranger_BaseColor.png": "T_Ranger_3_BaseColor.png"}

var _source := ""
var _done: Dictionary = {}


func _init() -> void:
	var source: String = OS.get_cmdline_user_args()[0]
	_source = source
	var groups := {CHARACTERS: PARTS, NATURE: NATURE_PARTS, PROPS: PROP_PARTS, VILLAGE: VILLAGE_PARTS}
	var only: PackedStringArray = OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray()
	if "animations" in only:
		_build_animations(source)
		quit()
		return
	for out: String in groups:
		if not only.is_empty() and not out.get_file() in only:
			continue
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
		_done.clear()
		for part: String in groups[out]:
			_copy_part(_find(source, part + ".gltf"), out)
	if not only.is_empty():
		quit()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEXTURES))
	for photo in PHOTO_TEXTURES:
		for kind: String in ["Color", "NormalGL"]:
			var file := "%s_1K-JPG_%s.jpg" % [photo, kind]
			DirAccess.copy_absolute(_find(source, file), TEXTURES.path_join("%s_%s.jpg" % [photo, kind]))
	_build_animations(source)
	quit()


func _copy_part(path: String, out: String) -> void:
	var folder := path.get_base_dir()
	var text := FileAccess.get_file_as_string(path)
	var data: Dictionary = JSON.parse_string(text)
	for buffer: Dictionary in data.buffers:
		var file: String = str(buffer.uri).uri_decode()
		DirAccess.copy_absolute(folder.path_join(file), out.path_join(file))
	for image: Dictionary in data.get("images", []):
		# The pack refers to some textures as "name_png.png", which do not exist.
		var wanted: String = str(image.uri).uri_decode().replace("_png.png", ".png")
		text = text.replace(str(image.uri), wanted.uri_encode())
		if _done.has(wanted):
			continue
		_done[wanted] = true
		var picture := Image.load_from_file(_texture_path(folder, wanted))
		if picture.get_width() > TEXTURE_SIZE:
			picture.resize(TEXTURE_SIZE, TEXTURE_SIZE * picture.get_height() / picture.get_width(), Image.INTERPOLATE_LANCZOS)
		if not ("Normal" in wanted or "ORM" in wanted or "Roughness" in wanted):
			picture.adjust_bcs(1.0, 1.0, SATURATION[out])
		picture.save_png(out.path_join(wanted))
	var target := FileAccess.open(out.path_join(path.get_file()), FileAccess.WRITE)
	target.store_string(text)
	print("copied ", path.get_file())


## Next to the model, or (village kit) in its Textures folder, with normals
## made for Godot preferred.
func _texture_path(folder: String, wanted: String) -> String:
	if REPLACED_TEXTURES.has(wanted):
		return _find(_source, REPLACED_TEXTURES[wanted])
	if FileAccess.file_exists(folder.path_join(wanted)):
		return folder.path_join(wanted)
	var textures := folder.get_base_dir().path_join("Textures")
	if "Normal" in wanted and FileAccess.file_exists(textures.path_join("Normals Godot-Unity").path_join(wanted)):
		return textures.path_join("Normals Godot-Unity").path_join(wanted)
	return textures.path_join(wanted)


func _build_animations(source: String) -> void:
	var library := AnimationLibrary.new()
	for file: String in CLIPS:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		document.append_from_file(_find(source, file), state)
		var scene := document.generate_scene(state)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		for clip: String in CLIPS[file]:
			var animation: Animation = player.get_animation(clip).duplicate(true)
			for track in animation.get_track_count():
				var bone := animation.track_get_path(track).get_concatenated_subnames()
				animation.track_set_path(track, NodePath("Skeleton3D:" + bone))
			animation.loop_mode = Animation.LOOP_LINEAR if clip.ends_with("Idle") or clip.ends_with("Loop") \
					else Animation.LOOP_NONE
			library.add_animation(clip, animation)
		scene.free()
	# Poses made by tools/make_poses.gd stay.
	var old_path := CHARACTERS.path_join("animations.res")
	if ResourceLoader.exists(old_path):
		var old: AnimationLibrary = load(old_path)
		for clip in old.get_animation_list():
			if clip.begins_with("TwoHand_"):
				library.add_animation(clip, old.get_animation(clip))
	ResourceSaver.save(library, old_path, ResourceSaver.FLAG_COMPRESS)
	print("animations: ", library.get_animation_list())


func _find(folder: String, file: String) -> String:
	if "Origin at 0" in folder:
		return ""
	if FileAccess.file_exists(folder.path_join(file)):
		return folder.path_join(file)
	for sub in DirAccess.get_directories_at(folder):
		var result := _find(folder.path_join(sub), file)
		if not result.is_empty():
			return result
	return ""
