class_name GameSettings
extends RefCounted
## Player preferences, saved to user://settings.cfg.

const DEFAULT_THEME := "ual"  # first run, before any saved choice

static var path := "user://settings.cfg"
static var mouse_sensitivity := 0.003
static var fov := 75.0
static var sfx_volume := 0.7
static var loadout := {}  # slot ("gun"/"melee") -> weapon id; missing = built-in
static var disabled_mods: Array = []
static var theme := ""  # empty = use mods/active_theme.cfg

static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		if ThemeLoader.list_themes().has(DEFAULT_THEME):
			theme = DEFAULT_THEME
			ThemeLoader.active_override = theme
		return
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	fov = float(cfg.get_value("video", "fov", fov))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	theme = str(cfg.get_value("game", "theme", theme))
	Difficulty.current_id = str(cfg.get_value("game", "difficulty", Difficulty.current_id))
	loadout = cfg.get_value("game", "loadout", {})
	disabled_mods = cfg.get_value("mods", "disabled", [])
	if not Difficulty.ids().has(Difficulty.current_id):
		Difficulty.current_id = "normal"
	ThemeLoader.active_override = theme if ThemeLoader.list_themes().has(theme) else ""

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("game", "theme", theme)
	cfg.set_value("game", "difficulty", Difficulty.current_id)
	cfg.set_value("game", "loadout", loadout)
	cfg.set_value("mods", "disabled", disabled_mods)
	cfg.save(path)
