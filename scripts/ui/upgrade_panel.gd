extends Control
class_name UpgradePanel
## Persistent in-run upgrade strip. Three compact boxes: icon + name, the
## current bonus as the largest number, and the Charge price at the bottom.

const STATS := [
	{"id": "damage", "name": "آسیب", "icon": "sword", "accent": UITheme.YELLOW, "step": 15},
	{"id": "rate", "name": "شلیک", "icon": "arrow", "accent": UITheme.CYAN, "step": 10},
	{"id": "range", "name": "برد", "icon": "target", "accent": UITheme.BLUE, "step": 6},
]

var game
var _boxes: Dictionary = {}
var _row: HBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(scroll)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(_row)

	for meta in STATS:
		_row.add_child(_build_box(meta))
	sync()


func _build_box(meta: Dictionary) -> Control:
	var id := str(meta["id"])
	var accent: Color = meta["accent"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(98, 86)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", UITheme.panel_sb(UITheme.PANEL_2, 10, UITheme.LINE, 1))
	b.add_theme_stylebox_override("hover", UITheme.panel_sb(Color("#1a2536"), 10, Color(accent.r, accent.g, accent.b, 0.7), 1))
	b.add_theme_stylebox_override("pressed", UITheme.panel_sb(Color("#0d141f"), 10, accent, 1))
	b.add_theme_stylebox_override("disabled", UITheme.panel_sb(Color("#0d141f"), 10, Color("#1b2636"), 1))
	b.add_theme_stylebox_override("focus", UITheme.focus_sb())
	b.pressed.connect(_pressed.bind(id))

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(UIKit.glyph(str(meta["icon"]), accent, 14.0, 2.0))
	var name_label := UIKit.label(str(meta["name"]), 11, UITheme.MUTED, "semi")
	head.add_child(name_label)
	v.add_child(head)

	var value := UIKit.label("+۰٪", 23, UITheme.TEXT, "bold")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(value)

	var price_holder := Control.new()
	price_holder.custom_minimum_size = Vector2(0, 20)
	price_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(price_holder)

	var price := HBoxContainer.new()
	price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.add_theme_constant_override("separation", 4)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_child(UIKit.glyph("lightning", UITheme.CYAN, 13.0, 2.0))
	var price_label := UIKit.label("۰", 13, UITheme.CYAN, "semi")
	price.add_child(price_label)
	price_holder.add_child(price)

	var max_label := UIKit.label("حداکثر", 13, UITheme.CYAN, "semi")
	max_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	max_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	max_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	max_label.visible = false
	price_holder.add_child(max_label)

	_boxes[id] = {
		"button": b, "value": value, "price": price,
		"price_label": price_label, "max": max_label, "accent": accent,
	}
	return b


func _pressed(id: String) -> void:
	if game == null:
		return
	if game.buy_temp(id):
		flash(id)
	sync()


func flash(id: String) -> void:
	if not _boxes.has(id):
		return
	var b: Button = _boxes[id]["button"]
	var tw := create_tween()
	tw.tween_property(b, "modulate", Color(1.6, 1.6, 1.5, 1.0), 0.05)
	tw.tween_property(b, "modulate", Color(1, 1, 1, 1), 0.22)


func sync() -> void:
	if game == null:
		return
	for meta in STATS:
		var id := str(meta["id"])
		if not _boxes.has(id):
			continue
		var box: Button = _boxes[id]["button"]
		var lvl := int(game.temp.get(id, 0))
		var capped := lvl >= Balance.TEMP_MAX
		var cost := Balance.temp_cost(lvl)
		var affordable := int(game.charge) >= cost
		var value_label: Label = _boxes[id]["value"]
		var price_row: Control = _boxes[id]["price"]
		var price_label: Label = _boxes[id]["price_label"]
		var max_label: Label = _boxes[id]["max"]
		var accent: Color = _boxes[id]["accent"]

		value_label.text = "+%s٪" % UITheme.fa(lvl * int(meta["step"]))
		value_label.add_theme_color_override("font_color", UITheme.CYAN if capped else (accent if lvl > 0 else UITheme.TEXT))
		price_row.visible = not capped
		max_label.visible = capped
		price_label.text = UIKit.money(cost)
		price_label.add_theme_color_override("font_color", UITheme.CYAN if affordable else UITheme.MUTED)
		box.disabled = capped or not game.running or game.paused or not affordable
		box.modulate = Color(1, 1, 1, 1) if (capped or affordable) else Color(1, 1, 1, 0.62)
