class_name LoadoutCard
extends Button
## One ready-made way to play: a picture, a name and a line about it.

var loadout := {}

func setup(d: Dictionary, group: ButtonGroup) -> void:
	loadout = d
	toggle_mode = true
	button_group = group
	custom_minimum_size = Vector2(172, 200)
	_style_selected()
	focus_mode = Control.FOCUS_ALL
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	box.add_child(_picture(d))
	var title := Label.new()
	title.text = str(d["name"])
	UiStyle.heading(title, 17)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	var about := Label.new()
	about.text = str(d["description"])
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(0, 46)
	about.add_theme_font_size_override("font_size", 12)
	about.add_theme_color_override("font_color", UiStyle.DIM)
	about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(about)

## Selected = dark red with an orange frame, text stays readable (the plain button turns solid red).
func _style_selected() -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.30, 0.07, 0.07, 0.98)
	s.border_color = UiStyle.ACCENT_HOT
	s.set_border_width_all(3)
	s.set_corner_radius_all(2)
	for state in ["pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, s)

## The mod's picture, or a coloured card with a big initial (stable per loadout).
static func _picture(d: Dictionary) -> Control:
	var tex := ContentDefs.preview_texture(d)
	if tex != null:
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		rect.custom_minimum_size = Vector2(0, 98)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect
	var back := ColorRect.new()
	back.custom_minimum_size = Vector2(0, 98)
	back.color = Color.from_hsv(float(hash(str(d["id"])) % 360) / 360.0, 0.55, 0.38)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var letter := Label.new()
	letter.text = str(d["name"]).substr(0, 1).to_upper()
	UiStyle.heading(letter, 56, Color(1, 1, 1, 0.55))
	letter.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(letter)
	return back
