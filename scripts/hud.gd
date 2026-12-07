extends Control

@onready var health_label: Label = $HealthLabel
@onready var weapon_label: Label = $WeaponLabel

func set_health(value: int) -> void:
	health_label.text = "Health: %d" % value

func set_weapon(weapon_name: String) -> void:
	weapon_label.text = "Weapon: %s" % weapon_name
