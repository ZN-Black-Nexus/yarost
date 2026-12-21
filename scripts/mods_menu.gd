extends Control
## Main-menu only: what mods are installed, what is wrong with them, on/off, and which weapons to
## bring. Deliberately not reachable during play, so content never changes mid-game.

signal closed
signal changed  # themes or weapons available may have changed

var list: ItemList
var details: Label
var toggle_button: Button
var theme_button: Button
var folder_button: Button
var reload_button: Button
var back_button: Button
var loadout_options := {}  # slot -> OptionButton

func _ready() -> void:
	hide()
	_build()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.04, 0.06, 1)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var title := Label.new()
	title.text = "MODS"
	title.add_theme_font_size_override("font_size", 40)
	root.add_child(title)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	root.add_child(columns)
	list = ItemList.new()
	list.custom_minimum_size = Vector2(380, 0)
	list.item_selected.connect(func(_i): _show_details())
	columns.add_child(list)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	details = Label.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(details)

	var loadout := HBoxContainer.new()
	loadout.add_theme_constant_override("separation", 12)
	root.add_child(loadout)
	for slot in ["melee", "gun"]:
		var label := Label.new()
		label.text = "Melee weapon" if slot == "melee" else "Ranged weapon"
		loadout.add_child(label)
		var option := OptionButton.new()
		option.custom_minimum_size = Vector2(240, 0)
		option.item_selected.connect(_on_loadout.bind(slot))
		loadout.add_child(option)
		loadout_options[slot] = option

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	root.add_child(buttons)
	toggle_button = _button(buttons, "Disable", _toggle)
	theme_button = _button(buttons, "Use its theme", _use_theme)
	folder_button = _button(buttons, "Open mods folder", _open_folder)
	reload_button = _button(buttons, "Rescan", refresh.bind(true))
	back_button = _button(buttons, "Back", close)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func open() -> void:
	refresh(true)
	show()
	back_button.grab_focus()

func close() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()

## rescan: look at the disk again (on open, or after the player dropped a new mod in).
func refresh(rescan: bool = false) -> void:
	var keep := selected_mod().get("source", "") as String
	if rescan:
		ModelLoader.clear_cache()
		ModRegistry.rescan()
	list.clear()
	for m in ModRegistry.all_mods():
		var state := "broken" if not m["valid"] else ("on" if m["enabled"] else "off")
		list.add_item("[%s]  %s %s" % [state, m["name"], m["version"]])
		list.set_item_metadata(list.item_count - 1, m["source"])
		if m["source"] == keep:
			list.select(list.item_count - 1)
	if list.item_count > 0 and list.get_selected_items().is_empty():
		list.select(0)
	_fill_loadout()
	_show_details()
	changed.emit()

func selected_mod() -> Dictionary:
	if list == null or list.get_selected_items().is_empty():
		return {}
	var source: String = list.get_item_metadata(list.get_selected_items()[0])
	for m in ModRegistry.all_mods():
		if m["source"] == source:
			return m
	return {}

func _show_details() -> void:
	var m := selected_mod()
	toggle_button.disabled = m.is_empty() or not m["valid"]
	theme_button.disabled = m.is_empty() or not m["valid"] or not m["enabled"] or not m["has_theme"]
	if m.is_empty():
		details.text = "No mods installed.\n\nPut a mod folder or .zip in:\n%s" % ProjectSettings.globalize_path(ModRegistry.user_mods_dir())
		return
	toggle_button.text = "Disable" if m["enabled"] else "Enable"
	var lines: Array[String] = ["%s %s" % [m["name"], m["version"]]]
	if m["author"] != "":
		lines.append("by " + str(m["author"]))
	if m["license"] != "":
		lines.append("License: " + str(m["license"]))
	lines.append("File: " + str(m["source"]))
	if m["description"] != "":
		lines.append("\n" + str(m["description"]))
	var contains: Array[String] = []
	if m["has_theme"]:
		contains.append("theme")
	for w in m["weapons"]:
		contains.append("%s weapon: %s" % ["melee" if w["slot"] == "melee" else "ranged", w["name"]])
	if not contains.is_empty():
		lines.append("\nContains: " + ", ".join(contains))
	if not m["problems"].is_empty():
		lines.append("\nProblems (mod is not loaded):")
		for p in m["problems"]:
			lines.append("  - " + str(p))
	details.text = "\n".join(lines)

func _fill_loadout() -> void:
	for slot in loadout_options:
		var option: OptionButton = loadout_options[slot]
		option.clear()
		var current: String = WeaponDefs.selected(slot).get("id", "")
		for id in WeaponDefs.ids_for_slot(slot):
			option.add_item(str(WeaponDefs.get_def(id)["name"]))
			option.set_item_metadata(option.item_count - 1, id)
			if id == current:
				option.select(option.item_count - 1)

func _on_loadout(index: int, slot: String) -> void:
	GameSettings.loadout[slot] = loadout_options[slot].get_item_metadata(index)
	GameSettings.save_settings()

func _toggle() -> void:
	var m := selected_mod()
	if m.is_empty() or not m["valid"]:
		return
	ModRegistry.set_enabled(m["id"], not m["enabled"])
	if not m["enabled"] and GameSettings.theme == m["id"]:
		_set_theme(GameSettings.DEFAULT_THEME)
	refresh()

func _use_theme() -> void:
	var m := selected_mod()
	if not m.is_empty() and m["has_theme"] and m["enabled"]:
		_set_theme(m["id"])
		changed.emit()

func _set_theme(id: String) -> void:
	GameSettings.theme = id
	ThemeLoader.active_override = id
	GameSettings.save_settings()

func _open_folder() -> void:
	ModRegistry.ensure_dirs()
	OS.shell_open(ProjectSettings.globalize_path(ModRegistry.user_mods_dir()))
