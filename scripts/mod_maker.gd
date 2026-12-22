class_name ModMaker
extends RefCounted
## The logic behind the in-game mod maker: which settings each kind of content has (built from the
## same schemas the game validates with), and writing/exporting mods into user://mods. It writes the
## exact same .cfg files a modder would write by hand.

const N := TYPE_FLOAT
const S := TYPE_STRING
const B := TYPE_BOOL
const C := TYPE_COLOR
const V := TYPE_VECTOR3
const KIND_NAMES := {"weapons": "Weapon", "characters": "Character", "enemies": "Enemy", "arenas": "Arena", "glory": "Glory kill", "loadouts": "Loadout"}
## Settings the form cannot show (they are kept as they are in the template).
const HIDDEN := ["boxes", "pads", "moves"]
const OPTIONS := {
	"slot": ["melee", "gun"], "blade_axis": ["-z", "+z", "+y", "-y", "+x", "-x"],
	"style": ["combo", "stab", "wide", "overhead"], "base": ["basic", "heavy", "crawler"],
	"type": ["default", "whirlwind", "blast", "none"], "rig": ["", "humanoid"],
	"weapon": ["any", "melee", "gun"], "zone": ["any", "head", "torso", "legs", "arm"],
	"approach": ["any", "front", "behind", "air"], "gore": ["none", "head", "arm", "leg", "legs", "gut", "halve", "crush", "cleave"],
	"look": ["auto", "head", "torso", "legs"], "melee_style": ["any", "combo", "stab", "wide", "overhead"],
}
const FILE_FILTERS := {"preview": "*.png, *.jpg ; Picture for the card", "model": "*.glb, *.gltf ; 3D model", "floor_texture": "*.png, *.jpg ; Image", "sky_image": "*.png, *.jpg, *.webp ; Panorama image"}

## Set by "Test now" for an enemy: only that one spawns (not saved, cleared on the menu).
static var test_enemy := ""

# [section, key, type, default, min, max]; null default = off unless switched on.
const WEAPON_FIELDS := [
	["weapon", "name", S, ""], ["weapon", "description", S, ""], ["weapon", "slot", S, "melee"],
	["weapon", "model", S, ""], ["weapon", "model_scale", N, 1.0, 0.01, 20.0], ["weapon", "blade_axis", S, "-z"],
	["stats", "damage", N, 10, 1, 500], ["stats", "cooldown", N, 0.5, 0.05, 10.0], ["stats", "range", N, 2.5, 0.5, 12.0],
	["stats", "arc_degrees", N, 50.0, 1.0, 360.0], ["stats", "knockback", N, 5.0, 0.0, 60.0],
	["melee", "style", S, "combo"], ["melee", "two_handed", B, true], ["melee", "length", N, 0.8, 0.2, 3.0], ["melee", "off_hand", N, 0.09, -1.0, 1.0],
	["feel", "windup", N, 1.0, 0.3, 8.0], ["feel", "strike", N, 1.0, 0.3, 8.0], ["feel", "recovery", N, 1.0, 0.3, 8.0],
	["feel", "shake", N, 1.0, 0.0, 4.0], ["feel", "hitstop", N, 1.0, 0.0, 4.0], ["feel", "pitch", N, 1.0, 0.2, 3.0],
	["gun", "speed", N, 170.0, 10.0, 400.0], ["gun", "pellets", N, 1, 1, 40], ["gun", "spread_degrees", N, 0.0, 0.0, 45.0],
	["gun", "auto_fire", B, false], ["gun", "recoil", N, 0.0, 0.0, 50.0], ["gun", "color", C, Color(1, 0.85, 0.4, 1)],
	["special", "type", S, "default"], ["special", "cooldown", N, 4.0, 0.5, 60.0], ["special", "damage", N, 30, 1, 500],
	["special", "range", N, 3.5, 0.5, 12.0], ["special", "knockback", N, 14.0, 0.0, 60.0],
]

static func fields(kind: String) -> Array:
	if kind == "weapons":
		return WEAPON_FIELDS
	var out := []
	for key in ContentDefs.SCHEMA[kind]:
		if HIDDEN.has(key):
			continue
		var e: Array = ContentDefs.SCHEMA[kind][key]
		var row := [e[0], key, e[1], e[2]]
		if e.size() > 4:
			row.append_array([e[3], e[4]])
		out.append(row)
	return out

## [value, label] pairs for a setting that picks from what is installed (empty = a free text box).
static func options_for(key: String) -> Array:
	var out := []
	match key:
		"character":
			for d in ContentDefs.all("characters").values():
				out.append([d["id"], d["name"]])
		"arena":
			out.append(["", "Open field (from theme)"])
			for d in ContentDefs.all("arenas").values():
				out.append([d["id"], d["name"]])
		"melee", "gun":
			if ContentDefs.SCHEMA["loadouts"].has(key):
				out.append(["", "(leave as chosen)"])
				for id in WeaponDefs.ids_for_slot(key):
					out.append([id, WeaponDefs.get_def(id)["name"]])
		"theme":
			out.append(["", "(leave as chosen)"])
			for id in ThemeLoader.list_themes():
				out.append([id, ThemeLoader.read_info(id)["name"]])
		_:
			if OPTIONS.has(key):
				for v in OPTIONS[key]:
					out.append([v, v if v != "" else "(none)"])
	return out

static func folder_for(kind: String) -> String:
	return kind

