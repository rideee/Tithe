extends SceneTree
## Copies the needed Quaternius files into assets/characters: shrinks textures,
## fixes broken texture names and builds one animation library.
## Usage: godot --headless --path . -s tools/prepare_characters.gd -- <folder with unpacked packs>

const OUT := "res://assets/characters"
const TEXTURE_SIZE := 1024
const PARTS: Array[String] = [
	"Superhero_Male_FullBody", "Superhero_Female_FullBody",
	"Hair_Beard", "Hair_SimpleParted",
	"Male_Peasant_Arms", "Male_Peasant_Body", "Male_Peasant_Feet", "Male_Peasant_Legs",
	"Male_Ranger_Acc_Pauldron", "Male_Ranger_Arms", "Male_Ranger_Body",
	"Male_Ranger_Feet_Boots", "Male_Ranger_Head_Hood", "Male_Ranger_Legs",
	"Female_Ranger_Arms", "Female_Ranger_Body",
	"Female_Ranger_Feet", "Female_Ranger_Head_Hood", "Female_Ranger_Legs",
]
const CLIPS := {
	"UAL1_Standard.glb": ["Idle_Loop", "Sword_Idle", "Jog_Fwd_Loop", "Roll", "Death01", "Sword_Attack"],
	"UAL2_Standard.glb": ["Sword_Regular_A", "Sword_Regular_B"],
}

## The brown outfit suits the game better than the default green one.
const REPLACED_TEXTURES := {"T_Ranger_BaseColor.png": "T_Ranger_3_BaseColor.png"}

var _source := ""
var _done: Dictionary = {}


func _init() -> void:
	var source: String = OS.get_cmdline_user_args()[0]
	_source = source
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for part in PARTS:
		_copy_part(_find(source, part + ".gltf"))
	_build_animations(source)
	quit()


func _copy_part(path: String) -> void:
	var folder := path.get_base_dir()
	var text := FileAccess.get_file_as_string(path)
	var data: Dictionary = JSON.parse_string(text)
	for buffer: Dictionary in data.buffers:
		var file: String = str(buffer.uri).uri_decode()
		DirAccess.copy_absolute(folder.path_join(file), OUT.path_join(file))
	for image: Dictionary in data.get("images", []):
		# The pack refers to some textures as "name_png.png", which do not exist.
		var wanted: String = str(image.uri).uri_decode().replace("_png.png", ".png")
		text = text.replace(str(image.uri), wanted.uri_encode())
		if _done.has(wanted):
			continue
		_done[wanted] = true
		var picture := Image.load_from_file(
				_find(_source, REPLACED_TEXTURES[wanted]) if REPLACED_TEXTURES.has(wanted) else folder.path_join(wanted))
		if picture.get_width() > TEXTURE_SIZE:
			picture.resize(TEXTURE_SIZE, TEXTURE_SIZE, Image.INTERPOLATE_LANCZOS)
		picture.save_png(OUT.path_join(wanted))
	var out := FileAccess.open(OUT.path_join(path.get_file()), FileAccess.WRITE)
	out.store_string(text)
	print("copied ", path.get_file())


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
	ResourceSaver.save(library, OUT.path_join("animations.res"), ResourceSaver.FLAG_COMPRESS)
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
