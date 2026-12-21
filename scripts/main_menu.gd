extends Control

const GAME_SCENE := "res://scenes/main.tscn"

@onready var play_button: Button = $Center/VBox/PlayButton
@onready var difficulty_option: OptionButton = $Center/VBox/DifficultyOption
@onready var difficulty_desc: Label = $Center/VBox/DifficultyDesc
@onready var theme_option: OptionButton = $Center/VBox/ThemeOption
@onready var mods_button: Button = $Center/VBox/ModsButton
@onready var mods_menu: Control = $ModsMenu
@onready var options_button: Button = $Center/VBox/OptionsButton
@onready var quit_button: Button = $Center/VBox/QuitButton
@onready var options_panel: Control = $OptionsPanel

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSettings.load_settings()
	_fill_difficulties()
	_fill_themes()
	play_button.pressed.connect(start_game)
	mods_button.pressed.connect(mods_menu.open)
	mods_menu.changed.connect(_fill_themes)
	mods_menu.closed.connect(func(): mods_button.grab_focus())
	options_button.pressed.connect(options_panel.open)
	quit_button.pressed.connect(func(): get_tree().quit())
	difficulty_option.item_selected.connect(_on_difficulty)
	theme_option.item_selected.connect(_on_theme)
	play_button.grab_focus()

func start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

func _fill_difficulties() -> void:
	difficulty_option.clear()
	for id in Difficulty.ids():
		difficulty_option.add_item(Difficulty.display_name(id))
		difficulty_option.set_item_metadata(difficulty_option.item_count - 1, id)
		if id == Difficulty.current_id:
			difficulty_option.select(difficulty_option.item_count - 1)
	difficulty_desc.text = str(Difficulty.value("description"))

func _fill_themes() -> void:
	theme_option.clear()
	var active := ThemeLoader.active_theme()
	for id in ThemeLoader.list_themes():
		theme_option.add_item(str(ThemeLoader.read_info(id)["name"]))
		theme_option.set_item_metadata(theme_option.item_count - 1, id)
		if id == active:
			theme_option.select(theme_option.item_count - 1)

func _on_difficulty(index: int) -> void:
	Difficulty.current_id = str(difficulty_option.get_item_metadata(index))
	difficulty_desc.text = str(Difficulty.value("description"))
	GameSettings.save_settings()

func _on_theme(index: int) -> void:
	GameSettings.theme = str(theme_option.get_item_metadata(index))
	ThemeLoader.active_override = GameSettings.theme
	GameSettings.save_settings()
