class_name ContentDefs
extends RefCounted
## Characters, enemies and arenas: the same idea as weapons. Each is one .cfg (built-ins in
## res://data/<kind>/, mods in <mod>/<kind>/). SCHEMA is the single list of what can be written:
## it drives defaults, validation (and could drive an in-game editor later).
## Entry: key -> [section, type, default, min, max]. A null default means "leave as it is".

const KINDS: Array[String] = ["characters", "enemies", "arenas", "glory", "loadouts"]
const GLORY_WEAPONS := ["any", "melee", "gun"]
const GLORY_ZONES := ["any", "head", "torso", "legs", "arm"]
const GLORY_APPROACHES := ["any", "front", "behind", "air"]
const GLORY_STYLES := ["any", "combo", "stab", "wide", "overhead"]
const GLORY_GORE := ["none", "head", "arm", "leg", "legs", "gut", "halve", "crush", "cleave"]
const N := TYPE_FLOAT
const S := TYPE_STRING
const B := TYPE_BOOL
const C := TYPE_COLOR
const V := TYPE_VECTOR3
const A := TYPE_ARRAY
const SCHEMA := {
	"characters": {
		"name": ["character", S, ""], "description": ["character", S, ""],
		"model": ["character", S, ""], "rig": ["character", S, ""], "color": ["character", C, null],
		"height": ["body", N, 1.0, 0.4, 3.0], "width": ["body", N, 1.0, 0.5, 2.0],
		"speed": ["movement", N, 1.0, 0.3, 3.0], "jump": ["movement", N, 1.0, 0.3, 3.0],
		"air_jumps": ["movement", N, 0, 0, 20], "gravity": ["movement", N, 1.0, 0.2, 3.0],
		"dash_power": ["movement", N, 1.0, 0.0, 3.0], "dash_charges": ["movement", N, -1, -1, 20],
		"health": ["stats", N, 1.0, 0.1, 10.0], "damage": ["stats", N, 1.0, 0.1, 10.0],
		"wall_jump": ["abilities", B, false], "glide": ["abilities", B, false],
		"ground_pound": ["abilities", B, false], "pound_damage": ["abilities", N, 30, 1, 500],
		"pound_radius": ["abilities", N, 4.0, 1.0, 15.0],
		"regen": ["abilities", N, 0.0, 0.0, 50.0], "lifesteal": ["abilities", N, 0, 0, 100],
	},
	"enemies": {
		"name": ["enemy", S, ""], "base": ["enemy", S, "basic"], "model": ["enemy", S, ""],
		"rig": ["enemy", S, ""], "color": ["enemy", C, null], "scale": ["enemy", N, 1.0, 0.3, 5.0],
		"health": ["stats", N, null, 1, 5000], "speed": ["stats", N, null, 0.0, 20.0],
		"damage": ["stats", N, null, 0, 500], "attack_range": ["stats", N, null, 0.5, 8.0],
		"attack_cooldown": ["stats", N, null, 0.1, 20.0], "knockback_resist": ["stats", N, null, 0.0, 1.0],
		"glory_chance": ["stats", N, null, 0.0, 1.0],
		"weight": ["spawn", N, 1.0, 0.0, 100.0], "first_wave": ["spawn", N, 1, 1, 100],
		"only": ["spawn", B, false],
	},
	"loadouts": {
		"name": ["loadout", S, ""], "description": ["loadout", S, ""], "preview": ["loadout", S, ""],
		"character": ["pick", S, "soldier"], "arena": ["pick", S, ""], "melee": ["pick", S, ""],
		"gun": ["pick", S, ""], "theme": ["pick", S, ""],
	},
	"glory": {
		"name": ["glory", S, ""], "description": ["glory", S, ""],
		"weapon": ["match", S, "any"], "melee_style": ["match", S, "any"], "zone": ["match", S, "any"],
		"approach": ["match", S, "any"], "weight": ["match", N, 1.0, 0.0, 100.0],
		"gore": ["effect", S, "none"], "heal": ["effect", N, 1.0, 0.0, 5.0],
		"impact": ["timing", N, 0.25, 0.1, 2.0], "duration": ["timing", N, 0.85, 0.3, 4.0],
		"distance": ["timing", N, 1.05, 0.4, 3.0],
		"look": ["camera", S, "auto"], "crouch": ["camera", N, 0.0, 0.0, 1.0],
		"shake": ["camera", N, 0.85, 0.0, 2.0], "fov": ["camera", N, 10.0, -20.0, 30.0],
		"moves": ["motion", A, []],
	},
	"arenas": {
		"name": ["arena", S, ""], "description": ["arena", S, ""],
		"size": ["floor", N, 80.0, 20.0, 1000.0], "floor_color": ["floor", C, null],
		"floor_texture": ["floor", S, ""], "tile": ["floor", N, 5.0, 0.5, 100.0],
		"sky_image": ["sky", S, ""], "sky_top_color": ["sky", C, null], "sky_horizon_color": ["sky", C, null],
		"sun_color": ["light", C, null], "sun_energy": ["light", N, null, 0.0, 8.0],
		"sun_angle": ["light", V, null], "ambient_color": ["light", C, null],
		"ambient_energy": ["light", N, null, 0.0, 8.0], "fog_color": ["light", C, null],
		"fog_density": ["light", N, null, 0.0, 0.5],
		"height": ["walls", N, 6.0, 0.0, 60.0], "color": ["walls", C, Color(0.18, 0.16, 0.2)],
		"boxes": ["geometry", A, []], "pads": ["geometry", A, []], "model": ["geometry", S, ""],
		"player_spawn": ["geometry", V, Vector3.ZERO], "gravity": ["geometry", N, 1.0, 0.2, 3.0],
	},
}
## Keys naming a file next to the .cfg.
const FILE_KEYS := ["model", "floor_texture", "sky_image", "preview"]

