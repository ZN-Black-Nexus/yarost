class_name ThemeLoader
extends RefCounted
## Loads the active theme pack from res://mods/<theme>/. Gameplay code never names a theme:
## it asks for a visual by generic id (enemy type_id, sky, ground) and gets a placeholder
## fallback when the pack does not provide one.

const MODS_DIR := "res://mods"
const ACTIVE_CONFIG := "res://mods/active_theme.cfg"
const REQUIRED_ANIMATIONS: Array[String] = ["idle", "walk", "attack", "death", "hurt"]
## Animation names per model slot. All optional at runtime; the validator reports gaps.
const PLAYER_ANIMATIONS: Array[String] = ["idle", "walk", "jump", "shoot", "melee", "hurt", "death"]
const WEAPON_ANIMATIONS: Array[String] = ["idle", "attack", "equip"]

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
	var n := theme_name if theme_name != "" else active_theme()
	var builtin := "%s/%s" % [MODS_DIR, n]
	if DirAccess.dir_exists_absolute(builtin):
		return builtin
	var mod := ModRegistry.by_id(n)
	return str(mod["dir"]) if not mod.is_empty() and mod["dir"] != "" else builtin

## Built-in packs plus enabled mods that carry a theme.
static func list_themes() -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(MODS_DIR):
		out.append(d)
	for m in ModRegistry.enabled_mods():
		if m["has_theme"]:
			out.append(m["id"])
	return out

## The built-in pack a theme builds on (`[info] base=`), or "" for a standalone theme.
static func base_dir(dir: String) -> String:
	var cfg := ConfigFile.new()
	cfg.load(dir + "/theme.cfg")
	var base := str(cfg.get_value("info", "base", ""))
	if base == "" or not base.is_valid_filename():
		return ""
	var path := "%s/%s" % [MODS_DIR, base]
	return path if path != dir and DirAccess.dir_exists_absolute(path) else ""

## theme.cfg of `dir`, laid over its base theme's so a mod only writes what it changes.
static func config(dir: String = "") -> ConfigFile:
	var d := dir if dir != "" else theme_dir()
	var out := ConfigFile.new()
	for part in [base_dir(d), d]:
		if part == "":
			continue
		var cfg := ConfigFile.new()
		if cfg.load(part + "/theme.cfg") != OK:
			continue
		for section in cfg.get_sections():
			for key in cfg.get_section_keys(section):
				out.set_value(section, key, cfg.get_value(section, key))
	return out

## Where a theme's asset lives: in the theme itself, else in its base.
static func find_file(file_name: String, dir: String = "") -> String:
	var d := dir if dir != "" else theme_dir()
	for part in [d, base_dir(d)]:
		if part == "":
			continue
		var path := "%s/%s" % [part, file_name]
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			return path
	return ""

## theme.cfg contents with defaults filled in.
static func read_info(theme_name: String = "") -> Dictionary:
	return read_info_dir(theme_dir(theme_name), theme_name)

static func read_info_dir(dir: String, theme_name: String = "") -> Dictionary:
	var cfg := config(dir)
	var raw_env := {}
	if cfg.has_section("environment"):
		for k in cfg.get_section_keys("environment"):
			raw_env[k] = cfg.get_value("environment", k)
	return {
		"env": raw_env,
		"fling_corpses": bool(cfg.get_value("info", "fling_corpses", false)),
		"name": cfg.get_value("info", "name", theme_name if theme_name != "" else active_theme()),
		"description": cfg.get_value("info", "description", ""),
		"author": cfg.get_value("info", "author", ""),
		"license": cfg.get_value("info", "license", ""),
		"sky": cfg.get_value("environment", "sky", ""),
		"ground_texture": cfg.get_value("environment", "ground_texture", ""),
		"ground_color": cfg.get_value("environment", "ground_color", ""),
		"ground_uv_scale": float(cfg.get_value("environment", "ground_uv_scale", 400.0)),
	}

