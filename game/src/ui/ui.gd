class_name UI
## Arayüz yardımcıları: retro, okunaklı ve dokunmaya uygun ortak stil.

const C_BG := Color(0.07, 0.09, 0.13)
const C_PANEL := Color(0.12, 0.15, 0.21)
const C_PANEL2 := Color(0.16, 0.2, 0.28)
const C_ACCENT := Color(1.0, 0.82, 0.18)
const C_TEXT := Color(0.94, 0.95, 0.97)
const C_DIM := Color(0.62, 0.67, 0.75)
const C_GOOD := Color(0.35, 0.85, 0.45)
const C_BAD := Color(0.95, 0.4, 0.35)

static var _theme: Theme


static func box(col: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 4, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = false
	return s


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", box(C_PANEL2, Color(0.3, 0.36, 0.48), 2, 4, 14))
	t.set_stylebox("hover", "Button", box(C_PANEL2.lightened(0.08), C_ACCENT, 2, 4, 14))
	t.set_stylebox("pressed", "Button", box(C_ACCENT.darkened(0.25), C_ACCENT, 2, 4, 14))
	t.set_stylebox("disabled", "Button", box(C_PANEL.darkened(0.2), Color(0.2, 0.22, 0.28), 2, 4, 14))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), C_ACCENT, 2, 4, 14))
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_pressed_color", "Button", Color(0.08, 0.08, 0.1))
	t.set_color("font_disabled_color", "Button", C_DIM.darkened(0.3))
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, Color(0.24, 0.29, 0.4), 2, 6, 14))
	t.set_stylebox("panel", "Panel", box(C_PANEL, Color(0.24, 0.29, 0.4), 2, 6, 14))
	t.set_color("font_color", "Label", C_TEXT)
	t.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.06, 0.09), Color(0.3, 0.36, 0.48), 2, 4, 10))
	t.set_stylebox("focus", "LineEdit", box(Color(0.05, 0.06, 0.09), C_ACCENT, 2, 4, 10))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0.1, 0.12, 0.16), Color(0, 0, 0, 0), 0, 4, 6))
	t.set_stylebox("grabber", "VScrollBar", box(Color(0.35, 0.4, 0.5), Color(0, 0, 0, 0), 0, 4, 6))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(C_ACCENT, Color(0, 0, 0, 0), 0, 4, 6))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(C_ACCENT, Color(0, 0, 0, 0), 0, 4, 6))
	_theme = t
	return t


static func root() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.theme = theme()
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	return c


static func label(text: String, size: int = 18, col: Color = C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func button(text: String, cb: Callable, min_w: float = 0.0, size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(min_w, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func panel() -> PanelContainer:
	return PanelContainer.new()


static func margin(c: Control, m: int = 16) -> MarginContainer:
	var mc := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + s, m)
	mc.add_child(c)
	return mc


static func spacer(h: float = 8.0, expand: bool = false) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(h, h)
	if expand:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


static func scroll(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc


## Seçenek döngüsü: ◀ değer ▶
static func cycler(values: Array, labels: Array, current: Variant, cb: Callable, w: float = 200.0) -> HBoxContainer:
	var h := hbox(4)
	var idx := maxi(0, values.find(current))
	var st := {"i": idx}
	var lab := label(str(labels[idx]), 18)
	lab.custom_minimum_size = Vector2(w, 0)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var upd := func(d: int) -> void:
		st["i"] = posmod(int(st["i"]) + d, values.size())
		lab.text = str(labels[st["i"]])
		cb.call(values[st["i"]])
	var bl := button("◀", func() -> void: upd.call(-1), 52)
	var br := button("▶", func() -> void: upd.call(1), 52)
	h.add_child(bl)
	h.add_child(lab)
	h.add_child(br)
	return h
