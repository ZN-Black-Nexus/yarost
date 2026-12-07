extends Control
## Shared by the main menu and the pause menu. Edits and saves GameSettings.

signal closed
signal changed

@onready var sens_slider: HSlider = $Center/Panel/VBox/SensRow/SensSlider
@onready var sens_value: Label = $Center/Panel/VBox/SensRow/SensValue
@onready var fov_slider: HSlider = $Center/Panel/VBox/FovRow/FovSlider
@onready var fov_value: Label = $Center/Panel/VBox/FovRow/FovValue
@onready var back_button: Button = $Center/Panel/VBox/BackButton

func _ready() -> void:
	sens_slider.value_changed.connect(_on_sens)
	fov_slider.value_changed.connect(_on_fov)
	back_button.pressed.connect(close)
	refresh()

func refresh() -> void:
	sens_slider.set_value_no_signal(GameSettings.mouse_sensitivity * 1000.0)
	fov_slider.set_value_no_signal(GameSettings.fov)
	_labels()

func _labels() -> void:
	sens_value.text = "%.1f" % (GameSettings.mouse_sensitivity * 1000.0)
	fov_value.text = "%d" % int(GameSettings.fov)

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
