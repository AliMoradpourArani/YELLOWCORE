extends RefCounted
class_name UIKit
## Small composable Control builders so every screen shares the same rhythm.


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func money(v: int) -> String:
	return UITheme.num(v)


static func label(text: String, size := 16, color: Color = UITheme.TEXT, weight := "regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func title(text: String, size := 26) -> Label:
	return label(text, size, UITheme.YELLOW, "bold")


static func btn(text: String, cb: Callable, primary := false, h := 46) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, h)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		b.add_theme_stylebox_override("normal", UITheme.primary_sb("normal"))
		b.add_theme_stylebox_override("hover", UITheme.primary_sb("hover"))
		b.add_theme_stylebox_override("pressed", UITheme.primary_sb("pressed"))
		b.add_theme_stylebox_override("disabled", UITheme.primary_sb("disabled"))
		b.add_theme_color_override("font_color", Color("#141a10"))
		b.add_theme_color_override("font_hover_color", Color("#141a10"))
		b.add_theme_color_override("font_pressed_color", Color("#141a10"))
		b.add_theme_color_override("font_disabled_color", Color("#7d7660"))
		b.add_theme_font_override("font", UITheme.font("bold"))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func icon_btn(text: String, cb: Callable, w := 44.0) -> Button:
	var b := btn(text, cb, false, 36)
	b.custom_minimum_size = Vector2(w, 36)
	b.add_theme_font_size_override("font_size", 14)
	return b


static func glyph(kind: String, color: Color, px := 20.0, weight := 2.2) -> GeometryIcon:
	var g := GeometryIcon.new()
	g.kind = kind
	g.color = color
	g.weight = weight
	g.custom_minimum_size = Vector2(px, px)
	g.size = Vector2(px, px)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


static func glyph_btn(kind: String, cb: Callable, px := 40.0, accent := UITheme.MUTED) -> Button:
	var b := btn("", cb, false, int(px))
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	b.tooltip_text = ""
	b.add_theme_stylebox_override("normal", UITheme.icon_button_sb("normal"))
	b.add_theme_stylebox_override("hover", UITheme.icon_button_sb("hover"))
	b.add_theme_stylebox_override("pressed", UITheme.icon_button_sb("pressed"))
	b.add_theme_stylebox_override("disabled", UITheme.icon_button_sb("disabled"))
	b.add_theme_stylebox_override("focus", UITheme.focus_sb())
	var box := CenterContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var g := glyph(kind, accent, roundf(px * 0.68), 2.3)
	box.add_child(g)
	return b


static func price_row(kind: String, amount: int, color := UITheme.YELLOW, px := 16.0, font := 14) -> HBoxContainer:
	var h := row(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(glyph(kind, color, px, 2.0))
	h.add_child(label(UITheme.num(amount), font, color, "semi"))
	return h


static func row(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func col(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func gap(h := 10) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func hgap(w := 10) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func stretch() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vspacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func pill(text: String, accent: Color, size := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(accent))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, size, UITheme.TEXT, "semi")
	p.add_child(l)
	return p


static func pill_of(l: Label, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.pill_sb(accent))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


static func hline(color := UITheme.LINE) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func scroll(child: Control, max_h := 320.0) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	s.custom_minimum_size = Vector2(0, clampf(max_h, 100.0, 340.0))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s
