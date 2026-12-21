extends CanvasLayer
## Esc toggles. Runs while the tree is paused (process_mode = Always).

const MENU_SCENE := "res://scenes/main_menu.tscn"

var is_open := false

@onready var resume_button: Button = $Center/VBox/ResumeButton
@onready var options_button: Button = $Center/VBox/OptionsButton
@onready var restart_button: Button = $Center/VBox/RestartButton
@onready var menu_button: Button = $Center/VBox/MenuButton
@onready var quit_button: Button = $Center/VBox/QuitButton
@onready var options_panel: Control = $OptionsPanel
@onready var root_ui: Control = $Center

func _ready() -> void:
	hide()
	root_ui.theme = UiStyle.theme()
	UiStyle.heading($Center/VBox/Title, 56, UiStyle.ACCENT)
	$Controls.add_theme_color_override("font_color", UiStyle.DIM)
	resume_button.pressed.connect(resume)
	options_button.pressed.connect(options_panel.open)
	restart_button.pressed.connect(restart)
	menu_button.pressed.connect(to_main_menu)
	quit_button.pressed.connect(func(): get_tree().quit())
	options_panel.changed.connect(_apply_settings)

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if options_panel.visible:
		options_panel.close()
	elif is_open:
		resume()
	else:
		open()
	get_viewport().set_input_as_handled()

func open() -> void:
	var p := _player()
	if is_open or p == null or p.dead:
		return
	is_open = true
	show()
	get_tree().paused = true
	p.set_mouse_captured(false)
	resume_button.grab_focus()

func resume() -> void:
	if not is_open:
		return
	is_open = false
	options_panel.hide()
	hide()
	get_tree().paused = false
	var p := _player()
	if p:
		p.set_mouse_captured(true)

func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)

func _apply_settings() -> void:
	var p := _player()
	if p:
		p.camera.fov = GameSettings.fov
