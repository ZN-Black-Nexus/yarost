extends Control

const GAME_SCENE := "res://scenes/main.tscn"

@onready var play_button: Button = %PlayButton
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var theme_option: OptionButton = %ThemeOption
@onready var arena_option: OptionButton = %ArenaOption
@onready var character_option: OptionButton = %CharacterOption
@onready var description: Label = %Description
@onready var mods_button: Button = %ModsButton
@onready var mods_menu: Control = $ModsMenu
@onready var maker_button: Button = %MakerButton
var mod_maker: ModMakerMenu
@onready var options_button: Button = %OptionsButton
@onready var quit_button: Button = %QuitButton
@onready var options_panel: Control = $OptionsPanel
@onready var loadout_options := {"melee": %MeleeOption, "gun": %GunOption}
@onready var run_box: VBoxContainer = %Run
@onready var grid: GridContainer = %Grid
var cards_box: HFlowContainer
var customize_button: Button
var cards := []
var _card_group := ButtonGroup.new()

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSettings.load_settings()
	theme = UiStyle.theme()
	var backdrop := UiStyle.backdrop()
	add_child(backdrop)
	move_child(backdrop, 0)
	UiStyle.heading(%Title, 92, UiStyle.ACCENT)
	UiStyle.heading(%Tagline, 18, UiStyle.DIM)
	UiStyle.heading(%RunTitle, 26)
	description.add_theme_color_override("font_color", UiStyle.DIM)
	ModMaker.test_enemy = ""
	GloryKills.forced = ""
	mod_maker = ModMakerMenu.new()
	mod_maker.name = "ModMaker"
	add_child(mod_maker)
	mod_maker.changed.connect(_fill_all)
	mod_maker.closed.connect(func(): maker_button.grab_focus())
	mod_maker.play_requested.connect(start_game)
	maker_button.pressed.connect(mod_maker.open)
	_build_cards()
	_fill_all()
	play_button.pressed.connect(start_game)
	mods_button.pressed.connect(mods_menu.open)
	mods_menu.changed.connect(_fill_all)
	mods_menu.closed.connect(func(): mods_button.grab_focus())
	options_button.pressed.connect(options_panel.open)
	quit_button.pressed.connect(func(): get_tree().quit())
	difficulty_option.item_selected.connect(_on_difficulty)
	theme_option.item_selected.connect(_on_theme)
	arena_option.item_selected.connect(_on_pick.bind("arena", arena_option))
	character_option.item_selected.connect(_on_pick.bind("character", character_option))
	for slot in loadout_options:
		loadout_options[slot].item_selected.connect(_on_pick.bind(slot, loadout_options[slot]))
	play_button.grab_focus()

## Ready-made setups as cards, with the separate pickers behind "Customize" for mixing your own.
func _build_cards() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "CardScroll"
	scroll.custom_minimum_size = Vector2(0, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_box = HFlowContainer.new()
	cards_box.name = "Cards"
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("h_separation", 10)
	cards_box.add_theme_constant_override("v_separation", 10)
	scroll.add_child(cards_box)
	customize_button = Button.new()
	customize_button.name = "CustomizeButton"
	customize_button.toggle_mode = true
	customize_button.text = "CUSTOMIZE"
	customize_button.toggled.connect(_on_customize)
	run_box.add_child(scroll)
	run_box.move_child(scroll, 1)
	run_box.add_child(customize_button)
	run_box.move_child(customize_button, 2)
	run_box.move_child(grid, 3)
	_on_customize(false)

func _on_customize(on: bool) -> void:
	for child in grid.get_children():
		var keep: bool = child == grid.get_node("DifficultyLabel") or child == difficulty_option
		child.visible = keep or on
	customize_button.text = "HIDE CUSTOMIZE" if on else "CUSTOMIZE"

func _fill_cards() -> void:
	for c in cards_box.get_children():
		cards_box.remove_child(c)
		c.queue_free()
	cards = []
	var defs := ContentDefs.all("loadouts").values()
	defs.sort_custom(func(a, b):
		var ka := [0 if a["id"] == "classic" else (1 if not str(a["id"]).contains("/") else 2), str(a["name"])]
		var kb := [0 if b["id"] == "classic" else (1 if not str(b["id"]).contains("/") else 2), str(b["name"])]
		return ka < kb)
	for d in defs:
		if ContentDefs.loadout_picks(d).is_empty():
			continue  # needs something that is not installed
		var card := LoadoutCard.new()
		cards_box.add_child(card)
		card.setup(d, _card_group)
		card.pressed.connect(_on_card.bind(d))
		cards.append(card)
	_sync_cards()

func _on_card(d: Dictionary) -> void:
	ContentDefs.apply_loadout(d)
	_fill_all()

## Highlights the card that matches the current choices (none if you mixed your own).
func _sync_cards() -> void:
	var any := false
	for card in cards:
		var match_it: bool = ContentDefs.loadout_matches(card.loadout)
		card.set_pressed_no_signal(match_it)
		any = any or match_it
	if not any:  # nothing matches: a custom setup
		for card in cards:
			card.set_pressed_no_signal(false)

func start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

func _fill_all() -> void:
	_fill_difficulties()
	_fill_cards()
	_fill_themes()
	var arenas := [["", "Open field (from theme)"]]
	for d in ContentDefs.all("arenas").values():
		arenas.append([d["id"], d["name"]])
	_fill(arena_option, arenas, str(ContentDefs.selected_arena().get("id", "")))
	var characters := []
	for d in ContentDefs.all("characters").values():
		characters.append([d["id"], d["name"]])
	_fill(character_option, characters, str(ContentDefs.selected_character()["id"]))
	for slot in loadout_options:
		var weapons := []
		for id in WeaponDefs.ids_for_slot(slot):
			weapons.append([id, WeaponDefs.get_def(id)["name"]])
		_fill(loadout_options[slot], weapons, str(WeaponDefs.selected(slot)["id"]))
	_describe()

static func _fill(option: OptionButton, entries: Array, current: String) -> void:
	option.clear()
	for e in entries:
		option.add_item(str(e[1]))
		option.set_item_metadata(option.item_count - 1, e[0])
		if e[0] == current:
			option.select(option.item_count - 1)

func _fill_difficulties() -> void:
	var entries := []
	for id in Difficulty.ids():
		entries.append([id, Difficulty.display_name(id)])
	_fill(difficulty_option, entries, Difficulty.current_id)

func _fill_themes() -> void:
	var entries := []
	for id in ThemeLoader.list_themes():
		entries.append([id, ThemeLoader.read_info(id)["name"]])
	_fill(theme_option, entries, ThemeLoader.active_theme())

## What the current choices mean.
func _describe() -> void:
	var lines: Array[String] = [str(Difficulty.value("description")), str(ContentDefs.selected_character()["description"])]
	var arena := ContentDefs.selected_arena()
	if not arena.is_empty():
		lines.append(str(arena["description"]))
	description.text = "\n".join(lines.filter(func(l): return l != ""))

func _on_difficulty(index: int) -> void:
	Difficulty.current_id = str(difficulty_option.get_item_metadata(index))
	GameSettings.save_settings()
	_describe()

func _on_theme(index: int) -> void:
	GameSettings.theme = str(theme_option.get_item_metadata(index))
	ThemeLoader.active_override = GameSettings.theme
	GameSettings.save_settings()
	_sync_cards()

func _on_pick(index: int, key: String, option: OptionButton) -> void:
	GameSettings.loadout[key] = option.get_item_metadata(index)
	GameSettings.save_settings()
	_describe()
	_sync_cards()
