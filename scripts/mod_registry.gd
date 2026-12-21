class_name ModRegistry
extends RefCounted
## Finds, checks and lists mods. A mod is a folder (or a .zip of one) containing `mod.cfg`.
## Mods are plain data: config files, glTF models, PNG/JPG textures, OGG/WAV sounds. Anything
## that could carry code (.gd, .tscn, .tres, .pck, libraries) is refused, so installing a mod
## can never run code. Steam Workshop will simply deliver the same folders to `search_dirs()`.

const ALLOWED_EXTENSIONS: Array[String] = [
	"cfg", "glb", "gltf", "bin", "png", "jpg", "jpeg", "webp", "ogg", "wav", "txt", "md",
]
const MAX_FILES := 2000
const MAX_FILE_BYTES := 256 * 1024 * 1024
const MAX_TOTAL_BYTES := 1024 * 1024 * 1024
const CACHE_DIR := "user://mod_cache"
const ID_PATTERN := "^[a-z0-9][a-z0-9_]{1,39}$"

## Extra search folders (tests, a future Workshop integration).
static var extra_dirs: Array[String] = []
static var mods: Array[Dictionary] = []
static var _scanned := false
## Bumped whenever the set of enabled mods changes, so caches know to rebuild.
static var generation := 0

static func user_mods_dir() -> String:
	return "user://mods"

static func search_dirs() -> Array[String]:
	var out: Array[String] = [user_mods_dir()]
	var beside := OS.get_executable_path().get_base_dir().path_join("mods")
	if not OS.has_feature("editor") and DirAccess.dir_exists_absolute(beside):
		out.append(beside)
	out.append_array(extra_dirs)
	return out

static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(user_mods_dir())

## True for a relative path that cannot escape its folder.
static func safe_relative(path: String) -> bool:
	if path == "" or path.is_absolute_path() or path.begins_with("/") or path.contains(":") or path.contains("\\"):
		return false
	for part in path.split("/"):
		if part == ".." or part == "":
			return false
	return true

static func extension_allowed(path: String) -> bool:
	return ALLOWED_EXTENSIONS.has(path.get_extension().to_lower())

static func current_generation() -> int:
	all_mods()
	return generation

static func all_mods() -> Array[Dictionary]:
	if not _scanned:
		scan()
	return mods

static func enabled_mods() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in all_mods():
		if m["valid"] and m["enabled"]:
			out.append(m)
	return out

static func by_id(id: String) -> Dictionary:
	for m in all_mods():
		if m["id"] == id:
			return m
	return {}

static func is_enabled(id: String) -> bool:
	return not GameSettings.disabled_mods.has(id)

static func set_enabled(id: String, on: bool) -> void:
	if on:
		GameSettings.disabled_mods.erase(id)
	else:
		if not GameSettings.disabled_mods.has(id):
			GameSettings.disabled_mods.append(id)
	for m in mods:
		if m["id"] == id:
			m["enabled"] = on
	GameSettings.save_settings()
	generation += 1

static func scan() -> void:
	ensure_dirs()
	_scanned = true  # set first: validating themes asks the registry for folders
	mods = []
	var seen := {}
	var builtin := DirAccess.get_directories_at(ThemeLoader.MODS_DIR)
	for dir in search_dirs():
		for entry in _entries(dir):
			var m := _inspect(entry)
			if m.is_empty():
				continue
			if m["valid"] and (seen.has(m["id"]) or builtin.has(m["id"])):
				m["valid"] = false
				m["problems"].append("id '%s' is already used by %s" % [m["id"], "a built-in pack" if builtin.has(m["id"]) else "another mod"])
			seen[m["id"]] = true
			m["enabled"] = is_enabled(m["id"])
			mods.append(m)
	generation += 1

static func rescan() -> void:
	_scanned = false
	scan()

