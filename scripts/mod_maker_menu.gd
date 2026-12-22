class_name ModMakerMenu
extends Control
## Make a mod without touching a file: pick what to make, start from something that exists, move
## the sliders, press Test. Writes the same .cfg a modder would write by hand.

signal closed
signal changed
signal play_requested

var mod_name_edit: LineEdit
var author_edit: LineEdit
var kind_option: OptionButton
var template_option: OptionButton
var item_name_edit: LineEdit
var form: VBoxContainer
var status: Label
var save_button: Button
var test_button: Button
var export_button: Button
var back_button: Button
var file_dialog: FileDialog
## "section/key" -> Callable returning the current value (null = leave at the game's default).
var getters := {}
var setters := {}
var _hidden_values := {}
var _pending_file_key := ""
var last_export := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	_build()

func _build() -> void:
	theme = UiStyle.theme()
	add_child(UiStyle.backdrop())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var title := Label.new()
	title.text = "MOD MAKER"
	UiStyle.heading(title, 44, UiStyle.ACCENT)
	root.add_child(title)

	var head := GridContainer.new()
	head.columns = 4
	head.add_theme_constant_override("h_separation", 14)
	head.add_theme_constant_override("v_separation", 8)
	root.add_child(head)
	mod_name_edit = _edit(head, "Mod name", "My Mod")
	author_edit = _edit(head, "Author", "")
	kind_option = OptionButton.new()
	_label(head, "Make a")
	head.add_child(kind_option)
	for kind in ModMaker.KIND_NAMES:
		kind_option.add_item(ModMaker.KIND_NAMES[kind])
		kind_option.set_item_metadata(kind_option.item_count - 1, kind)
	template_option = OptionButton.new()
	_label(head, "Start from")
	head.add_child(template_option)
	item_name_edit = _edit(head, "Its name", "")
	kind_option.item_selected.connect(func(_i): _fill_templates())
	template_option.item_selected.connect(func(_i): _load_template())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	form = VBoxContainer.new()
	form.size_flags_horizontal = SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)

	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(0, 44)
	root.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	root.add_child(buttons)
	save_button = _button(buttons, "Save", func(): save())
	test_button = _button(buttons, "Save and test now", test_now)
	export_button = _button(buttons, "Export .zip to share", export)
	back_button = _button(buttons, "Back", close)

	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.use_native_dialog = false
	file_dialog.size = Vector2i(900, 560)
	file_dialog.file_selected.connect(import_file)
	add_child(file_dialog)

func _label(parent: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiStyle.DIM)
	parent.add_child(l)

func _edit(parent: Node, label: String, value: String) -> LineEdit:
	_label(parent, label)
	var e := LineEdit.new()
	e.text = value
	e.custom_minimum_size = Vector2(260, 0)
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(e)
	return e

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func open() -> void:
	show()
	_fill_templates()
	set_status("Pick what to make and what to start from, change what you like, then press Test.")
	test_button.grab_focus()

func close() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause") and not file_dialog.visible:
		close()
		get_viewport().set_input_as_handled()

func kind() -> String:
	return str(kind_option.get_item_metadata(kind_option.selected))

func set_status(text: String, good: bool = true) -> void:
	status.text = text
	status.add_theme_color_override("font_color", UiStyle.TEXT if good else Color(1, 0.45, 0.35))

func _fill_templates() -> void:
	template_option.clear()
	template_option.add_item("Nothing (defaults)")
	template_option.set_item_metadata(0, "")
	for t in ModMaker.templates(kind()):
		template_option.add_item(str(t["name"]))
		template_option.set_item_metadata(template_option.item_count - 1, t)
	template_option.select(1 if template_option.item_count > 1 else 0)
	_load_template()

func _load_template() -> void:
	var t = template_option.get_item_metadata(template_option.selected)
	var values := {}
	if t is Dictionary:
		values = ModMaker.load_values(str(t["source"]))
		# a template's own files stay with the template
		for key in ContentDefs.FILE_KEYS:
			for path in values.keys():
				if path.ends_with("/" + key):
					values.erase(path)
		item_name_edit.text = "My " + str(t["name"])
	else:
		item_name_edit.text = "My " + ModMaker.KIND_NAMES[kind()]
	build_form(values)

## One row per setting of this kind of content.
func build_form(values: Dictionary) -> void:
	for c in form.get_children():
		c.queue_free()
		form.remove_child(c)
	getters.clear()
	setters.clear()
	var shown := {}
	var section_name := ""
	for f in ModMaker.fields(kind()):
		var path := "%s/%s" % [f[0], f[1]]
		shown[path] = true
		if f[1] == "name":
			continue
		if f[0] != section_name:
			section_name = f[0]
			var h := Label.new()
			h.text = section_name.to_upper()
			UiStyle.heading(h, 18, UiStyle.ACCENT_HOT)
			var pad := MarginContainer.new()
			pad.add_theme_constant_override("margin_top", 10)
			pad.add_child(h)
			form.add_child(pad)
		_add_row(f, path, values)
	_hidden_values = {}
	for path in values:
		if not shown.has(path):
			_hidden_values[path] = values[path]