## Gameplay numbers a theme may tune for a slot, from `[gameplay.<slot>]` in theme.cfg.
static func gameplay(slot: String) -> Dictionary:
	var cfg := config()
	var out := {}
	if cfg.has_section("gameplay." + slot):
		for k in cfg.get_section_keys("gameplay." + slot):
			out[k] = cfg.get_value("gameplay." + slot, k)
	return out

## A fresh instance of the enemy model for this type, or null (=> keep the placeholder).
## Convention: model origin at the feet, facing -Z.
static func enemy_model(type_id: String) -> Node3D:
	return model("enemies/" + type_id)

## Instance of <theme>/<slot>.tscn (e.g. "player/body", "weapons/gun") or null.
static func model(slot: String) -> Node3D:
	var own := theme_dir()
	for dir in [own, base_dir(own)]:
		if dir == "":
			continue
		for ext in ["tscn", "glb", "gltf"]:
			var path := "%s/%s.%s" % [dir, slot, ext]
			if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
				continue
			var inst := ModelLoader.load_scene(path)
			if inst == null:
				push_warning("Theme model failed to load: " + path)
				return null
			prepare_model(slot, inst, dir)
			return inst
	return null

## Loads an image-based texture from the theme folder; works for imported and raw files.
static func load_texture(file_name: String) -> Texture2D:
	if file_name == "":
		return null
	var full := file_name.begins_with("res://") or file_name.begins_with("user://") or file_name.is_absolute_path()
	var path := file_name if full else find_file(file_name)
	if path == "":
		path = "%s/%s" % [theme_dir(), file_name]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			return ImageTexture.create_from_image(img)
	push_warning("Theme texture not found: " + path)
	return null

## Applies the active theme to a world scene (expects children named Ground,
## WorldEnvironment, DirectionalLight3D, Player). Everything it changes is duplicated first:
## scene resources are shared between instances and must not leak into the next run.
## Sky, fog, ambient and sun. Only the keys present in `env` are changed; used by themes and arenas.
static func apply_environment(world: Node3D, env: Dictionary) -> void:
	var world_env := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun := world.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if world_env and world_env.environment:
		var e := world_env.environment.duplicate() as Environment
		world_env.environment = e
		var sky_tex := load_texture(str(env.get("sky", "")))
		if sky_tex:
			var pmat := PanoramaSkyMaterial.new()
			pmat.panorama = sky_tex
			var sky := Sky.new()
			sky.sky_material = pmat
			e.sky = sky
			e.background_mode = Environment.BG_SKY
		elif env.has("sky_top_color") or env.has("sky_horizon_color"):
			var mat := ProceduralSkyMaterial.new()
			mat.sky_top_color = env.get("sky_top_color", mat.sky_top_color)
			mat.sky_horizon_color = env.get("sky_horizon_color", mat.sky_horizon_color)
			mat.ground_horizon_color = env.get("sky_horizon_color", mat.ground_horizon_color)
			mat.ground_bottom_color = env.get("sky_top_color", mat.ground_bottom_color)
			var sky2 := Sky.new()
			sky2.sky_material = mat
			e.sky = sky2
			e.background_mode = Environment.BG_SKY
		if env.has("fog_enabled"):
			e.fog_enabled = bool(env["fog_enabled"])
		if env.has("fog_color"):
			e.fog_light_color = env["fog_color"]
		if env.has("fog_density"):
			e.fog_density = float(env["fog_density"])
		if env.has("ambient_color"):
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = env["ambient_color"]
		if env.has("ambient_energy"):
			e.ambient_light_energy = float(env["ambient_energy"])

	if sun:
		if env.has("sun_color"):
			sun.light_color = env["sun_color"]
		if env.has("sun_energy"):
			sun.light_energy = float(env["sun_energy"])
		if env.has("sun_rotation_degrees"):
			sun.rotation_degrees = env["sun_rotation_degrees"]

