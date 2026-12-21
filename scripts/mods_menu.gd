extends Control
## Main-menu only: what mods are installed, what is wrong with them, on/off. Deliberately not reachable during play, so content never changes mid-game.

signal closed
signal changed  # themes or weapons available may have changed

var list: ItemList
var details: Label
var toggle_button: Button
var theme_button: Button
var folder_button: Button
var reload_button: Button
var back_button: Button

func _ready() -> void:
	hide()
	_build()

func _build() -> void:
	theme = UiStyle.theme()
	add_child(UiStyle.backdrop())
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
	UiStyle.heading(title, 44, UiStyle.ACCENT)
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
	for kind in m["content"]:
		for d in m["content"][kind]:
			contains.append("%s: %s" % [kind.trim_suffix("s"), d["name"]])
	if not contains.is_empty():
		lines.append("\nContains: " + ", ".join(contains))
	if not m["problems"].is_empty():
		lines.append("\nProblems (mod is not loaded):")
		for p in m["problems"]:
			lines.append("  - " + str(p))
	details.text = "\n".join(lines)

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
