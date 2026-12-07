class_name ThemeLoader
extends RefCounted
## Loads the active theme pack from res://mods/<theme>/. Gameplay code never names a theme:
## it asks for a visual by generic id (enemy type_id, sky, ground) and gets a placeholder
## fallback when the pack does not provide one.

const MODS_DIR := "res://mods"
const ACTIVE_CONFIG := "res://mods/active_theme.cfg"
const REQUIRED_ANIMATIONS: Array[String] = ["idle", "walk", "attack", "death", "hurt"]

## Tests (or a future theme picker) can force a theme without touching the config file.
static var active_override := ""

static func active_theme() -> String:
	if active_override != "":
		return active_override
	var cfg := ConfigFile.new()
	if cfg.load(ACTIVE_CONFIG) != OK:
		return "default"
	return str(cfg.get_value("theme", "active", "default"))

static func theme_dir(theme_name: String = "") -> String:
	return "%s/%s" % [MODS_DIR, theme_name if theme_name != "" else active_theme()]

static func list_themes() -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(MODS_DIR):
		out.append(d)
	return out

## theme.cfg contents with defaults filled in.
static func read_info(theme_name: String = "") -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(theme_dir(theme_name) + "/theme.cfg")
	return {
		"name": cfg.get_value("info", "name", theme_name if theme_name != "" else active_theme()),
		"description": cfg.get_value("info", "description", ""),
		"author": cfg.get_value("info", "author", ""),
		"license": cfg.get_value("info", "license", ""),
		"sky": cfg.get_value("environment", "sky", ""),
		"ground_texture": cfg.get_value("environment", "ground_texture", ""),
		"ground_color": cfg.get_value("environment", "ground_color", ""),
		"ground_uv_scale": float(cfg.get_value("environment", "ground_uv_scale", 400.0)),
	}

## A fresh instance of the enemy model for this type, or null (=> keep the placeholder).
## Convention: model origin at the feet, facing -Z.
static func enemy_model(type_id: String) -> Node3D:
	var path := "%s/enemies/%s.tscn" % [theme_dir(), type_id]
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Theme enemy model failed to load: " + path)
		return null
	return scene.instantiate() as Node3D

## Loads an image-based texture from the theme folder; works for imported and raw files.
static func load_texture(file_name: String) -> Texture2D:
	if file_name == "":
		return null
	var path := "%s/%s" % [theme_dir(), file_name]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			return ImageTexture.create_from_image(img)
	push_warning("Theme texture not found: " + path)
	return null

static func apply_to_world(ground: MeshInstance3D, world_env: WorldEnvironment) -> void:
	var info := read_info()
	var sky_tex := load_texture(info["sky"])
	if sky_tex and world_env and world_env.environment:
		var mat := PanoramaSkyMaterial.new()
		mat.panorama = sky_tex
		var sky := Sky.new()
		sky.sky_material = mat
		world_env.environment.sky = sky
		world_env.environment.background_mode = Environment.BG_SKY
	var mat3d := ground.get_surface_override_material(0) as StandardMaterial3D if ground else null
	if mat3d:
		var tex := load_texture(info["ground_texture"])
		if tex:
			mat3d.albedo_texture = tex
			var s: float = info["ground_uv_scale"]
			mat3d.uv1_scale = Vector3(s, s, 1.0)
		if info["ground_color"] is Color:
			mat3d.albedo_color = info["ground_color"]

## Human-readable problems with a theme pack (empty = fine). Used by tests and modders.
static func validate_theme(theme_name: String) -> Array[String]:
	var problems: Array[String] = []
	var dir := theme_dir(theme_name)
	if not FileAccess.file_exists(dir + "/theme.cfg"):
		problems.append("missing theme.cfg")
	var info := read_info(theme_name)
	for key in ["sky", "ground_texture"]:
		if info[key] != "" and not FileAccess.file_exists("%s/%s" % [dir, info[key]]):
			problems.append("%s file not found: %s" % [key, info[key]])
	var enemies_dir := dir + "/enemies"
	if DirAccess.dir_exists_absolute(enemies_dir):
		for f in DirAccess.get_files_at(enemies_dir):
			if not f.ends_with(".tscn"):
				continue
			var scene := load("%s/%s" % [enemies_dir, f]) as PackedScene
			if scene == null:
				problems.append("%s: cannot load" % f)
				continue
			var inst := scene.instantiate()
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap == null:
				problems.append("%s: no AnimationPlayer (animations will be skipped)" % f)
			else:
				for a in REQUIRED_ANIMATIONS:
					if not ap.has_animation(a):
						problems.append("%s: missing animation '%s'" % [f, a])
			inst.free()
	return problems
