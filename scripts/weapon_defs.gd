class_name WeaponDefs
extends RefCounted
## Weapon definitions: small .cfg files (res://data/weapons for the built-ins, <mod>/weapons/ for
## mods). A modder picks a model, numbers and a swing style; the game supplies the animation.
##
## Convention for models: origin at the hand grip, the business end along -Z. If a model was made
## with another axis, `blade_axis` turns it.

const BUILTIN_DIR := "res://data/weapons"
const SLOTS: Array[String] = ["gun", "melee"]
const MELEE_STYLES: Array[String] = ["combo", "stab", "wide", "overhead"]
const SPECIALS := {"gun": ["blast", "none"], "melee": ["whirlwind", "none"]}
const AXES := {  # blade_axis -> rotation (degrees) that turns that axis into -Z
	"-z": Vector3(0, 0, 0), "+z": Vector3(0, 180, 0),
	"+y": Vector3(-90, 0, 0), "-y": Vector3(90, 0, 0),
	"+x": Vector3(0, 90, 0), "-x": Vector3(0, -90, 0),
}
const DEFAULTS := {
	"name": "", "description": "", "slot": "melee", "model": "", "model_scale": 1.0,
	"blade_axis": "-z", "model_offset": Vector3.ZERO,
	"damage": 10, "cooldown": 0.5, "range": 2.5, "arc_degrees": 50.0, "knockback": 5.0,
	"style": "combo", "two_handed": true, "length": 0.8, "off_hand": 0.09,
	"speed": 170.0, "pellets": 1, "spread_degrees": 0.0, "auto_fire": false, "recoil": 0.0,
	"color": Color(1, 0.85, 0.4, 1),
	"special": "default", "special_cooldown": 4.0, "special_damage": 30, "special_range": 3.5,
	"special_knockback": 14.0, "special_pellets": 9, "special_spread": 5.0, "special_recoil": 14.0,
	"windup": 1.0, "strike": 1.0, "recovery": 1.0, "shake": 1.0, "hitstop": 1.0, "pitch": 1.0, "sound": "",
}

static var _cache := {}
static var _generation := -1

## id -> definition. Built-ins first; enabled mods add theirs (ids are "<modid>/<file>").
static func all() -> Dictionary:
	var gen := ModRegistry.current_generation()
	if gen != _generation:
		reload()
	return _cache

static func reload() -> void:
	_cache = {}
	for f in DirAccess.get_files_at(BUILTIN_DIR):
		if f.ends_with(".cfg"):
			var d := parse("%s/%s" % [BUILTIN_DIR, f], f.get_basename(), "")
			if d.is_empty():
				continue
			_cache[d["id"]] = d
	for mod in ModRegistry.enabled_mods():
		for d in mod["weapons"]:
			_cache[d["id"]] = d
	_generation = ModRegistry.current_generation()

static func get_def(id: String) -> Dictionary:
	return all().get(id, {})

static func ids_for_slot(slot: String) -> Array[String]:
	var out: Array[String] = []
	for id in all():
		if all()[id]["slot"] == slot:
			out.append(id)
	return out

## The player's chosen weapon for a slot, or the built-in default.
static func selected(slot: String) -> Dictionary:
	var want: String = GameSettings.loadout.get(slot, "")
	var d := get_def(want)
	if d.is_empty() or d["slot"] != slot:
		d = get_def("sword" if slot == "melee" else "pistol")
	return d

