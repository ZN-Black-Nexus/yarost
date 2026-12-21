extends Control
## Shared by the main menu and the pause menu. Edits and saves GameSettings.

signal closed
signal changed

@onready var sens_slider: HSlider = $Center/Panel/VBox/SensRow/SensSlider
@onready var sens_value: Label = $Center/Panel/VBox/SensRow/SensValue
@onready var fov_slider: HSlider = $Center/Panel/VBox/FovRow/FovSlider
@onready var fov_value: Label = $Center/Panel/VBox/FovRow/FovValue
@onready var sfx_slider: HSlider = $Center/Panel/VBox/SfxRow/SfxSlider
@onready var sfx_value: Label = $Center/Panel/VBox/SfxRow/SfxValue
@onready var back_button: Button = $Center/Panel/VBox/BackButton

func _ready() -> void:
	theme = UiStyle.theme()
	sens_slider.value_changed.connect(_on_sens)
	fov_slider.value_changed.connect(_on_fov)
	sfx_slider.value_changed.connect(_on_sfx)
	back_button.pressed.connect(close)
	refresh()

func refresh() -> void:
	sens_slider.set_value_no_signal(GameSettings.mouse_sensitivity * 1000.0)
	fov_slider.set_value_no_signal(GameSettings.fov)
	sfx_slider.set_value_no_signal(GameSettings.sfx_volume * 100.0)
	_labels()

func _labels() -> void:
	sens_value.text = "%.1f" % (GameSettings.mouse_sensitivity * 1000.0)
	fov_value.text = "%d" % int(GameSettings.fov)
	sfx_value.text = "%d" % int(GameSettings.sfx_volume * 100.0)

func open() -> void:
	refresh()
	show()
	back_button.grab_focus()

func close() -> void:
	hide()
	closed.emit()

func _on_sens(v: float) -> void:
	GameSettings.mouse_sensitivity = v / 1000.0
	_labels()
	GameSettings.save_settings()
	changed.emit()

func _on_fov(v: float) -> void:
	GameSettings.fov = v
	_labels()
	GameSettings.save_settings()
	changed.emit()

func _on_sfx(v: float) -> void:
	GameSettings.sfx_volume = v / 100.0
	_labels()
	GameSettings.save_settings()
	changed.emit()
