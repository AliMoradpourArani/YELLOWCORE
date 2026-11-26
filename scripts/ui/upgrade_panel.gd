extends Control
class_name UpgradePanel
## In-run Battle Workshop styled after The Tower - Idle Tower Defense.
## Progressive disclosure: starts ultra-simple with just the 3 basic upgrades
## (Damage, Attack Speed, Range), revealing Defense, Crit and Utility tabs as
## the player advances through waves.

const TABS := [
	{"id": "attack", "label": "حمله", "accent": UITheme.DAMAGE},
	{"id": "defense", "label": "دفاع", "accent": UITheme.HP},
	{"id": "utility", "label": "اقتصاد", "accent": UITheme.BLUE},
]

const STATS := [
	{"id": "damage", "tab": "attack", "name": "آسیب شلیک", "tip": "قدرت هر گلوله را افزایش می‌دهد", "icon": "sword", "accent": UITheme.DAMAGE},
	{"id": "rate", "tab": "attack", "name": "سرعت شلیک", "tip": "تعداد شلیک در هر ثانیه را بیشتر می‌کند", "icon": "arrow", "accent": UITheme.RATE},
	{"id": "range", "tab": "attack", "name": "برد شلیک", "tip": "فاصلهٔ هدف‌گیری هسته را بزرگ‌تر می‌کند", "icon": "target", "accent": UITheme.RANGE},
	{"id": "crit", "tab": "attack", "name": "ضربهٔ مرگبار", "tip": "احتمال آسیب دو برابر در هر شلیک", "icon": "lightning", "accent": UITheme.YELLOW},

	{"id": "hp", "tab": "defense", "name": "جان هسته", "tip": "حداکثر سلامت محفظهٔ هسته را بالا می‌برد", "icon": "heart", "accent": UITheme.HP},
	{"id": "defense", "tab": "defense", "name": "زره حفاظتی", "tip": "بخشی از ضربهٔ هر دشمن را دفع می‌کند", "icon": "shield", "accent": UITheme.CYAN},
	{"id": "thorns", "tab": "defense", "name": "تیغ دفاعی", "tip": "درصدی از آسیب را به دشمن مهاجم برمی‌گرداند", "icon": "sword", "accent": UITheme.RED},
	{"id": "regen", "tab": "defense", "name": "ترمیم خودکار", "tip": "در طول نبرد ذره‌ذره سلامت هسته را بازیابی می‌کند", "icon": "heart", "accent": UITheme.REGEN},

	{"id": "cash_bonus", "tab": "utility", "name": "ضریب شارژ", "tip": "شارژ دریافتی از نابودی دشمنان را چندبرابر می‌کند", "icon": "lightning", "accent": UITheme.CHARGE},
	{"id": "free_up", "tab": "utility", "name": "ارتقای خودکار", "tip": "پایان هر موج به‌احتمال مشخص یکی از ارتقاهای نبرد را رایگان بالا می‌برد", "icon": "crown", "accent": UITheme.YELLOW},
]