## Reads one weapon cfg into a flat dictionary with defaults filled in ({} if unreadable).
static func parse(path: String, id: String, mod_dir: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var d := DEFAULTS.duplicate()
	d["id"] = id
	d["mod_dir"] = mod_dir
	d["source"] = path
	var map := {
		"weapon": ["name", "description", "slot", "model", "model_scale", "blade_axis", "model_offset"],
		"stats": ["damage", "cooldown", "range", "arc_degrees", "knockback"],
		"melee": ["style", "two_handed", "length", "off_hand"],
		"feel": ["windup", "strike", "recovery", "shake", "hitstop", "pitch", "sound"],
		"gun": ["speed", "pellets", "spread_degrees", "auto_fire", "recoil", "color"],
	}
	for section in map:
		for key in map[section]:
			d[key] = cfg.get_value(section, key, d[key])
	var sp := "special"
	d["special"] = str(cfg.get_value(sp, "type", "default"))
	for key in ["cooldown", "damage", "range", "knockback", "pellets", "recoil"]:
		d["special_" + key] = cfg.get_value(sp, key, d["special_" + key])
	d["special_spread"] = cfg.get_value(sp, "spread_degrees", d["special_spread"])
	if d["name"] == "":
		d["name"] = id.get_file().capitalize()
	if d["special"] == "default":
		d["special"] = SPECIALS.get(d["slot"], ["none"])[0]
	return d

## Human-readable problems (empty = fine).
static func validate(d: Dictionary) -> Array[String]:
	var p: Array[String] = []
	var label := str(d.get("id", "?"))
	if not SLOTS.has(d["slot"]):
		p.append("%s: slot must be one of %s" % [label, SLOTS])
		return p
	if not AXES.has(str(d["blade_axis"])):
		p.append("%s: blade_axis must be one of %s" % [label, AXES.keys()])
	if d["slot"] == "melee" and not MELEE_STYLES.has(d["style"]):
		p.append("%s: style must be one of %s" % [label, MELEE_STYLES])
	if not (SPECIALS[d["slot"]] as Array).has(d["special"]):
		p.append("%s: special must be one of %s" % [label, SPECIALS[d["slot"]]])
	var numbers_ok := true
	for key in ["damage", "cooldown", "range", "arc_degrees", "knockback", "model_scale", "length", "speed", "pellets", "special_cooldown", "windup", "strike", "recovery", "shake", "hitstop", "pitch"]:
		if not (d[key] is int or d[key] is float):
			p.append("%s: %s must be a number" % [label, key])
			numbers_ok = false
	if numbers_ok:
		if d["cooldown"] < 0.05 or d["cooldown"] > 10.0:
			p.append("%s: cooldown must be between 0.05 and 10 seconds" % label)
		if d["range"] < 0.5 or d["range"] > 12.0:
			p.append("%s: range must be between 0.5 and 12" % label)
		if d["damage"] < 1 or d["damage"] > 500:
			p.append("%s: damage must be between 1 and 500" % label)
		if d["pellets"] < 1 or d["pellets"] > 40:
			p.append("%s: pellets must be between 1 and 40" % label)
		if d["model_scale"] <= 0.0 or d["model_scale"] > 20.0:
			p.append("%s: model_scale must be between 0 and 20" % label)
	if numbers_ok:
		for key in ["windup", "strike", "recovery"]:
			if d[key] < 0.3 or d[key] > 8.0:
				p.append("%s: %s must be between 0.3 and 8" % [label, key])
		if d["pitch"] < 0.2 or d["pitch"] > 3.0 or d["shake"] < 0.0 or d["shake"] > 4.0 or d["hitstop"] < 0.0 or d["hitstop"] > 4.0:
			p.append("%s: pitch must be 0.2-3, shake and hitstop 0-4" % label)
	var model := str(d["model"])
	if model != "":
		if d["mod_dir"] == "":
			pass
		elif not ModRegistry.safe_relative(model):
			p.append("%s: model path must stay inside the mod folder" % label)
		elif not FileAccess.file_exists(str(d["source"]).get_base_dir().path_join(model)):
			p.append("%s: model file not found: %s" % [label, model])
	return p

## A fresh model for the weapon, rotated/scaled so it follows the grip convention. Null =
## no model of its own (the theme's weapon model, or the placeholder, is used).
static func make_model(d: Dictionary) -> Node3D:
	var model := str(d["model"])
	if model == "":
		return null
	var path: String = model if d["mod_dir"] == "" else str(d["source"]).get_base_dir().path_join(model)  # relative to the .cfg
	var inst := ModelLoader.load_scene(path)
	if inst == null:
		return null
	var holder := Node3D.new()
	holder.name = "Weapon"
	holder.add_child(inst)
	inst.rotation_degrees = AXES.get(str(d["blade_axis"]), Vector3.ZERO)
	inst.scale = Vector3.ONE * float(d["model_scale"])
	holder.position = d["model_offset"]
	return holder
