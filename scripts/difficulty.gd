class_name Difficulty
extends RefCounted
## Data-driven difficulty presets from res://data/difficulties.cfg.

const CONFIG := "res://data/difficulties.cfg"
const DEFAULTS := {
	"name": "Normal", "description": "",
	"enemy_health_mult": 1.0, "enemy_speed_mult": 1.0, "enemy_damage_mult": 1.0,
	"enemy_attack_cooldown_mult": 1.0, "wave_size_mult": 1.0, "wave_delay": 3.0,
	"player_max_health": 100, "player_speed": 13.0, "player_regen_per_sec": 0.0,
	"heal_on_kill": 0, "melee_heal_bonus": 0, "invincible": false, "infinite_dashes": false, "dash_charges": 3, "dash_cooldown": 1.0, "glory_heal": 25, "stagger_threshold": 0.3, "attack_speed_mult": 1.0,
}

static var current_id := "normal"

static func _config() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	return cfg

static func ids() -> Array[String]:
	var out: Array[String] = []
	for s in _config().get_sections():
		out.append(s)
	if out.is_empty():
		out.append("normal")
	return out

static func value(key: String, id: String = ""):
	var section := id if id != "" else current_id
	return _config().get_value(section, key, DEFAULTS[key])

static func display_name(id: String) -> String:
	return str(value("name", id))
