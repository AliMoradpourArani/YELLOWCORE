extends Control
class_name CardPanel
## Checkpoint card reward. Offers up to three cards, allows 1–2 picks, keeps
## picks distinct and applies them to the permanent save.

var needed := 1
var on_done: Callable

var offered: Array = []
var picked: Array = []

var _cards: HFlowContainer
var _confirm: Button
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.get_theme()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	set_meta("overlay", true)
	_offer()
	_build()


func _offer() -> void:
	var pool: Array = []
	for id in ["barrel", "lens", "capacitor"]:
		if Save.card_level(id) < Balance.CARD_MAX:
			pool.append(id)
	pool.shuffle()
	offered = pool.slice(0, 3)
	needed = mini(needed, offered.size())


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.016, 0.027, 0.05, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_sb(UITheme.PANEL, 20, UITheme.LINE, 1))
	panel.custom_minimum_size = Vector2(minf(760.0, maxf(320.0, get_viewport_rect().size.x - 28.0)), 0)
	center.add_child(panel)

	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 22)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pad.add_child(vb)

	var title := UIKit.title("پاداش نقطهٔ ذخیره", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := "یک کارت انتخاب کنید" if needed == 1 else "دو کارت متفاوت انتخاب کنید"
	if needed == 0:
		sub = "همهٔ کارت‌ها به حداکثر سطح رسیده‌اند"
	var sub_label := UIKit.label(sub, 15, UITheme.MUTED)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub_label)

	_cards = HFlowContainer.new()
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_cards)

	_hint = UIKit.label("", 13, UITheme.MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_hint)

	_confirm = UIKit.btn("تأیید", _confirm_pressed, true, 48)
	_confirm.custom_minimum_size = Vector2(0, 48)
	vb.add_child(_confirm)

	_refresh()


func _refresh() -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	for id in offered:
		_cards.add_child(_card(id, picked.has(id)))
	_confirm.disabled = picked.size() < needed
	_confirm.text = "تأیید" if needed > 0 else "ادامه"
	if needed == 0:
		_hint.text = ""
	elif picked.size() == needed:
		_hint.text = "انتخاب شما ثبت می‌شود."
	else:
		_hint.text = "%s انتخاب دیگر باقی مانده است." % UITheme.fa(needed - picked.size())


func _card(id: String, selected: bool) -> Button:
	var meta: Dictionary = Dialogs.CARD_META[id]
	var accent: Color = meta["color"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(196, 250)
	b.add_theme_stylebox_override("normal", UITheme.card_sb(accent, selected))
	b.add_theme_stylebox_override("hover", UITheme.card_sb(accent, true))
	b.add_theme_stylebox_override("pressed", UITheme.card_sb(accent, true))
	b.add_theme_stylebox_override("focus", UITheme.focus_sb())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(_pick.bind(id))

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)

	var icon := GeometryIcon.new()
	icon.kind = str(meta["icon"])
	icon.color = accent
	icon.custom_minimum_size = Vector2(64, 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)

	var name_label := UIKit.label(str(meta["name"]), 18, UITheme.TEXT, "bold")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)

	var desc := UIKit.label(str(meta["desc"]), 12, UITheme.MUTED)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(desc)

	var lvl := Save.card_level(id)
	var level_label := UIKit.label("سطح %s از ۳" % UITheme.fa(lvl), 13, accent, "semi")
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(level_label)

	var effect := UIKit.label("+%s٪ در هر سطح" % UITheme.fa(int(meta["per"])), 12, UITheme.TEXT)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(effect)

	v.add_child(UIKit.vspacer())

	var state_text := "انتخاب شد" if selected else "برای انتخاب کلیک کنید"
	var state_color := accent if selected else UITheme.MUTED
	if lvl >= Balance.CARD_MAX:
		state_text = "حداکثر سطح"
		state_color = UITheme.CYAN
	var state := UIKit.label(state_text, 12, state_color, "semi")
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(state)
	return b


func _pick(id: String) -> void:
	Snd.play("click")
	if picked.has(id):
		picked.erase(id)
	elif picked.size() < needed:
		picked.append(id)
	elif needed == 1:
		picked = [id]
	else:
		Snd.play("deny")
		return
	_refresh()


func _confirm_pressed() -> void:
	for id in picked:
		Save.upgrade_card(id)
	Save.save_game()
	Snd.play("checkpoint")
	var cb := on_done
	queue_free()
	if cb.is_valid():
		cb.call()