static func apply_to_world(world: Node3D) -> void:
	var info := read_info()
	var env: Dictionary = info["env"]
	var ground := world.get_node_or_null("Ground") as MeshInstance3D
	apply_environment(world, env)

	if ground:
		var mat3d := ground.get_surface_override_material(0) as StandardMaterial3D
		if mat3d:
			mat3d = mat3d.duplicate() as StandardMaterial3D
			ground.set_surface_override_material(0, mat3d)
			var tex := load_texture(str(env.get("ground_texture", "")))
			if tex:
				mat3d.albedo_texture = tex
				var s: float = info["ground_uv_scale"]
				mat3d.uv1_scale = Vector3(s, s, 1.0)
			if env.get("ground_color") is Color:
				mat3d.albedo_color = env["ground_color"]
		if bool(env.get("hide_default_ground", false)):
			world.remove_child(ground)
			ground.queue_free()

	# Optional level scene: extra geometry/props, its own floor and a PlayerSpawn marker.
	var level_file := str(env.get("level", ""))
	if level_file != "":
		var path := "%s/%s" % [theme_dir(), level_file]
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene == null:
			push_warning("Theme level failed to load: " + path)
		else:
			var level := scene.instantiate()
			level.name = "Level"
			world.add_child(level)
			var spawn := level.find_child("PlayerSpawn", true, false) as Node3D
			var player := world.get_node_or_null("Player") as Node3D
			if spawn and player:
				player.global_position = spawn.global_position

## Human-readable problems with a theme pack (empty = fine). Used by tests and modders.
static func validate_theme(theme_name: String) -> Array[String]:
	return validate_theme_dir(theme_dir(theme_name))

static func validate_theme_dir(dir: String) -> Array[String]:
	var problems: Array[String] = []
	if not FileAccess.file_exists(dir + "/theme.cfg"):
		problems.append("missing theme.cfg")
	var info := read_info_dir(dir)
	for key in ["sky", "ground_texture", "level"]:
		var file := str(info["env"].get(key, ""))
		if file != "" and find_file(file, dir) == "":
			problems.append("%s file not found: %s" % [key, file])
	for key in ["fog_color", "ambient_color", "sun_color", "sky_top_color", "sky_horizon_color", "ground_color"]:
		if info["env"].has(key) and not (info["env"][key] is Color):
			problems.append("%s must be a Color(...)" % key)
	if info["env"].has("level"):
		var lp := "%s/%s" % [dir, info["env"]["level"]]
		var ls := load(lp) as PackedScene if ResourceLoader.exists(lp) else null
		if ls == null:
			problems.append("level scene cannot be loaded")
	_validate_models(dir + "/enemies", REQUIRED_ANIMATIONS, problems, dir)
	_validate_models(dir + "/player", PLAYER_ANIMATIONS, problems, dir)
	_validate_models(dir + "/weapons", WEAPON_ANIMATIONS, problems, dir)
	return problems

static func _validate_models(models_dir: String, required: Array[String], problems: Array[String], dir: String = "") -> void:
	if not DirAccess.dir_exists_absolute(models_dir):
		return
	var folder := models_dir.get_file()
	for f in DirAccess.get_files_at(models_dir):
		if not (f.ends_with(".tscn") or f.ends_with(".glb") or f.ends_with(".gltf")):
			continue
		var inst: Node = ModelLoader.load_scene("%s/%s" % [models_dir, f])
		if inst == null:
			problems.append("%s/%s: cannot load" % [folder, f])
			continue
		var slot := "%s/%s" % [folder, f.get_basename()]
		var rig_cfg := ConfigFile.new()
		rig_cfg.load(dir + "/theme.cfg")
		var rig := str(rig_cfg.get_value("rig." + slot, "set", ""))
		if rig != "":
			if not ModelLoader.rig_exists(rig):
				problems.append("%s: unknown rig set '%s'" % [slot, rig])
			else:
				var missing := ModelLoader.missing_bones(inst, rig)
				if missing.size() > 0:
					problems.append("%s: skeleton does not match the '%s' rig (missing %d bones, e.g. %s)" % [slot, rig, missing.size(), missing[0]])
		prepare_model(slot, inst, dir)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap == null:
			problems.append("%s/%s: no AnimationPlayer (animations will be skipped)" % [folder, f])
		else:
			for a in required:
				if not has_anim(ap, a):
					problems.append("%s/%s: missing animation '%s'" % [folder, f, a])
		inst.free()