static var _cache := {}
static var _generation := -1
static var _tinted := {}

static func all(kind: String) -> Dictionary:
	var gen := ModRegistry.current_generation()
	if gen != _generation:
		_cache = {}
		for k in KINDS:
			var out := {}
			var dir := "res://data/" + k
			for f in DirAccess.get_files_at(dir):
				if f.ends_with(".cfg"):
					var d := parse(k, "%s/%s" % [dir, f], f.get_basename(), "")
					if not d.is_empty():
						out[d["id"]] = d
			for mod in ModRegistry.enabled_mods():
				for d in mod["content"].get(k, []):
					out[d["id"]] = d
			_cache[k] = out
		_generation = gen
	return _cache[kind]

static func get_def(kind: String, id: String) -> Dictionary:
	return all(kind).get(id, {})

static func selected_character() -> Dictionary:
	var d := get_def("characters", str(GameSettings.loadout.get("character", "")))
	return d if not d.is_empty() else get_def("characters", "soldier")

## {} means "no arena": the theme's own world.
static func selected_arena() -> Dictionary:
	return get_def("arenas", str(GameSettings.loadout.get("arena", "")))

static func parse(kind: String, path: String, id: String, mod_dir: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var d := {"id": id, "kind": kind, "source": path, "mod_dir": mod_dir}
	for key in SCHEMA[kind]:
		var e: Array = SCHEMA[kind][key]
		var fallback = e[2]
		if cfg.has_section_key(e[0], key):
			d[key] = cfg.get_value(e[0], key)
		else:
			d[key] = fallback.duplicate() if fallback is Array else fallback
	if str(d["name"]) == "":
		d["name"] = id.get_file().capitalize()
	# Anything written that is not in the schema is a typo worth pointing out.
	var unknown: Array[String] = []
	for section in cfg.get_sections():
		for key in cfg.get_section_keys(section):
			if not SCHEMA[kind].has(key) or SCHEMA[kind][key][0] != section:
				unknown.append("[%s] %s" % [section, key])
	d["unknown"] = unknown
	return d

static func validate(d: Dictionary) -> Array[String]:
	var p: Array[String] = []
	var label := str(d["id"])
	for u in d["unknown"]:
		p.append("%s: unknown setting %s" % [label, u])
	for key in SCHEMA[d["kind"]]:
		var e: Array = SCHEMA[d["kind"]][key]
		var v = d[key]
		if v == null:
			continue
		var type_ok: bool = typeof(v) == e[1] or (e[1] == TYPE_FLOAT and typeof(v) == TYPE_INT)
		if not type_ok:
			p.append("%s: %s must be a %s" % [label, key, type_string(e[1])])
		elif e.size() > 4 and (v < e[3] or v > e[4]):
			p.append("%s: %s must be between %s and %s" % [label, key, e[3], e[4]])
	for key in FILE_KEYS:
		var file := str(d.get(key, ""))
		if file != "" and d["mod_dir"] != "":
			if not ModRegistry.safe_relative(file):
				p.append("%s: %s must stay inside the mod folder" % [label, key])
			elif not FileAccess.file_exists(file_path(d, key)):
				p.append("%s: file not found: %s" % [label, file])
	if d["kind"] == "enemies" and not ["basic", "heavy", "crawler"].has(d["base"]):
		p.append("%s: base must be basic, heavy or crawler" % label)
	if d.get("rig", "") != "" and not ModelLoader.rig_exists(str(d["rig"])):
		p.append("%s: unknown rig '%s'" % [label, d["rig"]])
	if d["kind"] == "glory":
		for pair in [["weapon", GLORY_WEAPONS], ["melee_style", GLORY_STYLES], ["zone", GLORY_ZONES], ["approach", GLORY_APPROACHES], ["gore", GLORY_GORE], ["look", ["auto", "head", "torso", "legs"]]]:
			if not (pair[1] as Array).has(str(d[pair[0]])):
				p.append("%s: %s must be one of %s" % [label, pair[0], pair[1]])
		if true:
			if (d["moves"] as Array).size() > 20:
				p.append("%s: at most 20 moves" % label)
			for m in d["moves"]:
				var ok: bool = m is Array and (m.size() == 1 or (m.size() >= 3 and m[1] is Vector3 and m[2] is Vector3)) and (m[0] is float or m[0] is int)
				if not ok or float(m[0]) < 0.0 or float(m[0]) > 3.0:
					p.append("%s: each move is [seconds] or [seconds, Vector3(position), Vector3(rotation degrees), \"ease\"]" % label)
					break
			if float(d["impact"]) > float(d["duration"]):
				p.append("%s: impact must come before duration ends" % label)
	if d["kind"] == "arenas" and p.is_empty():
		for box in d["boxes"]:
			if not (box is Array and box.size() >= 2 and box[0] is Vector3 and box[1] is Vector3):
				p.append("%s: each box is [Vector3(position), Vector3(size), Color(optional)]" % label)
				break
		for pad in d["pads"]:
			if not (pad is Array and pad.size() >= 1 and pad[0] is Vector3):
				p.append("%s: each pad is [Vector3(position), strength(optional)]" % label)
				break
		if (d["boxes"] as Array).size() > 500 or (d["pads"] as Array).size() > 100:
			p.append("%s: too many boxes or pads" % label)
	return p

## Files named in a .cfg are relative to it (built-ins may give a res:// path).
static func file_path(d: Dictionary, key: String) -> String:
	var file := str(d.get(key, ""))
	if file == "":
		return ""
	return file if file.begins_with("res://") else str(d["source"]).get_base_dir().path_join(file)

## The definition's own model (rigged and tinted as asked), or null.
static func make_model(d: Dictionary) -> Node3D:
	var path := file_path(d, "model")
	if path == "":
		return null
	var inst := ModelLoader.load_scene(path)
	if inst == null:
		return null
	var rig := str(d.get("rig", ""))
	if rig != "":
		ModelLoader.prepare_rigged(inst, rig, "player/body" if d["kind"] == "characters" else "enemies/" + str(d["base"]))
	return inst

static func tint(root: Node, color: Variant) -> void:
	if color == null:
		return
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			# Cached: copies freed along with their model upset the renderer.
			var key := [mat.get_rid() if mat else RID(), color]
			if not _tinted.has(key):
				var copy: StandardMaterial3D = mat.duplicate() if mat is StandardMaterial3D else StandardMaterial3D.new()
				copy.albedo_color = color
				_tinted[key] = copy
			mi.set_surface_override_material(s, _tinted[key])

## --- Loadouts: a named bundle of character, arena, weapons and theme, shown as a card ---------

## A reference inside a loadout ("scythe") means the game's own item of that name, or else one
## from the same mod as the loadout ("giant_scythe/scythe"). "" = not resolvable.
static func resolve_ref(loadout: Dictionary, field: String, ref: String) -> String:
	var found := func(id: String) -> bool:
		match field:
			"character":
				return not get_def("characters", id).is_empty()
			"arena":
				return not get_def("arenas", id).is_empty()
			"theme":
				return ThemeLoader.list_themes().has(id)
		return not WeaponDefs.get_def(id).is_empty()
	if found.call(ref):
		return ref
	var own := str(loadout["id"])
	if own.contains("/") and not ref.contains("/"):
		var prefixed := "%s/%s" % [own.get_slice("/", 0), ref]
		if found.call(prefixed):
			return prefixed
	return ""

## {character, arena, melee, gun, theme} -> resolved ids, or {} if any named thing is not installed.
static func loadout_picks(d: Dictionary) -> Dictionary:
	var out := {}
	for field in ["character", "arena", "melee", "gun", "theme"]:
		var ref := str(d[field])
		if ref == "":
			out[field] = ""
			continue
		var id := resolve_ref(d, field, ref)
		if id == "":
			return {}
		out[field] = id
	return out

static func loadout_matches(d: Dictionary) -> bool:
	var picks := loadout_picks(d)
	if picks.is_empty():
		return false
	return picks["character"] == str(selected_character()["id"]) \
		and picks["arena"] == str(selected_arena().get("id", "")) \
		and picks["melee"] in ["", str(WeaponDefs.selected("melee")["id"])] \
		and picks["gun"] in ["", str(WeaponDefs.selected("gun")["id"])] \
		and picks["theme"] in ["", ThemeLoader.active_theme()]

static func apply_loadout(d: Dictionary) -> bool:
	var picks := loadout_picks(d)
	if picks.is_empty():
		return false
	GameSettings.loadout["character"] = picks["character"]
	GameSettings.loadout["arena"] = picks["arena"]
	for slot in ["melee", "gun"]:
		if picks[slot] != "":
			GameSettings.loadout[slot] = picks[slot]
	if picks["theme"] != "":
		GameSettings.theme = picks["theme"]
		ThemeLoader.active_override = picks["theme"]
	GameSettings.save_settings()
	return true

static func preview_texture(d: Dictionary) -> Texture2D:
	var path := file_path(d, "preview")
	return ThemeLoader.load_texture(path) if path != "" else null
