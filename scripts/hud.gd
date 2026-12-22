extends Control

signal restart_requested
signal menu_requested

@onready var health_label: Label = $HealthLabel
@onready var weapon_label: Label = $WeaponLabel
@onready var wave_label: Label = $WaveLabel
@onready var dash_label: Label = $DashLabel
@onready var alt_label: Label = $AltLabel
@onready var glory_prompt: Label = $GloryPrompt
var _glory_prompt_text := ""
@onready var damage_flash: ColorRect = $DamageFlash
@onready var game_over: Control = $GameOver
@onready var game_over_text: Label = $GameOver/VBox/Summary
@onready var restart_button: Button = $GameOver/VBox/RestartButton
@onready var menu_button: Button = $GameOver/VBox/MenuButton

func _ready() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.65)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.ACCENT
	$HealthBar.add_theme_stylebox_override("background", back)
	$HealthBar.add_theme_stylebox_override("fill", fill)
	game_over.theme = UiStyle.theme()
	UiStyle.heading($GameOver/VBox/Title, 64, UiStyle.ACCENT)
	game_over.visible = false
	glory_prompt.visible = false
	restart_button.pressed.connect(func(): restart_requested.emit())
	menu_button.pressed.connect(func(): menu_requested.emit())

func set_health(value: int, unlimited: bool = false, maximum: int = 100) -> void:
	$HealthBar.max_value = maximum
	$HealthBar.value = maximum if unlimited else value
	health_label.text = "Health: ∞" if unlimited else "Health: %d" % value

func set_weapon(weapon_name: String) -> void:
	weapon_label.text = "Weapon: %s" % weapon_name

func set_wave(wave: int) -> void:
	wave_label.text = "Wave: %d" % wave

func show_game_over(wave: int) -> void:
	game_over_text.text = "You reached wave %d" % wave
	game_over.visible = true
	$CrosshairH.visible = false
	$CrosshairV.visible = false

func set_dash(charges: int, max_charges: int, unlimited: bool = false) -> void:
	dash_label.text = "Dash: ∞" if unlimited else "Dash: " + "O".repeat(charges) + "-".repeat(maxi(0, max_charges - charges))

## The current weapon's right-click move and how long until it is ready.
func set_alt(alt_name: String, cooldown: float) -> void:
	alt_label.visible = alt_name != ""
	alt_label.text = "%s: %s" % [alt_name, "ready" if cooldown <= 0.0 else "%.1f" % cooldown]

func set_glory_prompt(on: bool, variant_name: String = "") -> void:
	glory_prompt.visible = on
	if _glory_prompt_text == "":
		_glory_prompt_text = glory_prompt.text
	glory_prompt.text = _glory_prompt_text if variant_name == "" else "%s  -  %s" % [_glory_prompt_text, variant_name]

## Red vignette-ish flash when the player is hurt (strength 0..1).
func flash_damage(strength: float) -> void:
	damage_flash.color.a = 0.45 * strength
	create_tween().tween_property(damage_flash, "color:a", 0.0, 0.3)