func _add_row(f: Array, path: String, values: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = str(f[1]).replace("_", " ").capitalize()
	label.custom_minimum_size = Vector2(240, 0)
	row.add_child(label)
	var nullable: bool = f[3] == null
	var current = values.get(path, f[3])
	var made := _make_control(f, current)
	var control: Control = made[0]
	var getter: Callable = made[1]
	var setter: Callable = made[2]
	if nullable:
		var on := CheckBox.new()
		on.text = "change"
		on.button_pressed = values.has(path)
		control.visible = on.button_pressed
		on.toggled.connect(func(p): control.visible = p)
		row.add_child(on)
		row.add_child(control)
		getters[path] = func(): return getter.call() if on.button_pressed else null
		setters[path] = func(v):
			on.button_pressed = v != null
			control.visible = on.button_pressed
			if v != null:
				setter.call(v)
	else:
		row.add_child(control)
		getters[path] = getter
		setters[path] = setter
	form.add_child(row)

## [control, getter, setter]
func _make_control(f: Array, current) -> Array:
	var key: String = f[1]
	var type: int = f[2]
	var choices: Array = ModMaker.options_for(key) if type == TYPE_STRING else []
	if not choices.is_empty():
		var o := OptionButton.new()
		var values := []
		for pair in choices:
			o.add_item(str(pair[1]))
			values.append(pair[0])
		var kept := str(current)
		if not values.has(kept):  # a reference to something not installed: keep it as written
			values.append(kept)
			o.add_item(kept)
		o.select(maxi(0, values.find(kept)))
		return [o, func(): return values[o.selected], func(v): o.select(maxi(0, values.find(str(v))))]
	match type:
		TYPE_FLOAT:
			var sb := SpinBox.new()
			var has_range: bool = f.size() > 5
			sb.min_value = f[4] if has_range else 0.0
			sb.max_value = f[5] if has_range else 1000.0
			var whole: bool = f[3] is int or (has_range and f[5] >= 100 and f[4] >= 0 and f[3] == null)
			sb.step = 1.0 if whole else 0.05
			sb.custom_minimum_size = Vector2(180, 0)
			sb.value = float(current) if current != null else float(f[4] if has_range else 0.0)
			return [sb, func(): return int(sb.value) if (f[3] is int and whole) else snappedf(sb.value, 0.001), func(v): sb.value = float(v)]
		TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(current)
			return [cb, func(): return cb.button_pressed, func(v): cb.button_pressed = bool(v)]
		TYPE_COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(120, 34)
			cp.color = current if current is Color else Color.WHITE
			cp.edit_alpha = false
			return [cp, func(): return cp.color, func(v): cp.color = v]
		TYPE_VECTOR3:
			var box := HBoxContainer.new()
			var spins: Array[SpinBox] = []
			var vec: Vector3 = current if current is Vector3 else Vector3.ZERO
			for i in 3:
				var sb := SpinBox.new()
				sb.min_value = -500.0
				sb.max_value = 500.0
				sb.step = 0.5
				sb.value = vec[i]
				sb.custom_minimum_size = Vector2(110, 0)
				box.add_child(sb)
				spins.append(sb)
			return [box, func(): return Vector3(spins[0].value, spins[1].value, spins[2].value), func(v): for i in 3: spins[i].value = v[i]]
	# text, possibly a file in the mod
	var holder := HBoxContainer.new()
	var le := LineEdit.new()
	le.text = str(current) if current != null else ""
	le.custom_minimum_size = Vector2(560, 0)
	le.size_flags_horizontal = SIZE_EXPAND_FILL
	holder.add_child(le)
	if ContentDefs.FILE_KEYS.has(key):
		var pick := Button.new()
		pick.text = "Choose file…"
		pick.pressed.connect(func(): _choose_file(key))
		holder.add_child(pick)
	return [holder, func(): return le.text, func(v): le.text = str(v)]

func _choose_file(key: String) -> void:
	_pending_file_key = key
	file_dialog.filters = PackedStringArray([ModMaker.FILE_FILTERS.get(key, "*.glb, *.gltf, *.png, *.jpg")])
	file_dialog.popup_centered()

## Copies a chosen file into the mod and writes its name into the setting that asked for it.
func import_file(path: String) -> void:
	ModMaker.ensure_mod(ModMaker.slug(mod_name_edit.text), mod_name_edit.text, author_edit.text)
	var file := ModMaker.import_file(ModMaker.slug(mod_name_edit.text), kind(), path)
	if file == "":
		set_status("That kind of file can't go in a mod (models: .glb/.gltf, images: .png/.jpg, sounds: .wav/.ogg).", false)
		return
	for p in setters:
		if str(p).ends_with("/" + _pending_file_key):
			setters[p].call(file)
	set_status("Added %s to the mod." % file)

func current_values() -> Dictionary:
	var out := _hidden_values.duplicate()
	for path in getters:
		out[path] = getters[path].call()
	return out

func save() -> Dictionary:
	if item_name_edit.text.strip_edges() == "" or mod_name_edit.text.strip_edges() == "":
		set_status("Give the mod and the thing you are making a name.", false)
		return {"ok": false}
	var result := ModMaker.save(mod_name_edit.text, author_edit.text, kind(), item_name_edit.text, current_values())
	changed.emit()
	if result["ok"]:
		set_status("Saved to %s" % ProjectSettings.globalize_path(ModMaker.mod_dir(result["mod_id"])))
	else:
		set_status("Saved, but the game won't load it yet:\n" + "\n".join(PackedStringArray(result["problems"])), false)
	return result

func test_now() -> void:
	var result := save()
	if not result["ok"]:
		return
	ModMaker.use_for_test(kind(), result["item_id"])
	play_requested.emit()

func export() -> String:
	var result := save()
	if not result["ok"]:
		return ""
	last_export = ModMaker.export_zip(result["mod_id"])
	if last_export == "":
		set_status("Could not write the zip.", false)
	else:
		set_status("Exported: %s\nSend that file to anyone; they drop it in their mods folder." % last_export)
	return last_export
