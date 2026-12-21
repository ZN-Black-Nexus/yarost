extends SceneTree
## Saves the animations of a rigged .glb as a standalone AnimationLibrary.
## Usage: godot --headless --path . -s res://tools/build_anim_library.gd -- <in.glb> <out.res>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load(args[0]) as PackedScene).instantiate()
	var ap := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var lib := ap.get_animation_library("").duplicate(true) as AnimationLibrary
	print("saved ", lib.get_animation_list().size(), " animations: ", error_string(ResourceSaver.save(lib, args[1], ResourceSaver.FLAG_COMPRESS)))
	scene.free()
	quit()
