extends Control
class_name TutorialOverlay
## Progressive spotlight tutorial overlay: dims the viewport around a real UI
## control or arena cluster so the highlighted area stays bright and clickable,
## paired with concise, contextual Persian instructions.

signal dismissed

var _dim_top: ColorRect
var _dim_bot: ColorRect
var _dim_left: ColorRect
var _dim_right: ColorRect
var _ring: ReferenceRect
var _card: PanelContainer
var _step_lbl: Label
var _text_lbl: Label
var _action_btn: Button

var _hole := Rect2()
var _on_continue: Callable
var _rect_getter: Callable
var _pulse := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	set_meta("overlay", true)

	var dim_col := Color(0.012, 0.020, 0.038, 0.76)
	_dim_top = _make_dim(dim_col)
	_dim_bot = _make_dim(dim_col)
	_dim_left = _make_dim(dim_col)
	_dim_right = _make_dim(dim_col)

	_ring = ReferenceRect.new()
	_ring.border_color = UITheme.YELLOW
	_ring.border_width = 2.5
	_ring.editor_only = false
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ring)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UITheme.panel_sb(UITheme.PANEL, 16, UITheme.YELLOW, 2))
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", UITheme.S4)
	pad.add_theme_constant_override("margin_right", UITheme.S4)
	pad.add_theme_constant_override("margin_top", UITheme.S3)
	pad.add_theme_constant_override("margin_bottom", UITheme.S3)
	_card.add_child(pad)

	var vb := UIKit.col(UITheme.S2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(vb)

	_step_lbl = UIKit.label("", UITheme.FS_XS, UITheme.YELLOW, "semi")
	_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT # visually right-aligned under RTL layout
	_step_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	vb.add_child(_step_lbl)

	_text_lbl = UIKit.label("", UITheme.FS_SM, UITheme.TEXT)
	_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT # visually right-aligned under RTL layout
	_text_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_text_lbl)

	_action_btn = UIKit.btn("متوجه شدم", _pressed_continue, true, 36)
	_action_btn.visible = false
	vb.add_child(_action_btn)

	resized.connect(_on_resized)


func _make_dim(col: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = col
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(c)
	return c


func show_step(rect: Rect2, step_text: String, body_text: String, show_continue := false, continue_label := "ادامه", on_continue := Callable(), rect_getter := Callable()) -> void:
	_rect_getter = rect_getter
	_hole = rect.grow(6.0)
	_step_lbl.text = step_text
	_step_lbl.visible = step_text != ""
	_text_lbl.text = body_text
	_on_continue = on_continue
	_action_btn.text = continue_label
	_action_btn.visible = show_continue
	visible = true
	_layout()
	call_deferred("_refresh_from_getter")


func _refresh_from_getter() -> void:
	if not visible:
		return
	if _rect_getter.is_valid():
		var fresh: Variant = _rect_getter.call()
		if typeof(fresh) == TYPE_RECT2 and (fresh as Rect2).size.x > 0.0:
			_hole = (fresh as Rect2).grow(6.0)
	_layout()


func _on_resized() -> void:
	if visible:
		call_deferred("_refresh_from_getter")


func _pressed_continue() -> void:
	Snd.play("click")
	if _on_continue.is_valid():
		_on_continue.call()
	else:
		dismissed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse += delta * 4.0
	var a := 0.55 + 0.45 * (0.5 + 0.5 * sin(_pulse))
	_ring.border_color = Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, a)


func _layout() -> void:
	var vp := size if size.x > 100.0 and size.y > 100.0 else get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var hx0 := clampf(_hole.position.x, 0.0, vp.x)
	var hy0 := clampf(_hole.position.y, 0.0, vp.y)
	var hx1 := clampf(_hole.end.x, hx0, vp.x)
	var hy1 := clampf(_hole.end.y, hy0, vp.y)

	_dim_top.position = Vector2.ZERO
	_dim_top.size = Vector2(vp.x, hy0)
	_dim_bot.position = Vector2(0.0, hy1)
	_dim_bot.size = Vector2(vp.x, maxf(0.0, vp.y - hy1))
	_dim_left.position = Vector2(0.0, hy0)
	_dim_left.size = Vector2(hx0, maxf(0.0, hy1 - hy0))
	_dim_right.position = Vector2(hx1, hy0)
	_dim_right.size = Vector2(maxf(0.0, vp.x - hx1), maxf(0.0, hy1 - hy0))

	_ring.position = Vector2(hx0, hy0)
	_ring.size = Vector2(hx1 - hx0, hy1 - hy0)

	# Explicitly constrain label wrap width BEFORE asking for combined minimum height;
	# otherwise an autowrap Label with 0 minimum width wraps 1 character per line (~1700px tall).
	var margin := 12.0
	var card_w := clampf(vp.x - margin * 2.0, 200.0, 340.0)
	var inner_w := maxf(140.0, card_w - float(UITheme.S4 * 2) - 8.0)
	_text_lbl.custom_minimum_size = Vector2(inner_w, 0.0)
	_card.custom_minimum_size = Vector2(card_w, 0.0)
	_card.reset_size()
	var min_sz := _card.get_combined_minimum_size()
	var card_h := clampf(min_sz.y, 64.0, vp.y * 0.45)
	_card.size = Vector2(card_w, card_h)

	var cx := clampf((hx0 + hx1) * 0.5 - card_w * 0.5, margin, maxf(margin, vp.x - card_w - margin))
	# Place above the spotlight if there is room, else below; never cover the hole.
	var cy := hy0 - card_h - 14.0
	if cy < margin:
		var below_y := hy1 + 14.0
		if below_y + card_h <= vp.y - margin:
			cy = below_y
		else:
			cy = clampf(margin, margin, maxf(margin, vp.y - card_h - margin))
	_card.position = Vector2(cx, cy)