var game
var active_tab := "attack"
var _boxes: Dictionary = {}
var _tab_btns: Dictionary = {}
var _tab_rows: Dictionary = {}
var _tab_bar: HBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var root_col := VBoxContainer.new()
	root_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_col.add_theme_constant_override("separation", 8)
	root_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_col)

	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 8)
	_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_bar.custom_minimum_size = Vector2(0, 28)
	_tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_col.add_child(_tab_bar)

	for t in TABS:
		var tid := str(t["id"])
		var b := UIKit.btn(str(t["label"]), _select_tab.bind(tid), false, 28)
		b.custom_minimum_size = Vector2(88, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		_tab_bar.add_child(b)
		_tab_btns[tid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root_col.add_child(scroll)

	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(holder)

	for t in TABS:
		var tid := str(t["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.visible = (tid == active_tab)
		holder.add_child(row)
		_tab_rows[tid] = row

	for meta in STATS:
		var tid := str(meta["tab"])
		(_tab_rows[tid] as HBoxContainer).add_child(_build_box(meta))

	_refresh_tabs()
	sync()


func select_tab(tid: String, notify := true) -> void:
	_select_tab(tid, notify)


func _select_tab(tid: String, notify := true) -> void:
	if not _tab_btns.has(tid):
		return
	active_tab = tid
	if notify:
		Snd.play("click")
	_refresh_tabs()
	sync()
	if notify and game != null and game.has_method("on_tutorial_tab"):
		game.on_tutorial_tab(tid)


func _refresh_tabs() -> void:
	var has_def := Save.is_unlocked("defense")
	var has_tr := Save.is_unlocked("thorns_regen")
	var has_util := Save.is_unlocked("utility")
	var has_crit := Save.is_unlocked("crit")
	if _tab_bar != null:
		_tab_bar.visible = has_def or has_util
	if active_tab == "defense" and not has_def:
		active_tab = "attack"
	if active_tab == "utility" and not has_util:
		active_tab = "attack"

	for t in TABS:
		var tid := str(t["id"])
		var unlocked := (tid == "attack") or (tid == "defense" and has_def) or (tid == "utility" and has_util)
		var on := tid == active_tab and unlocked
		if _tab_rows.has(tid):
			(_tab_rows[tid] as Control).visible = on
		if _tab_btns.has(tid):
			var b: Button = _tab_btns[tid]
			b.visible = unlocked
			var accent: Color = t["accent"]
			var bg := Color("#162338") if on else Color("#0b121e")
			var brd := accent if on else UITheme.LINE
			b.add_theme_stylebox_override("normal", UITheme.panel_sb(bg, UITheme.RADIUS_SM, brd, 1))
			b.add_theme_stylebox_override("hover", UITheme.panel_sb(bg.lightened(0.08), UITheme.RADIUS_SM, brd, 1))
			b.add_theme_color_override("font_color", accent if on else UITheme.MUTED)

	if _boxes.has("crit"):
		(_boxes["crit"]["button"] as Control).visible = has_crit
	if _boxes.has("thorns"):
		(_boxes["thorns"]["button"] as Control).visible = has_tr
	if _boxes.has("regen"):
		(_boxes["regen"]["button"] as Control).visible = has_tr


func box_rect(id: String) -> Rect2:
	if _boxes.has(id):
		return (_boxes[id]["button"] as Control).get_global_rect()
	return Rect2()


func tab_rect(tid: String) -> Rect2:
	if _tab_btns.has(tid):
		return (_tab_btns[tid] as Control).get_global_rect()
	return Rect2()


func visible_box_ids() -> Array:
	var out: Array = []
	for meta in STATS:
		var id := str(meta["id"])
		if str(meta["tab"]) == active_tab and _boxes.has(id):
			var b: Control = _boxes[id]["button"]
			if b.visible:
				out.append(id)
	return out


func _build_box(meta: Dictionary) -> Control:
	var id := str(meta["id"])
	var accent: Color = meta["accent"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(78, 86)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = str(meta.get("tip", ""))
	b.add_theme_stylebox_override("normal", UITheme.panel_sb(UITheme.PANEL_2, UITheme.RADIUS_SM, UITheme.LINE, UITheme.BORDER))
	b.add_theme_stylebox_override("hover", UITheme.panel_sb(Color("#1a2536"), UITheme.RADIUS_SM, Color(accent.r, accent.g, accent.b, 0.7), UITheme.BORDER))
	b.add_theme_stylebox_override("pressed", UITheme.panel_sb(Color("#0d141f"), UITheme.RADIUS_SM, accent, UITheme.BORDER))
	b.add_theme_stylebox_override("disabled", UITheme.panel_sb(Color("#0d141f"), UITheme.RADIUS_SM, Color("#1b2636"), UITheme.BORDER))
	b.add_theme_stylebox_override("focus", UITheme.focus_sb())
	b.pressed.connect(_pressed.bind(id))

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", UITheme.S2)
	pad.add_theme_constant_override("margin_right", UITheme.S2)
	pad.add_theme_constant_override("margin_top", UITheme.S2)
	pad.add_theme_constant_override("margin_bottom", UITheme.S2)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UITheme.S1)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(UIKit.glyph(str(meta["icon"]), accent, 16.0, 2.1))
	var name_label := UIKit.label(str(meta["name"]), UITheme.FS_XS, UITheme.MUTED, "semi")
	head.add_child(name_label)
	v.add_child(head)

	var value := UIKit.label("۰", 20, UITheme.TEXT, "bold")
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
	price.add_theme_constant_override("separation", UITheme.S1 + 1)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_child(UIKit.glyph("lightning", UITheme.CHARGE, 15.0, 2.1))
	var price_label := UIKit.label("۰", UITheme.FS_SM, UITheme.CHARGE, "semi")
	price.add_child(price_label)
	price_holder.add_child(price)

	var max_label := UIKit.label("حداکثر", UITheme.FS_SM, UITheme.CYAN, "semi")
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
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "modulate", Color(1.35, 1.35, 1.28, 1.0), 0.06)
	tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(b, "modulate", Color(1, 1, 1, 1), UITheme.DUR_BASE)
	tw.tween_property(b, "scale", Vector2(1, 1), UITheme.DUR_BASE)


## Real current value of the stat, in fluent Persian units.
func _value_text(id: String) -> String:
	if game == null:
		return "۰"
	match id:
		"damage":
			return UITheme.dec(game.turret_damage())
		"rate":
			return UITheme.dec(1.0 / maxf(0.001, game.turret_interval()), 2)
		"range":
			return UITheme.whole(game.turret_range_px())
		"crit":
			return "%s درصد" % UITheme.whole(game.turret_crit_chance() * 100.0)
		"hp":
			return UITheme.whole(game.reactor_max_hp())
		"defense":
			return UITheme.dec(game.defense_abs(), 1)
		"thorns":
			return "%s درصد" % UITheme.whole(game.thorns_frac() * 100.0)
		"regen":
			return UITheme.dec(game.reactor_regen(), 2)
		"cash_bonus":
			return "×%s" % UITheme.dec(game.cash_mult(), 2)
		"free_up":
			return "%s درصد" % UITheme.whole(game.free_upgrade_chance() * 100.0)
		_:
			return "۰"


func sync() -> void:
	_refresh_tabs()
	if game == null:
		return
	for meta in STATS:
		var id := str(meta["id"])
		if not _boxes.has(id):
			continue
		var box: Button = _boxes[id]["button"]
		var lvl := int(game.temp.get(id, 0))
		var capped := lvl >= Balance.TEMP_MAX
		var cost := Balance.temp_cost(lvl, id)
		var affordable := int(game.charge) >= cost
		var value_label: Label = _boxes[id]["value"]
		var price_row: Control = _boxes[id]["price"]
		var price_label: Label = _boxes[id]["price_label"]
		var max_label: Label = _boxes[id]["max"]
		var accent: Color = _boxes[id]["accent"]

		value_label.text = _value_text(id)
		value_label.add_theme_color_override("font_color", UITheme.CYAN if capped else (accent if lvl > 0 else UITheme.TEXT))
		price_row.visible = not capped
		max_label.visible = capped
		price_label.text = UIKit.money(cost)
		price_label.add_theme_color_override("font_color", UITheme.CHARGE if affordable else UITheme.MUTED)
		box.disabled = capped or not game.running or game.paused or not affordable
		box.modulate = Color(1, 1, 1, 1) if (capped or affordable) else Color(1, 1, 1, 0.62)