## Folders and zips directly inside a search dir.
static func _entries(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		out.append("%s/%s" % [dir, d])
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() == "zip":
			out.append("%s/%s" % [dir, f])
	out.sort()
	return out

static func _inspect(entry: String) -> Dictionary:
	var dir := entry
	var source := entry.get_file()
	var problems: Array[String] = []
	if entry.get_extension().to_lower() == "zip":
		var r := _extract_zip(entry)
		if r["problems"].size() > 0:
			return _broken(source, r["problems"])
		dir = r["dir"]
	var root := _find_root(dir)
	if root == "":
		return _broken(source, ["no mod.cfg found"])
	dir = root
	problems.append_array(_check_tree(dir))
	var cfg := ConfigFile.new()
	if cfg.load(dir + "/mod.cfg") != OK:
		return _broken(source, problems + ["mod.cfg cannot be read"])
	var m := {
		"id": str(cfg.get_value("mod", "id", "")),
		"name": str(cfg.get_value("mod", "name", "")),
		"version": str(cfg.get_value("mod", "version", "")),
		"author": str(cfg.get_value("mod", "author", "")),
		"license": str(cfg.get_value("mod", "license", "")),
		"description": str(cfg.get_value("mod", "description", "")),
		"api": int(cfg.get_value("mod", "api", 0)),
		"dir": dir, "source": source, "problems": problems, "valid": true,
		"has_theme": FileAccess.file_exists(dir + "/theme.cfg"), "weapons": [], "content": {}, "enabled": true,
	}
	var id: String = m["id"]
	var re := RegEx.create_from_string(ID_PATTERN)
	if re.search(id) == null:
		problems.append("id must be 2-40 characters: lowercase letters, digits, underscores")
	for key in ["name", "version", "license"]:
		if m[key] == "":
			problems.append("mod.cfg is missing %s" % key)
	if m["api"] != GameInfo.MOD_API:
		problems.append("made for mod api %d, this game uses %d" % [m["api"], GameInfo.MOD_API])
	var weapon_files := DirAccess.get_files_at(dir + "/weapons") if DirAccess.dir_exists_absolute(dir + "/weapons") else PackedStringArray()
	for f in weapon_files:
		if f.ends_with(".cfg"):
			var d := WeaponDefs.parse("%s/weapons/%s" % [dir, f], "%s/%s" % [id, f.get_basename()], dir)
			var wp := WeaponDefs.validate(d) if not d.is_empty() else ["%s: cannot be read" % f]
			if wp.is_empty():
				m["weapons"].append(d)
			else:
				problems.append_array(wp)
	for kind in ContentDefs.KINDS:
		var folder := dir + "/" + kind
		if not DirAccess.dir_exists_absolute(folder):
			continue
		m["content"][kind] = []
		for f in DirAccess.get_files_at(folder):
			if not f.ends_with(".cfg"):
				continue
			var d := ContentDefs.parse(kind, folder + "/" + f, "%s/%s" % [id, f.get_basename()], dir)
			var issues := ContentDefs.validate(d) if not d.is_empty() else ["%s: cannot be read" % f]
			if issues.is_empty():
				m["content"][kind].append(d)
			else:
				problems.append_array(issues)
	if m["has_theme"]:
		problems.append_array(ThemeLoader.validate_theme_dir(dir))
	m["valid"] = problems.is_empty()
	return m

static func _broken(source: String, problems: Array) -> Dictionary:
	var typed: Array[String] = []
	for p in problems:
		typed.append(str(p))
	return {"id": "", "name": source, "version": "", "author": "", "license": "", "description": "",
		"api": 0, "dir": "", "source": source, "problems": typed, "valid": false,
		"has_theme": false, "weapons": [], "content": {}, "enabled": false}

## The folder holding mod.cfg: the entry itself, or its only subfolder (zips often nest one).
static func _find_root(dir: String) -> String:
	if FileAccess.file_exists(dir + "/mod.cfg"):
		return dir
	var subs := DirAccess.get_directories_at(dir)
	if subs.size() == 1 and FileAccess.file_exists("%s/%s/mod.cfg" % [dir, subs[0]]):
		return "%s/%s" % [dir, subs[0]]
	return ""

## Refuses anything but plain data, and absurd sizes.
static func _check_tree(dir: String) -> Array[String]:
	var problems: Array[String] = []
	var stats := {"files": 0, "bytes": 0}
	_walk(dir, "", problems, stats)
	if stats["files"] > MAX_FILES:
		problems.append("too many files (%d, limit %d)" % [stats["files"], MAX_FILES])
	if stats["bytes"] > MAX_TOTAL_BYTES:
		problems.append("too large (limit %d MB)" % (MAX_TOTAL_BYTES / 1048576))
	return problems

static func _walk(base: String, rel: String, problems: Array[String], stats: Dictionary) -> void:
	var here := base if rel == "" else base + "/" + rel
	for f in DirAccess.get_files_at(here):
		var r := f if rel == "" else rel + "/" + f
		stats["files"] += 1
		if f.begins_with(".") and not f.ends_with(".import"):
			continue
		if not extension_allowed(f):
			problems.append("file type not allowed in mods: %s" % r)
			continue
		var file := FileAccess.open(here + "/" + f, FileAccess.READ)
		if file:
			var n := file.get_length()
			stats["bytes"] += n
			if n > MAX_FILE_BYTES:
				problems.append("file too large: %s" % r)
	for d in DirAccess.get_directories_at(here):
		_walk(base, d if rel == "" else rel + "/" + d, problems, stats)

## Unpacks a zip into the cache (once per file version) after checking every entry.
static func _extract_zip(zip_path: String) -> Dictionary:
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		return {"dir": "", "problems": ["cannot open zip"]}
	var problems: Array[String] = []
	var files := reader.get_files()
	var total := 0
	if files.size() > MAX_FILES:
		problems.append("too many files in zip")
	for f in files:
		if f.ends_with("/"):
			continue
		if not safe_relative(f):
			problems.append("unsafe path in zip: %s" % f)
		elif not extension_allowed(f):
			problems.append("file type not allowed in mods: %s" % f)
	if not problems.is_empty():
		reader.close()
		return {"dir": "", "problems": problems}
	var stamp := "%s_%d_%d" % [zip_path.get_file().get_basename().validate_filename(), FileAccess.get_modified_time(zip_path), FileAccess.open(zip_path, FileAccess.READ).get_length()]
	var out := "%s/%s" % [CACHE_DIR, stamp]
	if not FileAccess.file_exists(out + "/.complete"):
		DirAccess.make_dir_recursive_absolute(out)
		for f in files:
			if f.ends_with("/"):
				continue
			var data := reader.read_file(f)
			total += data.size()
			if data.size() > MAX_FILE_BYTES or total > MAX_TOTAL_BYTES:
				reader.close()
				return {"dir": "", "problems": ["zip is too large"]}
			DirAccess.make_dir_recursive_absolute((out + "/" + f).get_base_dir())
			var w := FileAccess.open(out + "/" + f, FileAccess.WRITE)
			w.store_buffer(data)
			w.close()
		FileAccess.open(out + "/.complete", FileAccess.WRITE).close()
	reader.close()
	return {"dir": out, "problems": problems}
