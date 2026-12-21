class_name UiStyle
extends RefCounted
## One look for every menu, built in code: dark slabs, blood-red accents.

const ACCENT := Color(0.86, 0.12, 0.09)
const ACCENT_HOT := Color(1.0, 0.42, 0.16)
const TEXT := Color(0.93, 0.9, 0.88)
const DIM := Color(0.62, 0.56, 0.56)
const SLAB := Color(0.10, 0.07, 0.085, 0.94)
const SLAB_LIGHT := Color(0.17, 0.11, 0.13, 0.96)

static var _theme: Theme

static func _box(bg: Color, accent: Color = Color.TRANSPARENT, left: int = 0, pad: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = accent
	s.border_width_left = left
	s.content_margin_left = pad + left
	s.content_margin_right = pad
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.set_corner_radius_all(2)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	var focus := _box(Color.TRANSPARENT, ACCENT_HOT)
	focus.set_border_width_all(2)
	focus.draw_center = false
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _box(SLAB_LIGHT, Color(0.4, 0.1, 0.1), 4))
		t.set_stylebox("hover", type, _box(Color(0.33, 0.08, 0.08, 0.98), ACCENT_HOT, 8))
		t.set_stylebox("pressed", type, _box(ACCENT, ACCENT_HOT, 8))
		t.set_stylebox("disabled", type, _box(Color(0.1, 0.09, 0.1, 0.7), Color(0.25, 0.2, 0.2), 4))
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(0.45, 0.4, 0.4))
	t.set_stylebox("panel", "PanelContainer", _box(SLAB, ACCENT, 3, 22))
	t.set_stylebox("panel", "Panel", _box(SLAB, ACCENT, 3, 22))
	t.set_stylebox("panel", "ItemList", _box(SLAB, Color(0.3, 0.08, 0.08), 3, 8))
	t.set_stylebox("selected", "ItemList", _box(Color(0.45, 0.08, 0.08), ACCENT_HOT, 5, 6))
	t.set_stylebox("selected_focus", "ItemList", _box(Color(0.55, 0.1, 0.09), ACCENT_HOT, 5, 6))
	t.set_stylebox("focus", "ItemList", focus)
	t.set_stylebox("panel", "PopupMenu", _box(SLAB_LIGHT, ACCENT, 3, 8))
	t.set_stylebox("hover", "PopupMenu", _box(Color(0.45, 0.08, 0.08)))
	t.set_color("font_color", "Label", TEXT)
	var track := _box(Color(0.22, 0.16, 0.17))
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = ACCENT
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	_theme = t
	return t

## Heavy, spaced lettering for headings.
static func heading(label: Label, size: int, color: Color = TEXT) -> void:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.1
	font.spacing_glyph = maxi(1, size / 14)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_y", maxi(2, size / 18))

## Full-screen animated backdrop: smoke, a red glow from below and rising embers.
static func backdrop() -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Backdrop"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/ui/backdrop.gdshader")
	rect.material = mat
	return rect
