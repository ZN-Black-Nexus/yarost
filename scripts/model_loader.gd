class_name ModelLoader
extends RefCounted
## Loads a model from a path at runtime: a packed scene (built-in content) or a glTF/GLB file
## (what mods ship, so nobody needs the Godot editor to make one).

const GLTF_EXTENSIONS: Array[String] = ["glb", "gltf"]

static var _templates := {}  # path -> PackedScene (null if unreadable)

static func load_scene(path: String) -> Node3D:
	var ext := path.get_extension().to_lower()
	if ext == "tscn" or ext == "scn":
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		return scene.instantiate() as Node3D if scene else null
	if not GLTF_EXTENSIONS.has(ext):
		push_warning("Unsupported model format: " + path)
		return null
	if not _templates.has(path):
		_templates[path] = _parse_gltf(path)
	var template: PackedScene = _templates[path]
	return template.instantiate() as Node3D if template else null

## Parses once into a PackedScene (a resource, so the cache never leaks nodes).
static func _parse_gltf(path: String) -> PackedScene:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		push_warning("Could not read model %s (error %d)" % [path, err])
		return null
	var root := doc.generate_scene(state) as Node3D
	if root == null:
		return null
	_own(root, root)
	var packed := PackedScene.new()
	err = packed.pack(root)
	root.free()
	return packed if err == OK else null

static func _own(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_own(c, owner)

static func clear_cache() -> void:
	_templates.clear()

## --- Rigs: shared animation sets -------------------------------------------------------------
## data/rigs/<set>.cfg names an animation library built for a standard skeleton, plus the default
## animation names and speeds per model slot. A mod model with that skeleton just says
## `[rig.enemies/basic] set="humanoid"` and gets all of it.

const RIG_DIR := "res://data/rigs"
static var _retargeted := {}  # "set|prefix" -> AnimationLibrary

static func _rig_cfg(set_name: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load("%s/%s.cfg" % [RIG_DIR, set_name])
	return cfg

static func rig_exists(set_name: String) -> bool:
	return set_name != "" and FileAccess.file_exists("%s/%s.cfg" % [RIG_DIR, set_name])

## Names/speeds for a slot: the set's entry for that exact slot, else for its kind
## ("enemy" for enemies/*, "player" for player/body).
static func rig_section(kind: String, set_name: String, slot: String) -> Dictionary:
	var cfg := _rig_cfg(set_name)
	var out := {}
	var generic := "enemy" if slot.begins_with("enemies/") else slot.get_slice("/", 0)
	for section in ["%s.%s" % [kind, generic], "%s.%s" % [kind, slot]]:
		if cfg.has_section(section):
			for k in cfg.get_section_keys(section):
				out[k] = cfg.get_value(section, k) if kind == "speeds" else str(cfg.get_value(section, k))
	return out

static func rig_bones(set_name: String) -> PackedStringArray:
	var lib := load(str(_rig_cfg(set_name).get_value("rig", "library", ""))) as AnimationLibrary
	var seen := {}
	if lib:
		for a in lib.get_animation_list():
			var anim := lib.get_animation(a)
			for t in anim.get_track_count():
				seen[str(anim.track_get_path(t).get_concatenated_subnames()).get_slice(":", 0)] = true
	return PackedStringArray(seen.keys())

## Names of bones a rig needs that the model's skeleton lacks.
static func missing_bones(inst: Node, set_name: String) -> PackedStringArray:
	var out := PackedStringArray()
	var sk := _skeleton_of(inst)
	if sk == null:
		return PackedStringArray(["(no skeleton)"])
	for b in rig_bones(set_name):
		if b != "" and sk.find_bone(b) < 0:
			out.append(b)
	return out

static func _skeleton_of(inst: Node) -> Skeleton3D:
	var found := inst.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## Gives the model an AnimationPlayer with the set's animations, re-aimed at its own skeleton.
static func attach_rig(inst: Node, set_name: String) -> bool:
	if not rig_exists(set_name):
		return false
	var sk := _skeleton_of(inst)
	if sk == null:
		return false
	var prefix := str(inst.get_path_to(sk))
	var key := "%s|%s" % [set_name, prefix]
	if not _retargeted.has(key):
		_retargeted[key] = _retarget(load(str(_rig_cfg(set_name).get_value("rig", "library", ""))) as AnimationLibrary, prefix)
	var lib: AnimationLibrary = _retargeted[key]
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		inst.add_child(ap)
		ap.root_node = NodePath("..")
	var target: AnimationLibrary = ap.get_animation_library("") if ap.has_animation_library("") else null
	if target == null:
		target = AnimationLibrary.new()
		ap.add_animation_library("", target)
	for a in lib.get_animation_list():
		if not target.has_animation(a):
			target.add_animation(a, lib.get_animation(a))
	return true

## Rig a model and give it the set's animation names, for definitions outside a theme.
static func prepare_rigged(inst: Node, set_name: String, slot: String) -> void:
	if not attach_rig(inst, set_name):
		return
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var aliases := rig_section("animations", set_name, slot)
	ap.set_meta("aliases", aliases)
	ap.set_meta("speeds", rig_section("speeds", set_name, slot))
	for ours in aliases:
		if ap.has_animation(aliases[ours]):
			ap.get_animation(aliases[ours]).loop_mode = Animation.LOOP_LINEAR if ours in ThemeLoader.LOOPING else Animation.LOOP_NONE

static func _retarget(source: AnimationLibrary, prefix: String) -> AnimationLibrary:
	var out := AnimationLibrary.new()
	if source == null:
		return out
	for a in source.get_animation_list():
		var anim := source.get_animation(a).duplicate() as Animation
		for t in anim.get_track_count():
			var path := anim.track_get_path(t)
			var subs := str(path.get_concatenated_subnames())
			if subs != "":
				anim.track_set_path(t, NodePath("%s:%s" % [prefix, subs]))
		out.add_animation(a, anim)
	return out