## --- Animation aliases -------------------------------------------------------------------
## Real-world models rarely use our animation names. theme.cfg can map ours to theirs:
##   [animations.enemies/basic]
##   walk="SkeletonArmature|Skeleton_Running"
## The map is stored on the model's AnimationPlayer; always play through the helpers below.

const LOOPING: Array[String] = ["idle", "walk", "stagger"]

static func read_aliases(slot: String, dir: String = "") -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load((dir if dir != "" else theme_dir()) + "/theme.cfg")
	var out := {}
	var section := "animations." + slot
	if cfg.has_section(section):
		for k in cfg.get_section_keys(section):
			out[k] = str(cfg.get_value(section, k))
	return out

## Attaches the alias map to the model's AnimationPlayer and sets loop modes
## (idle/walk loop, everything else plays once) so packs need no editing.
## A theme.cfg `[rig.<slot>] set="humanoid"` gives a glTF model the built-in humanoid
## animations (and sensible names/speeds for them) without the modder animating anything.
static func prepare_model(slot: String, inst: Node, dir: String = "") -> void:
	var cfg := ConfigFile.new()
	cfg.load((dir if dir != "" else theme_dir()) + "/theme.cfg")
	var rig := str(cfg.get_value("rig." + slot, "set", ""))
	if rig != "":
		ModelLoader.attach_rig(inst, rig)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var aliases := ModelLoader.rig_section("animations", rig, slot) if rig != "" else {}
	aliases.merge(read_aliases(slot, dir), true)
	ap.set_meta("aliases", aliases)
	var speeds := ModelLoader.rig_section("speeds", rig, slot) if rig != "" else {}
	if cfg.has_section("speeds." + slot):
		for k in cfg.get_section_keys("speeds." + slot):
			speeds[k] = float(cfg.get_value("speeds." + slot, k))
	ap.set_meta("speeds", speeds)
	for ours in ["idle", "walk", "attack", "hurt", "death", "jump", "shoot", "melee", "dash", "equip", "stagger", "glory"]:
		var real := resolve(ap, ours)
		if real != "":
			ap.get_animation(real).loop_mode = Animation.LOOP_LINEAR if ours in LOOPING else Animation.LOOP_NONE

## The model's real animation name for one of ours, or "" if it has none.
static func resolve(ap: AnimationPlayer, anim: String) -> String:
	if ap == null:
		return ""
	var aliases: Dictionary = ap.get_meta("aliases", {})
	var real: String = aliases.get(anim, anim)
	return real if ap.has_animation(real) else ""

static func has_anim(ap: AnimationPlayer, anim: String) -> bool:
	return resolve(ap, anim) != ""

## Plays (restarting finished/other animations, not one that is already running).
static func play(ap: AnimationPlayer, anim: String) -> bool:
	var real := resolve(ap, anim)
	if real == "":
		return false
	if ap.current_animation != real or not ap.is_playing():
		ap.play(real, -1, speed_of(ap, anim))
	return true

static func anim_length(ap: AnimationPlayer, anim: String) -> float:
	var real := resolve(ap, anim)
	return ap.get_animation(real).length / speed_of(ap, anim) if real != "" else 0.0

## Playback speed multiplier from theme.cfg [speeds.<slot>].
static func speed_of(ap: AnimationPlayer, anim: String) -> float:
	var speeds: Dictionary = ap.get_meta("speeds", {})
	return float(speeds.get(anim, 1.0))

static func is_playing(ap: AnimationPlayer, anim: String) -> bool:
	var real := resolve(ap, anim)
	return real != "" and ap.current_animation == real