## "My Cool Mod!" -> "my_cool_mod"
static func slug(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out if out != "" else "my_mod"

static func mod_dir(mod_slug: String) -> String:
	return ModRegistry.user_mods_dir().path_join(mod_slug)

## Everything the template's .cfg says, as "section/key" -> value (hidden keys included).
static func load_values(source: String) -> Dictionary:
	var out := {}
	var cfg := ConfigFile.new()
	if source == "" or cfg.load(source) != OK:
		return out
	for section in cfg.get_sections():
		for key in cfg.get_section_keys(section):
			out["%s/%s" % [section, key]] = cfg.get_value(section, key)
	return out

static func templates(kind: String) -> Array:
	var out := []
	var defs: Array = WeaponDefs.all().values() if kind == "weapons" else ContentDefs.all(kind).values()
	for d in defs:
		out.append({"id": d["id"], "name": d["name"], "source": d["source"]})
	return out

static func _same(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b

## The .cfg to write: only what differs from the defaults, plus anything the form cannot show.
static func build_cfg(kind: String, values: Dictionary) -> ConfigFile:
	var cfg := ConfigFile.new()
	var known := {}
	for f in fields(kind):
		known["%s/%s" % [f[0], f[1]]] = f
	for path in values:
		var v = values[path]
		if v == null:
			continue
		if known.has(path):
			var f: Array = known[path]
			if f[1] != "name" and f[3] != null and _same(v, f[3]):
				continue
			if f[2] == N and f[3] is int and v is float and is_equal_approx(v, roundf(v)):
				v = int(v)
		var parts: PackedStringArray = path.split("/")
		cfg.set_value(parts[0], parts[1], v)
	return cfg

## Creates or updates the mod folder, writes the item and rescans. Returns
## {ok, mod_id, item_id, problems}.
static func save(mod_name: String, author: String, kind: String, item_name: String, values: Dictionary) -> Dictionary:
	var mod_slug := slug(mod_name)
	var item_slug := slug(item_name)
	ensure_mod(mod_slug, mod_name, author)
	var dir := mod_dir(mod_slug).path_join(folder_for(kind))
	DirAccess.make_dir_recursive_absolute(dir)
	var v := values.duplicate()
	v[("weapon" if kind == "weapons" else _name_section(kind)) + "/name"] = item_name
	var err := build_cfg(kind, v).save(dir.path_join(item_slug + ".cfg"))
	ModelLoader.clear_cache()
	ModRegistry.rescan()
	var m := ModRegistry.by_id(mod_slug)
	var problems: Array = m.get("problems", ["the mod was not found after saving"])
	return {"ok": err == OK and not m.is_empty() and m["valid"], "mod_id": mod_slug, "item_id": "%s/%s" % [mod_slug, item_slug], "problems": problems}

static func _name_section(kind: String) -> String:
	return str(ContentDefs.SCHEMA[kind]["name"][0])

static func ensure_mod(mod_slug: String, mod_name: String, author: String) -> void:
	var dir := mod_dir(mod_slug)
	DirAccess.make_dir_recursive_absolute(dir)
	var cfg := ConfigFile.new()
	cfg.load(dir.path_join("mod.cfg"))
	cfg.set_value("mod", "id", mod_slug)
	cfg.set_value("mod", "name", mod_name)
	cfg.set_value("mod", "author", author)
	cfg.set_value("mod", "version", cfg.get_value("mod", "version", "1.0"))
	cfg.set_value("mod", "license", cfg.get_value("mod", "license", "CC0-1.0"))
	cfg.set_value("mod", "api", GameInfo.MOD_API)
	cfg.set_value("mod", "description", cfg.get_value("mod", "description", "Made with the Yarost mod maker."))
	cfg.save(dir.path_join("mod.cfg"))

## Copies a model or image into the mod, next to the item files. Returns the file name to write
## in the .cfg, or "" if the file is not allowed.
static func import_file(mod_slug: String, kind: String, source: String) -> String:
	if not ModRegistry.extension_allowed(source) or not FileAccess.file_exists(source):
		return ""
	var dir := mod_dir(mod_slug).path_join(folder_for(kind))
	DirAccess.make_dir_recursive_absolute(dir)
	var file := source.get_file()
	return file if DirAccess.copy_absolute(source, dir.path_join(file)) == OK else ""

## Makes the item the one used on the next run.
static func use_for_test(kind: String, item_id: String) -> void:
	test_enemy = ""
	GloryKills.forced = ""
	match kind:
		"weapons":
			GameSettings.loadout[str(WeaponDefs.get_def(item_id).get("slot", "melee"))] = item_id
		"characters":
			GameSettings.loadout["character"] = item_id
		"arenas":
			GameSettings.loadout["arena"] = item_id
		"enemies":
			test_enemy = item_id
		"glory":
			GloryKills.forced = item_id
		"loadouts":
			ContentDefs.apply_loadout(ContentDefs.get_def("loadouts", item_id))
	GameSettings.save_settings()

## A zip other people can drop into their mods folder. Returns its path ("" on failure).
static func export_zip(mod_slug: String) -> String:
	var m := ModRegistry.by_id(mod_slug)
	var dir := mod_dir(mod_slug)
	if m.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return ""
	var out_dir := "user://exports"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := "%s/%s-%s.zip" % [out_dir, mod_slug, m["version"]]
	var zip := ZIPPacker.new()
	if zip.open(path) != OK:
		return ""
	var stack: Array[String] = [""]
	while not stack.is_empty():
		var rel: String = stack.pop_back()
		var here := dir.path_join(rel) if rel != "" else dir
		for sub in DirAccess.get_directories_at(here):
			stack.append(rel.path_join(sub) if rel != "" else sub)
		for f in DirAccess.get_files_at(here):
			var name := rel.path_join(f) if rel != "" else f
			zip.start_file(name)
			zip.write_file(FileAccess.get_file_as_bytes(dir.path_join(name)))
			zip.close_file()
	zip.close()
	return ProjectSettings.globalize_path(path)
